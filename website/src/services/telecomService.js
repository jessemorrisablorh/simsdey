/**
 * Telecom & SMS Activation Service for Simsdey Web
 * Mirrors the exact logic, API endpoints, credentials, and pricing from:
 * - lib/core/services/telecom_service.dart
 * - lib/core/services/sms_activation_service.dart
 * - lib/core/services/firestore_service.dart
 */
import { 
  collection, 
  doc, 
  getDoc,
  serverTimestamp, 
  runTransaction,
  setDoc,
  updateDoc
} from 'firebase/firestore';
import { auth, db } from '../firebase';
import { getActiveProviderConfig } from './providerConfigService';
import { calculateSmsRetailPrice } from '../data/catalogConstants';
import {
  convertUsdToGhs,
  ensureWalletInitialized,
  getUsdToGhsRate,
  verifyPaystackTransactionStrict,
} from './paystackService';
import {
  MIN_REFERRAL_ORDER_USD,
  consumeReferralBonusCredit,
  rewardReferrerOnPurchase,
} from './referralService';
import { trackPurchase } from './analyticsService';

function getViteEnv(key) {
  return (typeof import.meta !== 'undefined' && import.meta.env?.[key]) || '';
}

function isConfiguredKey(key) {
  const clean = (key || '').trim();
  return (
    Boolean(clean) &&
    !clean.includes('placeholder') &&
    !clean.includes('test_api_key')
  );
}

async function withFirebaseAuthHeaders(headers = {}) {
  const merged = { ...headers };
  try {
    if (auth.currentUser) {
      const token = await auth.currentUser.getIdToken();
      if (token) merged['X-Firebase-Auth'] = token;
    }
  } catch (_) {}
  return merged;
}
// In-memory cache for live eSIM plans to prevent redundant carrier API queries
const _esimPlansCache = new Map();

export function clearEsimPlansCache() {
  _esimPlansCache.clear();
}

/**
 * Parse raw eSIM Access API package object into UI/Order plan format.
 */
function mapEsimAccessPackageToPlan(item, code, countryName) {
  const pkgCode = (item.packageCode || item.slug || '').toString();
  const name = (item.name || pkgCode).toString();
  const locCode = (item.locationCode || code).toString().toUpperCase();
  const volumeBytes = Number(item.volume) || 1073741824;
  const volumeMb = Math.round(volumeBytes / (1024 * 1024));
  const duration = Number(item.duration) || 30;

  // eSIM Access stores price & retailPrice in 1/10,000 USD
  const rawPrice = Number(item.price) || 20000.0;
  const wholesale = Number(
    (rawPrice >= 100 ? rawPrice / 10000.0 : rawPrice).toFixed(4)
  );

  const rawRetail = Number(item.retailPrice);
  const convertedRetail = (rawRetail && rawRetail > 0)
    ? (rawRetail >= 100 ? rawRetail / 10000.0 : rawRetail)
    : (wholesale * 1.65 + 0.50);
  const retail = Number(Math.max(4.50, wholesale * 1.65 + 0.50, convertedRetail).toFixed(2));

  const carriers = [];
  const netList = item.locationNetworkList;
  if (Array.isArray(netList)) {
    for (const loc of netList) {
      const opList = loc?.operatorList;
      if (Array.isArray(opList)) {
        for (const op of opList) {
          const opName = op?.operatorName;
          const netType = op?.networkType || '5G';
          if (opName && !carriers.includes(`${opName} (${netType})`)) {
            carriers.push(`${opName} (${netType})`);
          }
        }
      }
    }
  }
  if (carriers.length === 0 && item.netWork) {
    carriers.push(...item.netWork.split(',').map((s) => s.trim()));
  }
  if (carriers.length === 0) {
    carriers.push('Tier-1 High-Speed Partner');
  }

  const locStr = (item.location || '').toString();
  const locCount = locStr.split(',').filter(Boolean).length;
  const isGlobal = locCode.startsWith('GL-') || name.toLowerCase().includes('global') || locCount >= 60 || code === 'GLOBAL';
  const isMulti = !isGlobal && (locCode.includes('-') || locCount > 1 || code === 'EU');
  const category = isGlobal ? 'global' : isMulti ? 'regional' : 'local';

  return {
    id: pkgCode,
    name,
    countryCode: code,
    countryName: countryName || code,
    region: isGlobal ? 'Global' : isMulti ? 'Regional' : 'International',
    category,
    dataAllowanceMb: volumeMb,
    validityDays: duration,
    networkCoverage: (item.speed || '4G LTE / 5G High-Speed').toString(),
    supportedNetworks: carriers,
    price: retail,
    providerCost: wholesale,
    provider: 'esim_access',
    instructions: 'Scan the QR code or enter LPA details in Settings > Cellular > Add eSIM.',
  };
}

/**
 * Sync live eSIM Access catalog across countries into public Firestore `esim_products`
 * so unauthenticated visitors also browse real carrier packages.
 */
export async function syncLiveEsimCatalogToFirestore() {
  const esimConfig = getActiveProviderConfig('esim_access');
  const accessCode = (esimConfig?.apiKey || esimConfig?.accessCode || esimConfig?.apiSecret || getViteEnv('VITE_ESIM_ACCESS_CODE') || '').trim();
  if (!isConfiguredKey(accessCode)) {
    throw new Error('Configure eSIM Access Code (RT-AccessCode) in Admin -> Providers first.');
  }

  const res = await fetch('/api/esimaccess/open/package/list', {
    method: 'POST',
    headers: {
      'RT-AccessCode': accessCode,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ type: 'BASE' }),
  });

  if (!res.ok) {
    throw new Error(`eSIM Access HTTP ${res.status}. Ensure API key is valid and proxy is active.`);
  }
  const data = await res.json();
  if (!data || data.success === false || !Array.isArray(data.obj?.packageList)) {
    throw new Error(data?.errorMsg || data?.message || 'Unexpected eSIM Access catalog response.');
  }

  const grouped = {};
  for (const item of data.obj.packageList) {
    const rawLoc = String(item.locationCode || '').toUpperCase().trim();
    const nameLower = String(item.name || '').toLowerCase();
    const locStr = String(item.location || '').toUpperCase();

    let bucketCode = rawLoc;
    if (rawLoc === 'GL' || nameLower.includes('global') || locStr.split(',').length >= 30) {
      bucketCode = 'GL';
    } else if (rawLoc.includes('-') || locStr.includes(',') || rawLoc === 'EU') {
      if (nameLower.includes('europe') || locStr.includes('DE,')) {
        bucketCode = 'EU';
      } else {
        continue;
      }
    }

    if (!bucketCode || bucketCode.length > 6) continue;
    const plan = mapEsimAccessPackageToPlan(item, bucketCode === 'GL' ? 'GLOBAL' : bucketCode, bucketCode);
    if (!grouped[bucketCode]) grouped[bucketCode] = {};
    const dedupeKey = `${plan.dataAllowanceMb}_${plan.validityDays}`;
    if (!grouped[bucketCode][dedupeKey] || plan.price < grouped[bucketCode][dedupeKey].price) {
      grouped[bucketCode][dedupeKey] = plan;
    }
  }

  const entries = Object.entries(grouped);
  await Promise.all(entries.map(([bucketCode, mapObj]) => {
    const sorted = Object.values(mapObj).sort((a, b) => a.dataAllowanceMb - b.dataAllowanceMb);
    return setDoc(doc(db, 'esim_products', `country_${bucketCode}`), {
      countryCode: bucketCode,
      plans: sorted,
      provider: 'esim_access',
      updatedAt: serverTimestamp(),
    }, { merge: true });
  }));

  clearEsimPlansCache();
  return { countryCount: entries.length, totalRaw: data.obj.packageList.length };
}

/**
 * Fetch eSIM plans with source diagnostics (`live_api`, `cloud_catalog`, or `fallback`).
 */
export async function fetchEsimPlansWithSource(countryCode, countryName) {
  const code = (countryCode || 'US').toUpperCase();
  const isMultiRegionCode = code === 'GLOBAL' || code === 'EU';
  const cacheKey = code === 'GLOBAL' ? 'GLOBAL' : code;

  if (_esimPlansCache.has(cacheKey) && _esimPlansCache.get(cacheKey)?.length > 0) {
    return { plans: _esimPlansCache.get(cacheKey), source: 'live_api', diagnostic: '' };
  }

  const esimConfig = getActiveProviderConfig('esim_access');
  const accessCode = (esimConfig?.apiKey || esimConfig?.accessCode || esimConfig?.apiSecret || getViteEnv('VITE_ESIM_ACCESS_CODE') || '').trim();

  let diagnostic = '';

  // Query live eSIM Access API directly on startup (proxy injects server key for guests)
  try {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 45000);
    const requestPayload = isMultiRegionCode
      ? { locationCode: '!RG', type: 'BASE' }
      : { locationCode: code, type: 'BASE' };

    const headers = { 'Content-Type': 'application/json' };
    if (isConfiguredKey(accessCode)) {
      headers['RT-AccessCode'] = accessCode;
    }

    const res = await fetch('/api/esimaccess/open/package/list', {
      method: 'POST',
      headers,
      body: JSON.stringify(requestPayload),
      signal: controller.signal,
    });
    clearTimeout(timeout);

    if (res.ok) {
      const data = await res.json();
      if (data && data.success !== false && Array.isArray(data.obj?.packageList) && data.obj.packageList.length > 0) {
        const filteredRaw = isMultiRegionCode
          ? data.obj.packageList.filter((item) => {
              const name = String(item.name || '').toLowerCase();
              const locCode = String(item.locationCode || '').toUpperCase();
              const locCount = String(item.location || '').split(',').filter(Boolean).length;
              if (code === 'EU') {
                return locCode.startsWith('EU-') || name.includes('europe');
              }
              return locCode.startsWith('GL-') || name.includes('global') || locCount >= 60;
            })
          : data.obj.packageList;

        const livePlans = filteredRaw.map((item) => mapEsimAccessPackageToPlan(item, code, countryName));
        const uniquePlans = {};
        for (const plan of livePlans) {
          const key = `${plan.dataAllowanceMb}_${plan.validityDays}`;
          if (!uniquePlans[key] || plan.price < uniquePlans[key].price) {
            uniquePlans[key] = plan;
          }
        }

        const sorted = Object.values(uniquePlans).sort((a, b) => a.dataAllowanceMb - b.dataAllowanceMb);
        if (sorted.length > 0) {
          _esimPlansCache.set(cacheKey, sorted);
          return { plans: sorted, source: 'live_api', diagnostic: '' };
        }
        diagnostic = `No active carrier packages returned for ${countryName || code}.`;
      } else {
        diagnostic = data?.errorMsg || data?.message || 'Carrier returned no packages.';
      }
    } else {
      diagnostic = `Carrier API returned HTTP ${res.status}.`;
    }
  } catch (err) {
    console.error(`[eSIM Access] Error fetching plans for ${code}:`, err);
    diagnostic = `Unable to reach carrier API (${err.message}).`;
  }

  // Fallback to Firestore synced catalog if live carrier API timed out
  try {
    const fsDocId = code === 'GLOBAL' ? 'country_GL' : `country_${code}`;
    const snap = await getDoc(doc(db, 'esim_products', fsDocId));
    if (snap.exists() && Array.isArray(snap.data()?.plans) && snap.data().plans.length > 0) {
      const syncedPlans = snap.data().plans;
      _esimPlansCache.set(cacheKey, syncedPlans);
      return { plans: syncedPlans, source: 'cloud_catalog', diagnostic: '' };
    }
  } catch (_) {}

  return { plans: [], source: 'error', diagnostic };
}

