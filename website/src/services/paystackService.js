/**
 * Dedicated Paystack Service for Simsdey Web
 * Mirrors lib/core/services/paystack_service.dart
 * Handles USD to GHS currency conversion, Paystack checkout initialization,
 * strict Paystack verification, and replay-proof Firestore wallet crediting.
 */
import {
  doc,
  getDoc,
  runTransaction,
  serverTimestamp,
  setDoc,
} from 'firebase/firestore';
import { auth, db } from '../firebase';
import { getActiveProviderConfig } from './providerConfigService';

async function buildPaystackHeaders(secretKey, extra = {}) {
  const headers = { ...extra };
  if (secretKey && !secretKey.includes('placeholder') && !secretKey.includes('sk_live_simsdey')) {
    headers['Authorization'] = `Bearer ${secretKey}`;
  }
  try {
    if (auth.currentUser) {
      const token = await auth.currentUser.getIdToken();
      if (token) headers['X-Firebase-Auth'] = token;
    }
  } catch (_) {}
  return headers;
}

export const USD_TO_GHS_RATE = 15.50;
export const LIVE_PAYSTACK_PUBLIC_KEY = 'pk_live_59118b1fc13409bf6caa27e12e5f8b64328243f7';

let liveUsdToGhsRate = (() => {
  try {
    const saved = Number(localStorage.getItem('simsdey_usd_to_ghs_rate'));
    if (saved > 0 && saved < 1000) return saved;
  } catch (_) {}
  return USD_TO_GHS_RATE;
})();

export function getUsdToGhsRate() {
  return liveUsdToGhsRate;
}

export function setUsdToGhsRate(rate) {
  const num = Number(rate);
  if (num > 0 && num < 1000) {
    liveUsdToGhsRate = Number(num.toFixed(2));
    try {
      localStorage.setItem('simsdey_usd_to_ghs_rate', String(liveUsdToGhsRate));
    } catch (_) {}
  }
  return liveUsdToGhsRate;
}

export function convertUsdToGhs(usd, rate = liveUsdToGhsRate) {
  return Number((Number(usd || 0) * Number(rate || liveUsdToGhsRate)).toFixed(2));
}

export function formatGhs(ghs) {
  return `GH₵ ${Number(ghs).toFixed(2)}`;
}

const PENDING_ORDER_STORAGE_PREFIX = 'simsdey_pending_order_';

export function savePendingPaystackOrder(reference, payload) {
  if (!reference || !payload) return;
  try {
    localStorage.setItem(
      `${PENDING_ORDER_STORAGE_PREFIX}${reference}`,
      JSON.stringify({ ...payload, savedAt: Date.now() })
    );
  } catch (_) {}
}

export function loadPendingPaystackOrder(reference) {
  if (!reference) return null;
  try {
    const raw = localStorage.getItem(`${PENDING_ORDER_STORAGE_PREFIX}${reference}`);
    if (!raw) return null;
    return JSON.parse(raw);
  } catch (_) {
    return null;
  }
}

export function clearPendingPaystackOrder(reference) {
  if (!reference) return;
  try {
    localStorage.removeItem(`${PENDING_ORDER_STORAGE_PREFIX}${reference}`);
  } catch (_) {}
}

function getPaystackSecretKey() {
  const paystackConfig = getActiveProviderConfig('paystack');
  const envKey = (typeof import.meta !== 'undefined' && import.meta.env?.VITE_PAYSTACK_SECRET_KEY) || '';
  return (paystackConfig?.apiSecret || envKey || '').trim();
}

/**
 * Initialize a Paystack transaction via the live Paystack API
 */
export async function initializePaystackCheckout({
  email,
  amountUsd,
  purpose = 'deposit',
  planName = 'Wallet Top-up',
  countryCode = 'GH',
  userId,
}) {
  const secretKey = getPaystackSecretKey();
  const headers = await buildPaystackHeaders(secretKey, { 'Content-Type': 'application/json' });
  if (!headers['Authorization'] && !headers['X-Firebase-Auth']) {
    throw new Error('Please sign in or configure Paystack in Admin -> Providers.');
  }

  const cleanUsd = Number(amountUsd);
  if (!Number.isFinite(cleanUsd) || cleanUsd <= 0) {
    throw new Error('Invalid payment amount.');
  }

  const amountGhs = convertUsdToGhs(cleanUsd);
  const amountInPesewas = Math.round(amountGhs * 100);
  const reference = `pstk_${Date.now()}_${Math.floor(1000 + Math.random() * 9000)}`;

  try {
    const res = await fetch('/api/paystack/transaction/initialize', {
      method: 'POST',
      headers,
      body: JSON.stringify({
        email,
        amount: amountInPesewas,
        currency: 'GHS',
        reference,
        channels: ['mobile_money', 'card'],
        callback_url: `${window.location.origin}/wallet?ref=${reference}`,
        metadata: {
          userId,
          purpose,
          planName,
          amountUsd: cleanUsd,
          amountGhs,
          countryCode,
        },
      }),
    });

    const data = await res.json();
    if (res.ok && data.status && data.data) {
      return {
        success: true,
        reference,
        authorizationUrl: data.data.authorization_url,
        accessCode: data.data.access_code,
        amountGhs,
        amountUsd: cleanUsd,
      };
    }

    throw new Error(data.message || 'Payment initialization rejected by Paystack.');
  } catch (err) {
    console.error('[Paystack] Initialize error:', err);
    throw err;
  }
}

