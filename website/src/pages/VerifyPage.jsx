import React, { useState, useEffect } from 'react';
import { 
  ShieldCheck, 
  Search, 
  Clock, 
  Copy, 
  Check, 
  RotateCcw, 
  Sparkles, 
  Zap, 
  CheckCircle2, 
  XCircle, 
  AlertCircle,
  ChevronDown,
  ArrowRight,
  RefreshCw,
  PhoneCall,
  CreditCard,
  Wallet
} from 'lucide-react';
import confetti from 'canvas-confetti';
import { collection, query, where, onSnapshot, orderBy, doc, updateDoc, serverTimestamp } from 'firebase/firestore';
import { db } from '../firebase';
import { POPULAR_COUNTRIES, POPULAR_SMS_SERVICES } from '../data/mockData';
import { calculateSmsRetailPrice } from '../data/catalogConstants';
import { getServiceIconPath } from '../utils/serviceIcons';
import { 
  orderSmsActivation, 
  cancelSmsActivation, 
  checkSmsCodeOnSupplier
} from '../services/telecomService';
import { 
  convertUsdToGhs, 
  formatGhs, 
  initializePaystackCheckout, 
  LIVE_PAYSTACK_PUBLIC_KEY 
} from '../services/paystackService';
import { getActiveProviderConfig } from '../services/providerConfigService';
import { useAuth } from '../context/AuthContext';
import AuthModal from '../components/AuthModal';

const CATEGORIES = [
  'All',
  'Messaging',
  'AI & Tools',
  'Social',
  'Tech & Services',
  'Finance',
  'Entertainment',
  'Social & Gaming',
  'Others',
];