/**
 * Fetch eSIM plans from live eSIM Access carrier API (zero fallback).
 */
export async function fetchEsimPlansForCountry(countryCode, countryName) {
  const { plans } = await fetchEsimPlansWithSource(countryCode, countryName);
  return plans;
}

async function autoCreditPaystackFailureToWallet({
  userId,
  safeTxId,
  paystackReference,
  verifiedPayment,
  fallbackUsd,
  itemLabel,
  reason,
}) {
  const computedUsd = verifiedPayment?.ghsPaid
    ? Number((verifiedPayment.ghsPaid / getUsdToGhsRate()).toFixed(2))
    : Number(fallbackUsd || 0);
  const creditUsd = Math.max(0.01, Number((computedUsd > 0 ? computedUsd : fallbackUsd || 0).toFixed(2)));
  const ghsText = Number(verifiedPayment?.ghsPaid || convertUsdToGhs(creditUsd)).toFixed(2);

  try {
    await ensureWalletInitialized(userId);
    await runTransaction(db, async (transaction) => {
      const txRef = doc(db, 'transactions', safeTxId);
      const txSnap = await transaction.get(txRef);
      if (txSnap.exists()) return;

      const walletRef = doc(db, 'wallets', userId);
      const walletSnap = await transaction.get(walletRef);
      if (walletSnap.exists() && walletSnap.data()?.isFrozen === true) {
        throw new Error('Wallet is frozen.');
      }
      const current = walletSnap.exists() ? Number(walletSnap.data().balance || 0) : 0;

      transaction.set(walletRef, {
        userId,
        balance: Number((current + creditUsd).toFixed(2)),
        currency: 'USD',
        updatedAt: serverTimestamp(),
      }, { merge: true });

      transaction.set(txRef, {
        id: safeTxId,
        userId,
        type: 'deposit',
        amount: creditUsd,
        description: `Auto-Credit (Carrier Unavailable): ${itemLabel} • GH₵ ${ghsText} • Ref ${paystackReference}`,
        status: 'completed',
        referenceId: paystackReference,
        createdAt: serverTimestamp(),
      });
    });

    try {
      const notifRef = doc(collection(db, 'notifications'));
      await setDoc(notifRef, {
        userId,
        title: 'Payment Protected & Credited to Wallet',
        body: `$${creditUsd.toFixed(2)} USD (GH₵ ${ghsText}) from Paystack ref ${paystackReference} was credited to your Simsdey Wallet because ${itemLabel} could not be provisioned (${reason}).`,
        type: 'wallet',
        createdAt: serverTimestamp(),
        actionRoute: '/wallet',
      });
    } catch (_) {}

    const err = new Error(
      `Carrier could not fulfill right now (${reason}), so $${creditUsd.toFixed(2)} USD (GH₵ ${ghsText}) has been automatically credited to your Simsdey Wallet (Ref: ${paystackReference}). You can reuse it immediately with no extra payment.`
    );
    err.autoRefundedToWallet = true;
    err.creditedUsd = creditUsd;
    return err;
  } catch (walletErr) {
    console.error('[Paystack Auto-Credit Failure]', walletErr);
    return new Error(
      `${reason}. Your Paystack payment (Ref: ${paystackReference}) was verified — please contact Support with this reference for instant wallet credit.`
    );
  }
}