/**
 * Strictly verify a Paystack transaction against /api/paystack/transaction/verify/:ref.
 * Fails closed on HTTP errors, non-success statuses, or underpaid amounts.
 */
export async function verifyPaystackTransactionStrict(reference, expectedMinGhs = 0) {
  const cleanRef = (reference || '').trim();
  if (!cleanRef) {
    throw new Error('Missing Paystack payment reference.');
  }

  const secretKey = getPaystackSecretKey();
  const headers = await buildPaystackHeaders(secretKey, { 'Accept': 'application/json' });
  if (!headers['Authorization'] && !headers['X-Firebase-Auth']) {
    throw new Error('Paystack verification requires an active session.');
  }

  const res = await fetch(`/api/paystack/transaction/verify/${encodeURIComponent(cleanRef)}`, {
    headers,
  });

  if (!res.ok) {
    throw new Error(`Paystack verification HTTP ${res.status}. Payment could not be confirmed.`);
  }

  const data = await res.json();
  const status = String(data?.data?.status || '').toLowerCase();
  if (!data?.status || status !== 'success') {
    throw new Error(data?.message || `Paystack payment status is "${status || 'unverified'}".`);
  }

  const ghsPaid = Number(((Number(data.data.amount || 0)) / 100).toFixed(2));
  if (ghsPaid <= 0) {
    throw new Error('Paystack returned a zero payment amount.');
  }

  const minGhs = Number(expectedMinGhs || 0);
  if (minGhs > 0 && ghsPaid < minGhs * 0.98) {
    throw new Error(`Payment amount mismatch: expected GH₵ ${minGhs.toFixed(2)}, paid GH₵ ${ghsPaid.toFixed(2)}.`);
  }

  return {
    verified: true,
    reference: cleanRef,
    ghsPaid,
    channel: data.data.channel || 'paystack',
    currency: data.data.currency || 'GHS',
  };
}

export async function ensureWalletInitialized(userId) {
  if (!userId) return;
  const walletRef = doc(db, 'wallets', userId);
  const snap = await getDoc(walletRef);
  if (!snap.exists()) {
    await setDoc(walletRef, {
      userId,
      balance: 0.0,
      currency: 'USD',
      isFrozen: false,
      createdAt: serverTimestamp(),
      updatedAt: serverTimestamp(),
    });
  }
}

/**
 * Verify Paystack transaction strictly and credit funds idempotently to Firestore wallet.
 * Uses deterministic transaction ID `tx_pstk_${reference}` to prevent replay double-credits.
 */
export async function verifyAndFulfillPaystackDeposit({ reference, userId }) {
  if (!reference || !userId) throw new Error('Missing reference or user ID.');

  const verification = await verifyPaystackTransactionStrict(reference);
  const verifiedAmountUsd = Number((verification.ghsPaid / getUsdToGhsRate()).toFixed(2));
  if (verifiedAmountUsd <= 0) {
    throw new Error('Verified payment amount is too small to credit.');
  }

  await ensureWalletInitialized(userId);
  const safeRefId = `tx_pstk_${String(reference).replace(/[^a-zA-Z0-9_-]/g, '_')}`;
  let updatedBalance = 0;

  await runTransaction(db, async (transaction) => {
    const txRef = doc(db, 'transactions', safeRefId);
    const existingTx = await transaction.get(txRef);
    if (existingTx.exists()) {
      throw new Error('This payment reference has already been credited.');
    }

    const walletRef = doc(db, 'wallets', userId);
    const walletSnap = await transaction.get(walletRef);
    if (walletSnap.exists() && walletSnap.data()?.isFrozen === true) {
      throw new Error('Your wallet is currently frozen. Please contact support.');
    }

    const current = walletSnap.exists() ? Number(walletSnap.data().balance || 0) : 0;
    updatedBalance = Number((current + verifiedAmountUsd).toFixed(2));

    transaction.set(walletRef, {
      userId,
      balance: updatedBalance,
      currency: 'USD',
      updatedAt: serverTimestamp(),
    }, { merge: true });

    transaction.set(txRef, {
      id: safeRefId,
      userId,
      type: 'deposit',
      amount: verifiedAmountUsd,
      description: `Paystack Deposit (GH₵ ${verification.ghsPaid.toFixed(2)} • Ref: ${reference.substring(0, 18)})`,
      status: 'completed',
      referenceId: reference,
      channel: verification.channel,
      createdAt: serverTimestamp(),
    });
  });

  return {
    success: true,
    updatedBalance,
    creditedUsd: verifiedAmountUsd,
    ghsPaid: verification.ghsPaid,
    reference,
  };
}