export default function VerifyPage() {
  const { currentUser, walletBalance, formatPrice } = useAuth();
  const [selectedCategory, setSelectedCategory] = useState('All');
  const [searchQuery, setSearchQuery] = useState('');
  const [selectedCountry, setSelectedCountry] = useState(POPULAR_COUNTRIES[0]);
  const [countryDropdownOpen, setCountryDropdownOpen] = useState(false);
  const [activeTab, setActiveTab] = useState('marketplace'); // 'marketplace' or 'active'
  const [authModalOpen, setAuthModalOpen] = useState(false);
  const [isOrdering, setIsOrdering] = useState(false);
  const [selectedServiceToOrder, setSelectedServiceToOrder] = useState(null);
  const [checkoutModalOpen, setCheckoutModalOpen] = useState(false);
  const [userActivations, setUserActivations] = useState([]);
  const [copiedId, setCopiedId] = useState(null);
  const [actionError, setActionError] = useState('');

  // Dynamically load Paystack Inline JS script
  useEffect(() => {
    if (!window.PaystackPop) {
      const script = document.createElement('script');
      script.src = 'https://js.paystack.co/v1/inline.js';
      script.async = true;
      document.body.appendChild(script);
    }
  }, []);

  // Real-time Firestore listener for user's SMS activations
  useEffect(() => {
    if (!currentUser) {
      setUserActivations([]);
      return;
    }

    const q = query(
      collection(db, 'sms_activations'),
      where('userId', '==', currentUser.uid)
    );

    const unsubscribe = onSnapshot(q, (snapshot) => {
      const list = snapshot.docs.map((docSnap) => ({
        id: docSnap.id,
        ...docSnap.data(),
      }));

      // Sort by createdAt descending
      list.sort((a, b) => {
        const timeA = a.createdAt?.toMillis ? a.createdAt.toMillis() : Date.now();
        const timeB = b.createdAt?.toMillis ? b.createdAt.toMillis() : Date.now();
        return timeB - timeA;
      });

      setUserActivations(list);
    });

    return () => unsubscribe();
  }, [currentUser]);

  // Tick active activations countdowns every second & poll supplier for SMS code
  const [, setTick] = useState(0);
  useEffect(() => {
    const timer = setInterval(async () => {
      setTick((t) => t + 1);

      // Real-time polling for active SMS activations directly from carrier supplier
      const waiting = userActivations.filter(
        (a) => a.status === 'waitingForSms' || a.status === 'waiting'
      );

      for (const order of waiting) {
        // Auto-refund if expired
        const remaining = calculateTimeRemaining(order.expiresAt);
        if (remaining <= 0) {
          await cancelSmsActivation({
            activationId: order.id,
            userId: currentUser?.uid,
            amountRefundUsd: order.priceUsd,
            reason: '15-minute countdown expired without receiving SMS',
          });
          continue;
        }

        // Live check against SMSPool / supplier API
        if (order.supplierOrderId) {
          const checkRes = await checkSmsCodeOnSupplier(order.supplierOrderId);
          if (checkRes && checkRes.smsCode) {
            const actRef = doc(db, 'sms_activations', order.id);
            await updateDoc(actRef, {
              status: 'completed',
              smsCode: checkRes.smsCode,
              fullSmsText: checkRes.fullSmsText,
              receivedAt: serverTimestamp(),
            });
            confetti({
              particleCount: 80,
              spread: 90,
              colors: ['#84cc16', '#22c55e', '#ffffff'],
            });
          }
        }
      }
    }, 4000);

    return () => clearInterval(timer);
  }, [userActivations, currentUser]);

  // Filter services by category and search
  const filteredServices = POPULAR_SMS_SERVICES.filter((s) => {
    if (selectedCategory === 'Others') {
      if (s.id !== 'any_other') return false;
    } else if (selectedCategory !== 'All' && s.category !== selectedCategory) {
      return false;
    }

    if (searchQuery.trim()) {
      const q = searchQuery.toLowerCase();
      return (
        s.name.toLowerCase().includes(q) ||
        s.id.toLowerCase().includes(q) ||
        (s.id === 'any_other' && ('other'.includes(q) || 'others'.includes(q) || 'any'.includes(q)))
      );
    }
    return true;
  });

  const activeOrders = userActivations.filter(
    (a) => a.status === 'waitingForSms' || a.status === 'waiting'
  );

  const calculateTimeRemaining = (expiresAt) => {
    if (!expiresAt) return 0;
    const expiry = new Date(expiresAt).getTime();
    const now = Date.now();
    return Math.max(0, Math.floor((expiry - now) / 1000));
  };

  const handleCopy = (text, id) => {
    navigator.clipboard.writeText(text);
    setCopiedId(id);
    setTimeout(() => setCopiedId(null), 2500);
  };

  // Calculate deterministic retail price matching Flutter mobile app formula: (wholesale * 1.45 + 0.15)
  const getRetailPrice = (service) => {
    if (!service) return 0.80;
    if (service.wholesalePriceUsd) {
      return calculateSmsRetailPrice(service.wholesalePriceUsd);
    }
    if (service.basePriceUsd) {
      return calculateSmsRetailPrice(service.basePriceUsd);
    }
    return 0.80;
  };

  const handleOpenCheckout = (service) => {
    if (!currentUser) {
      setAuthModalOpen(true);
      return;
    }
    setSelectedServiceToOrder(service);
    setActionError('');
    setCheckoutModalOpen(true);
  };

  const handleConfirmOrder = async () => {
    if (!selectedServiceToOrder || !currentUser) return;
    setIsOrdering(true);
    setActionError('');

    const retailPrice = getRetailPrice(selectedServiceToOrder);
    const retailPriceGhs = convertUsdToGhs(retailPrice);
    const hasSufficientWallet = walletBalance >= retailPrice;

    try {
      // 1. Universal Wallet-First Payment (matches lib/features/numbers/screens/sms_verification_marketplace_screen.dart)
      if (hasSufficientWallet) {
        const order = await orderSmsActivation({
          userId: currentUser.uid,
          userEmail: currentUser.email,
          service: selectedServiceToOrder,
          country: selectedCountry,
          retailPriceUsd: retailPrice,
          paymentMethod: 'wallet',
        });

        setCheckoutModalOpen(false);
        setActiveTab('active');

        confetti({
          particleCount: 70,
          spread: 80,
          colors: ['#84cc16', '#a3e635', '#ffffff'],
        });
        return;
      }

      // 2. Insufficient Wallet Balance -> Launch Paystack Inline Checkout (Card / Mobile Money)
      const paystackConfig = getActiveProviderConfig('paystack');
      const publicKey = paystackConfig?.apiKey || LIVE_PAYSTACK_PUBLIC_KEY;

      const initResult = await initializePaystackCheckout({
        email: currentUser.email || 'customer@simsdey.com',
        amountUsd: retailPrice,
        purpose: 'sms',
        planName: `SMS Activation (${selectedServiceToOrder.name})`,
        countryCode: selectedCountry.code,
        userId: currentUser.uid,
      });

      if (!initResult.success) {
        throw new Error('Unable to connect to Paystack payment gateway. Please try again.');
      }

      if (window.PaystackPop) {
        const handler = window.PaystackPop.setup({
          key: publicKey,
          email: currentUser.email || 'customer@simsdey.com',
          amount: Math.round(initResult.amountGhs * 100),
          currency: 'GHS',
          ref: initResult.reference,
          metadata: {
            custom_fields: [
              { display_name: 'Product', variable_name: 'product', value: `SMS OTP (${selectedServiceToOrder.name})` },
              { display_name: 'Country', variable_name: 'country', value: selectedCountry.name },
              { display_name: 'User ID', variable_name: 'user_id', value: currentUser.uid },
            ],
          },
          callback: function (response) {
            setIsOrdering(true);
            (async () => {
              try {
                const order = await orderSmsActivation({
                  userId: currentUser.uid,
                  userEmail: currentUser.email,
                  service: selectedServiceToOrder,
                  country: selectedCountry,
                  retailPriceUsd: retailPrice,
                  paymentMethod: 'paystack',
                  paystackReference: response.reference || initResult.reference,
                  amountInGhs: initResult.amountGhs,
                });

                setCheckoutModalOpen(false);
                setActiveTab('active');

                confetti({
                  particleCount: 80,
                  spread: 90,
                  colors: ['#84cc16', '#22c55e', '#ffffff'],
                });
              } catch (err) {
                console.error('[Paystack SMS Provision Error]', err);
                setActionError(`Activation provisioning error: ${err.message}`);
              } finally {
                setIsOrdering(false);
              }
            })();
          },
          onClose: function () {
            setIsOrdering(false);
          },
        });
        handler.openIframe();
      } else if (initResult.authorizationUrl) {
        window.location.href = initResult.authorizationUrl;
      } else {
        throw new Error('Paystack gateway could not be loaded.');
      }
    } catch (err) {
      setActionError(err.message || 'Failed to order number. Check your connection.');
    } finally {
      setIsOrdering(false);
    }
  };

  const handleCancel = async (activation) => {
    if (!currentUser) return;
    try {
      await cancelSmsActivation({
        activationId: activation.id,
        userId: currentUser.uid,
        amountRefundUsd: activation.priceUsd,
        reason: 'Cancelled by user before receiving SMS',
      });
    } catch (err) {
      alert(err.message || 'Failed to cancel activation.');
    }
  };

  return (
    <div className="py-10 px-4 sm:px-6 lg:px-8 max-w-7xl mx-auto">
      {/* Page Header */}
      <div className="flex flex-col md:flex-row md:items-end justify-between gap-6 mb-10">
        <div>
          <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-brand-500/10 border border-brand-500/30 text-brand-400 text-xs font-bold uppercase tracking-wider mb-3">
            <Zap className="w-3.5 h-3.5" />
            Instant SMS OTP Verification • 100% Money-Back Guarantee
          </div>
          <h1 className="text-3xl sm:text-5xl font-display font-extrabold text-white tracking-tight">
            Verify <span className="text-brand-500">(Quick OTP)</span>
          </h1>
          <p className="mt-3 text-base sm:text-lg text-slate-300 max-w-2xl">
            Get disposable virtual numbers for WhatsApp, Telegram, OpenAI, Google, and 100+ platforms. Auto-refunds if no code arrives within 15 minutes.
          </p>
        </div>

        {/* Top-Level Tabs & Country Picker */}
        <div className="flex flex-wrap items-center gap-3">
          {/* Country Dropdown */}
          <div className="relative">
            <button
              onClick={() => setCountryDropdownOpen(!countryDropdownOpen)}
              className="px-4 py-2.5 rounded-xl bg-obsidian-card border border-obsidian-border text-sm font-bold text-white flex items-center gap-2 hover:border-brand-500/50 transition-all shadow-md"
            >
              <span className="text-lg">{selectedCountry.flag}</span>
              <span>{selectedCountry.name}</span>
              <span className="text-xs text-brand-400 font-mono font-bold">({selectedCountry.prefix})</span>
              <ChevronDown className="w-4 h-4 text-slate-400 ml-1" />
            </button>

            {countryDropdownOpen && (
              <div className="absolute right-0 mt-2 w-64 bg-obsidian-card border border-obsidian-border rounded-xl shadow-2xl p-2 z-50 max-h-80 overflow-y-auto">
                <div className="px-3 py-1 text-xs font-bold text-slate-400 uppercase tracking-wider">
                  Select Phone Number Country
                </div>
                {POPULAR_COUNTRIES.map((c) => (
                  <button
                    key={c.code}
                    onClick={() => {
                      setSelectedCountry(c);
                      setCountryDropdownOpen(false);
                    }}
                    className={`w-full px-3 py-2 rounded-lg text-left text-sm font-semibold flex items-center justify-between transition-colors ${
                      selectedCountry.code === c.code
                        ? 'bg-brand-500/20 text-brand-400'
                        : 'text-slate-300 hover:bg-obsidian-surface hover:text-white'
                    }`}
                  >
                    <div className="flex items-center gap-2">
                      <span className="text-lg">{c.flag}</span>
                      <span>{c.name}</span>
                    </div>
                    <span className="text-xs font-mono text-slate-400">{c.prefix}</span>
                  </button>
                ))}
              </div>
            )}
          </div>

          {/* Tab Switcher */}
          <div className="flex bg-obsidian-card border border-obsidian-border rounded-xl p-1">
            <button
              onClick={() => setActiveTab('marketplace')}
              className={`px-4 py-2 rounded-lg text-sm font-bold transition-all ${
                activeTab === 'marketplace'
                  ? 'bg-brand-500 text-obsidian-bg shadow-md'
                  : 'text-slate-400 hover:text-white'
              }`}
            >
              Services Catalog
            </button>
            <button
              onClick={() => setActiveTab('active')}
              className={`px-4 py-2 rounded-lg text-sm font-bold flex items-center gap-2 transition-all ${
                activeTab === 'active'
                  ? 'bg-brand-500 text-obsidian-bg shadow-md'
                  : 'text-slate-400 hover:text-white'
              }`}
            >
              <span>Live Activations</span>
              {activeOrders.length > 0 && (
                <span className="px-2 py-0.5 rounded-full text-xs font-extrabold bg-red-500 text-white animate-pulse">
                  {activeOrders.length}
                </span>
              )}
            </button>
          </div>
        </div>
      </div>

      {/* VIEW: LIVE ACTIVATIONS */}
      {activeTab === 'active' && (
        <div className="space-y-6 mb-12">
          <div className="flex items-center justify-between">
            <h2 className="text-xl font-bold text-white flex items-center gap-2">
              <RefreshCw className="w-5 h-5 text-brand-400" />
              Active Verification Codes & Sessions
            </h2>
            <button
              onClick={() => setActiveTab('marketplace')}
              className="text-sm font-bold text-brand-400 hover:underline flex items-center gap-1"
            >
              Order New Number <ArrowRight className="w-4 h-4" />
            </button>
          </div>

          {userActivations.length === 0 ? (
            <div className="p-12 text-center rounded-2xl bg-obsidian-card border border-obsidian-border">
              <Clock className="w-12 h-12 text-slate-600 mx-auto mb-4" />
              <h3 className="text-lg font-bold text-white">No Verification Sessions Active</h3>
              <p className="text-sm text-slate-400 mt-1 max-w-md mx-auto">
                You haven't ordered any temporary SMS verification numbers yet. Select a service from the catalog to get started.
              </p>
              <button
                onClick={() => setActiveTab('marketplace')}
                className="mt-6 px-6 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold hover:bg-brand-400 transition-all shadow-lg shadow-brand-500/20"
              >
                Browse Available Services
              </button>
            </div>
          ) : (
            <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
              {userActivations.map((item) => {
                const remaining = calculateTimeRemaining(item.expiresAt);
                const isWaiting = item.status === 'waitingForSms' || item.status === 'waiting';
                const isCompleted = item.status === 'completed';
                const isCancelled = item.status === 'cancelled' || item.status === 'refunded';

                return (
                  <div
                    key={item.id}
                    className={`p-6 rounded-2xl border transition-all ${
                      isCompleted
                        ? 'bg-brand-500/5 border-brand-500/40 shadow-xl shadow-brand-500/10'
                        : isWaiting
                        ? 'bg-obsidian-card border-amber-500/40 shadow-lg'
                        : 'bg-obsidian-card border-obsidian-border opacity-75'
                    }`}
                  >
                    <div className="flex items-start justify-between">
                      <div className="flex items-center gap-3">
                        <div className="relative w-12 h-12 rounded-2xl bg-obsidian-surface border border-obsidian-border flex items-center justify-center p-2.5 shadow-inner shrink-0">
                          <img
                            src={getServiceIconPath(item.serviceId)}
                            alt={item.serviceName}
                            className="w-full h-full object-contain"
                            onError={(e) => {
                              e.currentTarget.onerror = null;
                              e.currentTarget.src = '/icons/services/any_other.png';
                            }}
                          />
                          <span className="absolute -bottom-1 -right-1 text-xs">{item.countryFlag || '🌐'}</span>
                        </div>
                        <div>
                          <div className="flex items-center gap-2">
                            <h3 className="font-bold text-white text-lg">{item.serviceName}</h3>
                            <span className="text-xs px-2 py-0.5 rounded-full bg-obsidian-surface border border-obsidian-border text-slate-300 font-semibold">
                              {item.countryName}
                            </span>
                          </div>
                          <p className="text-xs text-slate-400 font-mono mt-0.5">
                            Order #{item.id?.substring(0, 10)}
                          </p>
                        </div>
                      </div>

                      {/* Status Badge */}
                      {isWaiting && (
                        <span className="px-3 py-1 rounded-full text-xs font-extrabold bg-amber-500/15 border border-amber-500/30 text-amber-400 flex items-center gap-1.5 animate-pulse">
                          <Clock className="w-3.5 h-3.5" />
                          {Math.floor(remaining / 60)}:{(remaining % 60).toString().padStart(2, '0')}
                        </span>
                      )}
                      {isCompleted && (
                        <span className="px-3 py-1 rounded-full text-xs font-extrabold bg-brand-500/20 border border-brand-500/40 text-brand-400 flex items-center gap-1">
                          <CheckCircle2 className="w-3.5 h-3.5" /> Code Received
                        </span>
                      )}
                      {isCancelled && (
                        <span className="px-3 py-1 rounded-full text-xs font-bold bg-slate-800 text-slate-400 border border-slate-700">
                          {item.status === 'refunded' ? '100% Refunded' : 'Cancelled'}
                        </span>
                      )}
                    </div>

                    {/* Phone Number Display */}
                    <div className="mt-5 p-3.5 rounded-xl bg-obsidian-surface border border-obsidian-border flex items-center justify-between">
                      <div>
                        <div className="text-[11px] font-bold text-slate-400 uppercase tracking-wider">
                          Dedicated Number
                        </div>
                        <div className="text-base font-mono font-bold text-white mt-0.5">
                          {item.phoneNumber}
                        </div>
                      </div>
                      <button
                        onClick={() => handleCopy(item.phoneNumber, `phone-${item.id}`)}
                        className="p-2 rounded-lg bg-obsidian-card hover:bg-slate-800 text-slate-300 hover:text-white border border-obsidian-border transition-colors flex items-center gap-1.5 text-xs font-bold"
                      >
                        {copiedId === `phone-${item.id}` ? (
                          <>
                            <Check className="w-3.5 h-3.5 text-brand-400" />
                            <span className="text-brand-400">Copied!</span>
                          </>
                        ) : (
                          <>
                            <Copy className="w-3.5 h-3.5" />
                            <span>Copy</span>
                          </>
                        )}
                      </button>
                    </div>

                    {/* Received SMS Code Box */}
                    {isCompleted && item.smsCode && (
                      <div className="mt-4 p-4 rounded-xl bg-brand-500/10 border border-brand-500/30">
                        <div className="flex items-center justify-between">
                          <div>
                            <span className="text-xs font-bold text-brand-400 uppercase tracking-wider">
                              Received SMS OTP Code
                            </span>
                            <div className="text-3xl font-extrabold font-mono text-white tracking-widest mt-1">
                              {item.smsCode}
                            </div>
                          </div>
                          <button
                            onClick={() => handleCopy(item.smsCode, `code-${item.id}`)}
                            className="px-4 py-2 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold hover:bg-brand-400 transition-all flex items-center gap-2 shadow-lg shadow-brand-500/20 text-sm"
                          >
                            {copiedId === `code-${item.id}` ? (
                              <>
                                <Check className="w-4 h-4" />
                                <span>Copied!</span>
                              </>
                            ) : (
                              <>
                                <Copy className="w-4 h-4" />
                                <span>Copy OTP</span>
                              </>
                            )}
                          </button>
                        </div>
                        {item.fullSmsText && (
                          <p className="mt-3 text-xs text-slate-300 bg-obsidian-dark/50 p-2.5 rounded-lg border border-brand-500/20 font-mono">
                            "{item.fullSmsText}"
                          </p>
                        )}
                      </div>
                    )}

                    {/* Waiting Message */}
                    {isWaiting && (
                      <div className="mt-4 p-3.5 rounded-xl bg-amber-500/10 border border-amber-500/20 flex items-center justify-between">
                        <div className="flex items-center gap-2">
                          <span className="w-2.5 h-2.5 rounded-full bg-amber-400 animate-ping" />
                          <span className="text-xs font-semibold text-amber-300">
                            Waiting for incoming SMS message...
                          </span>
                        </div>
                        <button
                          onClick={() => handleCancel(item)}
                          className="text-xs font-bold text-slate-400 hover:text-red-400 flex items-center gap-1 transition-colors"
                        >
                          <RotateCcw className="w-3.5 h-3.5" />
                          Cancel & Refund
                        </button>
                      </div>
                    )}
                  </div>
                );
              })}
            </div>
          )}
        </div>
      )}

      {/* VIEW: SERVICES MARKETPLACE */}
      {activeTab === 'marketplace' && (
        <>
          {/* Controls: Search & Categories */}
          <div className="space-y-4 mb-8">
            {/* Search Input */}
            <div className="relative max-w-xl">
              <Search className="absolute left-4 top-1/2 -translate-y-1/2 w-5 h-5 text-slate-400" />
              <input
                type="text"
                placeholder="Search service (e.g. WhatsApp, Telegram, ChatGPT, Google)..."
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                className="w-full pl-12 pr-4 py-3 rounded-xl bg-obsidian-card border border-obsidian-border text-white text-sm placeholder:text-slate-500 focus:outline-none focus:border-brand-500 transition-colors"
              />
            </div>

            {/* Category Pills */}
            <div className="flex items-center gap-2 overflow-x-auto pb-2 scrollbar-none">
              {CATEGORIES.map((cat) => (
                <button
                  key={cat}
                  onClick={() => setSelectedCategory(cat)}
                  className={`px-4 py-2 rounded-xl text-xs font-bold whitespace-nowrap transition-all ${
                    selectedCategory === cat
                      ? 'bg-brand-500 text-obsidian-bg shadow-md shadow-brand-500/20 font-extrabold'
                      : 'bg-obsidian-card text-slate-400 hover:text-white hover:bg-slate-800 border border-obsidian-border'
                  }`}
                >
                  {cat}
                </button>
              ))}
            </div>
          </div>

          {/* Services Grid */}
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-5">
            {filteredServices.map((service) => (
              <div
                key={service.id}
                className="p-5 rounded-2xl bg-obsidian-card border border-obsidian-border hover:border-brand-500/40 transition-all hover:-translate-y-1 group shadow-lg flex flex-col justify-between"
              >
                <div>
                  <div className="flex items-start justify-between mb-4">
                    <div className="w-12 h-12 rounded-2xl bg-obsidian-surface border border-obsidian-border flex items-center justify-center p-2.5 group-hover:scale-110 transition-transform shadow-inner">
                      <img
                        src={service.iconAsset || getServiceIconPath(service.id)}
                        alt={service.name}
                        className="w-full h-full object-contain"
                        onError={(e) => {
                          e.currentTarget.onerror = null;
                          e.currentTarget.src = '/icons/services/any_other.png';
                        }}
                      />
                    </div>
                    <span className="px-2.5 py-1 rounded-full text-[11px] font-extrabold bg-brand-500/10 text-brand-400 border border-brand-500/30">
                      {(service.successRate * 100).toFixed(0)}% Success
                    </span>
                  </div>

                  <h3 className="text-base font-bold text-white group-hover:text-brand-400 transition-colors">
                    {service.name}
                  </h3>
                  <p className="text-xs text-slate-400 mt-1">
                    {selectedCountry.flag} {selectedCountry.name} ({selectedCountry.prefix})
                  </p>
                </div>

                <div className="mt-6 pt-4 border-t border-obsidian-border flex items-center justify-between">
                  <div>
                    <span className="text-[10px] uppercase font-bold tracking-wider text-slate-400 block">
                      Price / OTP
                    </span>
                    <span className="text-lg font-extrabold text-white">
                      {formatPrice(getRetailPrice(service))}
                    </span>
                    <span className="text-[10px] text-slate-400 font-mono block">
                      ≈ {formatGhs(convertUsdToGhs(getRetailPrice(service)))}
                    </span>
                  </div>

                  <button
                    onClick={() => handleOpenCheckout(service)}
                    className="px-4 py-2 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold hover:bg-brand-400 transition-all text-xs flex items-center gap-1.5 shadow-md shadow-brand-500/10"
                  >
                    <span>Get Number</span>
                    <ArrowRight className="w-3.5 h-3.5" />
                  </button>
                </div>
              </div>
            ))}
          </div>

          {filteredServices.length === 0 && (
            <div className="text-center py-16 bg-obsidian-card rounded-2xl border border-obsidian-border">
              <AlertCircle className="w-10 h-10 text-slate-500 mx-auto mb-3" />
              <h3 className="text-base font-bold text-white">No services found</h3>
              <p className="text-xs text-slate-400 mt-1">
                Try searching for another keyword or select the "All" category.
              </p>
            </div>
          )}
        </>
      )}

      {/* CHECKOUT CONFIRMATION MODAL */}
      {checkoutModalOpen && selectedServiceToOrder && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-sm animate-fade-in">
          <div className="w-full max-w-md bg-obsidian-card border border-obsidian-border rounded-3xl p-6 sm:p-8 shadow-2xl relative">
            <button
              onClick={() => setCheckoutModalOpen(false)}
              className="absolute top-5 right-5 text-slate-400 hover:text-white"
            >
              <XCircle className="w-6 h-6" />
            </button>

            <div className="text-center">
              <div className="w-16 h-16 rounded-2xl bg-obsidian-surface border border-brand-500/40 flex items-center justify-center p-3.5 mx-auto mb-4 shadow-lg shadow-brand-500/10">
                <img
                  src={selectedServiceToOrder.iconAsset || getServiceIconPath(selectedServiceToOrder.id)}
                  alt={selectedServiceToOrder.name}
                  className="w-full h-full object-contain"
                  onError={(e) => {
                    e.currentTarget.onerror = null;
                    e.currentTarget.src = '/icons/services/any_other.png';
                  }}
                />
              </div>
              <h2 className="text-2xl font-extrabold text-white">
                Verify {selectedServiceToOrder.name}
              </h2>
              <p className="text-sm text-slate-400 mt-1">
                Order a temporary 15-minute phone number
              </p>
            </div>

            {/* Receipt Breakdown & Payment Method Selection */}
            {(() => {
              const currentRetailPrice = getRetailPrice(selectedServiceToOrder);
              const currentGhs = convertUsdToGhs(currentRetailPrice);
              const hasSufficientWallet = walletBalance >= currentRetailPrice;

              return (
                <>
                  <div className="mt-6 p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border space-y-3">
                    <div className="flex justify-between text-sm">
                      <span className="text-slate-400">Destination Country:</span>
                      <span className="font-bold text-white flex items-center gap-1.5">
                        <span>{selectedCountry.flag}</span>
                        <span>{selectedCountry.name}</span>
                        <span className="text-xs text-brand-400 font-mono">({selectedCountry.prefix})</span>
                      </span>
                    </div>
                    <div className="flex justify-between text-sm">
                      <span className="text-slate-400">Service:</span>
                      <span className="font-bold text-white">{selectedServiceToOrder.name}</span>
                    </div>
                    <div className="flex justify-between text-sm">
                      <span className="text-slate-400">Validity:</span>
                      <span className="font-bold text-brand-400">15 Minutes Countdown</span>
                    </div>
                    <div className="flex justify-between text-sm">
                      <span className="text-slate-400">Money-Back Guarantee:</span>
                      <span className="font-bold text-brand-400">100% Auto-Refund if no SMS</span>
                    </div>
                    <div className="pt-2 border-t border-obsidian-border flex justify-between items-center text-base">
                      <span className="font-bold text-white">Total Amount:</span>
                      <div className="text-right">
                        <span className="text-xl font-extrabold text-brand-400">
                          {formatPrice(currentRetailPrice)}
                        </span>
                        <span className="text-xs font-mono text-slate-400 block">
                          ≈ {formatGhs(currentGhs)}
                        </span>
                      </div>
                    </div>
                  </div>

                  {/* Payment Method & Wallet Info */}
                  <div className="mt-4 p-3.5 rounded-xl bg-obsidian-surface border border-obsidian-border space-y-2 text-xs">
                    <div className="flex items-center justify-between">
                      <span className="text-slate-400 flex items-center gap-1.5">
                        <Wallet className="w-4 h-4 text-brand-400" />
                        <span>Wallet Balance:</span>
                      </span>
                      <span className={`font-mono font-bold ${hasSufficientWallet ? 'text-brand-400' : 'text-amber-400'}`}>
                        ${walletBalance.toFixed(2)} USD
                      </span>
                    </div>

                    {!hasSufficientWallet ? (
                      <div className="pt-2 border-t border-obsidian-border/50 flex items-center justify-between text-slate-300">
                        <span className="flex items-center gap-1.5 text-brand-400 font-semibold">
                          <CreditCard className="w-4 h-4" />
                          <span>Direct Gateway Payment:</span>
                        </span>
                        <span className="font-mono font-bold text-white">
                          Card / Mobile Money
                        </span>
                      </div>
                    ) : (
                      <div className="pt-2 border-t border-obsidian-border/50 text-[11px] text-slate-400">
                        ✓ Sufficient wallet funds available for 1-click deduction.
                      </div>
                    )}
                  </div>

                  {actionError && (
                    <div className="mt-3 p-3 rounded-xl bg-red-500/10 border border-red-500/30 text-red-400 text-xs font-semibold">
                      {actionError}
                    </div>
                  )}

                  {/* Order Buttons */}
                  <div className="mt-6 flex flex-col gap-3">
                    <button
                      disabled={isOrdering}
                      onClick={handleConfirmOrder}
                      className="w-full py-3.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold hover:bg-brand-400 transition-all flex items-center justify-center gap-2 shadow-lg shadow-brand-500/20 disabled:opacity-50 text-sm"
                    >
                      {isOrdering ? (
                        <>
                          <RefreshCw className="w-5 h-5 animate-spin" />
                          <span>Connecting to SMS Provider...</span>
                        </>
                      ) : hasSufficientWallet ? (
                        <>
                          <Zap className="w-5 h-5" />
                          <span>Pay with Wallet ({formatPrice(currentRetailPrice)})</span>
                        </>
                      ) : (
                        <>
                          <CreditCard className="w-5 h-5" />
                          <span>Make Payment</span>
                        </>
                      )}
                    </button>
                    <button
                      onClick={() => setCheckoutModalOpen(false)}
                      className="w-full py-2.5 text-xs font-bold text-slate-400 hover:text-white"
                    >
                      Cancel
                    </button>
                  </div>
                </>
              );
            })()}
          </div>
        </div>
      )}

      {/* Auth Modal */}
      <AuthModal isOpen={authModalOpen} onClose={() => setAuthModalOpen(false)} />
    </div>
  );
}