export async function precheckEsimPurchase(plan) {
  const esimConfig = getActiveProviderConfig('esim_access');
  const accessCode = (esimConfig?.apiKey || esimConfig?.accessCode || esimConfig?.apiSecret || getViteEnv('VITE_ESIM_ACCESS_CODE') || '').trim();
  const baseHeaders = { 'Content-Type': 'application/json' };
  if (isConfiguredKey(accessCode)) {
    baseHeaders['RT-AccessCode'] = accessCode;
  }
  const headers = await withFirebaseAuthHeaders(baseHeaders);
  const res = await fetch('/api/esimaccess/open/balance/query', {
    method: 'POST',
    headers,
    body: JSON.stringify({}),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok || data?.success === false || !data?.obj) {
    throw new Error('Unable to verify live eSIM carrier availability right now. Please try again shortly.');
  }
  const rawBal = Number(data.obj.balance || 0);
  const balanceUsd = Number((rawBal / 10000.0).toFixed(2));
  const needed = Number(plan?.providerCost || 0.50);
  if (balanceUsd < needed) {
    throw new Error('eSIM inventory credits are currently recharging. Please try again shortly or contact support.');
  }
  return balanceUsd;
}

async function provisionLiveEsim(plan, userId) {
  const esimConfig = getActiveProviderConfig('esim_access');
  const accessCode = (esimConfig?.apiKey || esimConfig?.accessCode || esimConfig?.apiSecret || getViteEnv('VITE_ESIM_ACCESS_CODE') || '').trim();

  const baseHeaders = { 'Content-Type': 'application/json' };
  if (isConfiguredKey(accessCode)) {
    baseHeaders['RT-AccessCode'] = accessCode;
  }
  const headers = await withFirebaseAuthHeaders(baseHeaders);

  const res = await fetch('/api/esimaccess/open/esim/order', {
    method: 'POST',
    headers,
    body: JSON.stringify({
      transactionId: `tx_sim_${Date.now()}_${userId.substring(0, 6)}`,
      validateOnly: false,
      packageInfoList: [
        {
          packageCode: plan.id,
          count: 1,
          price: Math.round((Number(plan.providerCost || plan.price * 0.5) || 2.0) * 10000),
        },
      ],
    }),
  });
  const data = await res.json().catch(() => ({}));
  if (!res.ok || data?.success === false || !data?.obj) {
    throw new Error(data?.errorMsg || data?.message || 'eSIM carrier provisioning failed. No charge applied.');
  }
  const obj = data.obj;
  let esim = Array.isArray(obj.esimList) && obj.esimList.length > 0 ? obj.esimList[0] : obj;
  let activationCode = String(esim?.ac || esim?.qrCodeUrl || '');

  // eSIM Access often returns orderNo synchronously and finishes allocating LPA profile 1-8s later
  if (!activationCode && obj.orderNo) {
    for (let attempt = 0; attempt < 6; attempt++) {
      await new Promise((r) => setTimeout(r, 1500));
      try {
        const qRes = await fetch('/api/esimaccess/open/esim/query', {
          method: 'POST',
          headers,
          body: JSON.stringify({
            orderNo: obj.orderNo,
            pager: { pageNum: 1, pageSize: 10 },
          }),
        });
        if (qRes.ok) {
          const qData = await qRes.json().catch(() => ({}));
          const qList = qData?.obj?.esimList;
          if (Array.isArray(qList) && qList.length > 0) {
            esim = qList[0];
            activationCode = String(esim?.ac || esim?.qrCodeUrl || '');
            if (activationCode) break;
          }
        }
      } catch (_) {}
    }
  }

  const iccid = String(esim?.iccid || '');
  const lpaParts = activationCode.split('$');
  const smdpAddress = String(esim?.smdpAddress || (lpaParts.length >= 2 && lpaParts[1] ? lpaParts[1] : 'smdp.plus'));
  if (!activationCode) {
    throw new Error(`Carrier order ${obj.orderNo || ''} is still allocating. Please contact Support with your payment reference.`);
  }
  return { iccid, smdpAddress, activationCode };
}

/**
 * Purchase eSIM Order and record to Firestore
 */
export async function purchaseEsimOrder({
  userId,
  userEmail,
  plan,
  paymentMethod = 'wallet',
  discountUsd = 0,
}) {
  if (!userId) throw new Error('Authentication required.');

  const grossPriceUsd = Number(plan.price || 0);
  const eligibleDiscountUsd = grossPriceUsd >= MIN_REFERRAL_ORDER_USD ? Number(discountUsd || 0) : 0;
  const appliedDiscountUsd = Math.max(0, Math.min(eligibleDiscountUsd, grossPriceUsd));
  const netPayableUsd = Math.max(0, Number((grossPriceUsd - appliedDiscountUsd).toFixed(2)));

  // Pre-verify wallet is unfrozen and has sufficient funds before calling carrier API
  const walletPreSnap = await getDoc(doc(db, 'wallets', userId));
  if (walletPreSnap.exists() && walletPreSnap.data()?.isFrozen === true) {
    throw new Error('Your wallet is currently frozen. Please contact support.');
  }
  const preBalance = walletPreSnap.exists() ? Number(walletPreSnap.data().balance || 0) : 0;
  if (netPayableUsd > 0 && preBalance < netPayableUsd) {
    throw new Error(`Insufficient wallet balance ($${preBalance.toFixed(2)}). Please top up.`);
  }

  const { iccid, smdpAddress, activationCode } = await provisionLiveEsim(plan, userId);

  const orderData = {
    userId,
    userEmail: userEmail || '',
    productId: plan.id,
    planName: plan.name,
    countryCode: plan.countryCode,
    countryName: plan.countryName,
    dataAllowanceMb: plan.dataAllowanceMb || 1024,
    dataUsedMb: 0,
    validityDays: plan.validityDays || 30,
    price: grossPriceUsd,
    providerCost: Number(plan.providerCost || grossPriceUsd * 0.5),
    netPaidUsd: netPayableUsd,
    referralDiscountUsd: appliedDiscountUsd,
    provider: plan.provider || 'esim_access',
    status: 'active',
    iccid,
    smdpAddress,
    activationCode,
    qrCodeData: activationCode,
    purchasedAt: serverTimestamp(),
    expiresAt: new Date(Date.now() + (plan.validityDays || 30) * 86400 * 1000).toISOString(),
    paymentMethod,
  };

  // Atomically deduct net payable wallet balance and record transaction in Firestore
  await runTransaction(db, async (transaction) => {
    const walletRef = doc(db, 'wallets', userId);
    const walletSnap = await transaction.get(walletRef);
    if (walletSnap.exists() && walletSnap.data()?.isFrozen === true) {
      throw new Error('Your wallet is currently frozen. Please contact support.');
    }
    const currentBalance = walletSnap.exists() ? Number(walletSnap.data().balance || 0) : 0;

    if (netPayableUsd > 0 && currentBalance < netPayableUsd) {
      throw new Error(`Insufficient wallet balance ($${currentBalance.toFixed(2)}). Please top up.`);
    }

    if (netPayableUsd > 0) {
      transaction.set(walletRef, {
        balance: Number((currentBalance - netPayableUsd).toFixed(2)),
        updatedAt: serverTimestamp(),
      }, { merge: true });
    }

    const txRef = doc(collection(db, 'transactions'));
    transaction.set(txRef, {
      userId,
      type: 'esimPurchase',
      amount: netPayableUsd,
      description: appliedDiscountUsd > 0
        ? `eSIM: ${plan.name} (${plan.countryName}) • $${appliedDiscountUsd.toFixed(2)} Referral Bonus applied`
        : `eSIM: ${plan.name} (${plan.countryName})`,
      status: 'completed',
      referenceId: plan.id,
      createdAt: serverTimestamp(),
    });

    const orderRef = doc(collection(db, 'esim_orders'));
    transaction.set(orderRef, orderData);
  });

  if (appliedDiscountUsd > 0) {
    await consumeReferralBonusCredit(userId, appliedDiscountUsd);
  }
  await rewardReferrerOnPurchase({
    refereeUserId: userId,
    purchaseAmountUsd: netPayableUsd,
    originalOrderUsd: grossPriceUsd,
  });

  trackPurchase({
    transactionId: iccid || plan.id,
    value: netPayableUsd,
    itemId: plan.id,
    itemName: `${plan.name} (${plan.countryName})`,
    itemCategory: 'esim',
    paymentMethod: 'wallet',
  });

  return { ...orderData, activationCode, iccid };
}

/**
 * Purchase eSIM Order via Paystack Gateway and record to Firestore
 * Strictly verifies Paystack transaction and prevents reference replay attacks.
 */
export async function purchaseEsimWithPaystackOrder({
  userId,
  userEmail,
  plan,
  paystackReference,
  amountInGhs,
  channel = 'card/momo',
  discountUsd = 0,
}) {
  if (!userId) throw new Error('Authentication required.');
  if (!paystackReference) throw new Error('Missing Paystack payment reference.');

  const grossPriceUsd = Number(plan.price || 0);
  const eligibleDiscountUsd = grossPriceUsd >= MIN_REFERRAL_ORDER_USD ? Number(discountUsd || 0) : 0;
  const appliedDiscountUsd = Math.max(0, Math.min(eligibleDiscountUsd, grossPriceUsd));
  const netPayableUsd = Math.max(0, Number((grossPriceUsd - appliedDiscountUsd).toFixed(2)));
  const expectedGhs = convertUsdToGhs(netPayableUsd);

  // Strict Paystack API verification (fails closed)
  const verified = await verifyPaystackTransactionStrict(paystackReference, expectedGhs);
  const safeTxId = `tx_pstk_${String(paystackReference).replace(/[^a-zA-Z0-9_-]/g, '_')}`;
  const existingTx = await getDoc(doc(db, 'transactions', safeTxId));
  if (existingTx.exists()) {
    throw new Error('This Paystack payment reference has already been fulfilled.');
  }

  let provisioned;
  try {
    provisioned = await provisionLiveEsim(plan, userId);
  } catch (carrierErr) {
    throw await autoCreditPaystackFailureToWallet({
      userId,
      safeTxId,
      paystackReference,
      verifiedPayment: verified,
      fallbackUsd: netPayableUsd,
      itemLabel: `eSIM (${plan.name})`,
      reason: carrierErr?.message || 'eSIM provisioning unavailable',
    });
  }
  const { iccid, smdpAddress, activationCode } = provisioned;
  const verifiedGhs = verified.ghsPaid || Number(amountInGhs) || expectedGhs;

  const orderData = {
    userId,
    userEmail: userEmail || '',
    productId: plan.id,
    planName: plan.name,
    countryCode: plan.countryCode,
    countryName: plan.countryName,
    dataAllowanceMb: plan.dataAllowanceMb || 1024,
    dataUsedMb: 0,
    validityDays: plan.validityDays || 30,
    price: grossPriceUsd,
    providerCost: Number(plan.providerCost || grossPriceUsd * 0.5),
    netPaidUsd: netPayableUsd,
    referralDiscountUsd: appliedDiscountUsd,
    provider: plan.provider || 'esim_access',
    status: 'active',
    iccid,
    smdpAddress,
    activationCode,
    qrCodeData: activationCode,
    purchasedAt: serverTimestamp(),
    expiresAt: new Date(Date.now() + (plan.validityDays || 30) * 86400 * 1000).toISOString(),
    paymentMethod: 'paystack',
    paystackReference,
    amountInGhs: verifiedGhs,
  };

  let createdOrderId = '';
  await runTransaction(db, async (transaction) => {
    const txRef = doc(db, 'transactions', safeTxId);
    const txSnap = await transaction.get(txRef);
    if (txSnap.exists()) {
      throw new Error('This Paystack payment reference has already been fulfilled.');
    }

    const orderRef = doc(collection(db, 'esim_orders'));
    createdOrderId = orderRef.id;
    transaction.set(orderRef, orderData);
    transaction.set(txRef, {
      id: safeTxId,
      userId,
      type: 'esimPurchase',
      amount: netPayableUsd,
      description: appliedDiscountUsd > 0
        ? `eSIM: ${plan.name} (Paystack: GH₵ ${Number(verifiedGhs).toFixed(2)} • $${appliedDiscountUsd.toFixed(2)} Bonus • ${verified.channel || channel})`
        : `eSIM: ${plan.name} (Paystack: GH₵ ${Number(verifiedGhs).toFixed(2)} • ${verified.channel || channel})`,
      status: 'completed',
      referenceId: paystackReference,
      createdAt: serverTimestamp(),
    });
  });

  if (appliedDiscountUsd > 0) {
    await consumeReferralBonusCredit(userId, appliedDiscountUsd);
  }
  await rewardReferrerOnPurchase({
    refereeUserId: userId,
    purchaseAmountUsd: netPayableUsd,
    originalOrderUsd: grossPriceUsd,
  });

  try {
    const notifRef = doc(collection(db, 'notifications'));
    await setDoc(notifRef, {
      userId,
      title: 'eSIM Plan Activated',
      body: `${plan.name} (${plan.countryName}) is active via Paystack payment.`,
      type: 'esim',
      createdAt: serverTimestamp(),
      actionRoute: '/esim',
    });
  } catch (_) {}

  trackPurchase({
    transactionId: paystackReference || createdOrderId,
    value: netPayableUsd,
    itemId: plan.id,
    itemName: `${plan.name} (${plan.countryName})`,
    itemCategory: 'esim',
    paymentMethod: 'paystack',
  });

  return { ...orderData, id: createdOrderId, activationCode, iccid };
}

/**
 * Fetch available phone numbers from Telnyx API (works for guests via server proxy)
 * Profit-safe pricing accounting for Telnyx upfront_cost + monthly_cost:
 * Monthly: $4.99+, Weekly: $3.50+, Daily: $2.75+
 */
function isMaskedTelnyxNumber(rawNumber) {
  const trimmed = String(rawNumber || '').trim();
  return !trimmed || /[-*]/.test(trimmed) || !/^\+\d{7,}$/.test(trimmed);
}

function mapTelnyxAvailableNumbers(items = [], cCode, cName) {
  const validItems = items.filter((item) => {
    if (item.reservable === false) return false;
    if (Array.isArray(item.regulatory_requirements) && item.regulatory_requirements.length > 0) {
      return false;
    }
    if (isMaskedTelnyxNumber(item.phone_number)) return false;
    return true;
  });

  if (validItems.length === 0 && items.some((item) => isMaskedTelnyxNumber(item?.phone_number))) {
    throw new Error(
      'Virtual number inventory is currently masked by the carrier. Complete Level 2 / account verification in Telnyx Mission Control to unlock purchasable numbers.'
    );
  }

  return validItems
    .map((item) => {
      const rawNumber = item.phone_number || '';
      const id = item.id || `tnx-${rawNumber.replace(/\D/g, '')}`;
      const monthlyRaw = Number(item.cost_information?.monthly_cost || 1.00);
      const upfrontRaw = Number(item.cost_information?.upfront_cost || 1.00);
      const providerMonthlyCost = monthlyRaw > 0 ? monthlyRaw : 1.00;
      const providerUpfrontCost = upfrontRaw >= 0 ? upfrontRaw : 1.00;
      const providerFirstMonthCost = Number((providerUpfrontCost + providerMonthlyCost).toFixed(2));

      const features = item.features || [];
      const hasSms = features.some((f) => (typeof f === 'object' && f?.name === 'sms') || f === 'sms');
      const hasVoice = features.some((f) => (typeof f === 'object' && f?.name === 'voice') || f === 'voice');

      const capability = (hasSms && hasVoice)
        ? 'smsAndVoice'
        : hasSms
        ? 'smsOnly'
        : 'voiceOnly';

      const rawType = (item.phone_number_type || '').toLowerCase();
      const numberType = rawType === 'mobile' ? 'mobile' : rawType === 'toll_free' ? 'tollFree' : 'local';

      const monthlyPrice = Number(Math.max(4.99, providerUpfrontCost + providerMonthlyCost * 2.2 + 1.50).toFixed(2));
      const weeklyPrice = Number(Math.max(3.50, providerFirstMonthCost * 1.45 + 0.60, monthlyPrice * 0.60).toFixed(2));
      const dailyPrice = Number(Math.max(2.75, providerFirstMonthCost * 1.25 + 0.25).toFixed(2));

      return {
        id,
        phoneNumber: rawNumber,
        countryCode: cCode,
        countryName: cName,
        numberType,
        capability,
        provider: 'telnyx',
        monthlyPrice,
        weeklyPrice,
        dailyPrice,
        costMonthlyUsd: monthlyPrice,
        providerMonthlyCost,
        providerFirstMonthCost,
        supportsSms: hasSms,
        supportsVoice: hasVoice,
        requiresIdentityVerification: false,
        capabilities: hasSms && hasVoice ? ['SMS', 'Voice'] : hasSms ? ['SMS'] : ['Voice'],
      };
    });
}

export async function syncLiveNumbersCatalogToFirestore() {
  const telnyxConfig = getActiveProviderConfig('telnyx');
  const apiKey = (telnyxConfig?.apiKey || getViteEnv('VITE_TELNYX_API_KEY') || '').trim();
  if (!isConfiguredKey(apiKey)) return 0;

  const countries = [
    { code: 'US', name: 'United States' },
    { code: 'CA', name: 'Canada' },
  ];

  const byCountry = {};
  for (const c of countries) {
    try {
      const res = await fetch(`/api/telnyx/available_phone_numbers?filter[country_code]=${c.code}&filter[limit]=10`, {
        headers: {
          'Authorization': `Bearer ${apiKey}`,
          'Accept': 'application/json',
        },
      });
      if (res.ok) {
        const json = await res.json();
        if (Array.isArray(json?.data) && json.data.length > 0) {
          byCountry[c.code] = mapTelnyxAvailableNumbers(json.data, c.code, c.name);
        }
      }
    } catch (_) {}
  }

  if (Object.keys(byCountry).length > 0) {
    await setDoc(doc(db, 'system_settings', 'public_numbers_catalog'), {
      byCountry,
      updatedAt: serverTimestamp(),
    }, { merge: true });
  }
  return Object.keys(byCountry).length;
}

export async function fetchAvailableNumbersFromTelnyx(countryCode = 'US') {
  const cCode = (countryCode || 'US').toUpperCase();
  const telnyxConfig = getActiveProviderConfig('telnyx');
  const apiKey = (telnyxConfig?.apiKey || getViteEnv('VITE_TELNYX_API_KEY') || '').trim();

  const countryNames = {
    US: 'United States',
    GB: 'United Kingdom',
    CA: 'Canada',
    DE: 'Germany',
    GH: 'Ghana',
    NG: 'Nigeria',
    FR: 'France',
    ES: 'Spain',
    IT: 'Italy',
    NL: 'Netherlands',
  };

  const cName = countryNames[cCode] || cCode;

  // Live Telnyx API Query ONLY (no hardcoded fallback numbers)
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 20000);
  const headers = { 'Accept': 'application/json' };
  if (isConfiguredKey(apiKey)) {
    headers['Authorization'] = `Bearer ${apiKey}`;
  }

  try {
    const res = await fetch(`/api/telnyx/available_phone_numbers?filter[country_code]=${cCode}&filter[limit]=12`, {
      headers,
      signal: controller.signal,
    });
    clearTimeout(timeout);

    if (!res.ok) {
      const errJson = await res.json().catch(() => ({}));
      const rawDetail = String(errJson?.errors?.[0]?.detail || errJson?.message || '');
      const cleanDetail = /telnyx/i.test(rawDetail) || !rawDetail
        ? `Unable to load live carrier numbers right now (HTTP ${res.status}).`
        : rawDetail;
      throw new Error(cleanDetail);
    }
    const json = await res.json();
    if (json && Array.isArray(json.data) && json.data.length > 0) {
      return mapTelnyxAvailableNumbers(json.data, cCode, cName);
    }
    return [];
  } catch (err) {
    clearTimeout(timeout);
    console.error(`[Telnyx] Available numbers fetch error for ${cCode}:`, err);
    throw err;
  }
}

