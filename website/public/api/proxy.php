<?php
/**
 * Simsdey cPanel API Reverse Proxy
 * - Serves live read-only carrier catalogs (eSIM Access, Telnyx, Hero-SMS, 5SIM) immediately to unauthenticated visitors
 * - Requires verified Firebase ID token for any authenticated purchase/order/Paystack endpoint
 * - Never leaks server API keys or Paystack secret keys to browser JS
 */

define('SIMSDEY_PROXY', true);
@ini_set('display_errors', '0');
@ini_set('log_errors', '1');
error_reporting(0);

// Security headers & strict origin CORS policy
header('X-Content-Type-Options: nosniff');
header('X-Frame-Options: SAMEORIGIN');
header('Referrer-Policy: strict-origin-when-cross-origin');
header('Cache-Control: no-store, no-cache, must-revalidate');

$incomingOrigin = trim((string)($_SERVER['HTTP_ORIGIN'] ?? ''));
if ($incomingOrigin !== '') {
    $hostHeader = strtolower(trim((string)($_SERVER['HTTP_HOST'] ?? '')));
    $isLocalServer = strpos($hostHeader, 'localhost') === 0 || strpos($hostHeader, '127.0.0.1') === 0;
    $allowedOrigins = ['https://simsdey.com', 'https://www.simsdey.com'];
    if ($isLocalServer) {
        $allowedOrigins[] = 'http://localhost:3000';
        $allowedOrigins[] = 'http://127.0.0.1:3000';
    }
    if (!in_array($incomingOrigin, $allowedOrigins, true)) {
        http_response_code(403);
        header('Content-Type: application/json');
        echo json_encode(['status' => false, 'message' => 'Origin not permitted.']);
        exit;
    }
    header('Access-Control-Allow-Origin: ' . $incomingOrigin);
    header('Vary: Origin');
    header('Access-Control-Allow-Methods: GET, POST, DELETE, OPTIONS');
    header('Access-Control-Allow-Headers: Content-Type, Authorization, X-Firebase-Auth, RT-AccessCode');
    if (strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET') === 'OPTIONS') {
        http_response_code(204);
        exit;
    }
}

$STATIC_KEYS_FILE = __DIR__ . '/catalog_keys.php';
$DYNAMIC_KEYS_FILE = __DIR__ . '/.simsdey_catalog_keys.json';
$FIREBASE_WEB_API_KEY = 'AIzaSyAX_Ep4FOWrqo4G5mD9g_5eQ-kC-FbrDrI';
$FIREBASE_PROJECT_ID = 'simsdey';

function load_server_keys($staticFile, $dynamicFile) {
    $keys = [];
    if (file_exists($staticFile)) {
        $loaded = include $staticFile;
        if (is_array($loaded)) {
            $keys = $loaded;
        }
    }
    if (file_exists($dynamicFile)) {
        $raw = @file_get_contents($dynamicFile);
        $decoded = $raw ? json_decode($raw, true) : null;
        if (is_array($decoded)) {
            foreach ($decoded as $k => $v) {
                if (is_string($v) && trim($v) !== '') {
                    $keys[$k] = trim($v);
                }
            }
        }
    }
    return $keys;
}

function get_header_ci($headers, $nameLower) {
    foreach ($headers as $k => $v) {
        if (strtolower($k) === $nameLower) {
            return trim((string)$v);
        }
    }
    return '';
}

function get_bearer_token($incomingHeaders) {
    $auth = get_header_ci($incomingHeaders, 'authorization');
    if (stripos($auth, 'Bearer ') === 0) {
        return trim(substr($auth, 7));
    }
    $srv = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '';
    if (stripos($srv, 'Bearer ') === 0) {
        return trim(substr($srv, 7));
    }
    return '';
}

function verify_firebase_user_info($idToken, $apiKey) {
    if (!$idToken || !function_exists('curl_init')) return null;
    $ch = curl_init('https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=' . urlencode($apiKey));
    curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
    curl_setopt($ch, CURLOPT_POST, true);
    curl_setopt($ch, CURLOPT_TIMEOUT, 10);
    curl_setopt($ch, CURLOPT_HTTPHEADER, ['Content-Type: application/json']);
    curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode(['idToken' => $idToken]));
    $resp = curl_exec($ch);
    $code = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);
    if ($code !== 200 || !$resp) return null;
    $authData = json_decode($resp, true);
    $u = $authData['users'][0] ?? null;
    if (!is_array($u) || empty($u['localId'])) return null;
    return [
        'uid' => (string)$u['localId'],
        'email' => (string)($u['email'] ?? ''),
        'displayName' => (string)($u['displayName'] ?? ''),
    ];
}

function verify_firebase_user($idToken, $apiKey) {
    $info = verify_firebase_user_info($idToken, $apiKey);
    return $info ? $info['uid'] : '';
}

function firestore_rest_get_doc($projectId, $idToken, $collection, $docId) {
    $url = "https://firestore.googleapis.com/v1/projects/{$projectId}/databases/(default)/documents/{$collection}/" . rawurlencode($docId);
    $ch = curl_init($url);
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_TIMEOUT => 10,
        CURLOPT_HTTPHEADER => ['Authorization: Bearer ' . $idToken, 'Accept: application/json'],
    ]);
    $resp = curl_exec($ch);
    $code = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);
    if ($code !== 200 || !$resp) return null;
    return json_decode($resp, true);
}

function firestore_rest_patch_fields($projectId, $idToken, $collection, $docId, $fields, $fieldPaths) {
    $qs = implode('&', array_map(function($p) {
        return 'updateMask.fieldPaths=' . rawurlencode($p);
    }, $fieldPaths));
    $url = "https://firestore.googleapis.com/v1/projects/{$projectId}/databases/(default)/documents/{$collection}/" . rawurlencode($docId) . '?' . $qs;
    $ch = curl_init($url);
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CUSTOMREQUEST => 'PATCH',
        CURLOPT_TIMEOUT => 10,
        CURLOPT_HTTPHEADER => ['Authorization: Bearer ' . $idToken, 'Content-Type: application/json'],
        CURLOPT_POSTFIELDS => json_encode(['fields' => $fields]),
    ]);
    curl_exec($ch);
    $code = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);
    return ($code >= 200 && $code < 300);
}

function firestore_num_field($field) {
    if (!is_array($field)) return 0.0;
    if (isset($field['doubleValue'])) return (float)$field['doubleValue'];
    if (isset($field['integerValue'])) return (float)$field['integerValue'];
    return 0.0;
}

function firestore_user_phone_numbers($projectId, $idToken, $uid) {
    $url = "https://firestore.googleapis.com/v1/projects/{$projectId}/databases/(default)/documents:runQuery";
    $body = [
        'structuredQuery' => [
            'from' => [['collectionId' => 'phone_numbers']],
            'where' => [
                'fieldFilter' => [
                    'field' => ['fieldPath' => 'userId'],
                    'op' => 'EQUAL',
                    'value' => ['stringValue' => $uid],
                ],
            ],
        ],
    ];
    $ch = curl_init($url);
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_POST => true,
        CURLOPT_TIMEOUT => 10,
        CURLOPT_HTTPHEADER => ['Authorization: Bearer ' . $idToken, 'Content-Type: application/json'],
        CURLOPT_POSTFIELDS => json_encode($body),
    ]);
    $resp = curl_exec($ch);
    $code = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);
    if ($code !== 200 || !$resp) return [];
    $rows = json_decode($resp, true);
    return is_array($rows) ? $rows : [];
}

function telnyx_plan_max_quotas($billingPeriod, $purchasePrice) {
    $bp = strtolower(trim((string)$billingPeriod));
    $price = (float)$purchasePrice;
    if ($price < 2.50) return ['voice' => 0, 'sms' => 0];
    if ($bp === 'daily') return ['voice' => 5, 'sms' => 5];
    if ($bp === 'weekly') return ['voice' => 10, 'sms' => 10];
    if ($price < 4.50) return ['voice' => 10, 'sms' => 10];
    return ['voice' => 20, 'sms' => 25];
}

function usage_ledger_path() {
    return __DIR__ . '/.simsdey_usage_ledger.json';
}

function usage_ledger_get_sms($docId) {
    $path = usage_ledger_path();
    if (!file_exists($path)) return 0;
    $data = json_decode((string)@file_get_contents($path), true);
    if (!is_array($data)) return 0;
    return (int)($data['sms:' . $docId] ?? 0);
}

function usage_ledger_inc_sms($docId) {
    $path = usage_ledger_path();
    $data = file_exists($path) ? (json_decode((string)@file_get_contents($path), true) ?: []) : [];
    if (!is_array($data)) $data = [];
    $key = 'sms:' . $docId;
    $data[$key] = ((int)($data[$key] ?? 0)) + 1;
    @file_put_contents($path, json_encode($data), LOCK_EX);
    @chmod($path, 0600);
}

function usage_ledger_dec_sms($docId) {
    $path = usage_ledger_path();
    if (!file_exists($path)) return;
    $data = json_decode((string)@file_get_contents($path), true);
    if (!is_array($data)) return;
    $key = 'sms:' . $docId;
    $cur = (int)($data[$key] ?? 0);
    if ($cur > 0) {
        $data[$key] = $cur - 1;
        @file_put_contents($path, json_encode($data), LOCK_EX);
        @chmod($path, 0600);
    }
}

function normalize_e164_number($raw) {
    $trimmed = trim((string)$raw);
    if ($trimmed === '') return '';
    $cleaned = preg_replace('/[^\d+]/', '', $trimmed);
    if (strpos($cleaned, '+') === 0) return $cleaned;
    if (preg_match('/^\d{10}$/', $cleaned) === 1) return '+1' . $cleaned;
    if (preg_match('/^1\d{10}$/', $cleaned) === 1) return '+' . $cleaned;
    return '+' . $cleaned;
}

function compute_outbound_destination_pricing($rawDest) {
    $e164 = normalize_e164_number($rawDest);
    if ($e164 === '' || strlen($e164) < 7) {
        return [
            'allowed' => false,
            'reason' => 'Enter a valid destination phone number.',
            'tier' => 'invalid',
            'label' => 'Invalid',
            'supportsCredits' => false,
            'voiceRateUsd' => 0.05,
            'smsRateUsd' => 0.02,
        ];
    }
    $blockedPrefixes = [
        '+1900', '+1976', '+1809', '+1829', '+1849', '+1876',
        '+1242', '+1246', '+1264', '+1268', '+1284', '+1345',
        '+1441', '+1473', '+1649', '+1664', '+1721', '+1758',
        '+1767', '+1784', '+1868', '+1869',
        '+4470', '+4484', '+4487', '+449',
        '+881', '+882', '+883', '+53', '+850',
    ];
    foreach ($blockedPrefixes as $pfx) {
        if (strpos($e164, $pfx) === 0) {
            return [
                'allowed' => false,
                'reason' => 'Calls and SMS to premium-rate, satellite, or restricted prefixes are not supported.',
                'tier' => 'blocked',
                'label' => 'Restricted',
                'supportsCredits' => false,
                'voiceRateUsd' => 0.0,
                'smsRateUsd' => 0.0,
            ];
        }
    }
    if (strpos($e164, '+1') === 0) {
        return [
            'allowed' => true,
            'reason' => '',
            'tier' => 'tier1',
            'label' => 'US / Canada',
            'supportsCredits' => true,
            'voiceRateUsd' => 0.05,
            'smsRateUsd' => 0.02,
        ];
    }
    if (strpos($e164, '+44') === 0) {
        return [
            'allowed' => true,
            'reason' => '',
            'tier' => 'tier1',
            'label' => 'United Kingdom',
            'supportsCredits' => true,
            'voiceRateUsd' => 0.05,
            'smsRateUsd' => 0.02,
        ];
    }
    foreach (['+31', '+33', '+34', '+39', '+49', '+61', '+91'] as $t2) {
        if (strpos($e164, $t2) === 0) {
            return [
                'allowed' => true,
                'reason' => '',
                'tier' => 'tier2',
                'label' => 'EU / AU / IN',
                'supportsCredits' => false,
                'voiceRateUsd' => 0.15,
                'smsRateUsd' => 0.06,
            ];
        }
    }
    return [
        'allowed' => true,
        'reason' => '',
        'tier' => 'tier3',
        'label' => 'International',
        'supportsCredits' => false,
        'voiceRateUsd' => 0.35,
        'smsRateUsd' => 0.10,
    ];
}

