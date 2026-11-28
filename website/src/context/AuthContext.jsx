import React, { createContext, useContext, useState, useEffect } from 'react';
import { 
  onAuthStateChanged, 
  signInWithEmailAndPassword, 
  createUserWithEmailAndPassword, 
  signOut as fbSignOut,
  sendPasswordResetEmail
} from 'firebase/auth';
import { 
  doc, 
  getDoc, 
  setDoc, 
  onSnapshot, 
  serverTimestamp 
} from 'firebase/firestore';
import { auth, db } from '../firebase';

const AuthContext = createContext(null);

export const CURRENCIES = {
  USD: { code: 'USD', symbol: '$', rate: 1.0, flag: '🇺🇸', name: 'US Dollar' },
  GHS: { code: 'GHS', symbol: 'GH₵', rate: 15.5, flag: '🇬🇭', name: 'Ghana Cedi' },
  NGN: { code: 'NGN', symbol: '₦', rate: 1480.0, flag: '🇳🇬', name: 'Nigerian Naira' },
  GBP: { code: 'GBP', symbol: '£', rate: 0.79, flag: '🇬🇧', name: 'British Pound' },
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
  const [walletBalance, setWalletBalance] = useState(0.00);
  const [loading, setLoading] = useState(true);
  const [activeCurrency, setActiveCurrencyState] = useState(() => {
    try {
      const saved = localStorage.getItem('simsdey_currency');
      if (saved && CURRENCIES[saved]) return CURRENCIES[saved];
    } catch (_) {}
    return CURRENCIES.USD;
  });

  const setActiveCurrency = (currencyOrCode) => {
    let curr = currencyOrCode;
    if (typeof currencyOrCode === 'string') {
      curr = CURRENCIES[currencyOrCode.toUpperCase()] || CURRENCIES.USD;
    }
    setActiveCurrencyState(curr);
    try {
      localStorage.setItem('simsdey_currency', curr.code);
    } catch (_) {}
  };

  useEffect(() => {
    const unsubscribe = onAuthStateChanged(auth, async (user) => {
      setCurrentUser(user);
      if (user) {
        // Fetch or listen to user doc
        const userRef = doc(db, 'users', user.uid);
        const userSnap = await getDoc(userRef);
        if (userSnap.exists()) {
          setUserProfile(userSnap.data());
        } else {
          // Create user doc if not existing
          const initialData = {
            id: user.uid,
            email: user.email,
            fullName: user.displayName || user.email.split('@')[0],
            role: user.email.toLowerCase().includes('admin') ? 'admin' : 'customer',
            createdAt: serverTimestamp(),
            status: 'active',
          };
          await setDoc(userRef, initialData, { merge: true });
          setUserProfile(initialData);
        }

        // Real-time listener for wallet
        const walletRef = doc(db, 'wallets', user.uid);
        const unsubWallet = onSnapshot(walletRef, (snap) => {
          if (snap.exists()) {
            setWalletBalance(snap.data().balance || 0.00);
          } else {
            setDoc(walletRef, { userId: user.uid, balance: 15.00, currency: 'USD' }, { merge: true });
            setWalletBalance(15.00);
          }
        });

        setLoading(false);
        return () => unsubWallet();
      } else {
        setUserProfile(null);
        setWalletBalance(0.00);
        setLoading(false);
      }
    });

    return () => unsubscribe();
  }, []);

  const login = (email, password) => {
    return signInWithEmailAndPassword(auth, email, password);
  };

  const register = async (email, password, fullName, referralCode = '', country = 'US') => {
    const res = await createUserWithEmailAndPassword(auth, email, password);
    const userRef = doc(db, 'users', res.user.uid);
    const initialData = {
      id: res.user.uid,
      email: res.user.email,
      fullName: fullName.trim(),
      country: country || 'US',
      role: email.toLowerCase().includes('admin') ? 'admin' : 'customer',
      referralCode: referralCode.trim() || `SIMS${Math.random().toString(36).substring(2, 6).toUpperCase()}`,
      status: 'active',
      createdAt: serverTimestamp(),
    };
    await setDoc(userRef, initialData);

    // Initial welcome balance in wallet
    const walletRef = doc(db, 'wallets', res.user.uid);
    await setDoc(walletRef, {
      userId: res.user.uid,
      balance: 10.00, // $10 welcome balance
      currency: 'USD',
      updatedAt: serverTimestamp(),
    });

    setUserProfile(initialData);
    setWalletBalance(10.00);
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
    const converted = val * activeCurrency.rate;
    return `${activeCurrency.symbol}${converted.toLocaleString(undefined, { minimumFractionDigits: 2, maximumFractionDigits: 2, ...options })}`;
  };

  const isAdmin = userProfile?.role === 'admin' || userProfile?.isAdmin === true || currentUser?.email?.toLowerCase().includes('admin');

  return (
    <AuthContext.Provider
      value={{
        currentUser,
        userProfile,
        walletBalance,
        setWalletBalance,
        loading,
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