export async function precheckNumberPurchase(number) {
  if (isMaskedTelnyxNumber(number?.phoneNumber)) {
    throw new Error(
      `Number ${number?.phoneNumber || ''} is masked and cannot be ordered until Telnyx account verification is completed in Mission Control.`
    );
  }
  const telnyxConfig = getActiveProviderConfig('telnyx');
  const apiKey = (telnyxConfig?.apiKey || getViteEnv('VITE_TELNYX_API_KEY') || '').trim();
  const baseHeaders = { 'Accept': 'application/json' };
  if (isConfiguredKey(apiKey)) {
    baseHeaders['Authorization'] = `Bearer ${apiKey}`;
  }
  const headers = await withFirebaseAuthHeaders(baseHeaders);

  const balRes = await fetch('/api/telnyx/balance', { headers });
  const balJson = await balRes.json().catch(() => ({}));
  if (!balRes.ok || !balJson?.data) {
    throw new Error('Unable to verify virtual number carrier inventory right now. Please try again shortly.');
  }
  const availCredit = Number(balJson.data.available_credit ?? balJson.data.balance ?? 0);
  const needed = Number(number?.providerFirstMonthCost || 2.00);
  if (availCredit < needed) {
    throw new Error('Virtual line credits are currently recharging. Please try again shortly or contact support.');
  }

  const checkRes = await fetch(
    `/api/telnyx/available_phone_numbers?filter[phone_number]=${encodeURIComponent(number.phoneNumber)}`,
    { headers }
  );
  const checkJson = await checkRes.json().catch(() => ({}));
  const found = Array.isArray(checkJson?.data) ? checkJson.data[0] : null;
  if (!found || found.reservable === false) {
    throw new Error(`Number ${number.phoneNumber} was just reserved by another user. Please select another line.`);
  }
  return true;
}

/**
 * Rent Dedicated Virtual Phone Number
 * Supports both Wallet deduction and strictly verified Paystack Checkout.
 */
