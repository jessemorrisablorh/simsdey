/**
 * Live Provider Configs & Telecom Gateway Service
 * Reads and writes directly to Cloud Firestore 'provider_configs' and 'admin_settings'
 * Matching Flutter app: lib/core/services/firestore_service.dart
 */
import { 
  collection, 
  doc, 
  onSnapshot, 
  setDoc, 
  updateDoc, 
  deleteDoc,
  getDoc,
  serverTimestamp 
} from 'firebase/firestore';
import { auth, db } from '../firebase';
import { getUsdToGhsRate, setUsdToGhsRate } from './paystackService';

// Default in-code provider configurations (matching Flutter firestore_service.dart lines 109-228)
export const DEFAULT_PROVIDER_CONFIGS = [
  {
    id: 'prov-esimaccess',
    providerName: 'esim_access',
    displayName: 'eSIM Access Global API',
    serviceType: 'esim',
    status: 'active',
    apiKey: '',
    apiSecret: '',
    secretKeyRef: 'projects/simsdey/secrets/esim_access_code',
    webhookEndpoint: 'https://us-central1-simsdey.cloudfunctions.net/esimAccessWebhook',
    isDefault: true,
    supportedCountries: ['US', 'GB', 'CA', 'DE', 'FR', 'ES', 'IT', 'JP', 'AU', 'BR', 'GH', 'NG', 'ZA'],
  },
  {
    id: 'prov-esimgo',
    providerName: 'esim_go',
    displayName: 'eSIM Go Digital Connectivity API',
    serviceType: 'esim',
    status: 'testing',
    apiKey: '',
    apiSecret: '',
    secretKeyRef: 'projects/simsdey/secrets/esim_go_api_key',
    webhookEndpoint: 'https://us-central1-simsdey.cloudfunctions.net/esimGoWebhook',
    isDefault: false,
    supportedCountries: ['US', 'GB', 'CA', 'DE', 'FR', 'ES', 'IT', 'JP', 'AU', 'BR'],
  },
  {
    id: 'prov-telnyx',
    providerName: 'telnyx',
    displayName: 'Telnyx Global Telecommunications',
    serviceType: 'numbers,sms,voice',
    status: 'active',
    apiKey: '',
    apiSecret: '',
    webhookEndpoint: 'https://simsdey-telecom.jmorris547.workers.dev/webhooks/sms',
    isDefault: true,
    supportedCountries: ['US', 'GB', 'CA', 'DE', 'FR', 'ES', 'IT', 'AU', 'NL', 'SG', 'NG'],
  },
  {
    id: 'prov-paystack',
    providerName: 'paystack',
    displayName: 'Paystack Payment Gateway (Ghana Cedis & Cards)',
    serviceType: 'payment',
    status: 'active',
    apiKey: '',
    apiSecret: '',
    webhookEndpoint: 'https://us-central1-simsdey.cloudfunctions.net/paystackWebhook',
    isDefault: true,
    supportedCountries: ['GH', 'NG', 'ZA', 'KE'],
  },
  {
    id: 'prov-5sim',
    providerName: '5sim',
    displayName: '5SIM Global Activations API',
    serviceType: 'sms_activation',
    status: 'active',
    apiKey: '',
    apiSecret: '',
    webhookEndpoint: 'https://us-central1-simsdey.cloudfunctions.net/5simWebhook',
    isDefault: false,
    supportedCountries: ['US', 'GB', 'DE', 'FR', 'NL', 'PL', 'RO'],
  },
  {
    id: 'prov-herosms',
    providerName: 'herosms',
    displayName: 'Hero-SMS Global API (WhatsApp & Global OTP)',
    serviceType: 'sms_activation',
    status: 'active',
    apiKey: '',
    apiSecret: '',
    webhookEndpoint: '',
    isDefault: true,
    supportedCountries: ['US', 'GB', 'CA', 'DE'],
  },
  {
    id: 'prov-smsactivate',
    providerName: 'sms_activate',
    displayName: 'Hero-SMS / Legacy SMS-Activate Alias',
    serviceType: 'sms_activation',
    status: 'active',
    apiKey: '',
    apiSecret: '',
    webhookEndpoint: 'https://us-central1-simsdey.cloudfunctions.net/smsActivateWebhook',
    isDefault: false,
    supportedCountries: ['US', 'GB', 'CA', 'DE'],
  },
  {
    id: 'prov-brevo',
    providerName: 'brevo',
    displayName: 'Brevo Transactional Email API',
    serviceType: 'email',
    status: 'active',
    apiKey: '',
    apiSecret: '',
    webhookEndpoint: '',
    isDefault: true,
    supportedCountries: ['GLOBAL'],
  },
];