function compute_user_talk_capacity($projectId, $idToken, $uid, $targetFromNumber = '') {
    $rows = firestore_user_phone_numbers($projectId, $idToken, $uid);
    $normTarget = preg_replace('/[^\d+]/', '', trim((string)$targetFromNumber));
    $matchedDoc = null;
    $lineVoiceRem = 0;
    $lineSmsRem = 0;
    $lineSmsUsed = 0;
    $anyVoiceRem = 0;
    $hasActiveVoiceLine = false;

    foreach ($rows as $row) {
        $doc = $row['document'] ?? null;
        if (!is_array($doc)) continue;
        $fields = $doc['fields'] ?? [];
        $status = strtolower((string)($fields['status']['stringValue'] ?? 'active'));
        if ($status !== 'active') continue;
        $docId = basename((string)($doc['name'] ?? ''));
        $supportsVoice = !isset($fields['supportsVoice']) || !empty($fields['supportsVoice']['booleanValue']);
        if ($supportsVoice) {
            $hasActiveVoiceLine = true;
        }
        $bp = (string)($fields['billingPeriod']['stringValue'] ?? 'monthly');
        $price = firestore_num_field($fields['purchasePrice'] ?? null);
        $planMax = telnyx_plan_max_quotas($bp, $price);

        $incVoice = min($planMax['voice'], (int)firestore_num_field($fields['includedVoiceMinutes'] ?? null));
        $usedVoice = max(0, (int)firestore_num_field($fields['voiceMinutesUsed'] ?? null));
        $remVoice = max(0, $incVoice - $usedVoice);

        $incSms = min($planMax['sms'], (int)firestore_num_field($fields['includedSmsCount'] ?? null));
        $usedSmsFs = max(0, (int)firestore_num_field($fields['smsUsedCount'] ?? null));
        $usedSmsServer = usage_ledger_get_sms($docId);
        $effectiveSmsUsed = max($usedSmsFs, $usedSmsServer);
        $remSms = max(0, $incSms - $effectiveSmsUsed);

        $anyVoiceRem += $remVoice;

        if ($normTarget !== '') {
            $pn = trim((string)($fields['phoneNumber']['stringValue'] ?? ''));
            $normPn = preg_replace('/[^\d+]/', '', $pn);
            if ($pn === trim((string)$targetFromNumber) || ($normPn !== '' && $normPn === $normTarget)) {
                $matchedDoc = $docId;
                $lineVoiceRem = $remVoice;
                $lineSmsRem = $remSms;
                $lineSmsUsed = $effectiveSmsUsed;
            }
        }
    }

    $userDoc = firestore_rest_get_doc($projectId, $idToken, 'users', $uid);
    $uFields = is_array($userDoc['fields'] ?? null) ? $userDoc['fields'] : [];
    $packVoice = max(0, (int)firestore_num_field($uFields['talkVoiceMinutes'] ?? null));
    $packSms = max(0, (int)firestore_num_field($uFields['talkSmsCount'] ?? null));

    $walletDoc = firestore_rest_get_doc($projectId, $idToken, 'wallets', $uid);
    $wFields = is_array($walletDoc['fields'] ?? null) ? $walletDoc['fields'] : [];
    $isFrozen = (bool)($wFields['isFrozen']['booleanValue'] ?? false);
    $balUsd = $isFrozen ? 0.0 : max(0.0, firestore_num_field($wFields['balance'] ?? null));

    return [
        'matchedDocId' => $matchedDoc,
        'lineVoiceRem' => $lineVoiceRem,
        'lineSmsRem' => $lineSmsRem,
        'lineSmsUsed' => $lineSmsUsed,
        'anyVoiceRem' => $anyVoiceRem,
        'hasActiveVoiceLine' => $hasActiveVoiceLine,
        'packVoice' => $packVoice,
        'packSms' => $packSms,
        'walletFrozen' => $isFrozen,
        'walletBalance' => $balUsd,
        'userDoc' => $userDoc,
    ];
}

function number_routing_path() {
    return __DIR__ . '/.simsdey_number_routing.json';
}

function load_number_routing() {
    $path = number_routing_path();
    if (!file_exists($path)) return [];
    $data = json_decode((string)@file_get_contents($path), true);
    return is_array($data) ? $data : [];
}

function save_number_routing($map) {
    $path = number_routing_path();
    @file_put_contents($path, json_encode($map), LOCK_EX);
    @chmod($path, 0600);
}

function upsert_number_routing_entry($phoneNumber, $userId, $sipUsername = '', $forwardingNumber = '', $telnyxNumberId = '') {
    $norm = normalize_e164_number($phoneNumber);
    if ($norm === '' || trim((string)$userId) === '') return;
    $map = load_number_routing();
    $prev = is_array($map[$norm] ?? null) ? $map[$norm] : [];
    $map[$norm] = [
        'phoneNumber' => $norm,
        'userId' => trim((string)$userId),
        'sipUsername' => trim((string)$sipUsername) !== '' ? trim((string)$sipUsername) : (string)($prev['sipUsername'] ?? ''),
        'forwardingNumber' => trim((string)$forwardingNumber),
        'telnyxNumberId' => trim((string)$telnyxNumberId) !== '' ? trim((string)$telnyxNumberId) : (string)($prev['telnyxNumberId'] ?? ''),
        'updatedAt' => time(),
    ];
    save_number_routing($map);
}

function remove_number_routing_by_target($target, $uid) {
    $clean = trim((string)$target);
    if ($clean === '') return;
    $norm = normalize_e164_number($clean);
    $map = load_number_routing();
    $changed = false;
    foreach ($map as $pn => $entry) {
        if (!is_array($entry) || (string)($entry['userId'] ?? '') !== (string)$uid) continue;
        if ($pn === $norm || $pn === $clean || (string)($entry['telnyxNumberId'] ?? '') === $clean) {
            unset($map[$pn]);
            $changed = true;
        }
    }
    if ($changed) save_number_routing($map);
}

function sync_user_routing_from_firestore($projectId, $idToken, $uid, $fallbackSip = '') {
    $rows = firestore_user_phone_numbers($projectId, $idToken, $uid);
    $userDoc = firestore_rest_get_doc($projectId, $idToken, 'users', $uid);
    $uFields = is_array($userDoc['fields'] ?? null) ? $userDoc['fields'] : [];
    $userSip = trim((string)($uFields['telnyxSipUsername']['stringValue'] ?? ''));
    if ($userSip === '' && trim((string)$fallbackSip) !== '') {
        $userSip = trim((string)$fallbackSip);
    }
    $userFwd = trim((string)($uFields['forwardingNumber']['stringValue'] ?? ''));

    $map = load_number_routing();
    $activeNorms = [];
    foreach ($rows as $row) {
        $doc = $row['document'] ?? null;
        if (!is_array($doc)) continue;
        $fields = $doc['fields'] ?? [];
        $status = strtolower((string)($fields['status']['stringValue'] ?? 'active'));
        $pn = normalize_e164_number((string)($fields['phoneNumber']['stringValue'] ?? ''));
        if ($pn === '') continue;
        if ($status !== 'active') {
            if (($map[$pn]['userId'] ?? '') === $uid) {
                unset($map[$pn]);
            }
            continue;
        }
        $activeNorms[$pn] = true;
        $lineSip = trim((string)($fields['sipUsername']['stringValue'] ?? ''));
        $lineFwd = trim((string)($fields['forwardingNumber']['stringValue'] ?? ''));
        $telnyxNumId = trim((string)($fields['telnyxNumberId']['stringValue'] ?? ''));
        $effectiveFwd = $lineFwd !== '' ? $lineFwd : ($lineSip === '' ? $userFwd : '');
        $effectiveSip = $effectiveFwd !== '' ? '' : ($lineSip !== '' ? $lineSip : $userSip);
        $map[$pn] = [
            'phoneNumber' => $pn,
            'userId' => $uid,
            'sipUsername' => $effectiveSip,
            'forwardingNumber' => $effectiveFwd,
            'telnyxNumberId' => $telnyxNumId,
            'updatedAt' => time(),
        ];
    }
    save_number_routing($map);
    return count($activeNorms);
}

function inbox_sms_path() {
    return __DIR__ . '/.simsdey_inbox_sms.json';
}

function append_inbox_sms($userId, $msgRecord) {
    $path = inbox_sms_path();
    $data = file_exists($path) ? (json_decode((string)@file_get_contents($path), true) ?: []) : [];
    if (!is_array($data)) $data = [];
    $list = is_array($data[$userId] ?? null) ? $data[$userId] : [];
    $msgId = (string)($msgRecord['id'] ?? '');
    foreach ($list as $existing) {
        if ((string)($existing['id'] ?? '') === $msgId && $msgId !== '') {
            return;
        }
    }
    $list[] = $msgRecord;
    if (count($list) > 200) {
        $list = array_slice($list, -200);
    }
    $data[$userId] = $list;
    @file_put_contents($path, json_encode($data), LOCK_EX);
    @chmod($path, 0600);
}

function list_or_ack_inbox_sms($userId, $ackIds = null) {
    $path = inbox_sms_path();
    if (!file_exists($path)) return [];
    $data = json_decode((string)@file_get_contents($path), true);
    if (!is_array($data)) return [];
    $list = is_array($data[$userId] ?? null) ? $data[$userId] : [];
    if (is_array($ackIds) && count($ackIds) > 0) {
        $ackSet = array_flip(array_map('strval', $ackIds));
        $remaining = [];
        foreach ($list as $item) {
            $id = (string)($item['id'] ?? '');
            if ($id === '' || !isset($ackSet[$id])) {
                $remaining[] = $item;
            }
        }
        $data[$userId] = $remaining;
        @file_put_contents($path, json_encode($data), LOCK_EX);
        @chmod($path, 0600);
        return $remaining;
    }
    return $list;
}

function firestore_user_owns_phone_number($projectId, $idToken, $uid, $targetValue, $matchById = false) {
    $cleanTarget = trim((string)$targetValue);
    if ($cleanTarget === '') return false;
    $normTarget = preg_replace('/[^\d+]/', '', $cleanTarget);
    $rows = firestore_user_phone_numbers($projectId, $idToken, $uid);
    if (empty($rows)) return false;

    foreach ($rows as $row) {
        $doc = $row['document'] ?? null;
        if (!is_array($doc)) continue;
        $fields = $doc['fields'] ?? [];
        $docName = (string)($doc['name'] ?? '');
        $docId = basename($docName);
        $status = strtolower((string)($fields['status']['stringValue'] ?? 'active'));
        if ($matchById) {
            $tNumId = (string)($fields['telnyxNumberId']['stringValue'] ?? '');
            $extRef = (string)($fields['externalRef']['stringValue'] ?? '');
            $fId = (string)($fields['id']['stringValue'] ?? '');
            if ($docId === $cleanTarget || $fId === $cleanTarget || $tNumId === $cleanTarget || $extRef === $cleanTarget) {
                return true;
            }
        } else {
            if ($status !== 'active') continue;
            $pn = trim((string)($fields['phoneNumber']['stringValue'] ?? ''));
            $normPn = preg_replace('/[^\d+]/', '', $pn);
            if ($pn === $cleanTarget || ($normTarget !== '' && $normPn === $normTarget)) {
                return true;
            }
        }
    }
    return false;
}

function telnyx_json_request($method, $url, $telnyxKey, $payload = null) {
    $headers = [
        'Authorization: Bearer ' . $telnyxKey,
        'Accept: application/json',
    ];
    if ($payload !== null) {
        $headers[] = 'Content-Type: application/json';
    }
    $ch = curl_init($url);
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_CUSTOMREQUEST => $method,
        CURLOPT_TIMEOUT => 15,
        CURLOPT_HTTPHEADER => $headers,
    ]);
    if ($payload !== null) {
        curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($payload));
    }
    $resp = curl_exec($ch);
    $code = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);
    return [$code, $resp ? json_decode($resp, true) : null, $resp];
}

function verify_firebase_admin($idToken, $apiKey, $projectId) {
    $uid = verify_firebase_user($idToken, $apiKey);
    if (!$uid) return false;

    $docUrl = "https://firestore.googleapis.com/v1/projects/{$projectId}/databases/(default)/documents/users/" . urlencode($uid);
    $ch2 = curl_init($docUrl);
    curl_setopt($ch2, CURLOPT_RETURNTRANSFER, true);
    curl_setopt($ch2, CURLOPT_TIMEOUT, 10);
    curl_setopt($ch2, CURLOPT_HTTPHEADER, [
        'Authorization: Bearer ' . $idToken,
        'Accept: application/json',
    ]);
    $docResp = curl_exec($ch2);
    $docCode = (int)curl_getinfo($ch2, CURLINFO_HTTP_CODE);
    curl_close($ch2);
    if ($docCode !== 200 || !$docResp) return false;

    $docJson = json_decode($docResp, true);
    $fields = $docJson['fields'] ?? [];
    $role = strtolower((string)($fields['role']['stringValue'] ?? ''));
    $isAdminFlag = (bool)($fields['isAdmin']['booleanValue'] ?? false);
    return $isAdminFlag || $role === 'admin' || $role === 'superadmin';
}

$incomingHeaders = function_exists('getallheaders') ? getallheaders() : [];

