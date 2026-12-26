import React, { createContext, useContext, useState, useEffect } from 'react';
import {
  onAuthStateChanged,
  signInWithEmailAndPassword,
  createUserWithEmailAndPassword,
  sendPasswordResetEmail,
  signOut as fbSignOut
} from 'firebase/auth';
import {
  doc,
  setDoc,
  onSnapshot,
  serverTimestamp
} from 'firebase/firestore';
import { auth, db } from '../firebase';
import {
  WELCOME_BONUS_USD,
  generateReferralCode,
  ensureUserReferralProfile,
  redeemReferralCode,
} from '../services/referralService';
import { subscribeToUsdToGhsRate, subscribeToProviderConfigs, syncReadOnlyCatalogKeysToServerProxy } from '../services/providerConfigService';
import { getUsdToGhsRate } from '../services/paystackService';
import { clearEsimPlansCache } from '../services/telecomService';
import { hasOptionalStorageConsent } from '../components/CookieConsentBanner';
import { setAnalyticsUser, trackEvent } from '../services/analyticsService';

const AuthContext = createContext(null);

export const CURRENCIES = {
  USD: { code: 'USD', symbol: '$', rate: 1.0, flag: '🇺🇸', name: 'US Dollar' },
  GHS: { code: 'GHS', symbol: 'GH₵', rate: 15.5, flag: '🇬🇭', name: 'Ghana Cedi' },
  GBP: { code: 'GBP', symbol: '£', rate: 0.79, flag: '🇬🇧', name: 'British Pound' },
  NGN: { code: 'NGN', symbol: '₦', rate: 1680.0, flag: '🇳🇬', name: 'Nigerian Naira' },
  EUR: { code: 'EUR', symbol: '€', rate: 0.92, flag: '🇪🇺', name: 'Euro' },
  KES: { code: 'KES', symbol: 'KSh', rate: 130.0, flag: '🇰🇪', name: 'Kenyan Shilling' },
  ZAR: { code: 'ZAR', symbol: 'R', rate: 18.5, flag: '🇿🇦', name: 'South African Rand' },
  CAD: { code: 'CAD', symbol: 'CA$', rate: 1.36, flag: '🇨🇦', name: 'Canadian Dollar' },
  AUD: { code: 'AUD', symbol: 'A$', rate: 1.52, flag: '🇦🇺', name: 'Australian Dollar' },
  INR: { code: 'INR', symbol: '₹', rate: 83.5, flag: '🇮🇳', name: 'Indian Rupee' },
  AED: { code: 'AED', symbol: 'AED', rate: 3.67, flag: '🇦🇪', name: 'UAE Dirham' },
  PHP: { code: 'PHP', symbol: '₱', rate: 57.5, flag: '🇵🇭', name: 'Philippine Peso' },
  BRL: { code: 'BRL', symbol: 'R$', rate: 5.65, flag: '🇧🇷', name: 'Brazilian Real' },
  JPY: { code: 'JPY', symbol: '¥', rate: 155.0, flag: '🇯🇵', name: 'Japanese Yen' },
  CNY: { code: 'CNY', symbol: '¥', rate: 7.24, flag: '🇨🇳', name: 'Chinese Yuan' },
};