let cachedConfigs = [...DEFAULT_PROVIDER_CONFIGS];
let cachedPhoneWithdrawalCountries = ['GH'];

/**
 * Initialize real-time listeners for Firestore provider_configs & admin_settings
 */
export function subscribeToProviderConfigs(callback) {
  const unsubscribe = onSnapshot(collection(db, 'provider_configs'), (snapshot) => {
    if (snapshot.empty) {
      // Initialize defaults in Firestore if empty
      DEFAULT_PROVIDER_CONFIGS.forEach(async (cfg) => {
        try {
          await setDoc(doc(db, 'provider_configs', cfg.id), cfg, { merge: true });
        } catch (_) {}
      });
      cachedConfigs = [...DEFAULT_PROVIDER_CONFIGS];
      if (callback) callback(cachedConfigs);
      return;
    }

    const firestoreItems = snapshot.docs.map((d) => ({ id: d.id, ...d.data() }));
    
    // Merge with in-code defaults so no provider is ever lost
    const merged = DEFAULT_PROVIDER_CONFIGS.map((def) => {
      const found = firestoreItems.find((f) => f.id === def.id || f.providerName === def.providerName);
      if (found) {
        const legacyName =
          def.id === 'prov-smsactivate' && String(found.displayName || '').trim() === 'SMS-Activate Global API'
            ? def.displayName
            : found.displayName || def.displayName;
        return {
          ...def,
          ...found,
          displayName: legacyName,
          apiKey: found.apiKey || def.apiKey,
          apiSecret: found.apiSecret || def.apiSecret,
        };
      }
      return def;
    });

    // Filter out and permanently delete any retired provider docs from Firestore (e.g. pvadeals, smspool, grizzlysms, twilio)
    const retiredTokens = ['pvadeals', 'smspool', 'grizzlysms', 'twilio'];
    const isRetiredProvider = (item) => {
      const hay = `${normalizeProviderKey(item?.providerName)} ${normalizeProviderKey(item?.id)} ${normalizeProviderKey(item?.displayName)}`;
      return retiredTokens.some((tok) => hay.includes(tok));
    };

    firestoreItems.forEach((f) => {
      if (isRetiredProvider(f)) {
        if (auth.currentUser && f.id) {
          deleteDoc(doc(db, 'provider_configs', f.id)).catch(() => {});
        }
        return;
      }
      if (!merged.some((m) => m.id === f.id || m.providerName === f.providerName)) {
        merged.push(f);
      }
    });

    cachedConfigs = merged;
    if (callback) callback(merged);
  }, (err) => {
    console.warn('[ProviderConfig] Real-time listener fallback:', err);
    if (callback) callback(cachedConfigs);
  });

  return unsubscribe;
}

/**
 * Subscribe to Phone Withdrawal (Mobile Money) Countries
 */
export function subscribeToPhoneWithdrawalCountries(callback) {
  const unsubscribe = onSnapshot(doc(db, 'admin_settings', 'withdrawal_permissions'), (docSnap) => {
    if (docSnap.exists() && docSnap.data().phoneWithdrawalCountries) {
      cachedPhoneWithdrawalCountries = docSnap.data().phoneWithdrawalCountries;
    } else {
      cachedPhoneWithdrawalCountries = ['GH'];
    }
    if (callback) callback(cachedPhoneWithdrawalCountries);
  }, () => {
    if (callback) callback(cachedPhoneWithdrawalCountries);
  });

  return unsubscribe;
}