// Endpoint: /api/proxy.php?action=sync_catalog_keys (Admin only)
if (($_GET['action'] ?? '') === 'sync_catalog_keys') {
    header('Content-Type: application/json');
    if (strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'POST') {
        http_response_code(405);
        echo json_encode(['status' => false, 'message' => 'Method not allowed.']);
        exit;
    }

    $idToken = get_bearer_token($incomingHeaders);
    if (!verify_firebase_admin($idToken, $FIREBASE_WEB_API_KEY, $FIREBASE_PROJECT_ID)) {
        http_response_code(403);
        echo json_encode(['status' => false, 'message' => 'Admin authentication required.']);
        exit;
    }

    $payload = json_decode((string)file_get_contents('php://input'), true);
    if (!is_array($payload)) {
        http_response_code(400);
        echo json_encode(['status' => false, 'message' => 'Invalid JSON payload.']);
        exit;
    }

    $existing = file_exists($DYNAMIC_KEYS_FILE) ? (json_decode((string)@file_get_contents($DYNAMIC_KEYS_FILE), true) ?: []) : [];
    foreach (['esim_access', 'telnyx', 'fivesim', 'herosms', 'sms_activate', 'brevo'] as $allowedKey) {
        if (isset($payload[$allowedKey]) && is_string($payload[$allowedKey])) {
            $val = trim($payload[$allowedKey]);
            if ($val !== '') {
                $existing[$allowedKey] = $val;
            }
        }
    }
    if (!empty($existing['sms_activate']) && empty($existing['herosms'])) {
        $existing['herosms'] = $existing['sms_activate'];
    }
    unset($existing['pvadeals']);
    $existing['updatedAt'] = gmdate('c');

    if (@file_put_contents($DYNAMIC_KEYS_FILE, json_encode($existing), LOCK_EX) === false) {
        http_response_code(500);
        echo json_encode(['status' => false, 'message' => 'Unable to write server catalog key cache.']);
        exit;
    }
    @chmod($DYNAMIC_KEYS_FILE, 0600);
    // Invalidate cached OTP balances and catalogs immediately after key changes
    foreach (glob(rtrim(sys_get_temp_dir(), '/') . '/simsdey_otp_*') ?: [] as $tmpFile) {
        @unlink($tmpFile);
    }
    echo json_encode(['status' => true, 'message' => 'Server catalog keys synced.']);
    exit;
}

function ga4_base64url($data) {
    return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
}

function ga4_get_access_token($sa) {
    $clientEmail = trim((string)($sa['client_email'] ?? ''));
    $privateKey = (string)($sa['private_key'] ?? '');
    if ($clientEmail === '' || $privateKey === '') {
        return [null, 'Invalid service account JSON: missing client_email or private_key.'];
    }
    $now = time();
    $header = ga4_base64url(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
    $claims = ga4_base64url(json_encode([
        'iss' => $clientEmail,
        'scope' => 'https://www.googleapis.com/auth/analytics.readonly',
        'aud' => 'https://oauth2.googleapis.com/token',
        'iat' => $now,
        'exp' => $now + 3600,
    ]));
    $unsigned = $header . '.' . $claims;
    $sig = '';
    if (!function_exists('openssl_sign') || !@openssl_sign($unsigned, $sig, $privateKey, OPENSSL_ALGO_SHA256)) {
        return [null, 'Server OpenSSL unable to sign service account JWT.'];
    }
    $jwt = $unsigned . '.' . ga4_base64url($sig);

    $ch = curl_init('https://oauth2.googleapis.com/token');
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_POST => true,
        CURLOPT_TIMEOUT => 12,
        CURLOPT_HTTPHEADER => ['Content-Type: application/x-www-form-urlencoded'],
        CURLOPT_POSTFIELDS => http_build_query([
            'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
            'assertion' => $jwt,
        ]),
    ]);
    $resp = curl_exec($ch);
    $code = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);
    $json = $resp ? json_decode($resp, true) : null;
    if ($code !== 200 || empty($json['access_token'])) {
        $msg = (string)($json['error_description'] ?? $json['error'] ?? ('OAuth token exchange failed (HTTP ' . $code . ')'));
        return [null, $msg];
    }
    return [(string)$json['access_token'], ''];
}

function ga4_post_report($accessToken, $propertyId, $endpoint, $payload) {
    $url = "https://analyticsdata.googleapis.com/v1beta/properties/" . rawurlencode($propertyId) . ":" . $endpoint;
    $ch = curl_init($url);
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_POST => true,
        CURLOPT_TIMEOUT => 15,
        CURLOPT_HTTPHEADER => [
            'Authorization: Bearer ' . $accessToken,
            'Content-Type: application/json',
            'Accept: application/json',
        ],
        CURLOPT_POSTFIELDS => json_encode($payload),
    ]);
    $resp = curl_exec($ch);
    $code = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);
    $json = $resp ? json_decode($resp, true) : null;
    return [$code, $json];
}

// Endpoint: /api/proxy.php?action=test_brevo (Admin only)
if (($_GET['action'] ?? '') === 'test_brevo') {
    header('Content-Type: application/json');
    if (strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'POST') {
        http_response_code(405);
        echo json_encode(['status' => false, 'message' => 'Method not allowed.']);
        exit;
    }

    $idToken = get_bearer_token($incomingHeaders);
    if (!verify_firebase_admin($idToken, $FIREBASE_WEB_API_KEY, $FIREBASE_PROJECT_ID)) {
        http_response_code(403);
        echo json_encode(['status' => false, 'message' => 'Admin authentication required.']);
        exit;
    }

    $payload = json_decode((string)file_get_contents('php://input'), true);
    $serverKeys = load_server_keys($STATIC_KEYS_FILE, $DYNAMIC_KEYS_FILE);
    $brevoKey = trim((string)(is_array($payload) && !empty($payload['apiKey']) ? $payload['apiKey'] : ($serverKeys['brevo'] ?? '')));
    if ($brevoKey === '') {
        http_response_code(400);
        echo json_encode(['status' => false, 'message' => 'Brevo API key is missing.']);
        exit;
    }

    $ch = curl_init('https://api.brevo.com/v3/account');
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_TIMEOUT => 12,
        CURLOPT_HTTPHEADER => ['api-key: ' . $brevoKey, 'Accept: application/json'],
    ]);
    $resp = curl_exec($ch);
    $code = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);
    $json = $resp ? json_decode($resp, true) : null;
    if ($code === 200 && is_array($json)) {
        $acctEmail = (string)($json['email'] ?? '');
        $planType = (string)($json['plan'][0]['type'] ?? 'free');
        $credits = $json['plan'][0]['credits'] ?? null;
        $creditInfo = $credits !== null ? " • {$credits} email credits" : '';
        echo json_encode([
            'status' => true,
            'message' => "Brevo connected! Account: {$acctEmail} ({$planType}{$creditInfo}).",
        ]);
        exit;
    }

    $errMsg = (string)($json['message'] ?? ('Brevo rejected API key (HTTP ' . $code . ')'));
    http_response_code($code >= 400 ? $code : 400);
    echo json_encode(['status' => false, 'message' => $errMsg]);
    exit;
}

function default_welcome_email_template() {
    return [
        'enabled' => true,
        'senderName' => 'Simsdey',
        'senderEmail' => 'jmorris547@gmail.com',
        'replyToEmail' => 'support@simsdey.com',
        'subject' => 'Welcome to Simsdey, {{fullName}}!',
        'headline' => 'Your Global Connectivity Account Is Ready',
        'messageBody' => "Hi {{fullName}},\n\nWelcome to Simsdey! Your account ({{email}}) is now active.\n\nYou can now:\n• Activate travel eSIM data plans across 190+ destinations in seconds\n• Rent private virtual phone numbers for calls and two-way SMS\n• Get instant Quick OTP verification numbers with automatic wallet credit if no SMS arrives\n\nYour personal invite code is {{referralCode}} — share it with friends to earn rewards when they order.\n\nNeed help? Simply reply to this email or reach us anytime at support@simsdey.com.",
        'ctaText' => 'Explore Simsdey Marketplace',
        'ctaUrl' => 'https://simsdey.com/esim',
        'footerNote' => 'Simsdey Digital Telecom • https://simsdey.com',
    ];
}