export async function rentPhoneNumber({
  userId,
  userEmail,
  number,
  billingPeriod = 'monthly',
  paymentMethod = 'wallet',
  paystackReference = null,
  amountInGhs = null,
  discountUsd = 0,
}) {
  if (!userId) throw new Error('Authentication required to rent a phone number.');
  if (isMaskedTelnyxNumber(number?.phoneNumber)) {
    throw new Error(
      `Number ${number?.phoneNumber || ''} is masked and cannot be ordered until Telnyx account verification is completed in Mission Control.`
    );
  }

  const priceUsd = billingPeriod === 'daily'
    ? (number.dailyPrice || 2.75)
    : billingPeriod === 'weekly'
    ? (number.weeklyPrice || 3.50)
    : (number.monthlyPrice || 4.99);

  const eligibleDiscountUsd = priceUsd >= MIN_REFERRAL_ORDER_USD ? Number(discountUsd || 0) : 0;
  const appliedDiscountUsd = Math.max(0, Math.min(eligibleDiscountUsd, priceUsd));
  const netPayableUsd = Math.max(0, Number((priceUsd - appliedDiscountUsd).toFixed(2)));
  const expectedGhs = convertUsdToGhs(netPayableUsd);

  let verifiedPayment = null;
  let safeTxId = null;
  if (paymentMethod === 'paystack') {
    if (!paystackReference) throw new Error('Missing Paystack payment reference.');
    verifiedPayment = await verifyPaystackTransactionStrict(paystackReference, expectedGhs);
    safeTxId = `tx_pstk_${String(paystackReference).replace(/[^a-zA-Z0-9_-]/g, '_')}`;
    const existingTx = await getDoc(doc(db, 'transactions', safeTxId));
    if (existingTx.exists()) {
      throw new Error('This Paystack payment reference has already been fulfilled.');
    }
  } else {
    const walletPreSnap = await getDoc(doc(db, 'wallets', userId));
    if (walletPreSnap.exists() && walletPreSnap.data()?.isFrozen === true) {
      throw new Error('Your wallet is currently frozen. Please contact support.');
    }
    const preBalance = walletPreSnap.exists() ? Number(walletPreSnap.data().balance || 0) : 0;
    if (netPayableUsd > 0 && preBalance < netPayableUsd) {
      throw new Error(`Insufficient wallet balance ($${preBalance.toFixed(2)}). Please top up or pay via Paystack.`);
    }
  }

  const durationDays = billingPeriod === 'daily' ? 1 : billingPeriod === 'weekly' ? 7 : 30;
  const expires = new Date();
  expires.setDate(expires.getDate() + durationDays);

  const telnyxConfig = getActiveProviderConfig('telnyx');
  const apiKey = telnyxConfig?.apiKey;
  const baseHeaders = { 'Content-Type': 'application/json' };
  if (isConfiguredKey(apiKey)) {
    baseHeaders['Authorization'] = `Bearer ${apiKey.trim()}`;
  }
  const telnyxHeaders = await withFirebaseAuthHeaders(baseHeaders);

  let telnyxOrderId = null;
  let telnyxNumberId = null;
  try {
    const orderRes = await fetch('/api/telnyx/number_orders', {
      method: 'POST',
      headers: telnyxHeaders,
      body: JSON.stringify({
        phone_numbers: [{ phone_number: number.phoneNumber }],
        messaging_profile_id: '4001a201-265b-4f1a-a710-801be0852bd9',
        connection_id: '3098500431794406958',
      }),
    });
    const orderJson = await orderRes.json().catch(() => ({}));
    if (!orderRes.ok) {
      const msg = orderJson?.errors?.[0]?.detail || orderJson?.message || 'Unable to reserve phone number with carrier.';
      throw new Error(msg);
    }
    telnyxOrderId = orderJson?.data?.id || null;
    telnyxNumberId = orderJson?.data?.phone_numbers?.[0]?.id || null;
  } catch (carrierErr) {
    if (paymentMethod === 'paystack') {
      throw await autoCreditPaystackFailureToWallet({
        userId,
        safeTxId,
        paystackReference,
        verifiedPayment,
        fallbackUsd: netPayableUsd,
        itemLabel: `Virtual Number (${number.phoneNumber})`,
        reason: carrierErr?.message || 'Number no longer available',
      });
    }
    throw carrierErr;
  }

  let userSipUsername = '';
  let userForwardingNumber = '';
  try {
    const userSnap = await getDoc(doc(db, 'users', userId));
    if (userSnap.exists()) {
      userSipUsername = String(userSnap.data()?.telnyxSipUsername || '');
      userForwardingNumber = String(userSnap.data()?.forwardingNumber || '');
    }
  } catch (_) {}

  const starterQuota = billingPeriod === 'daily'
    ? { voice: 5, sms: 5 }
    : billingPeriod === 'weekly'
    ? { voice: 10, sms: 10 }
    : { voice: 20, sms: 25 };

  const numDoc = {
    userId,
    userEmail: userEmail || '',
    phoneNumber: number.phoneNumber,
    countryCode: number.countryCode,
    countryName: number.countryName || number.countryCode,
    numberType: number.numberType || 'mobile',
    capability: number.capability || 'smsAndVoice',
    provider: 'telnyx',
    telnyxOrderId,
    telnyxNumberId,
    externalRef: telnyxNumberId || number.phoneNumber,
    ...(userSipUsername ? { sipUsername: userSipUsername } : {}),
    ...(userForwardingNumber ? { forwardingNumber: userForwardingNumber } : {}),
    purchasePrice: priceUsd,
    providerCost: Number(number.providerFirstMonthCost || number.providerMonthlyCost || 2.00),
    renewalPrice: Number(number.monthlyPrice || 4.99),
    billingPeriod,
    includedVoiceMinutes: starterQuota.voice,
    voiceMinutesUsed: 0,
    includedSmsCount: starterQuota.sms,
    smsUsedCount: 0,
    status: 'active',
    autoRenew: true,
    supportsSms: number.supportsSms ?? true,
    supportsVoice: number.supportsVoice ?? true,
    capabilities: number.capabilities || ['SMS', 'Voice'],
    rentedAt: serverTimestamp(),
    expiresAt: expires.toISOString(),
    callerIdVerified: true,
    paymentMethod,
    paystackReference: paystackReference || null,
  };

  let docId = '';

  if (paymentMethod === 'paystack') {
    const ghs = (verifiedPayment?.ghsPaid || Number(amountInGhs) || expectedGhs).toFixed(2);
    await runTransaction(db, async (transaction) => {
      const txRef = doc(db, 'transactions', safeTxId);
      const txSnap = await transaction.get(txRef);
      if (txSnap.exists()) {
        throw new Error('This Paystack payment reference has already been fulfilled.');
      }

      const phoneRef = doc(collection(db, 'phone_numbers'));
      docId = phoneRef.id;
      transaction.set(phoneRef, { ...numDoc, id: docId, netPaidUsd: netPayableUsd, referralDiscountUsd: appliedDiscountUsd });

      transaction.set(txRef, {
        id: safeTxId,
        userId,
        type: 'numberRental',
        amount: netPayableUsd,
        description: appliedDiscountUsd > 0
          ? `Virtual Line: ${number.phoneNumber} (${number.countryCode} • Paystack GH₵ ${ghs} • $${appliedDiscountUsd.toFixed(2)} Bonus)`
          : `Virtual Line: ${number.phoneNumber} (${number.countryCode} • Paystack GH₵ ${ghs})`,
        status: 'completed',
        referenceId: paystackReference,
        createdAt: serverTimestamp(),
      });
    });
  } else {
    // Deduct net payable directly from wallet balance
    await runTransaction(db, async (transaction) => {
      const walletRef = doc(db, 'wallets', userId);
      const walletSnap = await transaction.get(walletRef);
      if (walletSnap.exists() && walletSnap.data()?.isFrozen === true) {
        throw new Error('Your wallet is currently frozen. Please contact support.');
      }
      const balance = walletSnap.exists() ? Number(walletSnap.data().balance || 0) : 0;

      if (netPayableUsd > 0 && balance < netPayableUsd) {
        throw new Error(`Insufficient wallet balance ($${balance.toFixed(2)}). Please top up or pay via Paystack.`);
      }

      if (netPayableUsd > 0) {
        transaction.set(walletRef, {
          balance: Number((balance - netPayableUsd).toFixed(2)),
          updatedAt: serverTimestamp(),
        }, { merge: true });
      }

      const txRef = doc(collection(db, 'transactions'));
      transaction.set(txRef, {
        userId,
        type: 'numberRental',
        amount: netPayableUsd,
        description: appliedDiscountUsd > 0
          ? `Line Rental: ${number.phoneNumber} (${billingPeriod.toUpperCase()}) • $${appliedDiscountUsd.toFixed(2)} Referral Bonus applied`
          : `Line Rental: ${number.phoneNumber} (${billingPeriod.toUpperCase()})`,
        status: 'completed',
        referenceId: number.phoneNumber,
        createdAt: serverTimestamp(),
      });

      const phoneRef = doc(collection(db, 'phone_numbers'));
      docId = phoneRef.id;
      transaction.set(phoneRef, { ...numDoc, id: docId, netPaidUsd: netPayableUsd, referralDiscountUsd: appliedDiscountUsd });
    });
  }

  if (appliedDiscountUsd > 0) {
    await consumeReferralBonusCredit(userId, appliedDiscountUsd);
  }
  await rewardReferrerOnPurchase({
    refereeUserId: userId,
    purchaseAmountUsd: netPayableUsd,
    originalOrderUsd: priceUsd,
  });

  // Add in-app notification (matching Flutter numbers_provider.dart lines 117-127)
  try {
    const notifRef = doc(collection(db, 'notifications'));
    await setDoc(notifRef, {
      userId,
      title: 'Virtual Line Rented',
      body: `${number.phoneNumber} (${number.countryName || number.countryCode}) is now active on your account.`,
      type: 'number',
      createdAt: serverTimestamp(),
      actionRoute: '/numbers',
    });
  } catch (_) {}

  trackPurchase({
    transactionId: docId || number.phoneNumber,
    value: netPayableUsd,
    itemId: number.countryCode,
    itemName: `Virtual Number (${number.countryCode} ${billingPeriod})`,
    itemCategory: 'virtual_number',
    paymentMethod,
  });

  return { id: docId, ...numDoc };
}

/**
 * Fetch live SMS verification pricing & stock from active funded suppliers
 * via server-side proxy (/api/proxy.php?action=otp_catalog). Zero API keys exposed to guests.
 */
const _ALLOWED_OTP_COUNTRIES = ['US', 'GB', 'CA', 'DE'];

const _FIVE_SIM_COUNTRY_MAP = {
  US: 'usa',
  GB: 'england',
  CA: 'canada',
  DE: 'germany',
};

const _HERO_COUNTRY_MAP = {
  US: '187', GB: '16', CA: '36', DE: '43',
};

const _SA_SERVICE_MAP = {
  whatsapp: 'wa', google: 'go', telegram: 'tg', openai: 'dr', tiktok: 'lf',
  instagram: 'ig', twitter: 'tw', facebook: 'fb', snapchat: 'fu', apple: 'wx',
  amazon: 'am', uber: 'ub', tinder: 'oi', steam: 'mt', microsoft: 'mm',
  linkedin: 'tn', netflix: 'nf', yahoo: 'mb', spotify: 'alj', reddit: 'bnl',
  paypal: 'ts', discord: 'ds', any_other: 'ot', other: 'ot',
};