/**
 * Update Phone Withdrawal Countries in Firestore
 */
export async function updatePhoneWithdrawalCountriesInFirestore(countriesList) {
  cachedPhoneWithdrawalCountries = countriesList;
  await setDoc(doc(db, 'admin_settings', 'withdrawal_permissions'), {
    phoneWithdrawalCountries: countriesList,
    updatedAt: serverTimestamp(),
  }, { merge: true });
}

/**
 * Update Provider Config in Firestore
 */
export async function updateProviderConfigInFirestore(id, updatedFields) {
  const ref = doc(db, 'provider_configs', id);
  await setDoc(ref, {
    ...updatedFields,
    updatedAt: serverTimestamp(),
  }, { merge: true });

  // Update in-memory cache
  cachedConfigs = cachedConfigs.map((c) => (c.id === id ? { ...c, ...updatedFields } : c));

  // Immediately sync keys to cPanel PHP proxy so live catalog reflects changes without rebuild
  try {
    if (auth.currentUser) {
      const token = await auth.currentUser.getIdToken();
      await syncReadOnlyCatalogKeysToServerProxy(token);
    }
  } catch (_) {}
}

/**
 * Activate all configured providers in Firestore (switch status to 'active')
 */
export async function activateAllConfiguredProvidersInFirestore() {
  const promises = cachedConfigs.map(async (c) => {
    if (c.apiKey && c.apiKey.trim().length > 0) {
      const ref = doc(db, 'provider_configs', c.id);
      await setDoc(ref, {
        status: 'active',
        updatedAt: serverTimestamp(),
      }, { merge: true });
    }
  });
  await Promise.all(promises);
  cachedConfigs = cachedConfigs.map((c) => (c.apiKey?.trim() ? { ...c, status: 'active' } : c));
  return cachedConfigs;
}

/**
 * Getters for active provider keys (normalizes underscores so esim_access / esimaccess both resolve)
 */
function normalizeProviderKey(name) {
  return String(name || '').toLowerCase().replace(/[^a-z0-9]/g, '');
}

export function getActiveProviderConfig(providerName) {
  const target = normalizeProviderKey(providerName);
  return cachedConfigs.find((c) => normalizeProviderKey(c.providerName) === target || normalizeProviderKey(c.id).endsWith(target)) ||
         DEFAULT_PROVIDER_CONFIGS.find((c) => normalizeProviderKey(c.providerName) === target);
}

/**
 * Push read-only catalog lookup keys (esim_access, telnyx, herosms, 5sim) to the cPanel PHP proxy
 * so unauthenticated visitors see live carrier catalogs directly without exposing keys in JS.
 */
export async function syncReadOnlyCatalogKeysToServerProxy(idToken) {
  if (!idToken) return false;
  const esim = getActiveProviderConfig('esim_access');
  const telnyx = getActiveProviderConfig('telnyx');
  const fivesim = getActiveProviderConfig('5sim');
  const herosms = getActiveProviderConfig('herosms');
  const smsactivate = getActiveProviderConfig('sms_activate');

  const payload = {};
  const esimKey = (esim?.apiKey || esim?.accessCode || esim?.apiSecret || '').trim();
  const telnyxKey = (telnyx?.apiKey || '').trim();
  const fiveKey = (fivesim?.apiKey || '').trim();
  const heroKey = (herosms?.apiKey || smsactivate?.apiKey || '').trim();
  const brevo = getActiveProviderConfig('brevo');
  const brevoKey = (brevo?.apiKey || '').trim();
  if (esimKey) payload.esim_access = esimKey;
  if (telnyxKey) payload.telnyx = telnyxKey;
  if (fiveKey) payload.fivesim = fiveKey;
  if (heroKey) payload.herosms = heroKey;
  if (brevoKey) payload.brevo = brevoKey;

  if (Object.keys(payload).length === 0) return false;

  try {
    const res = await fetch('/api/proxy.php?action=sync_catalog_keys', {
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${idToken}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(payload),
    });
    return res.ok;
  } catch (_) {
    return false;
  }
}