function render_welcome_email_content($tpl, $vars) {
    $replacePlain = function($str) use ($vars) {
        return strtr((string)$str, [
            '{{fullName}}' => $vars['fullName'],
            '{{firstName}}' => $vars['firstName'],
            '{{email}}' => $vars['email'],
            '{{referralCode}}' => $vars['referralCode'],
        ]);
    };
    $replaceSafeHtml = function($str) use ($vars) {
        $escaped = htmlspecialchars((string)$str, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
        return strtr($escaped, [
            '{{fullName}}' => htmlspecialchars($vars['fullName'], ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8'),
            '{{firstName}}' => htmlspecialchars($vars['firstName'], ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8'),
            '{{email}}' => htmlspecialchars($vars['email'], ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8'),
            '{{referralCode}}' => htmlspecialchars($vars['referralCode'], ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8'),
        ]);
    };

    $subject = trim($replacePlain($tpl['subject'] ?? 'Welcome to Simsdey!'));
    $headline = $replaceSafeHtml($tpl['headline'] ?? '');
    $bodyRaw = $replaceSafeHtml($tpl['messageBody'] ?? '');
    $bodyHtmlParagraphs = '';
    foreach (preg_split("/\r\n|\n|\r/", $bodyRaw) as $line) {
        $trimmed = trim($line);
        if ($trimmed === '') {
            $bodyHtmlParagraphs .= '<div style="height:12px;"></div>';
        } else {
            $bodyHtmlParagraphs .= '<p style="margin:0 0 8px 0;color:#CBD5E1;font-size:15px;line-height:1.6;">' . $trimmed . '</p>';
        }
    }

    $ctaText = $replaceSafeHtml($tpl['ctaText'] ?? '');
    $ctaUrl = trim($replacePlain($tpl['ctaUrl'] ?? 'https://simsdey.com/esim'));
    if (!preg_match('#^https?://#i', $ctaUrl)) {
        $ctaUrl = 'https://simsdey.com/esim';
    }
    $ctaSafeUrl = htmlspecialchars($ctaUrl, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
    $footerNote = $replaceSafeHtml($tpl['footerNote'] ?? 'Simsdey Digital Telecom • https://simsdey.com');

    $ctaBlock = $ctaText !== ''
        ? '<div style="margin:26px 0 8px 0;"><a href="' . $ctaSafeUrl . '" style="display:inline-block;background:#84CC16;color:#090D16;font-weight:800;font-size:14px;text-decoration:none;padding:13px 24px;border-radius:12px;">' . $ctaText . '</a></div>'
        : '';

    $html = '<!DOCTYPE html><html><body style="margin:0;padding:24px;background:#090D16;font-family:-apple-system,BlinkMacSystemFont,\'Segoe UI\',Roboto,sans-serif;">'
        . '<table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:600px;margin:0 auto;background:#0F172A;border:1px solid #23354E;border-radius:20px;overflow:hidden;">'
        . '<tr><td style="padding:28px 32px;border-bottom:1px solid #23354E;">'
        . '<span style="display:inline-block;font-size:20px;font-weight:800;color:#FFFFFF;letter-spacing:-0.3px;">Simsdey</span>'
        . '<span style="display:inline-block;margin-left:8px;padding:3px 9px;border-radius:999px;background:rgba(132,204,22,0.14);color:#84CC16;font-size:11px;font-weight:700;">GLOBAL CONNECTIVITY</span>'
        . '</td></tr>'
        . '<tr><td style="padding:32px;">'
        . ($headline !== '' ? '<h1 style="margin:0 0 18px 0;color:#FFFFFF;font-size:22px;line-height:1.3;font-weight:800;">' . $headline . '</h1>' : '')
        . $bodyHtmlParagraphs
        . $ctaBlock
        . '</td></tr>'
        . '<tr><td style="padding:18px 32px;background:#090D16;border-top:1px solid #23354E;color:#64748B;font-size:12px;">'
        . $footerNote
        . '</td></tr></table></body></html>';

    return [
        'subject' => $subject !== '' ? $subject : 'Welcome to Simsdey!',
        'htmlContent' => $html,
        'textContent' => $replacePlain($tpl['messageBody'] ?? ''),
    ];
}

// Endpoint: /api/proxy.php?action=send_welcome_email (User signup welcome OR Admin test)
if (($_GET['action'] ?? '') === 'send_welcome_email') {
    header('Content-Type: application/json');
    if (strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'POST') {
        http_response_code(405);
        echo json_encode(['status' => false, 'message' => 'Method not allowed.']);
        exit;
    }

    $idToken = get_bearer_token($incomingHeaders);
    $userInfo = verify_firebase_user_info($idToken, $FIREBASE_WEB_API_KEY);
    if (!$userInfo) {
        http_response_code(401);
        echo json_encode(['status' => false, 'message' => 'Authentication required.']);
        exit;
    }
    $uid = $userInfo['uid'];
    $payload = json_decode((string)file_get_contents('php://input'), true);
    if (!is_array($payload)) $payload = [];

    $testMode = !empty($payload['testMode']);
    $serverKeys = load_server_keys($STATIC_KEYS_FILE, $DYNAMIC_KEYS_FILE);
    $brevoKey = trim((string)($testMode && !empty($payload['apiKey']) ? $payload['apiKey'] : ($serverKeys['brevo'] ?? '')));

    if ($testMode) {
        if (!verify_firebase_admin($idToken, $FIREBASE_WEB_API_KEY, $FIREBASE_PROJECT_ID)) {
            http_response_code(403);
            echo json_encode(['status' => false, 'message' => 'Administrator access required to send test emails.']);
            exit;
        }
        $toEmail = trim((string)($payload['toEmail'] ?? $userInfo['email']));
        if ($toEmail === '' || !filter_var($toEmail, FILTER_VALIDATE_EMAIL)) {
            http_response_code(400);
            echo json_encode(['status' => false, 'message' => 'Enter a valid test recipient email address.']);
            exit;
        }
    } else {
        $toEmail = trim((string)$userInfo['email']);
        if ($toEmail === '') {
            http_response_code(400);
            echo json_encode(['status' => false, 'message' => 'Account has no email address.']);
            exit;
        }
        $sentLedgerPath = __DIR__ . '/.simsdey_welcome_sent.json';
        $sentLedger = file_exists($sentLedgerPath) ? (json_decode((string)@file_get_contents($sentLedgerPath), true) ?: []) : [];
        if (is_array($sentLedger) && !empty($sentLedger[$uid])) {
            echo json_encode(['status' => true, 'alreadySent' => true]);
            exit;
        }
    }

    if ($brevoKey === '') {
        echo json_encode([
            'status' => false,
            'configured' => false,
            'message' => 'Brevo API key is not configured yet.',
        ]);
        exit;
    }

    $userDoc = firestore_rest_get_doc($FIREBASE_PROJECT_ID, $idToken, 'users', $uid);
    $uFields = is_array($userDoc['fields'] ?? null) ? $userDoc['fields'] : [];
    if (!$testMode && !empty($uFields['welcomeEmailSent']['booleanValue'])) {
        $sentLedgerPath = __DIR__ . '/.simsdey_welcome_sent.json';
        $sentLedger = file_exists($sentLedgerPath) ? (json_decode((string)@file_get_contents($sentLedgerPath), true) ?: []) : [];
        if (!is_array($sentLedger)) $sentLedger = [];
        $sentLedger[$uid] = gmdate('c');
        @file_put_contents($sentLedgerPath, json_encode($sentLedger), LOCK_EX);
        @chmod($sentLedgerPath, 0600);
        echo json_encode(['status' => true, 'alreadySent' => true]);
        exit;
    }

    $tpl = default_welcome_email_template();
    if ($testMode && is_array($payload['templateOverride'] ?? null)) {
        $tpl = array_merge($tpl, $payload['templateOverride']);
    } else {
        $tplDoc = firestore_rest_get_doc($FIREBASE_PROJECT_ID, $idToken, 'admin_settings', 'welcome_email');
        $tFields = is_array($tplDoc['fields'] ?? null) ? $tplDoc['fields'] : [];
        if (!empty($tFields)) {
            if (isset($tFields['enabled']['booleanValue'])) $tpl['enabled'] = (bool)$tFields['enabled']['booleanValue'];
            foreach (['senderName', 'senderEmail', 'replyToEmail', 'subject', 'headline', 'messageBody', 'ctaText', 'ctaUrl', 'footerNote'] as $k) {
                if (isset($tFields[$k]['stringValue'])) {
                    $tpl[$k] = (string)$tFields[$k]['stringValue'];
                }
            }
        }
    }

    if (!$testMode && empty($tpl['enabled'])) {
        echo json_encode(['status' => true, 'skipped' => true, 'message' => 'Welcome email disabled by admin.']);
        exit;
    }

    $fullName = trim((string)($uFields['fullName']['stringValue'] ?? $userInfo['displayName'] ?? ''));
    if ($fullName === '') {
        $parts = explode('@', $toEmail);
        $fullName = ucfirst($parts[0] ?: 'Traveler');
    }
    $nameParts = preg_split('/\s+/', $fullName);
    $firstName = $nameParts[0] ?: $fullName;
    $referralCode = trim((string)($uFields['referralCode']['stringValue'] ?? 'SIMSDEY'));

    $rendered = render_welcome_email_content($tpl, [
        'fullName' => $fullName,
        'firstName' => $firstName,
        'email' => $toEmail,
        'referralCode' => $referralCode ?: 'SIMSDEY',
    ]);

    $senderEmail = trim((string)($tpl['senderEmail'] ?? 'jmorris547@gmail.com'));
    if (!filter_var($senderEmail, FILTER_VALIDATE_EMAIL)) {
        $senderEmail = 'jmorris547@gmail.com';
    }
    $senderName = trim((string)($tpl['senderName'] ?? 'Simsdey')) ?: 'Simsdey';
    $replyToEmail = trim((string)($tpl['replyToEmail'] ?? 'support@simsdey.com'));

    $brevoPayload = [
        'sender' => ['name' => $senderName, 'email' => $senderEmail],
        'to' => [['email' => $toEmail, 'name' => $fullName]],
        'subject' => $rendered['subject'],
        'htmlContent' => $rendered['htmlContent'],
        'textContent' => $rendered['textContent'],
        'tags' => [$testMode ? 'welcome_test' : 'welcome_signup'],
    ];
    if ($replyToEmail !== '' && filter_var($replyToEmail, FILTER_VALIDATE_EMAIL)) {
        $brevoPayload['replyTo'] = ['email' => $replyToEmail, 'name' => $senderName];
    }

    $ch = curl_init('https://api.brevo.com/v3/smtp/email');
    curl_setopt_array($ch, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_POST => true,
        CURLOPT_TIMEOUT => 15,
        CURLOPT_HTTPHEADER => [
            'api-key: ' . $brevoKey,
            'Content-Type: application/json',
            'Accept: application/json',
        ],
        CURLOPT_POSTFIELDS => json_encode($brevoPayload),
    ]);
    $bResp = curl_exec($ch);
    $bCode = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
    curl_close($ch);
    $bJson = $bResp ? json_decode($bResp, true) : null;

    if ($bCode >= 200 && $bCode < 300) {
        if (!$testMode) {
            $sentLedgerPath = __DIR__ . '/.simsdey_welcome_sent.json';
            $sentLedger = file_exists($sentLedgerPath) ? (json_decode((string)@file_get_contents($sentLedgerPath), true) ?: []) : [];
            if (!is_array($sentLedger)) $sentLedger = [];
            $sentLedger[$uid] = gmdate('c');
            @file_put_contents($sentLedgerPath, json_encode($sentLedger), LOCK_EX);
            @chmod($sentLedgerPath, 0600);

            firestore_rest_patch_fields(
                $FIREBASE_PROJECT_ID,
                $idToken,
                'users',
                $uid,
                [
                    'welcomeEmailSent' => ['booleanValue' => true],
                    'welcomeEmailSentAt' => ['stringValue' => gmdate('c')],
                ],
                ['welcomeEmailSent', 'welcomeEmailSentAt']
            );
        }
        echo json_encode([
            'status' => true,
            'messageId' => (string)($bJson['messageId'] ?? ''),
            'message' => $testMode ? "Test welcome email sent to {$toEmail} via Brevo!" : 'Welcome email sent.',
        ]);
        exit;
    }

    $errMsg = (string)($bJson['message'] ?? ('Brevo send failed (HTTP ' . $bCode . ')'));
    http_response_code($bCode >= 400 ? $bCode : 502);
    echo json_encode(['status' => false, 'message' => $errMsg]);
    exit;
}

// Endpoint: /api/proxy.php?action=ga4_report (Admin only)
if (($_GET['action'] ?? '') === 'ga4_report') {
    header('Content-Type: application/json');
    if (strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'GET') {
        http_response_code(405);
        echo json_encode(['status' => false, 'message' => 'Method not allowed.']);
        exit;
    }

    $idToken = get_bearer_token($incomingHeaders);
    if (!verify_firebase_admin($idToken, $FIREBASE_WEB_API_KEY, $FIREBASE_PROJECT_ID)) {
        http_response_code(403);
        echo json_encode(['status' => false, 'message' => 'Admin authentication required.']);
        exit;
    }

    $serverKeys = load_server_keys($STATIC_KEYS_FILE, $DYNAMIC_KEYS_FILE);
    $propertyId = trim((string)($serverKeys['ga_property_id'] ?? '571571755')) ?: '571571755';
    $saPath = __DIR__ . '/.ga_service_account.json';
    if (!file_exists($saPath)) {
        echo json_encode([
            'status' => false,
            'configured' => false,
            'permissionPending' => false,
            'propertyId' => $propertyId,
            'message' => 'Place your Google Cloud service account JSON key at website/public/api/.ga_service_account.json to display live GA4 reports.',
        ]);
        exit;
    }

    $forceRefresh = ($_GET['refresh'] ?? '') === '1';
    $cacheFile = rtrim(sys_get_temp_dir(), '/') . '/simsdey_ga4_' . preg_replace('/[^0-9]/', '', $propertyId) . '.json';
    if (!$forceRefresh && file_exists($cacheFile) && (time() - (int)@filemtime($cacheFile)) < 60) {
        $cached = @file_get_contents($cacheFile);
        if ($cached) {
            echo $cached;
            exit;
        }
    }

    $sa = json_decode((string)@file_get_contents($saPath), true);
    if (!is_array($sa)) {
        echo json_encode([
            'status' => false,
            'configured' => false,
            'permissionPending' => false,
            'propertyId' => $propertyId,
            'message' => 'Service account file is not valid JSON.',
        ]);
        exit;
    }

    [$accessToken, $tokErr] = ga4_get_access_token($sa);
    if (!$accessToken) {
        echo json_encode([
            'status' => false,
            'configured' => true,
            'permissionPending' => false,
            'propertyId' => $propertyId,
            'message' => $tokErr,
        ]);
        exit;
    }

    [$rtCode, $rtJson] = ga4_post_report($accessToken, $propertyId, 'runRealtimeReport', [
        'metrics' => [['name' => 'activeUsers']],
    ]);
    if ($rtCode === 403 || $rtCode === 401) {
        $errMsg = (string)($rtJson['error']['message'] ?? 'Service account lacks Viewer access on GA4 Property ' . $propertyId . '.');
        echo json_encode([
            'status' => false,
            'configured' => true,
            'permissionPending' => true,
            'propertyId' => $propertyId,
            'message' => $errMsg,
        ]);
        exit;
    }

    [$sumCode, $sumJson] = ga4_post_report($accessToken, $propertyId, 'runReport', [
        'dateRanges' => [
            ['startDate' => '7daysAgo', 'endDate' => 'today', 'name' => '7d'],
            ['startDate' => '30daysAgo', 'endDate' => 'today', 'name' => '30d'],
        ],
        'metrics' => [
            ['name' => 'activeUsers'],
            ['name' => 'sessions'],
            ['name' => 'screenPageViews'],
            ['name' => 'eventCount'],
            ['name' => 'ecommercePurchases'],
        ],
    ]);
    if ($sumCode >= 400) {
        $errMsg = (string)($sumJson['error']['message'] ?? ('GA4 API returned HTTP ' . $sumCode));
        echo json_encode([
            'status' => false,
            'configured' => true,
            'permissionPending' => ($sumCode === 403),
            'propertyId' => $propertyId,
            'message' => $errMsg,
        ]);
        exit;
    }

    [$pagesCode, $pagesJson] = ga4_post_report($accessToken, $propertyId, 'runReport', [
        'dateRanges' => [['startDate' => '30daysAgo', 'endDate' => 'today']],
        'dimensions' => [['name' => 'unifiedPagePathScreen']],
        'metrics' => [['name' => 'screenPageViews'], ['name' => 'activeUsers']],
        'limit' => 6,
    ]);
    [$geoCode, $geoJson] = ga4_post_report($accessToken, $propertyId, 'runReport', [
        'dateRanges' => [['startDate' => '30daysAgo', 'endDate' => 'today']],
        'dimensions' => [['name' => 'country']],
        'metrics' => [['name' => 'activeUsers'], ['name' => 'sessions']],
        'limit' => 6,
    ]);
    [$platCode, $platJson] = ga4_post_report($accessToken, $propertyId, 'runReport', [
        'dateRanges' => [['startDate' => '30daysAgo', 'endDate' => 'today']],
        'dimensions' => [['name' => 'platform']],
        'metrics' => [['name' => 'activeUsers'], ['name' => 'sessions']],
        'limit' => 5,
    ]);

    $rtActive = 0;
    foreach (($rtJson['rows'] ?? []) as $r) {
        $rtActive += (int)($r['metricValues'][0]['value'] ?? 0);
    }

    $emptySummary = ['activeUsers' => 0, 'sessions' => 0, 'screenPageViews' => 0, 'eventCount' => 0, 'conversions' => 0];
    $summary7d = $emptySummary;
    $summary30d = $emptySummary;
    foreach (($sumJson['rows'] ?? []) as $row) {
        $rangeName = (string)($row['dimensionValues'][0]['value'] ?? '');
        $m = $row['metricValues'] ?? [];
        $parsed = [
            'activeUsers' => (int)($m[0]['value'] ?? 0),
            'sessions' => (int)($m[1]['value'] ?? 0),
            'screenPageViews' => (int)($m[2]['value'] ?? 0),
            'eventCount' => (int)($m[3]['value'] ?? 0),
            'conversions' => (int)($m[4]['value'] ?? 0),
        ];
        if ($rangeName === 'date_range_0' || $rangeName === '7d') {
            $summary7d = $parsed;
        } elseif ($rangeName === 'date_range_1' || $rangeName === '30d') {
            $summary30d = $parsed;
        }
    }

    $mapRows = function($json, $key1, $key2) {
        $out = [];
        foreach (($json['rows'] ?? []) as $r) {
            $name = (string)($r['dimensionValues'][0]['value'] ?? '(not set)');
            $out[] = [
                'name' => $name !== '' ? $name : '(not set)',
                $key1 => (int)($r['metricValues'][0]['value'] ?? 0),
                $key2 => (int)($r['metricValues'][1]['value'] ?? 0),
            ];
        }
        return $out;
    };

    $result = json_encode([
        'status' => true,
        'configured' => true,
        'permissionPending' => false,
        'propertyId' => $propertyId,
        'realtimeActiveUsers' => $rtActive,
        'summary7d' => $summary7d,
        'summary30d' => $summary30d,
        'topPages' => $pagesCode === 200 ? $mapRows($pagesJson, 'views', 'users') : [],
        'topCountries' => $geoCode === 200 ? $mapRows($geoJson, 'users', 'sessions') : [],
        'platforms' => $platCode === 200 ? $mapRows($platJson, 'users', 'sessions') : [],
        'updatedAt' => gmdate('c'),
    ]);

    @file_put_contents($cacheFile, $result, LOCK_EX);
    @chmod($cacheFile, 0600);
    echo $result;
    exit;
}

// Endpoint: /api/proxy.php?action=telnyx_webrtc_session (Authenticated user WebRTC token & SIP credential)
if (($_GET['action'] ?? '') === 'telnyx_webrtc_session') {
    header('Content-Type: application/json');
    $fbToken = get_header_ci($incomingHeaders, 'x-firebase-auth');
    if ($fbToken === '') {
        $fbToken = get_bearer_token($incomingHeaders);
    }
    if ($fbToken === '') {
        $fbToken = (string)($_SERVER['HTTP_X_FIREBASE_AUTH'] ?? $_SERVER['REDIRECT_HTTP_X_FIREBASE_AUTH'] ?? '');
    }
    $uid = verify_firebase_user($fbToken, $FIREBASE_WEB_API_KEY);
    if (!$uid) {
        http_response_code(401);
        echo json_encode(['status' => false, 'message' => 'Authentication required for VoIP session.']);
        exit;
    }

    $serverKeys = load_server_keys($STATIC_KEYS_FILE, $DYNAMIC_KEYS_FILE);
    $telnyxKey = trim((string)($serverKeys['telnyx'] ?? ''));
    if ($telnyxKey === '') {
        http_response_code(503);
        echo json_encode(['status' => false, 'message' => 'Voice carrier configuration is not available right now.']);
        exit;
    }

    $TELNYX_CREDENTIAL_CONNECTION_ID = '3095003420138931458';
    $cap = compute_user_talk_capacity($FIREBASE_PROJECT_ID, $fbToken, $uid);
    $isAdminUser = verify_firebase_admin($fbToken, $FIREBASE_WEB_API_KEY, $FIREBASE_PROJECT_ID);
    $hasVoiceCredit = ($cap['anyVoiceRem'] >= 1) || ($cap['packVoice'] >= 1) || ($cap['walletBalance'] >= 0.05);
    if (!$isAdminUser) {
        if ($cap['walletFrozen']) {
            http_response_code(403);
            echo json_encode(['status' => false, 'message' => 'Your wallet is currently frozen. Please contact support.']);
            exit;
        }
        // Allow WebRTC registration whenever user has an active voice line (for inbound calls) OR outbound credit
        if (!$cap['hasActiveVoiceLine'] && !$hasVoiceCredit) {
            http_response_code(402);
            echo json_encode(['status' => false, 'message' => 'Rent an active voice-enabled virtual number or top up your wallet to connect voice calling.']);
            exit;
        }
    }
    $userDoc = $cap['userDoc'];
    $userFields = is_array($userDoc['fields'] ?? null) ? $userDoc['fields'] : [];
    $credId = trim((string)($userFields['telnyxCredentialId']['stringValue'] ?? ''));
    $sipUsername = trim((string)($userFields['telnyxSipUsername']['stringValue'] ?? ''));

    // Verify existing telephony credential still exists on Telnyx
    if ($credId !== '') {
        [$gCode, $gJson] = telnyx_json_request('GET', 'https://api.telnyx.com/v2/telephony_credentials/' . rawurlencode($credId), $telnyxKey);
        if ($gCode >= 200 && $gCode < 300 && !empty($gJson['data']['id'])) {
            $sipUsername = trim((string)($gJson['data']['sip_username'] ?? $sipUsername));
        } else {
            $credId = '';
            $sipUsername = '';
        }
    }

    // Create dedicated per-user Telnyx Telephony Credential on the active Credential Connection
    if ($credId === '') {
        $credName = 'simsdey_' . substr(preg_replace('/[^A-Za-z0-9]/', '', $uid), 0, 14) . '_' . substr(md5($uid . microtime(true)), 0, 6);
        [$cCode, $cJson, $cRaw] = telnyx_json_request('POST', 'https://api.telnyx.com/v2/telephony_credentials', $telnyxKey, [
            'connection_id' => $TELNYX_CREDENTIAL_CONNECTION_ID,
            'name' => $credName,
        ]);
        if ($cCode < 200 || $cCode >= 300 || empty($cJson['data']['id'])) {
            http_response_code(502);
            echo json_encode(['status' => false, 'message' => 'Unable to provision VoIP session right now.']);
            exit;
        }
        $credId = trim((string)$cJson['data']['id']);
        $sipUsername = trim((string)($cJson['data']['sip_username'] ?? ''));

        if ($credId !== '' && $sipUsername !== '') {
            firestore_rest_patch_fields($FIREBASE_PROJECT_ID, $fbToken, 'users', $uid, [
                'telnyxCredentialId' => ['stringValue' => $credId],
                'telnyxSipUsername' => ['stringValue' => $sipUsername],
            ], ['telnyxCredentialId', 'telnyxSipUsername']);
        }
    }

    // Mint fresh 24-hour WebRTC JWT token
    [$tCode, $tJson, $tRaw] = telnyx_json_request(
        'POST',
        'https://api.telnyx.com/v2/telephony_credentials/' . rawurlencode($credId) . '/token',
        $telnyxKey,
        new stdClass()
    );
    $jwtToken = is_string($tJson['data'] ?? null) ? trim($tJson['data']) : trim((string)($tRaw ?? ''));
    if ($tCode < 200 || $tCode >= 300 || $jwtToken === '' || substr($jwtToken, 0, 1) === '{') {
        http_response_code(502);
        echo json_encode(['status' => false, 'message' => 'Unable to authorize VoIP session token.']);
        exit;
    }

    // Sync user's active virtual numbers into server routing map for inbound calls/SMS
    sync_user_routing_from_firestore($FIREBASE_PROJECT_ID, $fbToken, $uid, $sipUsername);

    echo json_encode([
        'status' => true,
        'credentialId' => $credId,
        'sipUsername' => $sipUsername,
        'token' => $jwtToken,
        'canPlaceOutbound' => $isAdminUser || $hasVoiceCredit,
    ]);
    exit;
}

// Endpoint: /api/proxy.php?action=sync_number_routing (Authenticated routing sync)
if (($_GET['action'] ?? '') === 'sync_number_routing') {
    header('Content-Type: application/json');
    $fbToken = get_header_ci($incomingHeaders, 'x-firebase-auth');
    if ($fbToken === '') $fbToken = get_bearer_token($incomingHeaders);
    if ($fbToken === '') $fbToken = (string)($_SERVER['HTTP_X_FIREBASE_AUTH'] ?? $_SERVER['REDIRECT_HTTP_X_FIREBASE_AUTH'] ?? '');
    $uid = verify_firebase_user($fbToken, $FIREBASE_WEB_API_KEY);
    if (!$uid) {
        http_response_code(401);
        echo json_encode(['status' => false, 'message' => 'Authentication required.']);
        exit;
    }
    $count = sync_user_routing_from_firestore($FIREBASE_PROJECT_ID, $fbToken, $uid);
    echo json_encode(['status' => true, 'syncedLines' => $count]);
    exit;
}

// Endpoint: /api/proxy.php?action=sync_inbound_sms (Fetch buffered inbound SMS for signed-in user)
if (($_GET['action'] ?? '') === 'sync_inbound_sms') {
    header('Content-Type: application/json');
    $fbToken = get_header_ci($incomingHeaders, 'x-firebase-auth');
    if ($fbToken === '') $fbToken = get_bearer_token($incomingHeaders);
    if ($fbToken === '') $fbToken = (string)($_SERVER['HTTP_X_FIREBASE_AUTH'] ?? $_SERVER['REDIRECT_HTTP_X_FIREBASE_AUTH'] ?? '');
    $uid = verify_firebase_user($fbToken, $FIREBASE_WEB_API_KEY);
    if (!$uid) {
        http_response_code(401);
        echo json_encode(['status' => false, 'message' => 'Authentication required.']);
        exit;
    }
    sync_user_routing_from_firestore($FIREBASE_PROJECT_ID, $fbToken, $uid);
    $messages = list_or_ack_inbox_sms($uid);
    echo json_encode(['status' => true, 'messages' => $messages]);
    exit;
}

// Endpoint: /api/proxy.php?action=ack_inbound_sms (Acknowledge delivered inbound SMS)
if (($_GET['action'] ?? '') === 'ack_inbound_sms') {
    header('Content-Type: application/json');
    $fbToken = get_header_ci($incomingHeaders, 'x-firebase-auth');
    if ($fbToken === '') $fbToken = get_bearer_token($incomingHeaders);
    if ($fbToken === '') $fbToken = (string)($_SERVER['HTTP_X_FIREBASE_AUTH'] ?? $_SERVER['REDIRECT_HTTP_X_FIREBASE_AUTH'] ?? '');
    $uid = verify_firebase_user($fbToken, $FIREBASE_WEB_API_KEY);
    if (!$uid) {
        http_response_code(401);
        echo json_encode(['status' => false, 'message' => 'Authentication required.']);
        exit;
    }
    $body = json_decode((string)file_get_contents('php://input'), true);
    $ids = is_array($body['ids'] ?? null) ? $body['ids'] : [];
    list_or_ack_inbox_sms($uid, $ids);
    echo json_encode(['status' => true]);
    exit;
}

// Endpoint: /api/proxy.php?action=telnyx_call_webhook (Telnyx Call Control v2 inbound routing)
if (($_GET['action'] ?? '') === 'telnyx_call_webhook') {
    header('Content-Type: application/json');
    $body = json_decode((string)file_get_contents('php://input'), true);
    $payload = is_array($body['data']['payload'] ?? null) ? $body['data']['payload'] : [];
    $event = (string)($body['data']['event_type'] ?? '');
    $callId = trim((string)($payload['call_control_id'] ?? ''));
    $from = trim((string)($payload['from'] ?? ''));
    $to = normalize_e164_number((string)($payload['to'] ?? ''));
    $direction = strtolower(trim((string)($payload['direction'] ?? 'incoming')));
    $clientStateRaw = is_string($payload['client_state'] ?? null) ? $payload['client_state'] : '';

    $serverKeys = load_server_keys($STATIC_KEYS_FILE, $DYNAMIC_KEYS_FILE);
    $telnyxKey = trim((string)($serverKeys['telnyx'] ?? ''));

    if ($event === 'call.answered' && $callId !== '' && $clientStateRaw !== '' && $telnyxKey !== '') {
        $cs = json_decode((string)base64_decode($clientStateRaw, true), true);
        if (is_array($cs) && ($cs['action'] ?? '') === 'bridge_outbound' && !empty($cs['toNumber'])) {
            telnyx_json_request('POST', 'https://api.telnyx.com/v2/calls/' . rawurlencode($callId) . '/actions/transfer', $telnyxKey, [
                'to' => (string)$cs['toNumber'],
                'from' => (string)($cs['callerNumber'] ?? $from),
            ]);
        }
        echo json_encode(['handled' => true]);
        exit;
    }

    if ($event === 'call.initiated' && $direction !== 'outgoing' && $callId !== '' && $to !== '' && $telnyxKey !== '') {
        $routingMap = load_number_routing();
        $route = is_array($routingMap[$to] ?? null) ? $routingMap[$to] : null;
        if ($route) {
            $sip = trim((string)($route['sipUsername'] ?? ''));
            $fwd = trim((string)($route['forwardingNumber'] ?? ''));
            $targetUri = $fwd !== '' ? $fwd : ($sip !== '' ? ('sip:' . $sip . '@sip.telnyx.com') : '');
            if ($targetUri !== '') {
                telnyx_json_request('POST', 'https://api.telnyx.com/v2/calls/' . rawurlencode($callId) . '/actions/transfer', $telnyxKey, [
                    'to' => $targetUri,
                    'from' => $from,
                    'from_display_name' => $from,
                ]);
            }
        }
    }

    echo json_encode(['received' => true]);
    exit;
}

// Endpoint: /api/proxy.php?action=telnyx_sms_webhook (Telnyx Messaging v2 inbound SMS buffer)
if (($_GET['action'] ?? '') === 'telnyx_sms_webhook') {
    header('Content-Type: application/json');
    $body = json_decode((string)file_get_contents('php://input'), true);
    $eventType = (string)($body['data']['event_type'] ?? '');
    $payload = is_array($body['data']['payload'] ?? null) ? $body['data']['payload'] : [];
    $direction = strtolower(trim((string)($payload['direction'] ?? '')));

    if (($eventType !== '' && $eventType !== 'message.received') || $direction === 'outbound') {
        echo json_encode(['received' => true, 'ignored' => true]);
        exit;
    }

    $from = trim((string)($payload['from']['phone_number'] ?? $body['From'] ?? ''));
    $to = normalize_e164_number((string)($payload['to'][0]['phone_number'] ?? $body['To'] ?? ''));
    $text = (string)($payload['text'] ?? $body['Body'] ?? '');
    $msgId = trim((string)($payload['id'] ?? ('msg_' . sha1($from . '|' . $to . '|' . $text . '|' . gmdate('YmdHi')))));

    if ($from !== '' && $to !== '' && $text !== '') {
        $routingMap = load_number_routing();
        $route = is_array($routingMap[$to] ?? null) ? $routingMap[$to] : null;
        $ownerUid = trim((string)($route['userId'] ?? ''));
        if ($ownerUid !== '') {
            append_inbox_sms($ownerUid, [
                'id' => $msgId,
                'fromNumber' => $from,
                'toNumber' => $to,
                'text' => $text,
                'receivedAt' => gmdate('c'),
            ]);
        }
    }

    echo json_encode(['received' => true]);
    exit;
}

function parse_sa_price_entry($entry, $requirePhysical = false) {
    if (!is_array($entry)) return null;
    if (isset($entry['cost']) && isset($entry['count'])) {
        $cost = (float)$entry['cost'];
        $cnt = (int)$entry['count'];
        $phys = isset($entry['physicalCount']) ? (int)$entry['physicalCount'] : null;
        if ($requirePhysical && $phys !== null && $phys <= 0) {
            return null;
        }
        $effectiveCnt = ($requirePhysical && $phys !== null) ? $phys : $cnt;
        return ($cost > 0 && $effectiveCnt > 0) ? ['cost' => $cost, 'count' => $effectiveCnt] : null;
    }
    $minCost = INF;
    $totalCnt = 0;
    foreach ($entry as $k => $v) {
        $p = (float)$k;
        $cnt = is_array($v) ? (int)($v['count'] ?? 0) : (int)$v;
        $phys = (is_array($v) && isset($v['physicalCount'])) ? (int)$v['physicalCount'] : null;
        if ($requirePhysical && $phys !== null && $phys <= 0) continue;
        $effectiveCnt = ($requirePhysical && $phys !== null) ? $phys : $cnt;
        if ($p > 0 && $effectiveCnt > 0) {
            $totalCnt += $effectiveCnt;
            if ($p < $minCost) $minCost = $p;
        }
    }
    return ($totalCnt > 0 && is_finite($minCost)) ? ['cost' => $minCost, 'count' => $totalCnt] : null;
}

function extract_sa_country_map($json, $countryId) {
    if (!is_array($json)) return null;
    if (isset($json[$countryId]) && is_array($json[$countryId])) return $json[$countryId];
    if (isset($json['wa']) || isset($json['tg']) || isset($json['go']) || isset($json['ot'])) return $json;
    $first = reset($json);
    return is_array($first) ? $first : null;
}

// Endpoint: /api/proxy.php?action=otp_catalog&country=US (Public read-only live funded OTP catalog)
if (($_GET['action'] ?? '') === 'otp_catalog') {
    header('Content-Type: application/json');
    if (!function_exists('curl_init')) {
        http_response_code(500);
        echo json_encode(['status' => false, 'message' => 'PHP cURL extension is required.']);
        exit;
    }

    $ALLOWED_OTP_COUNTRIES = ['US', 'GB', 'CA', 'DE'];
    $country = strtoupper(preg_replace('/[^A-Za-z]/', '', (string)($_GET['country'] ?? 'US'))) ?: 'US';
    if (!in_array($country, $ALLOWED_OTP_COUNTRIES, true)) {
        http_response_code(400);
        echo json_encode([
            'status' => false,
            'country' => $country,
            'message' => 'Quick OTP numbers are available strictly for USA, UK, Canada, and Germany.',
        ]);
        exit;
    }

    $forceRefresh = (string)($_GET['refresh'] ?? '') === '1';
    $cacheFile = rtrim(sys_get_temp_dir(), '/') . '/simsdey_otp_cat_v4_' . $country . '.json';
    if (!$forceRefresh && file_exists($cacheFile) && (time() - @filemtime($cacheFile)) < 45) {
        $cached = @file_get_contents($cacheFile);
        if ($cached) {
            echo $cached;
            exit;
        }
    }

    $serverKeys = load_server_keys($STATIC_KEYS_FILE, $DYNAMIC_KEYS_FILE);
    $fiveSimKey = trim((string)($serverKeys['fivesim'] ?? ''));
    $heroSmsKey = trim((string)($serverKeys['herosms'] ?? $serverKeys['sms_activate'] ?? ''));

    // 1. Check funded balances (cached 60s unless refresh=1)
    $balCacheFile = rtrim(sys_get_temp_dir(), '/') . '/simsdey_otp_balances_v6.json';
    $balances = null;
    if (!$forceRefresh && file_exists($balCacheFile) && (time() - @filemtime($balCacheFile)) < 60) {
        $balances = json_decode((string)@file_get_contents($balCacheFile), true);
    }
    if (!is_array($balances)) {
        $fsBal = 0.0;
        $heroBal = 0.0;
        $heroConnected = false;
        if ($fiveSimKey !== '') {
            $ch = curl_init('https://5sim.net/v1/user/profile');
            curl_setopt_array($ch, [
                CURLOPT_RETURNTRANSFER => true,
                CURLOPT_TIMEOUT => 6,
                CURLOPT_HTTPHEADER => ['Authorization: Bearer ' . $fiveSimKey, 'Accept: application/json'],
            ]);
            $r = curl_exec($ch);
            curl_close($ch);
            $d = $r ? json_decode($r, true) : null;
            $fsBal = (float)($d['balance'] ?? 0);
        }
        if ($heroSmsKey !== '') {
            $ch = curl_init('https://hero-sms.io/stubs/handler_api.php?api_key=' . urlencode($heroSmsKey) . '&action=getBalance');
            curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 6]);
            $r = trim((string)curl_exec($ch));
            curl_close($ch);
            if (strpos($r, 'ACCESS_BALANCE:') === 0) {
                $heroConnected = true;
                $heroBal = (float)substr($r, 15);
            }
        }
        $balances = [
            'fivesim' => $fsBal,
            'herosms' => $heroBal,
            'heroConnected' => $heroConnected,
        ];
        @file_put_contents($balCacheFile, json_encode($balances), LOCK_EX);
    }

    $fsBalVal = (float)($balances['fivesim'] ?? 0);
    $heroBalVal = (float)($balances['herosms'] ?? 0);
    $heroConnected = !empty($balances['heroConnected']) && $heroSmsKey !== '';

    $fsFunded = $fsBalVal >= 15.0 && $fiveSimKey !== '';
    $heroFunded = $heroConnected && $heroBalVal >= 0.15;

    $servicesOut = [];
    $fundedProviders = [];
    $connectedProviders = [];
    if ($fsFunded) $fundedProviders[] = '5sim';
    if ($heroConnected) $connectedProviders[] = 'herosms';
    if ($heroFunded) $fundedProviders[] = 'herosms';

    $FIVE_SIM_MAP = [
        'US' => 'usa', 'GB' => 'england', 'CA' => 'canada', 'DE' => 'germany',
    ];
    // Hero-SMS / SMS-Activate compatible country IDs (strictly USA, UK, Canada, Germany)
    $HERO_COUNTRY_MAP = [
        'US' => '187', 'GB' => '16', 'CA' => '36', 'DE' => '43',
    ];
    $SA_SERVICES = [
        'whatsapp'  => 'wa',  'google'    => 'go',  'telegram'  => 'tg',
        'openai'    => 'dr',  'tiktok'    => 'lf',  'instagram' => 'ig',
        'twitter'   => 'tw',  'facebook'  => 'fb',  'snapchat'  => 'fu',
        'apple'     => 'wx',  'amazon'    => 'am',  'uber'      => 'ub',
        'tinder'    => 'oi',  'steam'     => 'mt',  'microsoft' => 'mm',
        'linkedin'  => 'tn',  'netflix'   => 'nf',  'yahoo'     => 'mb',
        'spotify'   => 'alj', 'reddit'    => 'bnl', 'paypal'    => 'ts',
        'discord'   => 'ds',  'any_other' => 'ot',
    ];
    $calcRetail = function($w) {
        $cost = (float)$w;
        if ($cost <= 0) return 1.50;
        if ($cost > 1.00) {
            $v = round(max(2.37, $cost * 1.25 + 0.55), 2);
        } elseif ($cost > 0.30) {
            $v = round($cost * 1.15 + 1.22, 2);
        } else {
            $v = round($cost * 1.35 + 1.12, 2);
        }
        return $v < 1.50 ? 1.50 : $v;
    };

    // Query Hero-SMS whenever connected (US, UK, Canada, Germany; WhatsApp requires physicalCount > 0)
    if ($heroConnected && isset($HERO_COUNTRY_MAP[$country])) {
        $hc = $HERO_COUNTRY_MAP[$country];
        $ch = curl_init('https://hero-sms.io/stubs/handler_api.php?api_key=' . urlencode($heroSmsKey) . '&action=getPrices&country=' . urlencode($hc));
        curl_setopt_array($ch, [CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 8]);
        $r = curl_exec($ch);
        $code = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
        curl_close($ch);
        if ($code === 200 && $r) {
            $json = json_decode($r, true);
            $cData = extract_sa_country_map($json, $hc);
            if (is_array($cData)) {
                foreach ($SA_SERVICES as $slug => $saCode) {
                    $parsed = parse_sa_price_entry($cData[$saCode] ?? null, $slug === 'whatsapp');
                    if ($parsed) {
                        $w = round($parsed['cost'], 2);
                        $servicesOut[$slug] = [
                            'wholesalePriceUsd' => $w,
                            'retailPriceUsd' => $calcRetail($w),
                            'stockCount' => $parsed['count'],
                            'supplierId' => 'herosms',
                            'supplierServiceCode' => $saCode,
                            'supplierCountryId' => $hc,
                            'purchasable' => ($heroBalVal >= $parsed['cost']),
                            'live' => true,
                        ];
                    }
                }
            }
        }
    }

    // Query 5SIM ONLY if funded as backup, filtering WhatsApp to operators with real delivery rate
    if ($fsFunded) {
        $fsCountry = $FIVE_SIM_MAP[$country] ?? strtolower($country);
        $ch = curl_init('https://5sim.net/v1/guest/prices?country=' . urlencode($fsCountry));
        curl_setopt_array($ch, [
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_TIMEOUT => 8,
            CURLOPT_HTTPHEADER => ['Accept: application/json'],
        ]);
        $r = curl_exec($ch);
        $code = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
        curl_close($ch);
        if ($code === 200 && $r) {
            $json = json_decode($r, true);
            $cMap = $json[$fsCountry] ?? (is_array($json) ? reset($json) : null);
            if (is_array($cMap)) {
                foreach ($cMap as $svcKey => $ops) {
                    if (!is_array($ops)) continue;
                    $svcLower = strtolower($svcKey);
                    $bestOp = null;
                    $bestRate = -1.0;
                    $bestCost = INF;
                    $cnt = 0;
                    foreach ($ops as $opName => $op) {
                        if (!is_array($op)) continue;
                        $oc = (int)($op['count'] ?? 0);
                        $ocost = (float)($op['cost'] ?? 0);
                        $orate = (float)($op['rate'] ?? 0);
                        if ($oc > 0 && $ocost > 0) {
                            $cnt += $oc;
                            if ($orate > $bestRate || ($orate == $bestRate && $ocost < $bestCost)) {
                                $bestRate = $orate;
                                $bestCost = $ocost;
                                $bestOp = (string)$opName;
                            }
                        }
                    }
                    // For WhatsApp, do not expose 0% delivery pools (e.g. countries where 5SIM fails WhatsApp)
                    if ($svcLower === 'whatsapp' && $bestRate < 10.0) {
                        continue;
                    }
                    if ($cnt > 0 && is_finite($bestCost)) {
                        $w = round($bestCost, 2);
                        $retail = $calcRetail($w);
                        $existing = $servicesOut[$svcLower] ?? null;
                        if (!$existing || empty($existing['purchasable']) || $retail < $existing['retailPriceUsd']) {
                            $servicesOut[$svcLower] = [
                                'wholesalePriceUsd' => $w,
                                'retailPriceUsd' => $retail,
                                'stockCount' => $cnt,
                                'supplierId' => '5sim',
                                'fiveSimOperator' => $bestOp ?: 'any',
                                'successRate' => $bestRate > 0 ? round($bestRate / 100, 2) : 0.95,
                                'purchasable' => true,
                                'live' => true,
                            ];
                        }
                    }
                }
            }
        }
    }

    if (count($servicesOut) > 0) {
        $outJson = json_encode([
            'status' => true,
            'country' => $country,
            'fundedProviders' => $fundedProviders,
            'connectedProviders' => $connectedProviders,
            'balances' => [
                'herosms' => $heroConnected ? round($heroBalVal, 2) : null,
                'fivesim' => $fiveSimKey !== '' ? round($fsBalVal, 2) : null,
            ],
            'services' => $servicesOut,
        ]);
        @file_put_contents($cacheFile, $outJson, LOCK_EX);
        echo $outJson;
    } else {
        http_response_code(503);
        echo json_encode([
            'status' => false,
            'country' => $country,
            'fundedProviders' => $fundedProviders,
            'connectedProviders' => $connectedProviders,
            'message' => (count($connectedProviders) === 0 && count($fundedProviders) === 0)
                ? 'Live OTP inventory is temporarily unavailable. Please try again shortly.'
                : 'No live OTP numbers currently in stock for this country. Try USA, UK, Canada, or Germany.',
        ]);
    }
    exit;
}

$ALLOWLIST = [
    'esimaccess'  => 'https://api.esimaccess.com/api/v1',
    '5sim'        => 'https://5sim.net/v1',
    'telnyx'      => 'https://api.telnyx.com/v2',
    'paystack'    => 'https://api.paystack.co',
    'herosms'     => 'https://hero-sms.io',
    'smsactivate' => 'https://hero-sms.io',
];

$READONLY_CATALOG_PATHS = [
    'esimaccess' => ['open/package/list'],
    'telnyx'     => ['available_phone_numbers'],
    '5sim'       => [], // all guest/* allowed below
];

$provider = strtolower(trim($_GET['provider'] ?? ''));
$path = ltrim((string)($_GET['path'] ?? ''), '/');

if (!isset($ALLOWLIST[$provider]) || strpos($path, '..') !== false) {
    http_response_code(403);
    header('Content-Type: application/json');
    echo json_encode(['status' => false, 'message' => 'Unknown or disallowed proxy target.']);
    exit;
}

if (!function_exists('curl_init')) {
    http_response_code(500);
    header('Content-Type: application/json');
    echo json_encode(['status' => false, 'message' => 'PHP cURL extension is required on server.']);
    exit;
}

$queryParams = $_GET;
unset($queryParams['provider'], $queryParams['path']);
$qs = http_build_query($queryParams);
$targetUrl = $ALLOWLIST[$provider] . '/' . $path . ($qs !== '' ? ('?' . $qs) : '');

$method = strtoupper($_SERVER['REQUEST_METHOD'] ?? 'GET');
$rawBody = file_get_contents('php://input');

$headerMap = [];
foreach ($incomingHeaders as $name => $value) {
    $lower = strtolower($name);
    if ($lower === 'authorization') {
        $headerMap['Authorization'] = $value;
    } elseif ($lower === 'rt-accesscode') {
        $headerMap['RT-AccessCode'] = $value;
    } elseif ($lower === 'content-type') {
        $headerMap['Content-Type'] = $value;
    } elseif ($lower === 'accept') {
        $headerMap['Accept'] = $value;
    }
}

$authServer = $_SERVER['HTTP_AUTHORIZATION'] ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '';
if ($authServer !== '' && !isset($headerMap['Authorization'])) {
    $headerMap['Authorization'] = $authServer;
}
$rtServer = $_SERVER['HTTP_RT_ACCESSCODE'] ?? $_SERVER['REDIRECT_HTTP_RT_ACCESSCODE'] ?? '';
if ($rtServer !== '' && !isset($headerMap['RT-AccessCode'])) {
    $headerMap['RT-AccessCode'] = $rtServer;
}

$cleanPath = strtok($path, '?');
$isReadOnlyCatalogPath =
    (isset($READONLY_CATALOG_PATHS[$provider]) && in_array($cleanPath, $READONLY_CATALOG_PATHS[$provider], true)) ||
    ($provider === '5sim' && strpos($cleanPath, 'guest/') === 0);

$isAdminOnlyEndpoint = ($provider === 'paystack' && $cleanPath === 'balance');

function is_allowed_protected_path($provider, $cleanPath, $queryParams) {
    switch ($provider) {
        case 'esimaccess':
            return in_array($cleanPath, [
                'open/balance/query', 'open/esim/order', 'open/esim/query', 'open/esim/sendSms', 'open/esim/cancel'
            ], true);
        case 'telnyx':
            return $cleanPath === 'balance'
                || $cleanPath === 'number_orders'
                || $cleanPath === 'phone_numbers'
                || $cleanPath === 'messages'
                || $cleanPath === 'calls'
                || preg_match('#^phone_numbers/[A-Za-z0-9_-]+$#', $cleanPath) === 1
                || preg_match('#^calls/[A-Za-z0-9:_=-]+/actions/hangup$#', $cleanPath) === 1;
        case 'paystack':
            return $cleanPath === 'transaction/initialize'
                || $cleanPath === 'balance'
                || preg_match('#^transaction/verify/[A-Za-z0-9_-]+$#', $cleanPath) === 1;
        case '5sim':
            return $cleanPath === 'user/profile'
                || strpos($cleanPath, 'user/buy/activation/') === 0
                || preg_match('#^user/(check|cancel)/[A-Za-z0-9_-]+$#', $cleanPath) === 1;
        case 'herosms':
        case 'smsactivate':
            if ($cleanPath !== 'stubs/handler_api.php') return false;
            $act = (string)($queryParams['action'] ?? '');
            return in_array($act, ['getBalance', 'getPrices', 'getNumber', 'getStatus', 'setStatus'], true);
        default:
            return false;
    }
}

$serverKeys = load_server_keys($STATIC_KEYS_FILE, $DYNAMIC_KEYS_FILE);

if ($isReadOnlyCatalogPath) {
    // Public catalog endpoints: inject server-side keys without requiring visitor login
    if ($provider === 'esimaccess' && trim((string)($headerMap['RT-AccessCode'] ?? '')) === '' && !empty($serverKeys['esim_access'])) {
        $headerMap['RT-AccessCode'] = $serverKeys['esim_access'];
    }
    if ($provider === 'telnyx') {
        $incomingAuth = trim((string)($headerMap['Authorization'] ?? ''));
        if (($incomingAuth === '' || $incomingAuth === 'Bearer') && !empty($serverKeys['telnyx'])) {
            $headerMap['Authorization'] = 'Bearer ' . $serverKeys['telnyx'];
        }
    }
} else {
    if (!is_allowed_protected_path($provider, $cleanPath, $queryParams)) {
        http_response_code(403);
        header('Content-Type: application/json');
        echo json_encode(['status' => false, 'message' => 'Endpoint not permitted.']);
        exit;
    }

    // Protected purchase/order/payment endpoints: ALWAYS verify Firebase ID token (admin required for admin-only paths)
    $fbToken = get_header_ci($incomingHeaders, 'x-firebase-auth');
    if ($fbToken === '') {
        $fbToken = (string)($_SERVER['HTTP_X_FIREBASE_AUTH'] ?? $_SERVER['REDIRECT_HTTP_X_FIREBASE_AUTH'] ?? '');
    }

    $uid = verify_firebase_user($fbToken, $FIREBASE_WEB_API_KEY);
    if (!$uid) {
        http_response_code(401);
        header('Content-Type: application/json');
        echo json_encode(['status' => false, 'message' => 'Authentication required for this transaction.']);
        exit;
    }
    if ($isAdminOnlyEndpoint && !verify_firebase_admin($fbToken, $FIREBASE_WEB_API_KEY, $FIREBASE_PROJECT_ID)) {
        http_response_code(403);
        header('Content-Type: application/json');
        echo json_encode(['status' => false, 'message' => 'Administrator authorization required.']);
        exit;
    }

    // Strict ownership, destination pricing & server-side billing checks for customer-initiated Telnyx SMS, Calls & Number Releases
    $smsBilled = null;
    if ($provider === 'telnyx') {
        $isMsgPost = ($method === 'POST' && $cleanPath === 'messages');
        $isCallPost = ($method === 'POST' && $cleanPath === 'calls');
        $isNumberDelete = ($method === 'DELETE' && preg_match('#^phone_numbers/([A-Za-z0-9_-]+)$#', $cleanPath, $delMatches) === 1);
        if ($isMsgPost || $isCallPost || $isNumberDelete) {
            $isAdminCaller = verify_firebase_admin($fbToken, $FIREBASE_WEB_API_KEY, $FIREBASE_PROJECT_ID);
            if (!$isAdminCaller) {
                if ($isMsgPost || $isCallPost) {
                    $reqJson = json_decode((string)$rawBody, true);
                    $fromNumber = is_array($reqJson) ? trim((string)($reqJson['from'] ?? '')) : '';
                    $toNumber = is_array($reqJson) ? trim((string)($reqJson['to'] ?? '')) : '';
                    if ($isCallPost && is_array($reqJson) && !empty($reqJson['client_state'])) {
                        $csDecoded = json_decode((string)base64_decode((string)$reqJson['client_state'], true), true);
                        if (is_array($csDecoded) && !empty($csDecoded['toNumber'])) {
                            $toNumber = trim((string)$csDecoded['toNumber']);
                        }
                    }

                    $destQuote = compute_outbound_destination_pricing($toNumber);
                    if (!$destQuote['allowed']) {
                        http_response_code(403);
                        header('Content-Type: application/json');
                        echo json_encode(['status' => false, 'message' => $destQuote['reason']]);
                        exit;
                    }

                    $cap = compute_user_talk_capacity($FIREBASE_PROJECT_ID, $fbToken, $uid, $fromNumber);
                    if ($fromNumber === '' || empty($cap['matchedDocId'])) {
                        http_response_code(403);
                        header('Content-Type: application/json');
                        echo json_encode(['status' => false, 'message' => 'You can only use active virtual numbers owned by your account.']);
                        exit;
                    }
                    if ($cap['walletFrozen']) {
                        http_response_code(403);
                        header('Content-Type: application/json');
                        echo json_encode(['status' => false, 'message' => 'Your wallet is currently frozen. Please contact support.']);
                        exit;
                    }
                    if ($isMsgPost) {
                        $smsRate = (float)$destQuote['smsRateUsd'];
                        $supportsCredits = !empty($destQuote['supportsCredits']);
                        if ($supportsCredits && $cap['lineSmsRem'] >= 1) {
                            $prevUsed = (int)$cap['lineSmsUsed'];
                            usage_ledger_inc_sms($cap['matchedDocId']);
                            firestore_rest_patch_fields(
                                $FIREBASE_PROJECT_ID,
                                $fbToken,
                                'phone_numbers',
                                $cap['matchedDocId'],
                                ['smsUsedCount' => ['integerValue' => (string)($prevUsed + 1)]],
                                ['smsUsedCount']
                            );
                            $smsBilled = ['source' => 'line', 'usd' => 0.0, 'docId' => $cap['matchedDocId'], 'prev' => $prevUsed];
                        } elseif ($supportsCredits && $cap['packSms'] >= 1) {
                            $prevPack = (int)$cap['packSms'];
                            $okPatch = firestore_rest_patch_fields(
                                $FIREBASE_PROJECT_ID,
                                $fbToken,
                                'users',
                                $uid,
                                ['talkSmsCount' => ['integerValue' => (string)($prevPack - 1)]],
                                ['talkSmsCount']
                            );
                            if (!$okPatch) {
                                http_response_code(500);
                                header('Content-Type: application/json');
                                echo json_encode(['status' => false, 'message' => 'Unable to deduct SMS Boost credit. Please try again.']);
                                exit;
                            }
                            $smsBilled = ['source' => 'pack', 'usd' => 0.0, 'prev' => $prevPack];
                        } elseif ($cap['walletBalance'] >= $smsRate) {
                            $prevBal = (float)$cap['walletBalance'];
                            $newBal = round(max(0.0, $prevBal - $smsRate), 2);
                            $okPatch = firestore_rest_patch_fields(
                                $FIREBASE_PROJECT_ID,
                                $fbToken,
                                'wallets',
                                $uid,
                                ['balance' => ['doubleValue' => $newBal]],
                                ['balance']
                            );
                            if (!$okPatch) {
                                http_response_code(500);
                                header('Content-Type: application/json');
                                echo json_encode(['status' => false, 'message' => 'Unable to process wallet SMS charge. Please try again.']);
                                exit;
                            }
                            $smsBilled = ['source' => 'wallet', 'usd' => $smsRate, 'prev' => $prevBal];
                        } else {
                            http_response_code(402);
                            header('Content-Type: application/json');
                            $errMsg = $supportsCredits
                                ? 'No SMS credits remaining ($0.02/SMS). Top up your wallet or grab a Talk & Text Boost pack.'
                                : 'Insufficient Wallet balance for SMS to ' . $destQuote['label'] . ' ($' . number_format($smsRate, 2) . '/SMS PAYG).';
                            echo json_encode(['status' => false, 'message' => $errMsg]);
                            exit;
                        }
                    } else {
                        $voiceRate = (float)$destQuote['voiceRateUsd'];
                        $supportsCredits = !empty($destQuote['supportsCredits']);
                        $walletMins = (int)floor($cap['walletBalance'] / max(0.01, $voiceRate));
                        $totalMins = $supportsCredits
                            ? ($cap['lineVoiceRem'] + $cap['packVoice'] + $walletMins)
                            : $walletMins;
                        if ($totalMins < 1) {
                            http_response_code(402);
                            header('Content-Type: application/json');
                            $errMsg = $supportsCredits
                                ? 'No voice minutes remaining ($0.05/min). Top up your wallet or grab a Talk & Text Boost pack.'
                                : 'Insufficient Wallet balance for calls to ' . $destQuote['label'] . ' ($' . number_format($voiceRate, 2) . '/min PAYG).';
                            echo json_encode(['status' => false, 'message' => $errMsg]);
                            exit;
                        }
                        if (is_array($reqJson)) {
                            $reqJson['time_limit_secs'] = min(max(60, $totalMins * 60), 3600);
                            $rawBody = json_encode($reqJson);
                        }
                    }
                } elseif ($isNumberDelete) {
                    $targetId = $delMatches[1] ?? '';
                    $ownsNumber = $targetId !== '' && firestore_user_owns_phone_number($FIREBASE_PROJECT_ID, $fbToken, $uid, $targetId, true);
                    if (!$ownsNumber && $targetId !== '') {
                        $tKey = trim((string)($serverKeys['telnyx'] ?? ''));
                        if ($tKey === '') {
                            $authVal = trim((string)($headerMap['Authorization'] ?? ''));
                            if (stripos($authVal, 'Bearer ') === 0) {
                                $tKey = trim(substr($authVal, 7));
                            }
                        }
                        if ($tKey !== '') {
                            [$gCode, $gJson] = telnyx_json_request('GET', 'https://api.telnyx.com/v2/phone_numbers/' . rawurlencode($targetId), $tKey);
                            if ($gCode >= 200 && $gCode < 300) {
                                $resolvedPn = trim((string)($gJson['data']['phone_number'] ?? ''));
                                if ($resolvedPn !== '') {
                                    $ownsNumber = firestore_user_owns_phone_number($FIREBASE_PROJECT_ID, $fbToken, $uid, $resolvedPn, false);
                                }
                            }
                        }
                    }
                    if (!$ownsNumber) {
                        http_response_code(403);
                        header('Content-Type: application/json');
                        echo json_encode(['status' => false, 'message' => 'You are not authorized to release this number.']);
                        exit;
                    }
                }
            }
        }
    }

    $needsKey =
        ($provider === 'esimaccess' && trim((string)($headerMap['RT-AccessCode'] ?? '')) === '') ||
        (in_array($provider, ['herosms', 'smsactivate'], true) && trim((string)($_GET['api_key'] ?? '')) === '') ||
        (!in_array($provider, ['esimaccess', 'herosms', 'smsactivate'], true) && (trim((string)($headerMap['Authorization'] ?? '')) === '' || trim((string)($headerMap['Authorization'] ?? '')) === 'Bearer'));

    if ($needsKey) {
        if ($provider === 'esimaccess' && !empty($serverKeys['esim_access'])) {
            $headerMap['RT-AccessCode'] = $serverKeys['esim_access'];
        } elseif ($provider === 'telnyx' && !empty($serverKeys['telnyx'])) {
            $headerMap['Authorization'] = 'Bearer ' . $serverKeys['telnyx'];
        } elseif ($provider === '5sim' && !empty($serverKeys['fivesim'])) {
            $headerMap['Authorization'] = 'Bearer ' . $serverKeys['fivesim'];
        } elseif ($provider === 'paystack' && !empty($serverKeys['paystack_secret'])) {
            $headerMap['Authorization'] = 'Bearer ' . $serverKeys['paystack_secret'];
        } elseif (($provider === 'herosms' || $provider === 'smsactivate')) {
            $hk = (string)($serverKeys['herosms'] ?? $serverKeys['sms_activate'] ?? '');
            if ($hk !== '') {
                $queryParams['api_key'] = $hk;
                $qs = http_build_query($queryParams);
                $targetUrl = $ALLOWLIST[$provider] . '/' . $path . ($qs !== '' ? ('?' . $qs) : '');
            }
        }
    }
}

if (!isset($headerMap['Accept'])) {
    $headerMap['Accept'] = 'application/json';
}

// Fast 5-minute disk cache for slow read-only eSIM Access package lists (prevents 18s+ timeouts on mobile & web)
$isEsimCatalogQuery = ($provider === 'esimaccess' && $cleanPath === 'open/package/list' && $method === 'POST');
$esimCacheFile = null;
if ($isEsimCatalogQuery) {
    $esimCacheKey = md5((string)$rawBody);
    $esimCacheFile = rtrim(sys_get_temp_dir(), '/') . '/simsdey_esim_cat_' . $esimCacheKey . '.json';
    if (file_exists($esimCacheFile) && (time() - @filemtime($esimCacheFile)) < 300) {
        $cachedEsim = @file_get_contents($esimCacheFile);
        if ($cachedEsim !== false && strlen($cachedEsim) > 20) {
            http_response_code(200);
            header('Content-Type: application/json');
            header('X-Simsdey-Cache: HIT');
            echo $cachedEsim;
            exit;
        }
    }
}

$forwardHeaders = ['Expect:'];
foreach ($headerMap as $k => $v) {
    $forwardHeaders[] = $k . ': ' . $v;
}

$ch = curl_init($targetUrl);
curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
curl_setopt($ch, CURLOPT_CUSTOMREQUEST, $method);
curl_setopt($ch, CURLOPT_TIMEOUT, $isEsimCatalogQuery ? 45 : 25);
curl_setopt($ch, CURLOPT_CONNECTTIMEOUT, 10);
curl_setopt($ch, CURLOPT_FOLLOWLOCATION, false);
curl_setopt($ch, CURLOPT_HTTPHEADER, $forwardHeaders);

if (!in_array($method, ['GET', 'HEAD'], true) && $rawBody !== false && $rawBody !== '') {
    curl_setopt($ch, CURLOPT_POSTFIELDS, $rawBody);
}

$responseBody = curl_exec($ch);
$httpCode = (int)curl_getinfo($ch, CURLINFO_HTTP_CODE);
$contentType = curl_getinfo($ch, CURLINFO_CONTENT_TYPE) ?: 'application/json';
$curlError = curl_error($ch);
curl_close($ch);

if ($isEsimCatalogQuery) {
    if ($responseBody !== false && $httpCode >= 200 && $httpCode < 300) {
        $decodedEsim = json_decode((string)$responseBody, true);
        if (is_array($decodedEsim) && !empty($decodedEsim['success']) && !empty($decodedEsim['obj']['packageList'])) {
            @file_put_contents($esimCacheFile, $responseBody, LOCK_EX);
        }
    } elseif ($esimCacheFile && file_exists($esimCacheFile)) {
        $staleEsim = @file_get_contents($esimCacheFile);
        if ($staleEsim !== false && strlen($staleEsim) > 20) {
            http_response_code(200);
            header('Content-Type: application/json');
            header('X-Simsdey-Cache: STALE');
            echo $staleEsim;
            exit;
        }
    }
}

if (!function_exists('refund_sms_billing')) {
    function refund_sms_billing($projectId, $fbToken, $uid, $smsBilled) {
        if (!is_array($smsBilled)) return;
        if ($smsBilled['source'] === 'line') {
            usage_ledger_dec_sms($smsBilled['docId']);
            firestore_rest_patch_fields(
                $projectId,
                $fbToken,
                'phone_numbers',
                $smsBilled['docId'],
                ['smsUsedCount' => ['integerValue' => (string)$smsBilled['prev']]],
                ['smsUsedCount']
            );
        } elseif ($smsBilled['source'] === 'pack') {
            firestore_rest_patch_fields(
                $projectId,
                $fbToken,
                'users',
                $uid,
                ['talkSmsCount' => ['integerValue' => (string)$smsBilled['prev']]],
                ['talkSmsCount']
            );
        } elseif ($smsBilled['source'] === 'wallet') {
            firestore_rest_patch_fields(
                $projectId,
                $fbToken,
                'wallets',
                $uid,
                ['balance' => ['doubleValue' => round((float)$smsBilled['prev'], 2)]],
                ['balance']
            );
        }
    }
}

if ($responseBody === false) {
    refund_sms_billing($FIREBASE_PROJECT_ID, $fbToken, $uid, $smsBilled);
    http_response_code(502);
    header('Content-Type: application/json');
    echo json_encode(['status' => false, 'message' => 'Upstream gateway error: ' . $curlError]);
    exit;
}

if (isset($smsBilled) && is_array($smsBilled)) {
    if ($httpCode < 200 || $httpCode >= 300) {
        refund_sms_billing($FIREBASE_PROJECT_ID, $fbToken, $uid, $smsBilled);
    } else {
        header('X-Simsdey-Server-Billed: 1');
        header('X-Simsdey-Billed-Source: ' . $smsBilled['source']);
        header('X-Simsdey-Billed-Usd: ' . number_format((float)$smsBilled['usd'], 2, '.', ''));
    }
}

// Keep cPanel routing map in sync on number purchases & releases
if ($provider === 'telnyx' && $httpCode >= 200 && $httpCode < 300 && !empty($uid)) {
    if ($method === 'POST' && $cleanPath === 'number_orders') {
        $orderResp = json_decode((string)$responseBody, true);
        $userDocTmp = firestore_rest_get_doc($FIREBASE_PROJECT_ID, $fbToken, 'users', $uid);
        $uFieldsTmp = is_array($userDocTmp['fields'] ?? null) ? $userDocTmp['fields'] : [];
        $sipTmp = trim((string)($uFieldsTmp['telnyxSipUsername']['stringValue'] ?? ''));
        $fwdTmp = trim((string)($uFieldsTmp['forwardingNumber']['stringValue'] ?? ''));
        $orderedList = is_array($orderResp['data']['phone_numbers'] ?? null) ? $orderResp['data']['phone_numbers'] : [];
        if (empty($orderedList)) {
            $reqTmp = json_decode((string)$rawBody, true);
            $orderedList = is_array($reqTmp['phone_numbers'] ?? null) ? $reqTmp['phone_numbers'] : [];
        }
        foreach ($orderedList as $ordItem) {
            if (is_array($ordItem) && !empty($ordItem['phone_number'])) {
                upsert_number_routing_entry(
                    (string)$ordItem['phone_number'],
                    $uid,
                    $sipTmp,
                    $fwdTmp,
                    (string)($ordItem['id'] ?? '')
                );
            }
        }
    } elseif ($method === 'DELETE' && preg_match('#^phone_numbers/([A-Za-z0-9_-]+)$#', $cleanPath, $delDone) === 1) {
        remove_number_routing_by_target($delDone[1] ?? '', $uid);
    }
}

http_response_code($httpCode > 0 ? $httpCode : 502);
header('Content-Type: ' . $contentType);
echo $responseBody;