export async function fetchLiveOtpCatalogPrices(countryCode = 'US', { refresh = false, withMeta = false } = {}) {
  const upper = String(countryCode || 'US').toUpperCase();

  try {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 22000);
    const refreshParam = refresh ? '&refresh=1' : '';
    const res = await fetch(`/api/proxy.php?action=otp_catalog&country=${encodeURIComponent(upper)}${refreshParam}`, {
      headers: { 'Accept': 'application/json' },
      signal: controller.signal,
    });
    clearTimeout(timeout);

    const json = await res.json().catch(() => ({}));
    if (res.ok && json?.status && json?.services && Object.keys(json.services).length > 0) {
      if (withMeta) {
        return {
          services: json.services,
          fundedProviders: json.fundedProviders || [],
          connectedProviders: json.connectedProviders || [],
          balances: json.balances || {},
        };
      }
      return json.services;
    }
    if (json?.message) {
      throw new Error(json.message);
    }
    return null;
  } catch (e) {
    console.warn('[OTP Catalog] Live price fetch notice:', e?.message || e);
    throw e;
  }
}

export async function precheckOtpPurchase({ service, country, expectedRetailUsd }) {
  const upper = String(country?.code || 'US').toUpperCase();
  const meta = await fetchLiveOtpCatalogPrices(upper, { refresh: true, withMeta: true });
  const catalog = meta?.services || meta;
  const slug = String(service?.id || '').toLowerCase();
  const live = catalog?.[slug] || (slug === 'any_other' ? catalog?.['other'] : null);
  if (!live || Number(live.stockCount || 0) <= 0) {
    throw new Error(`${service?.name || 'This service'} is currently out of live stock in ${country?.name || upper}. Please select another country or service.`);
  }
  if (live.purchasable === false) {
    throw new Error(
      `This OTP route is temporarily unavailable while carrier credits recharge. Please try another country or contact support.`
    );
  }
  if (Number(live.retailPriceUsd || 0) > Number(expectedRetailUsd || 0) + 0.02) {
    throw new Error(`Carrier price updated to $${Number(live.retailPriceUsd).toFixed(2)}. Please refresh prices before paying.`);
  }
  return live;
}

/**
 * Order Quick SMS OTP Activation (routed strictly to funded live suppliers)
 * Enforces strict Paystack verification, auto-wallet-credit on carrier failure, replay protection, and unfrozen wallet checks.
 */
export async function orderSmsActivation({
  userId,
  userEmail,
  service,
  country,
  retailPriceUsd,
  paymentMethod = 'wallet',
  paystackReference = null,
  amountInGhs = null,
  discountUsd = 0,
}) {
  if (!userId) throw new Error('Please sign in to order a verification number.');
  if (service?.purchasable === false) {
    throw new Error(
      'This OTP route is temporarily unavailable while carrier credits recharge. Please try another country or contact support.'
    );
  }

  const grossPriceUsd = Math.max(1.50, Number(retailPriceUsd || 0));
  const eligibleDiscountUsd = grossPriceUsd >= MIN_REFERRAL_ORDER_USD ? Number(discountUsd || 0) : 0;
  const appliedDiscountUsd = Math.max(0, Math.min(eligibleDiscountUsd, grossPriceUsd));
  const netPayableUsd = Math.max(0, Number((grossPriceUsd - appliedDiscountUsd).toFixed(2)));
  const expectedGhs = convertUsdToGhs(netPayableUsd);

  let verifiedPayment = null;
  let safeTxId = null;
  if (paymentMethod === 'paystack') {
    if (!paystackReference) throw new Error('Missing Paystack payment reference.');
    verifiedPayment = await verifyPaystackTransactionStrict(paystackReference, expectedGhs);
    safeTxId = `tx_pstk_${String(paystackReference).replace(/[^a-zA-Z0-9_-]/g, '_')}`;
    const existingTx = await getDoc(doc(db, 'transactions', safeTxId));
    if (existingTx.exists()) {
      throw new Error('This Paystack payment reference has already been fulfilled.');
    }
  } else {
    const walletPreSnap = await getDoc(doc(db, 'wallets', userId));
    if (walletPreSnap.exists() && walletPreSnap.data()?.isFrozen === true) {
      throw new Error('Your wallet is currently frozen. Please contact support.');
    }
    const preBalance = walletPreSnap.exists() ? Number(walletPreSnap.data().balance || 0) : 0;
    if (netPayableUsd > 0 && preBalance < netPayableUsd) {
      throw new Error(`Insufficient wallet balance ($${preBalance.toFixed(2)}). Please top up or pay via Paystack.`);
    }
  }

  const fiveSimConfig = getActiveProviderConfig('5sim');
  const heroSmsConfig = getActiveProviderConfig('herosms') || getActiveProviderConfig('sms_activate');

  const fiveSimKey = (fiveSimConfig?.apiKey || getViteEnv('VITE_FIVESIM_API_KEY') || '').trim();
  const heroSmsKey = (heroSmsConfig?.apiKey || getViteEnv('VITE_HEROSMS_API_KEY') || '').trim();

  const upperCountry = (country.code || 'US').toUpperCase();
  if (!_ALLOWED_OTP_COUNTRIES.includes(upperCountry)) {
    throw new Error('Quick OTP numbers are available strictly for USA, UK, Canada, and Germany.');
  }
  const fiveSimCountry = _FIVE_SIM_COUNTRY_MAP[upperCountry] || String(country.code || 'usa').toLowerCase();
  const productSlug = service.id === 'any_other' ? 'other' : String(service.id || 'whatsapp').toLowerCase();
  const saServiceCode = service.supplierServiceCode || _SA_SERVICE_MAP[String(service.id || '').toLowerCase()] || 'ot';
  const saCountryId = service.supplierCountryId || _HERO_COUNTRY_MAP[upperCountry];

  const trySmsActivateProtocolOrder = async (proxyProvider, key, supplierLabel, isRubCurrency) => {
    if (!saCountryId) return null;
    const headers = await withFirebaseAuthHeaders({ 'Accept': 'text/plain,application/json' });
    const qp = new URLSearchParams({
      action: 'getNumber',
      service: saServiceCode,
      country: String(saCountryId),
    });
    if (isConfiguredKey(key)) {
      qp.set('api_key', key);
    }
    const r = await fetch(`/api/${proxyProvider}/stubs/handler_api.php?${qp.toString()}`, { headers });
    const txt = (await r.text()).trim();
    if (txt.startsWith('ACCESS_NUMBER:')) {
      const parts = txt.split(':');
      const ordId = parts[1] || `${proxyProvider}_${Date.now()}`;
      const rawPhone = (parts[2] || '').trim();
      if (rawPhone) {
        return {
          phoneNumber: rawPhone.startsWith('+') ? rawPhone : `+${rawPhone}`,
          supplierId: supplierLabel,
          supplierOrderId: ordId,
          supplierCost: Number(service?.wholesalePriceUsd || (isRubCurrency ? 0.50 : 0.40)),
        };
      }
    }
    let errCode = txt;
    try {
      const parsedErr = JSON.parse(txt);
      errCode = String(parsedErr?.title || parsedErr?.message || parsedErr?.error || txt);
    } catch (_) {}
    if (errCode === 'NO_NUMBERS' || errCode === 'NO_BALANCE' || errCode === 'BAD_KEY' || errCode === 'NO_ACTIVATION') {
      throw new Error(
        errCode === 'NO_NUMBERS'
          ? 'This verification route is temporarily out of stock for the selected country.'
          : 'Carrier route is temporarily unavailable. Please try another country.'
      );
    }
    if (!r.ok) {
      throw new Error('Verification route temporarily unavailable for this country.');
    }
    return null;
  };

  const tryHeroSmsOrder = () => trySmsActivateProtocolOrder('herosms', heroSmsKey, 'herosms', false);

  const tryFiveSimOrder = async () => {
    const fiveSimBaseHeaders = { 'Accept': 'application/json' };
    if (isConfiguredKey(fiveSimKey)) fiveSimBaseHeaders['Authorization'] = `Bearer ${fiveSimKey}`;
    const fiveSimHeaders = await withFirebaseAuthHeaders(fiveSimBaseHeaders);
    const chosenOp = String(service?.fiveSimOperator || '').trim() || 'any';
    const operatorsToTry = chosenOp !== 'any' ? [chosenOp, 'any'] : ['any'];

    for (const op of operatorsToTry) {
      const r5 = await fetch(
        `/api/5sim/user/buy/activation/${encodeURIComponent(fiveSimCountry)}/${encodeURIComponent(op)}/${encodeURIComponent(productSlug)}`,
        { headers: fiveSimHeaders }
      );
      if (!r5.ok) continue;
      const d5 = await r5.json().catch(() => ({}));
      const p5 = String(d5?.phone || '');
      if (p5) {
        return {
          phoneNumber: p5.startsWith('+') ? p5 : `+${p5}`,
          supplierId: '5sim',
          supplierOrderId: String(d5.id || `5s_${Date.now()}`),
          supplierCost: Number(Number(d5.price || service?.wholesalePriceUsd || 0.50).toFixed(2)),
        };
      }
    }
    return null;
  };

  let purchased = null;
  let primaryCarrierError = null;
  let lastCarrierError = null;
  const preferred = String(service?.supplierId || 'herosms').toLowerCase();
  const attemptMap = {
    herosms: tryHeroSmsOrder,
    '5sim': tryFiveSimOrder,
  };
  const attemptKeys = [
    preferred,
    ...Object.keys(attemptMap).filter((k) => k !== preferred),
  ].filter((k, idx, arr) => attemptMap[k] && arr.indexOf(k) === idx);

  for (const keyName of attemptKeys) {
    try {
      const res = await attemptMap[keyName]();
      if (res && res.phoneNumber) {
        purchased = res;
        break;
      }
    } catch (err) {
      if (keyName === preferred && !primaryCarrierError) {
        primaryCarrierError = err;
      }
      lastCarrierError = err;
    }
  }

  if (!purchased || !purchased.phoneNumber) {
    const reason = (primaryCarrierError || lastCarrierError)?.message || 'All verification suppliers are currently out of stock for this route.';
    if (paymentMethod === 'paystack') {
      throw await autoCreditPaystackFailureToWallet({
        userId,
        safeTxId,
        paystackReference,
        verifiedPayment,
        fallbackUsd: netPayableUsd,
        itemLabel: `${service.name} (${country.code}) OTP`,
        reason,
      });
    }
    throw new Error(reason);
  }

  const { phoneNumber, supplierId, supplierOrderId, supplierCost } = purchased;

  const now = new Date();
  const expiresAt = new Date(now.getTime() + 15 * 60 * 1000);

  const activationDoc = {
    userId,
    userEmail: userEmail || '',
    serviceId: service.id,
    serviceName: service.name,
    category: service.category || 'Messaging',
    countryCode: country.code,
    countryName: country.name,
    countryFlag: country.flag || '🌐',
    phoneNumber,
    supplierId,
    supplierOrderId,
    supplierCost,
    priceUsd: netPayableUsd,
    originalPriceUsd: grossPriceUsd,
    referralDiscountUsd: appliedDiscountUsd,
    status: 'waitingForSms',
    smsCode: null,
    fullSmsText: null,
    createdAt: serverTimestamp(),
    expiresAt: expiresAt.toISOString(),
    paymentMethod,
    paystackReference: paystackReference || null,
  };

  let docId = '';

  if (paymentMethod === 'paystack') {
    const ghsAmount = (verifiedPayment?.ghsPaid || Number(amountInGhs) || expectedGhs).toFixed(2);
    await runTransaction(db, async (transaction) => {
      const txRef = doc(db, 'transactions', safeTxId);
      const txSnap = await transaction.get(txRef);
      if (txSnap.exists()) {
        throw new Error('This Paystack payment reference has already been fulfilled.');
      }

      const actRef = doc(collection(db, 'sms_activations'));
      docId = actRef.id;
      transaction.set(actRef, { ...activationDoc, id: docId });

      transaction.set(txRef, {
        id: safeTxId,
        userId,
        type: 'numberRental',
        amount: netPayableUsd,
        description: appliedDiscountUsd > 0
          ? `SMS Verification: ${service.name} (${country.code} • Paystack GH₵ ${ghsAmount} • $${appliedDiscountUsd.toFixed(2)} Bonus)`
          : `SMS Verification: ${service.name} (${country.code} • Paystack GH₵ ${ghsAmount})`,
        status: 'completed',
        referenceId: paystackReference,
        createdAt: serverTimestamp(),
      });
    });
  } else {
    // Deduct net payable directly from wallet balance
    await runTransaction(db, async (transaction) => {
      const walletRef = doc(db, 'wallets', userId);
      const walletSnap = await transaction.get(walletRef);
      if (walletSnap.exists() && walletSnap.data()?.isFrozen === true) {
        throw new Error('Your wallet is currently frozen. Please contact support.');
      }
      const currentBalance = walletSnap.exists() ? Number(walletSnap.data().balance || 0) : 0;

      if (netPayableUsd > 0 && currentBalance < netPayableUsd) {
        throw new Error(`Insufficient wallet balance ($${currentBalance.toFixed(2)}). Please top up or pay via Paystack.`);
      }

      if (netPayableUsd > 0) {
        transaction.set(walletRef, {
          balance: Number((currentBalance - netPayableUsd).toFixed(2)),
          updatedAt: serverTimestamp(),
        }, { merge: true });
      }

      const txRef = doc(collection(db, 'transactions'));
      transaction.set(txRef, {
        userId,
        type: 'numberRental',
        amount: netPayableUsd,
        description: appliedDiscountUsd > 0
          ? `SMS Activation: ${service.name} (${country.code}) • $${appliedDiscountUsd.toFixed(2)} Referral Bonus applied`
          : `SMS Activation: ${service.name} (${country.code})`,
        status: 'completed',
        referenceId: service.id,
        createdAt: serverTimestamp(),
      });

      const actRef = doc(collection(db, 'sms_activations'));
      docId = actRef.id;
      transaction.set(actRef, { ...activationDoc, id: docId });
    });
  }

  if (appliedDiscountUsd > 0) {
    await consumeReferralBonusCredit(userId, appliedDiscountUsd);
  }
  await rewardReferrerOnPurchase({
    refereeUserId: userId,
    purchaseAmountUsd: netPayableUsd,
    originalOrderUsd: grossPriceUsd,
  });

  trackPurchase({
    transactionId: docId,
    value: netPayableUsd,
    itemId: service.id,
    itemName: `OTP: ${service.name} (${country.code})`,
    itemCategory: 'quick_otp',
    paymentMethod,
  });

  return { id: docId, ...activationDoc };
}