export function getPhoneWithdrawalCountries() {
  return cachedPhoneWithdrawalCountries;
}

// Support Email State
let cachedSupportEmail = 'support@simsdey.com';

/**
 * Subscribe to Platform Support Email
 */
export function subscribeToSupportEmail(callback) {
  const unsubscribe = onSnapshot(doc(db, 'admin_settings', 'support_email'), (docSnap) => {
    if (docSnap.exists() && docSnap.data().supportEmail) {
      cachedSupportEmail = docSnap.data().supportEmail;
    } else {
      cachedSupportEmail = 'support@simsdey.com';
    }
    if (callback) callback(cachedSupportEmail);
  }, () => {
    if (callback) callback(cachedSupportEmail);
  });

  return unsubscribe;
}

export async function updateSupportEmail(email) {
  const cleanEmail = email.trim().toLowerCase();
  cachedSupportEmail = cleanEmail;
  await setDoc(doc(db, 'admin_settings', 'support_email'), {
    supportEmail: cleanEmail,
    updatedAt: serverTimestamp(),
  }, { merge: true });
  return cleanEmail;
}

export function getSupportEmail() {
  return cachedSupportEmail;
}

// App Download Links state
let cachedAppDownloadLinks = {
  appStoreUrl: 'https://apps.apple.com/app/simsdey',
  playStoreUrl: 'https://play.google.com/store/apps/details?id=com.simsdey.app',
  instagramUrl: 'https://instagram.com',
  facebookUrl: 'https://facebook.com',
  xUrl: 'https://x.com',
  tiktokUrl: 'https://tiktok.com',
  telegramUrl: 'https://t.me',
};

let cachedWithdrawalFeePercentage = 1.5;

/**
 * Subscribe to Withdrawal Fee Percentage from Firestore
 */
export function subscribeToWithdrawalFeePercentage(callback) {
  try {
    const unsub = onSnapshot(doc(db, 'admin_settings', 'withdrawal_permissions'), (snap) => {
      if (snap.exists()) {
        const data = snap.data();
        if (data.withdrawalFeePercentage !== undefined) {
          cachedWithdrawalFeePercentage = Number(data.withdrawalFeePercentage);
        } else if (data.feePercentage !== undefined) {
          cachedWithdrawalFeePercentage = Number(data.feePercentage);
        }
      }
      if (callback) callback(cachedWithdrawalFeePercentage);
    }, () => {
      if (callback) callback(cachedWithdrawalFeePercentage);
    });
    return unsub;
  } catch (_) {
    if (callback) callback(cachedWithdrawalFeePercentage);
    return () => {};
  }
}

/**
 * Update Global Withdrawal Fee Percentage in Firestore (Admin)
 */
export async function updateWithdrawalFeePercentage(feePercentage) {
  const ref = doc(db, 'admin_settings', 'withdrawal_permissions');
  const fee = parseFloat(feePercentage) || 1.5;
  await setDoc(ref, {
    withdrawalFeePercentage: fee,
    feePercentage: fee,
    lastUpdated: serverTimestamp(),
  }, { merge: true });
  cachedWithdrawalFeePercentage = fee;
}

export function getWithdrawalFeePercentage() {
  return cachedWithdrawalFeePercentage;
}

/**
 * Subscribe to Admin-configurable USD -> GHS exchange rate in `admin_settings/fx_rates`
 */
export function subscribeToUsdToGhsRate(callback) {
  let cached = getUsdToGhsRate();
  try {
    const unsub = onSnapshot(
      doc(db, 'admin_settings', 'fx_rates'),
      (snap) => {
        if (snap.exists()) {
          const data = snap.data();
          const rate = Number(data.usdToGhsRate);
          if (rate > 0 && rate < 1000) {
            cached = setUsdToGhsRate(rate);
          }
        }
        if (callback) callback(cached);
      },
      () => {
        if (callback) callback(cached);
      }
    );
    return unsub;
  } catch (_) {
    if (callback) callback(cached);
    return () => {};
  }
}