export function AuthProvider({ children }) {
  const [currentUser, setCurrentUser] = useState(null);
  const [userProfile, setUserProfile] = useState(null);
  const [tokenRole, setTokenRole] = useState('');
  const [walletBalance, setWalletBalance] = useState(0.00);
  const [loading, setLoading] = useState(true);
  const [usdToGhsRate, setUsdToGhsRateState] = useState(() => getUsdToGhsRate());
  const [providerConfigsVersion, setProviderConfigsVersion] = useState(0);
  const [activeCurrency, setActiveCurrencyState] = useState(() => {
    try {
      const saved = localStorage.getItem('simsdey_currency');
      if (saved && CURRENCIES[saved]) return CURRENCIES[saved];
    } catch (_) { }
    return CURRENCIES.USD;
  });

  const setActiveCurrency = (currencyOrCode) => {
    let curr = currencyOrCode;
    if (typeof currencyOrCode === 'string') {
      curr = CURRENCIES[currencyOrCode.toUpperCase()] || CURRENCIES.USD;
    }
    setActiveCurrencyState(curr);
    try {
      if (hasOptionalStorageConsent()) {
        localStorage.setItem('simsdey_currency', curr.code);
      }
    } catch (_) { }
  };

  useEffect(() => {
    const unsubFx = subscribeToUsdToGhsRate((newRate) => {
      if (newRate > 0) {
        CURRENCIES.GHS.rate = newRate;
        setUsdToGhsRateState(newRate);
        setActiveCurrencyState((prev) =>
          prev?.code === 'GHS' ? { ...prev, rate: newRate } : prev
        );
      }
    });
    return () => unsubFx();
  }, []);

  useEffect(() => {
    let unsubUserDoc = () => { };
    let unsubWallet = () => { };
    let unsubProviders = () => { };

    const unsubscribe = onAuthStateChanged(auth, async (user) => {
      unsubUserDoc();
      unsubWallet();
      unsubProviders();
      setCurrentUser(user);
      setAnalyticsUser(user?.uid || null);

      if (user) {
        setLoading(true);
        try {
          const tokenRes = await user.getIdTokenResult();
          setTokenRole(String(tokenRes?.claims?.role || ''));
        } catch (_) {
          setTokenRole('');
        }
        const userRef = doc(db, 'users', user.uid);

        // Wait for initial Firestore profile snapshot before releasing loading gate so role checks don't race
        unsubUserDoc = onSnapshot(
          userRef,
          async (userSnap) => {
            if (userSnap.exists()) {
              const data = userSnap.data();
              setUserProfile(data);
              if (!data.referralCode) {
                ensureUserReferralProfile(user.uid, data.fullName || user.displayName || 'Traveler');
              }
            } else {
              const fallbackName = user.displayName || user.email?.split('@')[0] || 'Traveler';
              const ownCode = generateReferralCode(user.uid, fallbackName);
              const initialData = {
                id: user.uid,
                userId: user.uid,
                email: user.email,
                fullName: fallbackName,
                role: 'user',
                referralCode: ownCode,
                referralBonusCredit: 0.0,
                referralRewarded: false,
                createdAt: serverTimestamp(),
                status: 'active',
                accountStatus: 'active',
              };
              try {
                await setDoc(userRef, initialData, { merge: true });
              } catch (_) {}
              setUserProfile(initialData);
              ensureUserReferralProfile(user.uid, fallbackName, ownCode);
            }
            setLoading(false);
          },
          (err) => {
            console.warn('[Auth] User profile listener error:', err);
            setLoading(false);
          }
        );

        // Real-time listener for wallet (production-safe $0.00 default balance)
        const walletRef = doc(db, 'wallets', user.uid);
        unsubWallet = onSnapshot(
          walletRef,
          (snap) => {
            if (snap.exists()) {
              setWalletBalance(snap.data().balance || 0.00);
            } else {
              setDoc(
                walletRef,
                { userId: user.uid, balance: 0.00, currency: 'USD', lastUpdatedAt: serverTimestamp() },
                { merge: true }
              ).catch(() => {});
              setWalletBalance(0.00);
            }
          },
          () => {}
        );
      } else {
        setUserProfile(null);
        setTokenRole('');
        setWalletBalance(0.00);
        setLoading(false);
      }
    });

    return () => {
      unsubUserDoc();
      unsubWallet();
      unsubProviders();
      unsubscribe();
    };
  }, []);

  const login = async (email, password) => {
    const res = await signInWithEmailAndPassword(auth, email, password);
    trackEvent('login', { method: 'email' });
    return res;
  };

  const register = async (email, password, fullName, friendReferralCode = '', country = 'US') => {
    const cleanEmail = (email || '').trim().toLowerCase();
    const cleanName = (fullName || '').trim();
    const res = await createUserWithEmailAndPassword(auth, cleanEmail, password);
    const uid = res.user.uid;
    const userRef = doc(db, 'users', uid);

    const ownCode = generateReferralCode(uid, cleanName);
    const initialData = {
      id: uid,
      userId: uid,
      email: cleanEmail,
      fullName: cleanName,
      country: country || 'US',
      role: 'user',
      referralCode: ownCode,
      referralBonusCredit: 0.0,
      referralRewarded: false,
      status: 'active',
      accountStatus: 'active',
      createdAt: serverTimestamp(),
    };
    await setDoc(userRef, initialData, { merge: true });

    // Provision user's own referral code in `referral_codes` & `referrals`
    await ensureUserReferralProfile(uid, cleanName, ownCode);

    // Redeem friend's invite code (entered in form or captured from ?ref= link)
    let pendingCode = (friendReferralCode || '').trim().toUpperCase();
    if (!pendingCode) {
      try {
        pendingCode = (
          sessionStorage.getItem('simsdey_pending_ref') ||
          localStorage.getItem('simsdey_pending_ref') ||
          ''
        ).trim().toUpperCase();
      } catch (_) { }
    }

    if (pendingCode) {
      const redeemed = await redeemReferralCode({
        code: pendingCode,
        refereeUserId: uid,
        refereeName: cleanName,
        refereeEmail: cleanEmail,
      });
      if (redeemed.success) {
        initialData.referredBy = redeemed.referrerUserId;
        initialData.referralCodeUsed = pendingCode;
        initialData.referralBonusCredit = redeemed.welcomeBonusUsd ?? WELCOME_BONUS_USD;
        try {
          sessionStorage.removeItem('simsdey_pending_ref');
          localStorage.removeItem('simsdey_pending_ref');
        } catch (_) { }
      }
    }

    // Production wallet initialization ($0.00 cash; referral discount sits on referralBonusCredit)
    const walletRef = doc(db, 'wallets', uid);
    await setDoc(
      walletRef,
      {
        userId: uid,
        balance: 0.00,
        currency: 'USD',
        updatedAt: serverTimestamp(),
      },
      { merge: true }
    );

    setUserProfile(initialData);
    setWalletBalance(0.00);
    trackEvent('sign_up', { method: 'email', country: country || 'US' });

    // Trigger admin-drafted Brevo welcome email (non-blocking, idempotent server-side)
    res.user
      .getIdToken()
      .then((idTok) =>
        fetch('/api/proxy.php?action=send_welcome_email', {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${idTok}`,
            'Content-Type': 'application/json',
          },
          body: '{}',
        })
      )
      .catch(() => {});

    return res;
  };

  const logout = () => {
    return fbSignOut(auth);
  };

  const resetPassword = (emailToReset) => {
    return sendPasswordResetEmail(auth, emailToReset);
  };

  const formatPrice = (usdAmount, options = {}) => {
    const val = typeof usdAmount === 'number' ? usdAmount : parseFloat(usdAmount) || 0;
    const effectiveRate = activeCurrency.code === 'GHS' ? usdToGhsRate : activeCurrency.rate;
    const converted = val * effectiveRate;
    return `${activeCurrency.symbol}${converted.toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2, ...options })}`;
  };

  const profileRole = String(userProfile?.role || '').toLowerCase().trim();
  const claimRole = String(tokenRole || '').toLowerCase().trim();
  const isAdmin =
    profileRole === 'admin' ||
    profileRole === 'superadmin' ||
    userProfile?.isAdmin === true ||
    claimRole === 'admin' ||
    claimRole === 'superadmin';

  // Sync provider configs & server catalog keys strictly for verified admin sessions
  useEffect(() => {
    if (!currentUser || !isAdmin) return undefined;
    const unsub = subscribeToProviderConfigs(async () => {
      clearEsimPlansCache();
      try {
        const token = await currentUser.getIdToken();
        await syncReadOnlyCatalogKeysToServerProxy(token);
      } catch (_) {}
      setProviderConfigsVersion((v) => v + 1);
    });
    return () => unsub();
  }, [currentUser, isAdmin]);

  return (
    <AuthContext.Provider
      value={{
        currentUser,
        userProfile,
        walletBalance,
        setWalletBalance,
        loading,
        usdToGhsRate,
        providerConfigsVersion,
        activeCurrency,
        setActiveCurrency,
        formatPrice,
        login,
        register,
        logout,
        resetPassword,
        isAdmin,
      }}
    >
      {!loading && children}
    </AuthContext.Provider>
  );
}

export function useAuth() {
  return useContext(AuthContext);
}