/**
 * Cancel and refund activation back to wallet.
 * Computes refund strictly from stored activation priceUsd inside Firestore transaction.
 */
export async function cancelSmsActivation({ activationId, userId, reason = 'Cancelled by user' }) {
  if (!activationId || !userId) return;

  const fiveSimConfig = getActiveProviderConfig('5sim');
  const heroSmsConfig = getActiveProviderConfig('herosms') || getActiveProviderConfig('sms_activate');
  const fiveSimKey = (fiveSimConfig?.apiKey || getViteEnv('VITE_FIVESIM_API_KEY') || '').trim();
  const heroSmsKey = (heroSmsConfig?.apiKey || getViteEnv('VITE_HEROSMS_API_KEY') || '').trim();
  let supplierOrderId = activationId;
  let supplierId = 'herosms';

  await runTransaction(db, async (transaction) => {
    const actRef = doc(db, 'sms_activations', activationId);
    const actSnap = await transaction.get(actRef);
    if (!actSnap.exists()) return;

    const actData = actSnap.data();
    if (actData.userId !== userId) {
      throw new Error('Unauthorized refund attempt.');
    }
    if (actData.status === 'refunded' || actData.status === 'completed') {
      return;
    }

    supplierOrderId = actData.supplierOrderId || activationId;
    supplierId = actData.supplierId || 'herosms';
    const refundAmount = Number(actData.priceUsd || 0);

    const walletRef = doc(db, 'wallets', userId);
    const walletSnap = await transaction.get(walletRef);
    if (walletSnap.exists() && walletSnap.data()?.isFrozen === true) {
      throw new Error('Wallet is frozen.');
    }
    const currentBalance = walletSnap.exists() ? Number(walletSnap.data().balance || 0) : 0;

    if (refundAmount > 0) {
      transaction.set(walletRef, {
        userId,
        balance: Number((currentBalance + refundAmount).toFixed(2)),
        updatedAt: serverTimestamp(),
      }, { merge: true });
    }

    transaction.update(actRef, {
      status: 'refunded',
      cancelReason: reason,
      refundedAt: serverTimestamp(),
    });

    const txRef = doc(collection(db, 'transactions'));
    transaction.set(txRef, {
      userId,
      type: 'refund',
      amount: refundAmount,
      description: `Refund: SMS Activation (${reason})`,
      status: 'completed',
      referenceId: activationId,
      createdAt: serverTimestamp(),
    });
  });

  try {
    if (supplierId === '5sim') {
      const baseHeaders = { 'Accept': 'application/json' };
      if (isConfiguredKey(fiveSimKey)) baseHeaders['Authorization'] = `Bearer ${fiveSimKey}`;
      const headers = await withFirebaseAuthHeaders(baseHeaders);
      fetch(`/api/5sim/user/cancel/${encodeURIComponent(supplierOrderId)}`, { headers }).catch(() => {});
    } else if (supplierId === 'herosms' || supplierId === 'sms_activate') {
      const headers = await withFirebaseAuthHeaders({ 'Accept': 'text/plain' });
      const qp = new URLSearchParams({ action: 'setStatus', status: '8', id: String(supplierOrderId) });
      if (isConfiguredKey(heroSmsKey)) qp.set('api_key', heroSmsKey);
      fetch(`/api/herosms/stubs/handler_api.php?${qp.toString()}`, { headers }).catch(() => {});
    }
  } catch (_) {}
}

/**
 * Check incoming SMS code on supplier (HeroSMS / 5SIM)
 */
export async function checkSmsCodeOnSupplier(supplierOrderId, supplierId = 'herosms') {
  const fiveSimConfig = getActiveProviderConfig('5sim');
  const heroSmsConfig = getActiveProviderConfig('herosms') || getActiveProviderConfig('sms_activate');
  const fiveSimKey = (fiveSimConfig?.apiKey || getViteEnv('VITE_FIVESIM_API_KEY') || '').trim();
  const heroSmsKey = (heroSmsConfig?.apiKey || getViteEnv('VITE_HEROSMS_API_KEY') || '').trim();

  if (supplierId === 'herosms' || supplierId === 'sms_activate') {
    try {
      const headers = await withFirebaseAuthHeaders({ 'Accept': 'text/plain' });
      const qp = new URLSearchParams({ action: 'getStatus', id: String(supplierOrderId) });
      if (isConfiguredKey(heroSmsKey)) qp.set('api_key', heroSmsKey);
      const res = await fetch(`/api/herosms/stubs/handler_api.php?${qp.toString()}`, { headers });
      if (res.ok) {
        const text = (await res.text()).trim();
        if (text.startsWith('STATUS_OK:')) {
          const code = text.slice(10).trim();
          if (code) {
            return {
              smsCode: code,
              fullSmsText: `Your verification code is: ${code}`,
            };
          }
        }
      }
    } catch (e) {
      console.warn(`[${supplierId}] checkSmsCode error:`, e);
    }
    return null;
  }

  if (supplierId === '5sim') {
    try {
      const baseHeaders = { 'Accept': 'application/json' };
      if (isConfiguredKey(fiveSimKey)) baseHeaders['Authorization'] = `Bearer ${fiveSimKey}`;
      const headers = await withFirebaseAuthHeaders(baseHeaders);
      const res = await fetch(`/api/5sim/user/check/${encodeURIComponent(supplierOrderId)}`, { headers });
      if (res.ok) {
        const json = await res.json();
        const smsArr = Array.isArray(json.sms) ? json.sms : [];
        if (smsArr.length > 0 && smsArr[0]?.code) {
          return {
            smsCode: String(smsArr[0].code),
            fullSmsText: String(smsArr[0].text || `Your verification code is: ${smsArr[0].code}`),
          };
        }
      }
    } catch (e) {
      console.warn('[5SIM] checkSmsCode error:', e);
    }
    return null;
  }

  return null;
}