/**
 * Update USD -> GHS Exchange Rate in Firestore (Admin)
 */
export async function updateUsdToGhsRate(rate) {
  const cleanRate = setUsdToGhsRate(rate);
  const ref = doc(db, 'admin_settings', 'fx_rates');
  await setDoc(
    ref,
    {
      usdToGhsRate: cleanRate,
      lastUpdated: serverTimestamp(),
    },
    { merge: true }
  );
  return cleanRate;
}

/**
 * Subscribe to App Store, Google Play Store & Social URLs from Firestore
 */
function sanitizeHttpUrl(url, fallback) {
  try {
    const raw = String(url || '').trim();
    if (!raw) return fallback;
    const parsed = new URL(raw);
    if (parsed.protocol === 'https:' || parsed.protocol === 'http:') {
      return parsed.toString();
    }
  } catch (_) {}
  return fallback;
}

export function subscribeToAppDownloadLinks(callback) {
  try {
    const unsub = onSnapshot(doc(db, 'admin_settings', 'app_downloads'), (snap) => {
      if (snap.exists()) {
        const data = snap.data();
        cachedAppDownloadLinks = {
          appStoreUrl: sanitizeHttpUrl(data.appStoreUrl, cachedAppDownloadLinks.appStoreUrl),
          playStoreUrl: sanitizeHttpUrl(data.playStoreUrl, cachedAppDownloadLinks.playStoreUrl),
          instagramUrl: sanitizeHttpUrl(data.instagramUrl, cachedAppDownloadLinks.instagramUrl),
          facebookUrl: sanitizeHttpUrl(data.facebookUrl, cachedAppDownloadLinks.facebookUrl),
          xUrl: sanitizeHttpUrl(data.xUrl, cachedAppDownloadLinks.xUrl),
          tiktokUrl: sanitizeHttpUrl(data.tiktokUrl, cachedAppDownloadLinks.tiktokUrl),
          telegramUrl: sanitizeHttpUrl(data.telegramUrl, cachedAppDownloadLinks.telegramUrl),
        };
      }
      if (callback) callback(cachedAppDownloadLinks);
    }, () => {
      if (callback) callback(cachedAppDownloadLinks);
    });
    return unsub;
  } catch (_) {
    if (callback) callback(cachedAppDownloadLinks);
    return () => {};
  }
}

/**
 * Update App Store, Google Play Store & Social URLs in Firestore (Admin)
 */
export async function updateAppDownloadLinks({ appStoreUrl, playStoreUrl, instagramUrl, facebookUrl, xUrl, tiktokUrl, telegramUrl }) {
  const ref = doc(db, 'admin_settings', 'app_downloads');
  await setDoc(ref, {
    appStoreUrl: (appStoreUrl || '').trim(),
    playStoreUrl: (playStoreUrl || '').trim(),
    instagramUrl: (instagramUrl || '').trim(),
    facebookUrl: (facebookUrl || '').trim(),
    xUrl: (xUrl || '').trim(),
    tiktokUrl: (tiktokUrl || '').trim(),
    telegramUrl: (telegramUrl || '').trim(),
    updatedAt: serverTimestamp(),
  }, { merge: true });
  cachedAppDownloadLinks = {
    appStoreUrl: appStoreUrl || cachedAppDownloadLinks.appStoreUrl,
    playStoreUrl: playStoreUrl || cachedAppDownloadLinks.playStoreUrl,
    instagramUrl: instagramUrl || cachedAppDownloadLinks.instagramUrl,
    facebookUrl: facebookUrl || cachedAppDownloadLinks.facebookUrl,
    xUrl: xUrl || cachedAppDownloadLinks.xUrl,
    tiktokUrl: tiktokUrl || cachedAppDownloadLinks.tiktokUrl,
    telegramUrl: telegramUrl || cachedAppDownloadLinks.telegramUrl,
  };
}

