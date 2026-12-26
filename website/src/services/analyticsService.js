import {
  getAnalytics,
  isSupported,
  logEvent,
  setAnalyticsCollectionEnabled,
  setUserId,
} from 'firebase/analytics';
import app, { firebaseMeasurementId } from '../firebase';
import { COOKIE_CONSENT_KEY, hasOptionalStorageConsent } from '../components/CookieConsentBanner';

let analyticsInstance = null;
let initPromise = null;
let pendingUserId = null;
let consentListenerRegistered = false;

/**
 * Returns true when a valid GA4 Measurement ID (G-...) is configured.
 */
export function isAnalyticsConfigured() {
  return (
    typeof firebaseMeasurementId === 'string' &&
    firebaseMeasurementId.startsWith('G-') &&
    !firebaseMeasurementId.includes('XXXX')
  );
}

/**
 * Lazily initializes Firebase Analytics only when:
 * 1. A GA4 Measurement ID is configured via VITE_FIREBASE_MEASUREMENT_ID
 * 2. The user has granted optional storage/analytics consent ("Accept All")
 * 3. The browser supports Firebase Analytics
 */
export async function ensureAnalyticsInitialized() {
  if (!isAnalyticsConfigured() || !hasOptionalStorageConsent()) {
    if (analyticsInstance) {
      try {
        setAnalyticsCollectionEnabled(analyticsInstance, false);
      } catch (_) {}
    }
    return null;
  }

  if (analyticsInstance) {
    try {
      setAnalyticsCollectionEnabled(analyticsInstance, true);
    } catch (_) {}
    return analyticsInstance;
  }

  if (!initPromise) {
    initPromise = (async () => {
      try {
        const supported = await isSupported();
        if (!supported) return null;
        const instance = getAnalytics(app);
        setAnalyticsCollectionEnabled(instance, true);
        if (pendingUserId) {
          setUserId(instance, pendingUserId);
        }
        analyticsInstance = instance;
        return instance;
      } catch (_) {
        return null;
      } finally {
        initPromise = null;
      }
    })();
  }

  return initPromise;
}

/**
 * Subscribes to CookieConsentBanner updates so Analytics activates or
 * deactivates immediately when the visitor changes their consent choice.
 */
export function initAnalyticsConsentListener() {
  if (consentListenerRegistered || typeof window === 'undefined') return;
  consentListenerRegistered = true;

  const syncFromConsent = async () => {
    if (hasOptionalStorageConsent()) {
      const instance = await ensureAnalyticsInitialized();
      if (instance) {
        trackPageView(
          `${window.location.pathname}${window.location.search}`,
          document.title
        );
      }
    } else if (analyticsInstance) {
      try {
        setAnalyticsCollectionEnabled(analyticsInstance, false);
      } catch (_) {}
    }
  };

  window.addEventListener('simsdey:consent-updated', syncFromConsent);
  window.addEventListener('storage', (e) => {
    if (e.key === COOKIE_CONSENT_KEY) {
      syncFromConsent();
    }
  });
}

export async function setAnalyticsUser(uid) {
  pendingUserId = uid || null;
  const instance = await ensureAnalyticsInitialized();
  if (!instance) return;
  try {
    setUserId(instance, pendingUserId);
  } catch (_) {}
}

export async function trackPageView(path, title) {
  const instance = await ensureAnalyticsInitialized();
  if (!instance) return;
  try {
    logEvent(instance, 'page_view', {
      page_path: path,
      page_title: title || (typeof document !== 'undefined' ? document.title : ''),
      page_location: typeof window !== 'undefined' ? window.location.href : undefined,
    });
  } catch (_) {}
}

export async function trackEvent(eventName, params = {}) {
  if (!eventName) return;
  const instance = await ensureAnalyticsInitialized();
  if (!instance) return;
  try {
    logEvent(instance, eventName, params);
  } catch (_) {}
}

export async function trackPurchase({
  transactionId,
  value,
  currency = 'USD',
  itemId,
  itemName,
  itemCategory,
  paymentMethod,
}) {
  const numericValue = Number(value);
  await trackEvent('purchase', {
    transaction_id: transactionId || undefined,
    value: Number.isFinite(numericValue) ? Number(numericValue.toFixed(2)) : 0,
    currency,
    payment_type: paymentMethod || 'wallet',
    items: [
      {
        item_id: itemId || itemName || 'simsdey_item',
        item_name: itemName || 'Simsdey Order',
        item_category: itemCategory || 'telecom',
        price: Number.isFinite(numericValue) ? Number(numericValue.toFixed(2)) : 0,
        quantity: 1,
      },
    ],
  });
}
