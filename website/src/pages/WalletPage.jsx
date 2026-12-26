import React, { useState, useEffect } from 'react';
import { Link } from 'react-router-dom';
import {
  Wallet,
  ArrowDownLeft,
  ArrowUpRight,
  CreditCard,
  ShieldCheck,
  Clock,
  Plus,
  X,
  Check,
  AlertCircle,
  Building,
  Smartphone,
  Delete,
  Lock,
  Zap,
  RefreshCw,
  ChevronRight
} from 'lucide-react';
import confetti from 'canvas-confetti';
import { collection, query, where, onSnapshot, doc, updateDoc, serverTimestamp, runTransaction } from 'firebase/firestore';
import { db } from '../firebase';
import { useAuth } from '../context/AuthContext';
import AuthModal from '../components/AuthModal';
import {
  initializePaystackCheckout,
  verifyAndFulfillPaystackDeposit,
  convertUsdToGhs,
  formatGhs,
  loadPendingPaystackOrder,
  clearPendingPaystackOrder
} from '../services/paystackService';
import {
  purchaseEsimWithPaystackOrder,
  orderSmsActivation,
  rentPhoneNumber,
  purchaseTalkTextPack
} from '../services/telecomService';
import { subscribeToPhoneWithdrawalCountries, subscribeToWithdrawalFeePercentage } from '../services/providerConfigService';
import useIsMobileViewport from '../hooks/useIsMobileViewport';
import MobileAppBar from '../components/mobile/MobileAppBar';
import CurrencySelectorModal from '../components/CurrencySelectorModal';