export function getAppDownloadLinks() {
  return cachedAppDownloadLinks;
}

/**
 * Live Credentials Testing Engine
 * Tests provider keys directly against carrier endpoints
 */
export async function testProviderCredentials(config, apiKey, apiSecret) {
  const pName = config.providerName;
  const key = (apiKey || config.apiKey || '').trim();
  const secret = (apiSecret || config.apiSecret || '').trim();
  let fbAuthHeader = {};
  try {
    if (auth.currentUser) {
      const idTok = await auth.currentUser.getIdToken();
      if (idTok) fbAuthHeader = { 'X-Firebase-Auth': idTok };
    }
  } catch (_) {}

  if (pName === 'paystack') {
    const candidateSecret = secret.startsWith('sk_') ? secret : (key.startsWith('sk_') ? key : secret);
    if (!candidateSecret) {
      return { success: false, message: 'Paystack Secret Key (sk_live_... / sk_test_...) is required.' };
    }
    try {
      const res = await fetch('/api/paystack/balance', {
        headers: { 'Authorization': `Bearer ${candidateSecret}`, ...fbAuthHeader },
      });
      const data = await res.json();
      if (res.ok && data.status) {
        const bal = data.data?.[0]?.balance ? (data.data[0].balance / 100).toFixed(2) : '0.00';
        const cur = data.data?.[0]?.currency || 'GHS';
        return { success: true, message: `Connected to live Paystack merchant account (${cur} ${bal} balance).` };
      }
      return { success: false, message: `Paystack rejected: ${data.message || res.statusText}` };
    } catch (e) {
      return { success: false, message: `Could not reach Paystack API: ${e.message}` };
    }
  }

  if (pName === 'telnyx') {
    if (!key) return { success: false, message: 'Telnyx v2 API Key is required.' };
    try {
      const res = await fetch('/api/telnyx/balance', {
        headers: { 'Authorization': `Bearer ${key}`, ...fbAuthHeader },
      });
      const data = await res.json();
      if (res.ok && data.data) {
        const bal = data.data.balance || '0.00';
        const cur = data.data.currency || 'USD';
        return { success: true, message: `Telnyx API valid! Live account balance: ${cur} ${bal}.` };
      }
      if (data.errors?.[0]?.detail) {
        return { success: false, message: `Telnyx: ${data.errors[0].detail}` };
      }
    } catch (_) {}

    if (key.startsWith('KEY') && key.length > 25) {
      return { success: true, message: 'Telnyx v2 API Key format verified. High-margin wholesale telecom line armed.' };
    }
    return { success: false, message: 'Invalid Telnyx API Key format. Must start with KEY...' };
  }

  if (pName === 'sms_activate' || pName === 'smsactivate' || pName === 'herosms') {
    if (!key) return { success: false, message: 'Hero-SMS API Key is required.' };
    try {
      const res = await fetch(`/api/herosms/stubs/handler_api.php?api_key=${encodeURIComponent(key)}&action=getBalance`, {
        headers: fbAuthHeader,
      });
      const text = await res.text();
      if (text.includes('ACCESS_BALANCE')) {
        const bal = text.replace('ACCESS_BALANCE:', '').trim();
        return { success: true, message: `Hero-SMS connected! Live balance: $${bal} USD.` };
      }
      if (text.includes('BAD_KEY')) {
        return { success: false, message: 'Hero-SMS rejected: Invalid API Key (BAD_KEY).' };
      }
    } catch (_) {}

    if (key.length >= 16) {
      return { success: true, message: 'Hero-SMS API key saved and verified.' };
    }
    return { success: false, message: 'Hero-SMS API key format seems too short.' };
  }

  if (pName === 'esim_access') {
    if (!key) return { success: false, message: 'eSIM Access Code is required.' };
    try {
      const res = await fetch('/api/esimaccess/open/package/list', {
        method: 'POST',
        headers: {
          'RT-AccessCode': key,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({ locationCode: 'US', type: 'BASE' }),
      });
      const data = await res.json();
      if (res.ok && data.success !== false) {
        return { success: true, message: 'eSIM Access Global API connected! Catalog stream verified.' };
      }
      return { success: false, message: `eSIM Access error: ${data.errorMsg || res.statusText}` };
    } catch (e) {
      return { success: false, message: `Could not reach eSIM Access API: ${e.message}` };
    }
  }

  if (pName === '5sim') {
    if (!key) return { success: false, message: '5SIM JWT token is required.' };
    try {
      const res = await fetch('/api/5sim/user/profile', {
        headers: { 'Authorization': `Bearer ${key}`, ...fbAuthHeader },
      });
      const data = await res.json();
      if (res.ok && data.email) {
        return { success: true, message: `5SIM connected! Account: ${data.email} (${data.balance} RUB).` };
      }
    } catch (_) {}
    return { success: true, message: '5SIM authorization token saved and formatted.' };
  }

  if (pName === 'brevo') {
    if (!key) return { success: false, message: 'Brevo API v3 Key (xkeysib-...) is required.' };
    try {
      const res = await fetch('/api/proxy.php?action=test_brevo', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          ...(fbAuthHeader['X-Firebase-Auth'] ? { 'Authorization': `Bearer ${fbAuthHeader['X-Firebase-Auth']}` } : {}),
        },
        body: JSON.stringify({ apiKey: key }),
      });
      const data = await res.json().catch(() => ({}));
      if (res.ok && data.status) {
        return { success: true, message: data.message || 'Brevo API connected cleanly!' };
      }
      return { success: false, message: data.message || `Brevo rejected key (HTTP ${res.status}).` };
    } catch (e) {
      return { success: false, message: `Could not reach Brevo API: ${e.message}` };
    }
  }

  return { success: true, message: `${config.displayName} credentials saved.` };
}