async function buildTelnyxAuthHeaders(extra = {}) {
  const telnyxConfig = getActiveProviderConfig('telnyx');
  const telnyxKey = (telnyxConfig?.apiKey || getViteEnv('VITE_TELNYX_API_KEY') || '').trim();
  const baseHeaders = { ...extra };
  if (isConfiguredKey(telnyxKey)) {
    baseHeaders['Authorization'] = `Bearer ${telnyxKey}`;
  }
  const headers = await withFirebaseAuthHeaders(baseHeaders);
  if (!headers['Authorization'] && !headers['X-Firebase-Auth']) {
    throw new Error('Carrier session authentication is required.');
  }
  return headers;
}

/**
 * Releases a rented virtual number on Telnyx carrier & marks it cancelled in Firestore.
 */
export async function releaseRentedPhoneNumber({ userId, numberDoc }) {
  if (!userId || !numberDoc?.id) throw new Error('Invalid rented number selection.');
  let carrierReleased = false;
  try {
    const headers = await buildTelnyxAuthHeaders({ Accept: 'application/json' });
    let targetId = numberDoc.telnyxNumberId || '';
    if (!targetId && numberDoc.phoneNumber) {
      const lookupRes = await fetch(
        `/api/telnyx/phone_numbers?filter[phone_number]=${encodeURIComponent(numberDoc.phoneNumber)}`,
        { headers }
      );
      const lookupJson = await lookupRes.json().catch(() => ({}));
      const found = Array.isArray(lookupJson?.data) ? lookupJson.data[0] : null;
      if (!found) {
        carrierReleased = true; // Already released on carrier
      } else {
        targetId = found.id;
      }
    }
    if (targetId) {
      const delRes = await fetch(`/api/telnyx/phone_numbers/${encodeURIComponent(targetId)}`, {
        method: 'DELETE',
        headers,
      });
      if (delRes.ok) {
        carrierReleased = true;
      } else if (delRes.status === 404 && numberDoc.phoneNumber) {
        const fallbackRes = await fetch(
          `/api/telnyx/phone_numbers?filter[phone_number]=${encodeURIComponent(numberDoc.phoneNumber)}`,
          { headers }
        );
        const fallbackJson = await fallbackRes.json().catch(() => ({}));
        const fallbackList = Array.isArray(fallbackJson?.data) ? fallbackJson.data : [];
        if (fallbackList.length === 0) {
          carrierReleased = true;
        } else {
          carrierReleased = true;
          for (const item of fallbackList) {
            if (!item?.id) continue;
            const d2 = await fetch(`/api/telnyx/phone_numbers/${encodeURIComponent(item.id)}`, {
              method: 'DELETE',
              headers,
            });
            if (!d2.ok && d2.status !== 404) carrierReleased = false;
          }
        }
      }
    }
  } catch (e) {
    console.warn('[releaseRentedPhoneNumber] Carrier lookup/delete note:', e);
  }

  await updateDoc(doc(db, 'phone_numbers', numberDoc.id), {
    status: 'cancelled',
    autoRenew: false,
    carrierReleased,
    releasedAt: new Date().toISOString(),
    releaseReason: 'user_cancelled',
  });
  return { carrierReleased };
}

/**
 * Talk & Text Boost Packs (1-to-1 parity with lib/features/numbers/models/phone_number_model.dart TalkTextPack)
 */
export const TALK_TEXT_PACKS = [
  {
    id: 'pack_starter_boost',
    name: 'Starter Talk & Text Boost',
    subtitle: 'Save 19% vs PAYG • Great for US/CA/UK calls & texts',
    priceUsd: 1.99,
    voiceMinutes: 35,
    smsCount: 35,
    isRecommended: false,
  },
  {
    id: 'pack_power_boost',
    name: 'Power Talk & Text Pack',
    subtitle: 'Save 17% • Best value for frequent US/CA/UK calls & SMS',
    priceUsd: 4.99,
    voiceMinutes: 80,
    smsCount: 100,
    isRecommended: true,
  },
];

/**
 * Purchases a Talk & Text Boost Pack via Wallet or verified Paystack reference
 * and atomically increments users/{userId}.talkVoiceMinutes & talkSmsCount.
 */
export async function purchaseTalkTextPack({
  userId,
  pack,
  paymentMethod = 'wallet',
  paystackReference = null,
  amountInGhs = null,
}) {
  if (!userId) throw new Error('Authentication required to buy a Talk & Text Boost pack.');
  const canonicalPack = TALK_TEXT_PACKS.find((p) => p.id === pack?.id) || TALK_TEXT_PACKS[0];
  const priceUsd = Number(canonicalPack.priceUsd);
  const expectedGhs = convertUsdToGhs(priceUsd);

  let verifiedPayment = null;
  let safeTxId = null;
  if (paymentMethod === 'paystack') {
    if (!paystackReference) throw new Error('Missing Paystack payment reference.');
    verifiedPayment = await verifyPaystackTransactionStrict(paystackReference, expectedGhs);
    safeTxId = `tx_pstk_${String(paystackReference).replace(/[^a-zA-Z0-9_-]/g, '_')}`;
  } else {
    const walletPreSnap = await getDoc(doc(db, 'wallets', userId));
    if (walletPreSnap.exists() && walletPreSnap.data()?.isFrozen === true) {
      throw new Error('Your wallet is currently frozen. Please contact support.');
    }
    const preBalance = walletPreSnap.exists() ? Number(walletPreSnap.data().balance || 0) : 0;
    if (preBalance < priceUsd) {
      throw new Error(`Insufficient wallet balance ($${preBalance.toFixed(2)}). Please top up or pay via Paystack.`);
    }
  }

  await runTransaction(db, async (transaction) => {
    const userRef = doc(db, 'users', userId);
    const userSnap = await transaction.get(userRef);
    const curVoice = userSnap.exists() ? Number(userSnap.data()?.talkVoiceMinutes || 0) : 0;
    const curSms = userSnap.exists() ? Number(userSnap.data()?.talkSmsCount || 0) : 0;

    if (paymentMethod === 'paystack') {
      const txRef = doc(db, 'transactions', safeTxId);
      const txSnap = await transaction.get(txRef);
      if (txSnap.exists()) {
        throw new Error('This Paystack payment reference has already been fulfilled.');
      }
      const ghs = (verifiedPayment?.ghsPaid || Number(amountInGhs) || expectedGhs).toFixed(2);
      transaction.set(
        userRef,
        {
          talkVoiceMinutes: curVoice + canonicalPack.voiceMinutes,
          talkSmsCount: curSms + canonicalPack.smsCount,
          updatedAt: new Date().toISOString(),
        },
        { merge: true }
      );
      transaction.set(txRef, {
        id: safeTxId,
        userId,
        type: 'numberRenewal',
        amount: priceUsd,
        description: `${canonicalPack.name} (+${canonicalPack.voiceMinutes} mins, +${canonicalPack.smsCount} SMS • Paystack GH₵ ${ghs})`,
        status: 'completed',
        referenceId: paystackReference,
        createdAt: serverTimestamp(),
      });
    } else {
      const walletRef = doc(db, 'wallets', userId);
      const walletSnap = await transaction.get(walletRef);
      if (walletSnap.exists() && walletSnap.data()?.isFrozen === true) {
        throw new Error('Your wallet is currently frozen. Please contact support.');
      }
      const balance = walletSnap.exists() ? Number(walletSnap.data()?.balance || 0) : 0;
      if (balance < priceUsd) {
        throw new Error(`Insufficient wallet balance ($${balance.toFixed(2)}). Please top up or pay via Paystack.`);
      }
      transaction.set(
        walletRef,
        {
          balance: Number((balance - priceUsd).toFixed(2)),
          updatedAt: serverTimestamp(),
        },
        { merge: true }
      );
      transaction.set(
        userRef,
        {
          talkVoiceMinutes: curVoice + canonicalPack.voiceMinutes,
          talkSmsCount: curSms + canonicalPack.smsCount,
          updatedAt: new Date().toISOString(),
        },
        { merge: true }
      );
      const txRef = doc(collection(db, 'transactions'));
      transaction.set(txRef, {
        userId,
        type: 'numberRenewal',
        amount: priceUsd,
        description: `${canonicalPack.name} (+${canonicalPack.voiceMinutes} mins, +${canonicalPack.smsCount} SMS)`,
        status: 'completed',
        referenceId: canonicalPack.id,
        createdAt: serverTimestamp(),
      });
    }
  });

  try {
    await setDoc(doc(collection(db, 'notifications')), {
      userId,
      title: 'Talk & Text Boost Activated',
      body: `${canonicalPack.name} (+${canonicalPack.voiceMinutes} mins, +${canonicalPack.smsCount} SMS) added to your account.`,
      type: 'number',
      createdAt: serverTimestamp(),
      actionRoute: '/numbers',
    });
  } catch (_) {}

  trackPurchase({
    transactionId: paystackReference || canonicalPack.id,
    value: priceUsd,
    itemId: canonicalPack.id,
    itemName: canonicalPack.name,
    itemCategory: 'talk_text_pack',
    paymentMethod,
  });

  return canonicalPack;
}