export default function WalletPage() {
  const isMobile = useIsMobileViewport();
  const { currentUser, userProfile, walletBalance, setWalletBalance, activeCurrency, formatPrice, usdToGhsRate } = useAuth();
  const [currencyOpen, setCurrencyOpen] = useState(false);

  // Auto-open Add Money or Withdraw modal when navigated via MobileHomeScreen (?action=deposit|withdraw)
  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    const action = params.get('action');
    if (action === 'deposit' && currentUser) {
      setDepositModalOpen(true);
      window.history.replaceState({}, document.title, window.location.pathname);
    } else if (action === 'withdraw' && currentUser) {
      setTypedAmount('0');
      setKeypadError('');
      setKeypadModalOpen(true);
      window.history.replaceState({}, document.title, window.location.pathname);
    }
  }, [currentUser]);

  // Modals & States
  const [depositModalOpen, setDepositModalOpen] = useState(false);
  const [keypadModalOpen, setKeypadModalOpen] = useState(false);
  const [reviewModalOpen, setReviewModalOpen] = useState(false);
  const [addPaymentMethodOpen, setAddPaymentMethodOpen] = useState(false);
  const [authModalOpen, setAuthModalOpen] = useState(false);
  const [withdrawalFeeRate, setWithdrawalFeeRate] = useState(1.5);

  // Deposit Form
  const [depositAmount, setDepositAmount] = useState('25');
  const [isDepositing, setIsDepositing] = useState(false);
  const [depositError, setDepositError] = useState('');

  // Keypad & Withdrawal State
  const [typedAmount, setTypedAmount] = useState('0');
  const [keypadError, setKeypadError] = useState('');
  const [phoneWithdrawalCountries, setPhoneWithdrawalCountries] = useState(['GH']);
  const [userCountry, setUserCountry] = useState('GH'); // User's country or detected location
  const [paymentMethods, setPaymentMethods] = useState([]);
  const [selectedMethod, setSelectedMethod] = useState(null);

  // New Payment Method Form
  const [methodType, setMethodType] = useState('mobile_money'); // 'mobile_money' or 'bank'
  const [phoneNetwork, setPhoneNetwork] = useState('MTN');
  const [phoneNumber, setPhoneNumber] = useState('');
  const [bankName, setBankName] = useState('');
  const [bankAccountName, setBankAccountName] = useState('');
  const [bankAccountNumber, setBankAccountNumber] = useState('');

  // Transactions
  const [transactions, setTransactions] = useState([]);
  const [isProcessingWithdrawal, setIsProcessingWithdrawal] = useState(false);
  const [isVerifyingDeposit, setIsVerifyingDeposit] = useState(false);
  const [depositBanner, setDepositBanner] = useState(null);

  // Check URL params for returned Paystack reference (supports both wallet deposits and direct product checkout redirects)
  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    const ref = params.get('ref');
    if (ref && currentUser) {
      setIsVerifyingDeposit(true);
      setDepositBanner(null);

      const pendingOrder = loadPendingPaystackOrder(ref);
      const fulfillRedirectOrder = async () => {
        if (pendingOrder && pendingOrder.userId === currentUser.uid) {
          if (pendingOrder.kind === 'esim') {
            await purchaseEsimWithPaystackOrder({
              ...pendingOrder,
              paystackReference: ref,
              channel: 'paystack_redirect',
            });
            clearPendingPaystackOrder(ref);
            return `eSIM provisioned for ${pendingOrder.plan?.name || 'your plan'}! Open eSIMs -> My eSIMs to install your QR code.`;
          }
          if (pendingOrder.kind === 'sms') {
            const order = await orderSmsActivation({
              ...pendingOrder,
              paymentMethod: 'paystack',
              paystackReference: ref,
            });
            clearPendingPaystackOrder(ref);
            return `Verification number ${order.phoneNumber} assigned! Open Verify -> Active Numbers to view incoming SMS codes.`;
          }
          if (pendingOrder.kind === 'number') {
            const order = await rentPhoneNumber({
              ...pendingOrder,
              paymentMethod: 'paystack',
              paystackReference: ref,
            });
            clearPendingPaystackOrder(ref);
            return `Virtual line ${order.phoneNumber} activated! Open Numbers -> My Rented Numbers to manage SMS.`;
          }
          if (pendingOrder.kind === 'talk_pack') {
            const activated = await purchaseTalkTextPack({
              ...pendingOrder,
              paymentMethod: 'paystack',
              paystackReference: ref,
            });
            clearPendingPaystackOrder(ref);
            return `${activated.name} activated! +${activated.voiceMinutes} call mins & +${activated.smsCount} SMS added to your Simsdey account.`;
          }
        }
        const res = await verifyAndFulfillPaystackDeposit({ reference: ref, userId: currentUser.uid });
        return `Deposit confirmed! +$${Number(res.creditedUsd || 0).toFixed(2)} USD added to your wallet.`;
      };

      fulfillRedirectOrder()
        .then((text) => {
          setDepositBanner({ type: 'success', text });
          confetti({ particleCount: 70, spread: 60, colors: ['#84cc16', '#a3e635'] });
        })
        .catch((e) => {
          if (e?.autoRefundedToWallet || String(e?.message || '').includes('already been fulfilled')) {
            clearPendingPaystackOrder(ref);
          }
          setDepositBanner({
            type: 'error',
            text: e.message || 'Could not verify Paystack payment.',
          });
        })
        .finally(() => {
          setIsVerifyingDeposit(false);
          window.history.replaceState({}, document.title, window.location.pathname);
        });
    }
  }, [currentUser]);

  // Subscribe to phone payout countries & transactions
  // Subscribe to phone payout countries, fee percentage & transactions
  useEffect(() => {
    const unsubCountries = subscribeToPhoneWithdrawalCountries((countries) => {
      setPhoneWithdrawalCountries(countries);
    });

    if (!currentUser) return () => unsubCountries();
    const unsubFee = subscribeToWithdrawalFeePercentage((fee) => {
      if (fee !== undefined) setWithdrawalFeeRate(fee);
    });

    if (!currentUser) return () => {
      unsubCountries();
      unsubFee();
    };

    const q = query(
      collection(db, 'transactions'),
      where('userId', '==', currentUser.uid)
    );

    const unsubTx = onSnapshot(q, (snap) => {
      const list = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      list.sort((a, b) => {
        const timeA = a.createdAt?.toMillis ? a.createdAt.toMillis() : Date.now();
        const timeB = b.createdAt?.toMillis ? b.createdAt.toMillis() : Date.now();
        return timeB - timeA;
      });
      setTransactions(list);
    });

    // Saved withdrawal methods (aligned with Flutter & firestore.rules: users/{uid}/withdrawal_methods)
    const qMethods = query(
      collection(db, 'users', currentUser.uid, 'withdrawal_methods')
    );
    const unsubMethods = onSnapshot(qMethods, (snap) => {
      const mList = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      setPaymentMethods(mList);
      if (mList.length > 0 && !selectedMethod) {
        setSelectedMethod(mList[0]);
      }
    });

    return () => {
      unsubCountries();
      unsubFee();
      unsubTx();
      unsubMethods();
    };
  }, [currentUser]);

  // Determine if user is in a country that accepts Mobile Money
  const isMoMoAllowed = phoneWithdrawalCountries.map((c) => c.toUpperCase()).includes(userCountry.toUpperCase());

  // Keypad Handlers
  const handleDigit = (digit) => {
    setKeypadError('');
    if (typedAmount === '0') {
      setTypedAmount(digit);
    } else {
      if (typedAmount.includes('.')) {
        const parts = typedAmount.split('.');
        if (parts[1]?.length >= 2) return;
      } else if (typedAmount.length >= 7) {
        return;
      }
      setTypedAmount(typedAmount + digit);
    }
  };

  const handleDecimal = () => {
    setKeypadError('');
    if (!typedAmount.includes('.')) {
      setTypedAmount(typedAmount === '' ? '0.' : `${typedAmount}.`);
    }
  };

  const handleDelete = () => {
    setKeypadError('');
    if (typedAmount.length <= 1) {
      setTypedAmount('0');
    } else {
      setTypedAmount(typedAmount.slice(0, -1));
    }
  };

  const handleOpenWithdraw = () => {
    if (!currentUser) {
      setAuthModalOpen(true);
      return;
    }
    setTypedAmount('0');
    setKeypadError('');

    // If user has no saved payout method, open method modal directly
    if (paymentMethods.length === 0) {
      setMethodType(isMoMoAllowed ? 'mobile_money' : 'bank');
      setAddPaymentMethodOpen(true);
      return;
    }

    setKeypadModalOpen(true);
  };

  const handleProceedToReview = () => {
    const val = parseFloat(typedAmount);
    if (!val || val < 5.0) {
      setKeypadError('Minimum withdrawal amount is $5.00 USD.');
      return;
    }
    if (val > walletBalance) {
      setKeypadError(`Insufficient balance. Maximum withdrawable: $${walletBalance.toFixed(2)}.`);
      return;
    }

    setKeypadModalOpen(false);
    setReviewModalOpen(true);
  };

  const handleSavePaymentMethod = async () => {
    if (!currentUser) return;

    if (methodType === 'mobile_money') {
      if (!phoneNumber.trim()) return alert('Please enter your Mobile Money phone number.');
    } else {
      if (!bankName.trim() || !bankAccountNumber.trim() || !bankAccountName.trim()) {
        return alert('Please fill in bank name, account number, and account holder name.');
      }
    }

    const newMethod = {
      userId: currentUser.uid,
      type: methodType,
      country: userCountry,
      network: methodType === 'mobile_money' ? phoneNetwork : null,
      phoneNumber: methodType === 'mobile_money' ? phoneNumber.trim() : null,
      bankName: methodType === 'bank' ? bankName.trim() : null,
      accountNumber: methodType === 'bank' ? bankAccountNumber.trim() : null,
      accountName: methodType === 'bank' ? bankAccountName.trim() : null,
      createdAt: serverTimestamp(),
    };

    try {
      const docRef = doc(collection(db, 'users', currentUser.uid, 'withdrawal_methods'));
      await runTransaction(db, async (tx) => {
        tx.set(docRef, { ...newMethod, id: docRef.id });
      });
      setSelectedMethod({ ...newMethod, id: docRef.id });
      setAddPaymentMethodOpen(false);
      setKeypadModalOpen(true);
    } catch (e) {
      alert(`Failed to save payment method: ${e.message}`);
    }
  };

  const handleConfirmWithdrawal = async () => {
    const amountNum = parseFloat(typedAmount);
    if (!amountNum || amountNum < 5.0) return;

    const status = String(userProfile?.accountStatus || userProfile?.status || 'active').toLowerCase();
    if (status === 'suspended' || status === 'banned') {
      alert('Your account is currently restricted. Please contact support.');
      return;
    }

    setIsProcessingWithdrawal(true);
    const fee = Number((amountNum * (withdrawalFeeRate / 100)).toFixed(2));
    const netPayout = Number((amountNum - fee).toFixed(2));

    try {
      await runTransaction(db, async (transaction) => {
        const walletRef = doc(db, 'wallets', currentUser.uid);
        const walletSnap = await transaction.get(walletRef);
        if (walletSnap.exists() && walletSnap.data()?.isFrozen === true) {
          throw new Error('Your wallet is currently frozen. Please contact support.');
        }
        const currentBal = walletSnap.exists() ? Number(walletSnap.data().balance || 0) : 0;

        if (currentBal < amountNum) {
          throw new Error('Insufficient wallet balance.');
        }

        const newBal = Number((currentBal - amountNum).toFixed(2));
        transaction.update(walletRef, {
          balance: newBal,
          updatedAt: serverTimestamp(),
        });

        const txRef = doc(collection(db, 'transactions'));
        const desc = selectedMethod?.type === 'mobile_money'
          ? `Withdrawal to ${selectedMethod.network} MoMo (${selectedMethod.phoneNumber}) • Net: $${netPayout.toFixed(2)} (Fee: $${fee.toFixed(2)})`
          : `Withdrawal to Bank ${selectedMethod?.bankName} (${selectedMethod?.accountNumber}) • Net: $${netPayout.toFixed(2)} (Fee: $${fee.toFixed(2)})`;

        transaction.set(txRef, {
          userId: currentUser.uid,
          type: 'withdrawal',
          amount: amountNum,
          description: desc,
          status: 'pending',
          fee,
          netPayout,
          destination: selectedMethod || null,
          createdAt: serverTimestamp(),
        });
      });

      setReviewModalOpen(false);
      setTypedAmount('0');
      alert(`Withdrawal request of $${amountNum.toFixed(2)} submitted! Net payout of $${netPayout.toFixed(2)} is queued for processing.`);
    } catch (e) {
      alert(`Withdrawal failed: ${e.message}`);
    } finally {
      setIsProcessingWithdrawal(false);
    }
  };

  const handleStartPaystackDeposit = async () => {
    const amt = parseFloat(depositAmount);
    if (!amt || amt < 5.0) {
      setDepositError('Minimum deposit amount is $5.00 USD.');
      return;
    }

    setIsDepositing(true);
    setDepositError('');

    try {
      const checkout = await initializePaystackCheckout({
        email: currentUser.email,
        amountUsd: amt,
        purpose: 'deposit',
        planName: 'Wallet Top-Up',
        countryCode: userCountry,
        userId: currentUser.uid,
      });

      if (checkout.authorizationUrl) {
        window.location.href = checkout.authorizationUrl;
      }
    } catch (err) {
      setDepositError(err.message || 'Payment initialization failed.');
      setIsDepositing(false);
    }
  };

  if (!currentUser) {
    return (
      <div className={isMobile ? 'min-h-screen bg-[#090D16]' : ''}>
        {isMobile && <MobileAppBar title="Wallet & Billing" fallbackTo="/" />}
        <div className="max-w-xl mx-auto px-4 py-24 text-center">
          <div className="w-16 h-16 rounded-3xl bg-brand-500/10 text-brand-400 flex items-center justify-center mx-auto mb-4 border border-brand-500/30">
            <Wallet className="w-8 h-8" />
          </div>
          <h2 className="font-display font-extrabold text-2xl text-white">Sign In to View Wallet</h2>
          <p className="text-slate-400 text-sm mt-1 mb-6">
            Access your funds, top up with card or mobile money, and review your global transactions.
          </p>
          <button
            onClick={() => setAuthModalOpen(true)}
            className="px-6 py-3 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all shadow-lg shadow-brand-500/20"
          >
            Sign In / Create Account
          </button>
          <AuthModal isOpen={authModalOpen} onClose={() => setAuthModalOpen(false)} />
        </div>
      </div>
    );
  }

  const withdrawalVal = parseFloat(typedAmount) || 0;
  const withdrawalFee = Number((withdrawalVal * (withdrawalFeeRate / 100)).toFixed(2));
  const withdrawalTotal = Number((withdrawalVal - withdrawalFee).toFixed(2));

  return (
    <div className={isMobile ? 'min-h-screen bg-[#090D16] text-slate-100' : ''}>
      {isMobile && (
        <MobileAppBar
          title="Wallet & Billing"
          fallbackTo="/"
          actions={
            <button
              type="button"
              onClick={() => setDepositModalOpen(true)}
              aria-label="Add Money"
              className="p-2 rounded-xl text-brand-400 hover:bg-white/10 transition-colors"
            >
              <Plus className="w-5 h-5" />
            </button>
          }
        />
      )}
    <div className={isMobile ? 'px-4 py-4 max-w-lg mx-auto' : 'max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-10'}>

      {/* Paystack Return Verification Feedback */}
      {(isVerifyingDeposit || depositBanner) && (
        <div className={`mb-6 p-4 rounded-2xl border flex items-center justify-between gap-3 text-xs font-semibold ${isVerifyingDeposit
          ? 'bg-brand-500/10 border-brand-500/30 text-brand-400'
          : depositBanner?.type === 'success'
            ? 'bg-emerald-500/10 border-emerald-500/30 text-emerald-400'
            : 'bg-red-500/10 border-red-500/30 text-red-400'
          }`}>
          <span>
            {isVerifyingDeposit ? 'Verifying Paystack payment...' : depositBanner?.text}
          </span>
          {!isVerifyingDeposit && (
            <button onClick={() => setDepositBanner(null)} className="text-current hover:opacity-75">
              <X className="w-4 h-4" />
            </button>
          )}
        </div>
      )}

      {/* Wallet Balance Hero Card (matching Mobile App lib/features/home/screens/home_screen.dart) */}
      <div className="w-full rounded-[24px] bg-gradient-to-br from-[#090D16] to-[#1E293B] border border-white/10 mb-10 shadow-2xl relative overflow-hidden">
        {/* Decorative primary color circles design */}
        <div className="absolute -top-11 -right-11 w-44 h-44 rounded-full bg-[#84cc16]/[0.09] pointer-events-none" />
        <div className="absolute -top-4 right-9 w-24 h-24 rounded-full bg-[#84cc16]/[0.14] pointer-events-none" />
        <div className="absolute top-6 -right-4 w-28 h-28 rounded-full border border-[#84cc16]/25 pointer-events-none" />
        <div className="absolute -bottom-9 right-16 w-20 h-20 rounded-full bg-[#84cc16]/[0.08] pointer-events-none" />
        <div className="absolute top-10 right-28 w-3 h-3 rounded-full bg-[#84cc16]/40 pointer-events-none" />

        {/* Foreground Content */}
        <div className="relative z-10 p-7 sm:p-9 flex flex-col sm:flex-row sm:items-center justify-between gap-6">
          <div>
            <div className="flex items-center gap-2.5 mb-3.5">
              <div className="p-2 rounded-xl bg-[#84cc16]/15 text-[#84cc16] flex items-center justify-center">
                <Wallet className="w-4 h-4" />
              </div>
              <span className="text-white/70 text-xs font-medium tracking-wide">
                Available Balance
              </span>
              <button
                type="button"
                onClick={() => setCurrencyOpen(true)}
                className="px-2.5 py-0.5 rounded-full text-[10px] font-bold bg-brand-500/20 text-brand-400 border border-brand-500/30 flex items-center gap-1"
              >
                <span>{activeCurrency.flag}</span>
                <span>{activeCurrency.code}</span>
              </button>
            </div>

            <div className="font-display font-extrabold text-4xl sm:text-6xl text-white tracking-tight">
              {formatPrice(walletBalance)}
            </div>

            <div className="flex flex-wrap items-center gap-3 mt-3 text-xs text-slate-400">
              <span>Account: <strong className="text-slate-300 font-medium">{currentUser.email}</strong></span>
              <span className="text-slate-600">•</span>
              <span className="text-emerald-400 font-semibold flex items-center gap-1">
                <span className="w-1.5 h-1.5 rounded-full bg-emerald-400 animate-pulse" />
                Multi-Currency Wallet
              </span>
            </div>
          </div>

          <div className="flex flex-wrap items-center gap-3 sm:self-center">
            {/* Add Money */}
            <button
              onClick={() => setDepositModalOpen(true)}
              className="px-6 py-3 rounded-xl bg-[#84cc16] hover:bg-[#a3e635] text-[#090D16] font-extrabold text-xs transition-all flex items-center gap-2 shadow-lg shadow-[#84cc16]/20 active:scale-95 cursor-pointer"
            >
              <Plus className="w-4 h-4 text-[#090D16] stroke-[3]" />
              <span>Add Money</span>
            </button>

            {/* Withdraw */}
            <button
              onClick={handleOpenWithdraw}
              className="px-6 py-3 rounded-xl bg-transparent border border-white/20 hover:border-white/40 text-white font-bold text-xs transition-all flex items-center gap-2 hover:bg-white/5 active:scale-95 cursor-pointer"
            >
              <ArrowUpRight className="w-4 h-4 text-white" />
              <span>Withdraw</span>
            </button>
          </div>
        </div>
      </div>

      {/* Transaction History Section */}
                <div className="space-y-4">
                  <div className="flex items-center justify-between">
                    <h2 className="text-xl font-bold text-white flex items-center gap-2">
                      <Clock className="w-5 h-5 text-brand-400" />
                      Transaction History
                    </h2>
                    <span className="text-xs text-slate-400 font-semibold">
                      {transactions.length} Records
                    </span>
                  </div>

                  {transactions.length === 0 ? (
                    <div className="p-12 text-center rounded-2xl bg-obsidian-card border border-obsidian-border">
                      <Clock className="w-10 h-10 text-slate-400 mx-auto mb-3" aria-hidden="true" />
                      <p className="text-sm font-bold text-white">No transactions recorded yet</p>
                      <p className="text-xs text-slate-400 mt-1">
                        Top up your balance or make an eSIM purchase to see live audit records.
                      </p>
                    </div>
                  ) : (
                    <div className="bg-obsidian-card border border-obsidian-border rounded-2xl overflow-hidden divide-y divide-obsidian-border">
                      {transactions.map((tx) => {
                        const isCredit = tx.type === 'deposit' || tx.type === 'refund';
                        return (
                          <div key={tx.id} className="p-4 sm:p-5 flex items-center justify-between hover:bg-obsidian-surface/50 transition-colors">
                            <div className="flex items-center gap-3.5">
                              <div
                                className={`w-10 h-10 rounded-xl flex items-center justify-center ${isCredit
                                  ? 'bg-emerald-500/10 text-emerald-400 border border-emerald-500/20'
                                  : 'bg-red-500/10 text-red-400 border border-red-500/20'
                                  }`}
                              >
                                {isCredit ? <ArrowDownLeft className="w-5 h-5" /> : <ArrowUpRight className="w-5 h-5" />}
                              </div>
                              <div>
                                <div className="font-bold text-sm text-white">{tx.description}</div>
                                <div className="text-[11px] text-slate-400 mt-0.5 font-mono">
                                  {tx.type} • ID: {tx.id?.substring(0, 10)}
                                </div>
                              </div>
                            </div>

                            <div className="text-right">
                              <span className={`font-display font-extrabold text-base ${isCredit ? 'text-emerald-400' : 'text-white'}`}>
                                {isCredit ? '+' : '-'}${Math.abs(tx.amount || 0).toFixed(2)}
                              </span>
                              <span className="block text-[10px] text-slate-400 uppercase font-bold">
                                {tx.status || 'completed'}
                              </span>
                            </div>
                          </div>
                        );
                      })}
                    </div>
                  )}
                </div>

                {/* 1. DEPOSIT MODAL (LIVE PAYSTACK CHECKOUT) */}
                {depositModalOpen && (
                  <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-sm animate-fade-in">
                    <div className="w-full max-w-md bg-obsidian-card border border-obsidian-border rounded-3xl p-6 sm:p-8 shadow-2xl relative">
                      <button
                        type="button"
                        onClick={() => setDepositModalOpen(false)}
                        aria-label="Close deposit modal"
                        className="absolute top-5 right-5 text-slate-300 hover:text-white"
                      >
                        <X className="w-6 h-6" />
                      </button>

                      {/* GHS Conversion Preview */}
                      <div className="p-3.5 rounded-xl bg-obsidian-surface border border-obsidian-border space-y-1.5 text-xs">
                        <div className="flex justify-between">
                          <span className="text-slate-400">Payment Method:</span>
                          <span className="font-bold text-white">Card / Mobile Money</span>
                        </div>
                        <div className="flex justify-between">
                          <span className="text-slate-400">Ghana Cedis Equivalent:</span>
                          <span className="font-bold text-brand-400">
                            {formatGhs(convertUsdToGhs(parseFloat(depositAmount) || 0))}
                          </span>
                        </div>
                        <div className="text-[10px] text-slate-400">
                          Exchange rate: 1 USD = {Number(usdToGhsRate || 15.50).toFixed(2)} GH₵ (Local Mobile Money: MTN, Telecel, AT)
                        </div>
                      </div>

                      <div className="mt-6 space-y-4">
                        {/* Presets */}
                        <div className="grid grid-cols-4 gap-2">
                          {['10', '25', '50', '100'].map((amt) => (
                            <button
                              key={amt}
                              onClick={() => setDepositAmount(amt)}
                              className={`py-2 rounded-xl text-xs font-bold transition-all ${depositAmount === amt
                                ? 'bg-brand-500 text-obsidian-bg font-extrabold'
                                : 'bg-obsidian-surface text-slate-300 border border-obsidian-border'
                                }`}
                            >
                              ${amt}
                            </button>
                          ))}
                        </div>

                        {/* Custom Input */}
                        <div>
                          <label htmlFor="wallet-deposit-amount" className="text-xs font-bold text-slate-300 block mb-1">
                            Amount in USD ($)
                          </label>
                          <input
                            id="wallet-deposit-amount"
                            type="number"
                            value={depositAmount}
                            onChange={(e) => setDepositAmount(e.target.value)}
                            className="w-full px-4 py-3 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-lg font-bold focus:outline-none focus:border-brand-500"
                          />
                        </div>

                        {/* GHS Conversion Preview */}
                        <div className="p-3.5 rounded-xl bg-obsidian-surface border border-obsidian-border space-y-1.5 text-xs">
                          <div className="flex justify-between">
                            <span className="text-slate-400">Payment Method:</span>
                            <span className="font-bold text-white">Card / Mobile Money</span>
                          </div>
                          <div className="flex justify-between">
                            <span className="text-slate-400">Ghana Cedis Equivalent:</span>
                            <span className="font-bold text-brand-400">
                              {formatGhs(convertUsdToGhs(parseFloat(depositAmount) || 0))}
                            </span>
                          </div>
                          <div className="text-[10px] text-slate-400">
                            Exchange rate: 1 USD = {Number(usdToGhsRate || 15.50).toFixed(2)} GH₵ (Local Mobile Money: MTN, Telecel, AT)
                          </div>
                        </div>

                        {depositError && (
                          <div className="p-3 rounded-xl bg-red-500/10 border border-red-500/30 text-red-400 text-xs font-semibold">
                            {depositError}
                          </div>
                        )}

                        <p className="text-[11px] text-slate-300 text-center leading-relaxed">
                          By topping up, you agree to our{' '}
                          <Link to="/terms" onClick={() => setDepositModalOpen(false)} className="text-brand-400 underline hover:text-brand-300">
                            Terms
                          </Link>{' '}
                          &amp;{' '}
                          <Link to="/refund-policy" onClick={() => setDepositModalOpen(false)} className="text-brand-400 underline hover:text-brand-300">
                            Refund Policy
                          </Link>
                          .
                        </p>

                        <button
                          type="button"
                          disabled={isDepositing}
                          onClick={handleStartPaystackDeposit}
                          className="w-full py-3.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold hover:bg-brand-400 transition-all flex items-center justify-center gap-2 shadow-lg shadow-brand-500/20 disabled:opacity-50 text-xs"
                        >
                          {isDepositing ? (
                            <RefreshCw className="w-4 h-4 animate-spin" />
                          ) : (
                            <Zap className="w-4 h-4" />
                          )}
                          <span>Make Payment</span>
                        </button>
                      </div>
                    </div>
                  </div>
                )}

                {/* 2. WITHDRAWAL KEYPAD MODAL (Matches Flutter withdraw_keypad_screen.dart) */}
                {keypadModalOpen && (
                  <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-sm animate-fade-in">
                    <div className="w-full max-w-sm bg-obsidian-card border border-obsidian-border rounded-3xl p-6 sm:p-8 shadow-2xl relative">
                      <button
                        type="button"
                        onClick={() => setKeypadModalOpen(false)}
                        aria-label="Close withdrawal keypad modal"
                        className="absolute top-5 right-5 text-slate-300 hover:text-white"
                      >
                        <X className="w-6 h-6" />
                      </button>

                      <div className="text-center">
                        <span className="text-[11px] uppercase font-bold text-slate-400 tracking-wider">
                          Enter Withdrawal Amount
                        </span>
                        <div className="mt-2 text-4xl font-extrabold font-display text-white">
                          ${typedAmount}
                        </div>
                        <div className="text-xs text-slate-400 mt-1">
                          Available: ${walletBalance.toFixed(2)} USD
                        </div>
                      </div>

                      {keypadError && (
                        <div className="mt-4 p-2.5 rounded-xl bg-red-500/10 border border-red-500/30 text-red-400 text-xs font-semibold text-center">
                          {keypadError}
                        </div>
                      )}

                      {/* Keypad Grid (3x4) */}
                      <div className="mt-6 grid grid-cols-3 gap-3">
                        {['1', '2', '3', '4', '5', '6', '7', '8', '9'].map((digit) => (
                          <button
                            key={digit}
                            onClick={() => handleDigit(digit)}
                            className="py-3.5 rounded-2xl bg-obsidian-surface border border-obsidian-border hover:bg-slate-800 text-xl font-bold text-white transition-all active:scale-95"
                          >
                            {digit}
                          </button>
                        ))}
                        <button
                          onClick={handleDecimal}
                          className="py-3.5 rounded-2xl bg-obsidian-surface border border-obsidian-border hover:bg-slate-800 text-xl font-bold text-white transition-all active:scale-95"
                        >
                          .
                        </button>
                        <button
                          onClick={() => handleDigit('0')}
                          className="py-3.5 rounded-2xl bg-obsidian-surface border border-obsidian-border hover:bg-slate-800 text-xl font-bold text-white transition-all active:scale-95"
                        >
                          0
                        </button>
                        <button
                          onClick={handleDelete}
                          className="py-3.5 rounded-2xl bg-obsidian-surface border border-obsidian-border hover:bg-red-500/10 hover:text-red-400 text-slate-400 transition-all flex items-center justify-center active:scale-95"
                        >
                          <Delete className="w-5 h-5" />
                        </button>
                      </div>

                      {/* Proceed to Review */}
                      <button
                        onClick={handleProceedToReview}
                        className="w-full mt-6 py-3.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold hover:bg-brand-400 transition-all flex items-center justify-center gap-2 shadow-lg shadow-brand-500/20 text-xs"
                      >
                        <span>Proceed to Review</span>
                        <ChevronRight className="w-4 h-4" />
                      </button>
                    </div>
                  </div>
                )}

                {/* 3. WITHDRAWAL REVIEW MODAL (Matches Flutter withdraw_review_screen.dart) */}
                {reviewModalOpen && (
                  <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-sm animate-fade-in">
                    <div className="w-full max-w-md bg-obsidian-card border border-obsidian-border rounded-3xl p-6 sm:p-8 shadow-2xl relative">
                      <button
                        onClick={() => setReviewModalOpen(false)}
                        className="absolute top-5 right-5 text-slate-400 hover:text-white"
                      >
                        <X className="w-6 h-6" />
                      </button>

                      <h2 className="text-xl font-extrabold text-white">Review & Approve Payout</h2>
                      <p className="text-xs text-slate-400 mt-1">
                        Verify your withdrawal details before confirming transfer
                      </p>

                      <div className="mt-6 p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border space-y-3 text-xs sm:text-sm">
                        <div className="flex justify-between">
                          <span className="text-slate-400">Withdrawal Amount:</span>
                          <span className="font-bold text-white">${withdrawalVal.toFixed(2)} USD</span>
                        </div>
                        <div className="flex justify-between">
                          <span className="text-slate-400">Platform Transaction Fee (1.5%):</span>
                          <span className="text-slate-400">Platform Transaction Fee ({withdrawalFeeRate}%):</span>
                          <span className="font-bold text-slate-300">${withdrawalFee.toFixed(2)} USD</span>
                        </div>
                        <div className="flex justify-between pt-2 border-t border-obsidian-border">
                          <span className="font-bold text-white">Net Payout to You:</span>
                          <span className="text-lg font-extrabold text-brand-400">${withdrawalTotal.toFixed(2)} USD</span>
                        </div>
                      </div>

                      {/* Selected Destination Card */}
                      <div className="mt-4 p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border">
                        <span className="text-[10px] uppercase font-bold text-slate-400 block mb-1">
                          Payout Destination
                        </span>
                        {selectedMethod?.type === 'mobile_money' ? (
                          <div className="flex items-center gap-2 text-xs font-bold text-white">
                            <Smartphone className="w-4 h-4 text-brand-400" />
                            <span>{selectedMethod.network} Mobile Money: {selectedMethod.phoneNumber}</span>
                          </div>
                        ) : (
                          <div className="flex items-center gap-2 text-xs font-bold text-white">
                            <Building className="w-4 h-4 text-brand-400" />
                            <span>{selectedMethod?.bankName} (Acc: {selectedMethod?.accountNumber})</span>
                          </div>
                        )}
                      </div>

                      <div className="mt-6 flex gap-3">
                        <button
                          onClick={() => setReviewModalOpen(false)}
                          className="flex-1 py-3 rounded-xl bg-obsidian-surface text-slate-400 font-bold text-xs"
                        >
                          Back
                        </button>
                        <button
                          disabled={isProcessingWithdrawal}
                          onClick={handleConfirmWithdrawal}
                          className="flex-1 py-3 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold hover:bg-brand-400 transition-all flex items-center justify-center gap-2 shadow-lg shadow-brand-500/20 text-xs disabled:opacity-50"
                        >
                          {isProcessingWithdrawal ? <RefreshCw className="w-4 h-4 animate-spin" /> : <Lock className="w-4 h-4" />}
                          <span>Approve & Withdraw</span>
                        </button>
                      </div>
                    </div>
                  </div>
                )}

                {/* 4. ADD PAYMENT METHOD MODAL (Country detection & enforcement) */}
                {addPaymentMethodOpen && (
                  <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-sm animate-fade-in">
                    <div className="w-full max-w-md bg-obsidian-card border border-obsidian-border rounded-3xl p-6 sm:p-8 shadow-2xl relative max-h-[90vh] overflow-y-auto">
                      <button
                        onClick={() => setAddPaymentMethodOpen(false)}
                        className="absolute top-5 right-5 text-slate-400 hover:text-white"
                      >
                        <X className="w-6 h-6" />
                      </button>

                      <h2 className="text-xl font-extrabold text-white">Add Payout Method</h2>
                      <p className="text-xs text-slate-400 mt-1">
                        {isMoMoAllowed
                          ? 'Your location supports direct Mobile Money payouts or Bank Transfers.'
                          : 'Your current location only supports withdrawal via Bank Account.'}
                      </p>

                      {/* Country Selector */}
                      <div className="mt-4">
                        <label className="text-xs font-bold text-slate-400 block mb-1">
                          Your Payout Country
                        </label>
                        <select
                          value={userCountry}
                          onChange={(e) => {
                            const val = e.target.value;
                            setUserCountry(val);
                            if (!phoneWithdrawalCountries.map((c) => c.toUpperCase()).includes(val.toUpperCase())) {
                              setMethodType('bank');
                            }
                          }}
                          className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-bold focus:outline-none"
                        >
                          <option value="GH">🇬🇭 Ghana (Mobile Money Enabled)</option>
                          <option value="US">🇺🇸 United States (Bank Only)</option>
                          <option value="GB">🇬🇧 United Kingdom (Bank Only)</option>
                          <option value="NG">🇳🇬 Nigeria (Bank Only)</option>
                        </select>
                      </div>

                      {/* Method Type Radio */}
                      <div className="mt-4 flex gap-2">
                        {isMoMoAllowed && (
                          <button
                            type="button"
                            onClick={() => setMethodType('mobile_money')}
                            className={`flex-1 py-2.5 rounded-xl text-xs font-bold border transition-all ${methodType === 'mobile_money'
                              ? 'bg-brand-500 text-obsidian-bg border-brand-500'
                              : 'bg-obsidian-surface text-slate-400 border-obsidian-border'
                              }`}
                          >
                            Mobile Money
                          </button>
                        )}
                        <button
                          type="button"
                          onClick={() => setMethodType('bank')}
                          className={`flex-1 py-2.5 rounded-xl text-xs font-bold border transition-all ${methodType === 'bank'
                            ? 'bg-brand-500 text-obsidian-bg border-brand-500'
                            : 'bg-obsidian-surface text-slate-400 border-obsidian-border'
                            }`}
                        >
                          Bank Account
                        </button>
                      </div>

                      {/* Form Fields */}
                      {methodType === 'mobile_money' ? (
                        <div className="mt-4 space-y-3">
                          <div>
                            <label className="text-xs font-bold text-slate-400 block mb-1">
                              Mobile Network
                            </label>
                            <select
                              value={phoneNetwork}
                              onChange={(e) => setPhoneNetwork(e.target.value)}
                              className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-bold focus:outline-none"
                            >
                              <option value="MTN">MTN Mobile Money</option>
                              <option value="Telecel">Telecel Cash</option>
                              <option value="AT">AT Money (AirtelTigo)</option>
                            </select>
                          </div>
                          <div>
                            <label className="text-xs font-bold text-slate-400 block mb-1">
                              Phone Number
                            </label>
                            <input
                              type="tel"
                              placeholder="e.g. 0244123456"
                              value={phoneNumber}
                              onChange={(e) => setPhoneNumber(e.target.value)}
                              className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-bold focus:outline-none focus:border-brand-500"
                            />
                          </div>
                        </div>
                      ) : (
                        <div className="mt-4 space-y-3">
                          <div>
                            <label className="text-xs font-bold text-slate-400 block mb-1">Bank Name</label>
                            <input
                              type="text"
                              placeholder="e.g. Chase Bank, Ecobank, Zenith Bank"
                              value={bankName}
                              onChange={(e) => setBankName(e.target.value)}
                              className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-bold focus:outline-none focus:border-brand-500"
                            />
                          </div>
                          <div>
                            <label className="text-xs font-bold text-slate-400 block mb-1">Account Holder Full Name</label>
                            <input
                              type="text"
                              placeholder="e.g. John Doe"
                              value={bankAccountName}
                              onChange={(e) => setBankAccountName(e.target.value)}
                              className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-bold focus:outline-none focus:border-brand-500"
                            />
                          </div>
                          <div>
                            <label className="text-xs font-bold text-slate-400 block mb-1">Account Number / IBAN</label>
                            <input
                              type="text"
                              placeholder="e.g. 1029384756"
                              value={bankAccountNumber}
                              onChange={(e) => setBankAccountNumber(e.target.value)}
                              className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-bold focus:outline-none focus:border-brand-500"
                            />
                          </div>
                        </div>
                      )}

                      <button
                        onClick={handleSavePaymentMethod}
                        className="w-full mt-6 py-3.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold hover:bg-brand-400 transition-all text-xs shadow-lg shadow-brand-500/20"
                      >
                        Save Method & Continue
                      </button>
                    </div>
                  </div>
                )}

                <CurrencySelectorModal
                  isOpen={currencyOpen}
                  onClose={() => setCurrencyOpen(false)}
                />
              </div>
              </div>
              );
}