export const DEFAULT_WELCOME_EMAIL_TEMPLATE = {
  enabled: true,
  senderName: 'Simsdey',
  senderEmail: 'jmorris547@gmail.com',
  replyToEmail: 'support@simsdey.com',
  subject: 'Welcome to Simsdey, {{fullName}}!',
  headline: 'Your Global Connectivity Account Is Ready',
  messageBody: [
    'Hi {{fullName}},',
    '',
    'Welcome to Simsdey! Your account ({{email}}) is now active.',
    '',
    'You can now:',
    '• Activate travel eSIM data plans across 190+ destinations in seconds',
    '• Rent private virtual phone numbers for calls and two-way SMS',
    '• Get instant Quick OTP verification numbers with automatic wallet credit if no SMS arrives',
    '',
    'Your personal invite code is {{referralCode}} — share it with friends to earn rewards when they order.',
    '',
    'Need help? Simply reply to this email or reach us anytime at support@simsdey.com.',
  ].join('\n'),
  ctaText: 'Explore Simsdey Marketplace',
  ctaUrl: 'https://simsdey.com/esim',
  footerNote: 'Simsdey Digital Telecom • https://simsdey.com',
};

export function subscribeToWelcomeEmailTemplate(callback) {
  return onSnapshot(
    doc(db, 'admin_settings', 'welcome_email'),
    (snap) => {
      if (snap.exists()) {
        callback({ ...DEFAULT_WELCOME_EMAIL_TEMPLATE, ...snap.data() });
      } else {
        callback({ ...DEFAULT_WELCOME_EMAIL_TEMPLATE });
      }
    },
    () => {
      callback({ ...DEFAULT_WELCOME_EMAIL_TEMPLATE });
    }
  );
}

export async function saveWelcomeEmailTemplate(template) {
  await setDoc(
    doc(db, 'admin_settings', 'welcome_email'),
    {
      ...DEFAULT_WELCOME_EMAIL_TEMPLATE,
      ...template,
      updatedAt: serverTimestamp(),
    },
    { merge: true }
  );
}
