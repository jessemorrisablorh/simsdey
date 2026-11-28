import React, { useState, useEffect } from 'react';
import { 
  Smartphone, 
  PhoneCall, 
  MessageSquare, 
  Clock, 
  CheckCircle2, 
  Plus, 
  Copy, 
  Check, 
  Zap, 
  Globe, 
  ArrowRight, 
  RefreshCw, 
  Search, 
  X,
  CreditCard,
  Wallet,
  ShieldCheck,
  ChevronDown
} from 'lucide-react';
import confetti from 'canvas-confetti';
import { collection, query, where, onSnapshot } from 'firebase/firestore';
import { db } from '../firebase';
import { useAuth } from '../context/AuthContext';
import { fetchAvailableNumbersFromTelnyx, rentPhoneNumber } from '../services/telecomService';
import { 
  convertUsdToGhs, 
  formatGhs, 
  initializePaystackCheckout, 
  LIVE_PAYSTACK_PUBLIC_KEY 
} from '../services/paystackService';
import { getActiveProviderConfig, subscribeToAppDownloadLinks } from '../services/providerConfigService';
import AuthModal from '../components/AuthModal';
import { Link } from 'react-router-dom';

const DESTINATION_COUNTRIES = [
  { code: 'US', name: 'United States', flag: '🇺🇸', prefix: '+1' },
  { code: 'GB', name: 'United Kingdom', flag: '🇬🇧', prefix: '+44' },
  { code: 'CA', name: 'Canada', flag: '🇨🇦', prefix: '+1' },
  { code: 'DE', name: 'Germany', flag: '🇩🇪', prefix: '+49' },
];

const CAPABILITY_FILTERS = [
  { id: 'all', label: 'All Capabilities' },
  { id: 'smsAndVoice', label: 'SMS + Voice' },
  { id: 'smsOnly', label: 'SMS Only' },
  { id: 'voiceOnly', label: 'Voice Only' },
];

export default function NumbersMarketplacePage() {
  const { currentUser, walletBalance, formatPrice } = useAuth();
  const [activeTab, setActiveTab] = useState('rented'); // 'rented' or 'catalog'
  const [userNumbers, setUserNumbers] = useState([]);
  const [selectedCountry, setSelectedCountry] = useState(DESTINATION_COUNTRIES[0]);
  const [selectedCapability, setSelectedCapability] = useState('all');
  const [availableNumbers, setAvailableNumbers] = useState([]);
  const [isLoadingAvailable, setIsLoadingAvailable] = useState(false);
  
  // Pricing & Checkout modal state
  const [selectedNumberToRent, setSelectedNumberToRent] = useState(null);
  const [selectedPeriod, setSelectedPeriod] = useState('monthly'); // 'monthly', 'weekly', 'daily'
  const [isRenting, setIsRenting] = useState(false);
  const [actionError, setActionError] = useState('');
  
  const [authModalOpen, setAuthModalOpen] = useState(false);
  const [copiedId, setCopiedId] = useState(null);

  // Mobile App Requirement modal & links
  const [downloadLinks, setDownloadLinks] = useState({
    appStoreUrl: 'https://apps.apple.com/app/simsdey',
    playStoreUrl: 'https://play.google.com/store/apps/details?id=com.simsdey.app',
  });
  const [appModalOpen, setAppModalOpen] = useState(false);
  const [appModalReason, setAppModalReason] = useState('call'); // 'call' | 'sms' | 'rental_complete'
  const [activeNumberItem, setActiveNumberItem] = useState(null);

  // Subscribe to dynamic app download links from Firestore
  useEffect(() => {
    const unsub = subscribeToAppDownloadLinks((links) => {
      if (links) setDownloadLinks(links);
    });
    return () => unsub();
  }, []);

  // Dynamically load Paystack Inline JS script
  useEffect(() => {
    if (!window.PaystackPop) {
      const script = document.createElement('script');
      script.src = 'https://js.paystack.co/v1/inline.js';
      script.async = true;
      document.body.appendChild(script);
    }
  }, []);

  // Stream user's rented numbers from Firestore (matches lib/features/numbers/providers/numbers_provider.dart userNumbersStreamProvider)
  useEffect(() => {
    if (!currentUser) {
      setUserNumbers([]);
      return;
    }
    const q = query(
      collection(db, 'phone_numbers'),
      where('userId', '==', currentUser.uid)
    );

    const unsub = onSnapshot(q, (snap) => {
      const list = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      setUserNumbers(list);
      if (list.length === 0) {
        setActiveTab('catalog');
      }
    });

    return () => unsub();
  }, [currentUser]);

  // Fetch available numbers from live Telnyx API (matches availableNumbersProvider & telecom_service.dart)
  useEffect(() => {
    let isMounted = true;
    setIsLoadingAvailable(true);
    fetchAvailableNumbersFromTelnyx(selectedCountry.code)
      .then((nums) => {
        if (isMounted) {
          setAvailableNumbers(nums);
          setIsLoadingAvailable(false);
        }
      })
      .catch(() => {
        if (isMounted) setIsLoadingAvailable(false);
      });

    return () => { isMounted = false; };
  }, [selectedCountry]);

  const handleCopy = (text, id) => {
    navigator.clipboard.writeText(text);
    setCopiedId(id);
    setTimeout(() => setCopiedId(null), 2000);
  };

  const handleOpenRentalPlans = (number) => {
    if (!currentUser) {
      setAuthModalOpen(true);
      return;
    }
    setSelectedNumberToRent(number);
    setSelectedPeriod('monthly');
    setActionError('');
  };

  // Get current selected price based on period
  const getSelectedPriceUsd = () => {
    if (!selectedNumberToRent) return 3.99;
    if (selectedPeriod === 'daily') return selectedNumberToRent.dailyPrice || 0.35;
    if (selectedPeriod === 'weekly') return selectedNumberToRent.weeklyPrice || 1.50;
    return selectedNumberToRent.monthlyPrice || 3.99;
  };

  // Handle Rental: Wallet-First or Paystack Gateway (matches lib/features/numbers/screens/number_pricing_plans_screen.dart lines 63-122)
  const handleConfirmRental = async () => {
    if (!selectedNumberToRent || !currentUser) return;
    setIsRenting(true);
    setActionError('');

    const priceUsd = getSelectedPriceUsd();
    const hasSufficientWallet = walletBalance >= priceUsd;

    try {
      // 1. Universal Wallet-First Instant Deduction
      if (hasSufficientWallet) {
        await rentPhoneNumber({
          userId: currentUser.uid,
          userEmail: currentUser.email,
          number: selectedNumberToRent,
          billingPeriod: selectedPeriod,
          paymentMethod: 'wallet',
        });

        const rentedNum = selectedNumberToRent;
        setSelectedNumberToRent(null);
        setActiveTab('rented');
        setActiveNumberItem(rentedNum);
        setAppModalReason('rental_complete');
        setAppModalOpen(true);

        confetti({
          particleCount: 80,
          spread: 80,
          colors: ['#84cc16', '#a3e635', '#ffffff'],
        });
        return;
      }

      // 2. Insufficient Wallet Balance -> Launch Paystack Inline Checkout
      const paystackConfig = getActiveProviderConfig('paystack');
      const publicKey = paystackConfig?.apiKey || LIVE_PAYSTACK_PUBLIC_KEY;

      const initResult = await initializePaystackCheckout({
        email: currentUser.email || 'customer@simsdey.com',
        amountUsd: priceUsd,
        purpose: 'number',
        planName: `Virtual Line: ${selectedNumberToRent.phoneNumber} (${selectedPeriod.toUpperCase()})`,
        countryCode: selectedNumberToRent.countryCode,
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
              { display_name: 'Product', variable_name: 'product', value: `Virtual Line (${selectedNumberToRent.phoneNumber})` },
              { display_name: 'Billing Period', variable_name: 'billing_period', value: selectedPeriod },
              { display_name: 'User ID', variable_name: 'user_id', value: currentUser.uid },
            ],
          },
          callback: function (response) {
            setIsRenting(true);
            (async () => {
              try {
                await rentPhoneNumber({
                  userId: currentUser.uid,
                  userEmail: currentUser.email,
                  number: selectedNumberToRent,
                  billingPeriod: selectedPeriod,
                  paymentMethod: 'paystack',
                  paystackReference: response.reference || initResult.reference,
                  amountInGhs: initResult.amountGhs,
                });

                const rentedNum = selectedNumberToRent;
                setSelectedNumberToRent(null);
                setActiveTab('rented');
                setActiveNumberItem(rentedNum);
                setAppModalReason('rental_complete');
                setAppModalOpen(true);

                confetti({
                  particleCount: 80,
                  spread: 90,
                  colors: ['#84cc16', '#22c55e', '#ffffff'],
                });
              } catch (err) {
                console.error('[Paystack Number Provision Error]', err);
                setActionError(`Number rental error: ${err.message}`);
              } finally {
                setIsRenting(false);
              }
            })();
          },
          onClose: function () {
            setIsRenting(false);
          },
        });
        handler.openIframe();
      } else if (initResult.authorizationUrl) {
        window.location.href = initResult.authorizationUrl;
      } else {
        throw new Error('Paystack gateway could not be loaded.');
      }
    } catch (e) {
      setActionError(e.message || 'Rental initialization failed.');
    } finally {
      setIsRenting(false);
    }
  };

  // Filter available numbers by selected capability
  const filteredAvailableNumbers = availableNumbers.filter((n) => {
    if (selectedCapability === 'all') return true;
    return n.capability === selectedCapability;
  });

  return (
    <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-10">
      
      {/* Page Header */}
      <div className="flex flex-col md:flex-row md:items-end justify-between gap-6 mb-8">
        <div>
          <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-brand-500/10 border border-brand-500/30 text-brand-400 text-xs font-bold uppercase tracking-wider mb-3">
            <Smartphone className="w-3.5 h-3.5" />
            Dedicated Virtual Lines & SMS Reception
          </div>
          <h1 className="text-3xl sm:text-5xl font-display font-extrabold text-white tracking-tight">
            Virtual Phone Numbers
          </h1>
          <p className="mt-2 text-slate-300 text-sm sm:text-base max-w-2xl">
            Rent dedicated monthly phone numbers with non-VoIP carrier routes in 30+ countries for two-way SMS, calls, and business use.
          </p>
        </div>

        {/* Quick CTA to Verify (Quick OTP) */}
        <div className="p-4 rounded-2xl bg-obsidian-card border border-brand-500/30 flex items-center gap-4">
          <div>
            <span className="text-[11px] font-extrabold text-brand-400 uppercase tracking-wider block">
              Only need a 1-time verification code?
            </span>
            <span className="text-xs text-slate-300">
              Use our instant 15-minute OTP tool for $0.66 - $0.95.
            </span>
          </div>
          <Link
            to="/verify"
            className="px-4 py-2 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all shrink-0 shadow-md shadow-brand-500/20"
          >
            Quick Verify &gt;
          </Link>
        </div>
      </div>

      {/* Tabs */}
      <div className="flex bg-obsidian-card border border-obsidian-border rounded-2xl p-1 mb-8 max-w-md">
        <button
          onClick={() => setActiveTab('rented')}
          className={`flex-1 py-2.5 rounded-xl text-xs font-bold transition-all ${
            activeTab === 'rented'
              ? 'bg-brand-500 text-obsidian-bg shadow-md font-extrabold'
              : 'text-slate-400 hover:text-white'
          }`}
        >
          My Rented Numbers ({userNumbers.length})
        </button>
        <button
          onClick={() => setActiveTab('catalog')}
          className={`flex-1 py-2.5 rounded-xl text-xs font-bold transition-all ${
            activeTab === 'catalog'
              ? 'bg-brand-500 text-obsidian-bg shadow-md font-extrabold'
              : 'text-slate-400 hover:text-white'
          }`}
        >
          Rent a New Line
        </button>
      </div>

      {/* VIEW: MY RENTED NUMBERS */}
      {activeTab === 'rented' && (
        <div className="space-y-6">
          {userNumbers.length === 0 ? (
            <div className="p-16 text-center rounded-3xl bg-obsidian-card border border-obsidian-border max-w-2xl mx-auto">
              <PhoneCall className="w-12 h-12 text-slate-600 mx-auto mb-4" />
              <h3 className="text-lg font-bold text-white">No virtual numbers rented yet</h3>
              <p className="text-sm text-slate-400 mt-1 max-w-md mx-auto">
                Rent a private second phone number for SMS verification, business calls, and messaging.
              </p>
              <button
                onClick={() => setActiveTab('catalog')}
                className="mt-6 px-6 py-3 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold hover:bg-brand-400 transition-all shadow-lg shadow-brand-500/20 text-xs"
              >
                Browse Available Numbers
              </button>
            </div>
          ) : (
            <div className="grid grid-cols-1 md:grid-cols-2 gap-5">
              {userNumbers.map((num) => (
                <div
                  key={num.id}
                  className="p-6 rounded-3xl bg-obsidian-card border border-brand-500/30 flex flex-col justify-between"
                >
                  <div>
                    <div className="flex items-center justify-between mb-4">
                      <span className="px-3 py-1 rounded-full text-xs font-extrabold bg-emerald-500/10 text-emerald-400 border border-emerald-500/30 flex items-center gap-1.5">
                        <CheckCircle2 className="w-3.5 h-3.5" />
                        ACTIVE LINE
                      </span>
                      <span className="text-xs font-bold text-slate-400 uppercase">
                        {num.billingPeriod || 'Monthly'}
                      </span>
                    </div>

                    <div className="text-2xl font-display font-extrabold text-white tracking-wider font-mono">
                      {num.phoneNumber}
                    </div>

                    <div className="flex items-center gap-2 mt-1 text-xs text-slate-400">
                      <span>{num.countryName || num.countryCode}</span>
                      <span>•</span>
                      <span className="capitalize">{num.numberType || 'Mobile'}</span>
                    </div>

                    <div className="flex flex-wrap gap-2 mt-4">
                      <span className="px-2.5 py-1 rounded-lg bg-emerald-500/10 border border-emerald-500/20 text-[11px] font-bold text-emerald-400">
                        {num.supportsSms !== false ? '✓ SMS Supported' : '✕ No SMS'}
                      </span>
                      <span className="px-2.5 py-1 rounded-lg bg-emerald-500/10 border border-emerald-500/20 text-[11px] font-bold text-emerald-400">
                        {num.supportsVoice !== false ? '✓ Voice Supported' : '✕ No Voice'}
                      </span>
                      <span className="px-2.5 py-1 rounded-lg bg-obsidian-surface border border-obsidian-border text-[11px] font-bold text-slate-300">
                        Tier-1 Carrier
                      </span>
                    </div>
                  </div>

                  <div className="mt-6 pt-4 border-t border-obsidian-border flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                    <span className="text-xs text-slate-400">
                      Auto-renews at {formatPrice(num.purchasePrice || 3.99)}/{num.billingPeriod === 'daily' ? 'day' : num.billingPeriod === 'weekly' ? 'wk' : 'mo'}
                    </span>
                    <div className="flex items-center gap-2">
                      <button
                        onClick={() => {
                          setActiveNumberItem(num);
                          setAppModalReason('call');
                          setAppModalOpen(true);
                        }}
                        className="px-3 py-1.5 rounded-xl bg-obsidian-surface hover:bg-slate-800 text-xs font-bold text-white border border-obsidian-border transition-colors flex items-center gap-1.5"
                        title="Make phone calls using the Simsdey mobile app"
                      >
                        <PhoneCall className="w-3.5 h-3.5 text-brand-400" />
                        <span>Call</span>
                      </button>

                      <button
                        onClick={() => {
                          setActiveNumberItem(num);
                          setAppModalReason('sms');
                          setAppModalOpen(true);
                        }}
                        className="px-3 py-1.5 rounded-xl bg-obsidian-surface hover:bg-slate-800 text-xs font-bold text-white border border-obsidian-border transition-colors flex items-center gap-1.5"
                        title="Send & receive SMS using the Simsdey mobile app"
                      >
                        <MessageSquare className="w-3.5 h-3.5 text-brand-400" />
                        <span>SMS</span>
                      </button>

                      <button
                        onClick={() => handleCopy(num.phoneNumber, num.id)}
                        className="px-3 py-1.5 rounded-xl bg-obsidian-surface hover:bg-slate-800 text-xs font-bold text-brand-400 border border-obsidian-border transition-colors flex items-center gap-1.5"
                      >
                        {copiedId === num.id ? (
                          <>
                            <Check className="w-3.5 h-3.5" />
                            <span>Copied!</span>
                          </>
                        ) : (
                          <>
                            <Copy className="w-3.5 h-3.5" />
                            <span>Copy</span>
                          </>
                        )}
                      </button>
                    </div>
                  </div>
                </div>
              ))}
            </div>
          )}
        </div>
      )}

      {/* VIEW: CATALOG (TELNYX LIVE NUMBERS) */}
      {activeTab === 'catalog' && (
        <div className="space-y-6">
          {/* Mobile App Requirement Notice */}
          <div className="p-4 sm:p-5 rounded-2xl bg-gradient-to-r from-brand-500/15 via-obsidian-card to-obsidian-card border border-brand-500/30 flex flex-col sm:flex-row sm:items-center justify-between gap-4 shadow-lg">
            <div className="flex items-center gap-3.5">
              <div className="p-2.5 rounded-xl bg-brand-500/20 text-brand-400 shrink-0">
                <Smartphone className="w-5 h-5" />
              </div>
              <div>
                <span className="font-bold text-white text-xs sm:text-sm block">
                  Simsdey Mobile App Required for Calls & 2-Way SMS
                </span>
                <span className="text-slate-400 text-[11px] sm:text-xs mt-0.5 block max-w-xl">
                  You can browse, rent, and manage virtual phone numbers here on web. To dial outbound phone calls, answer calls, and send/read 2-way SMS messages, you need the official Simsdey Mobile App.
                </span>
              </div>
            </div>
            <div className="flex items-center gap-2 shrink-0">
              <a
                href={downloadLinks.appStoreUrl || 'https://apps.apple.com/app/simsdey'}
                target="_blank"
                rel="noopener noreferrer"
                className="px-3.5 py-2 rounded-xl bg-black border border-white/20 hover:border-brand-500 text-white text-xs font-bold transition-all flex items-center gap-1.5 shadow-sm"
              >
                <span>🍏 App Store</span>
              </a>
              <a
                href={downloadLinks.playStoreUrl || 'https://play.google.com/store/apps/details?id=com.simsdey.app'}
                target="_blank"
                rel="noopener noreferrer"
                className="px-3.5 py-2 rounded-xl bg-black border border-white/20 hover:border-brand-500 text-white text-xs font-bold transition-all flex items-center gap-1.5 shadow-sm"
              >
                <span>▶ Google Play</span>
              </a>
            </div>
          </div>

          {/* Destination Selector & Capability Chips */}
          <div className="p-4 sm:p-5 rounded-2xl bg-obsidian-card border border-obsidian-border space-y-4">
            {/* Country Selector Dropdown (matches lib/features/numbers/screens/number_marketplace_screen.dart lines 73-111) */}
            <div className="flex flex-col sm:flex-row sm:items-center gap-3">
              <span className="text-xs font-semibold text-slate-300 shrink-0">
                Destination:
              </span>
              <div className="relative flex-1 max-w-sm">
                <select
                  value={selectedCountry.code}
                  onChange={(e) => {
                    const found = DESTINATION_COUNTRIES.find((c) => c.code === e.target.value);
                    if (found) setSelectedCountry(found);
                  }}
                  className="w-full px-4 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-bold focus:outline-none focus:border-brand-500 cursor-pointer appearance-none pr-10 shadow-sm"
                >
                  {DESTINATION_COUNTRIES.map((c) => (
                    <option key={c.code} value={c.code} className="bg-obsidian-card text-white py-1">
                      {c.flag} {c.name} ({c.prefix})
                    </option>
                  ))}
                </select>
                <ChevronDown className="absolute right-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-slate-400 pointer-events-none" />
              </div>
            </div>

            {/* Capability Filter Chips (matches lib/features/numbers/screens/number_marketplace_screen.dart lines 115-150) */}
            <div className="flex flex-col sm:flex-row sm:items-center gap-3 pt-3 border-t border-obsidian-border/50">
              <span className="text-xs font-bold text-slate-400 uppercase tracking-wider shrink-0">
                Capability:
              </span>
              <div className="flex items-center gap-2 overflow-x-auto pb-1 scrollbar-none">
                {CAPABILITY_FILTERS.map((cap) => (
                  <button
                    key={cap.id}
                    onClick={() => setSelectedCapability(cap.id)}
                    className={`px-3 py-1.5 rounded-xl text-xs font-bold whitespace-nowrap transition-all ${
                      selectedCapability === cap.id
                        ? 'bg-brand-500/20 text-brand-400 border border-brand-500/40 font-extrabold'
                        : 'bg-obsidian-surface text-slate-400 hover:text-white border border-obsidian-border'
                    }`}
                  >
                    {cap.label}
                  </button>
                ))}
              </div>
            </div>
          </div>

          {/* Numbers Grid */}
          {isLoadingAvailable ? (
            <div className="py-20 text-center bg-obsidian-card rounded-3xl border border-obsidian-border">
              <RefreshCw className="w-8 h-8 text-brand-400 animate-spin mx-auto mb-3" />
              <p className="text-sm font-bold text-slate-300">Searching Telnyx carrier inventories...</p>
            </div>
          ) : (
            <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-5">
              {filteredAvailableNumbers.map((num) => (
                <div
                  key={num.id}
                  className="p-6 rounded-3xl bg-obsidian-card border border-obsidian-border hover:border-brand-500/40 transition-all flex flex-col justify-between group shadow-lg"
                >
                  <div>
                    <div className="flex items-center justify-between mb-3">
                      <span className="text-xs font-bold text-slate-400 flex items-center gap-1.5">
                        <span>{selectedCountry.flag}</span>
                        <span>{num.countryName}</span>
                        <span className="text-[10px] px-1.5 py-0.5 rounded bg-obsidian-surface text-slate-300 font-semibold capitalize">
                          {num.numberType}
                        </span>
                      </span>
                      <span className="px-2 py-0.5 rounded-full text-[10px] font-extrabold bg-brand-500/20 text-brand-400">
                        AVAILABLE
                      </span>
                    </div>

                    <div className="text-xl font-mono font-extrabold text-white mt-1 group-hover:text-brand-400 transition-colors">
                      {num.phoneNumber}
                    </div>

                    <div className="flex flex-wrap gap-2 mt-4">
                      <span className="px-2 py-0.5 rounded-md bg-emerald-500/10 text-[10px] font-bold text-emerald-400 border border-emerald-500/20">
                        {num.supportsSms ? '✓ SMS Supported' : '✕ No SMS'}
                      </span>
                      <span className="px-2 py-0.5 rounded-md bg-emerald-500/10 text-[10px] font-bold text-emerald-400 border border-emerald-500/20">
                        {num.supportsVoice ? '✓ Voice Supported' : '✕ No Voice'}
                      </span>
                    </div>
                  </div>

                  <div className="mt-6 pt-4 border-t border-obsidian-border flex items-center justify-between">
                    <div>
                      <div className="text-base font-extrabold text-brand-400">
                        {formatPrice(num.monthlyPrice)}
                        <span className="text-xs text-slate-400 font-normal">/mo</span>
                      </div>
                      <span className="text-[10px] text-slate-400 block font-mono">
                        or {formatPrice(num.weeklyPrice)}/wk
                      </span>
                    </div>

                    <button
                      onClick={() => handleOpenRentalPlans(num)}
                      className="px-4 py-2 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all shadow-md shadow-brand-500/10 flex items-center gap-1"
                    >
                      <span>Get Number</span>
                      <ArrowRight className="w-3.5 h-3.5" />
                    </button>
                  </div>
                </div>
              ))}
            </div>
          )}

          {!isLoadingAvailable && filteredAvailableNumbers.length === 0 && (
            <div className="text-center py-16 bg-obsidian-card rounded-2xl border border-obsidian-border">
              <PhoneCall className="w-10 h-10 text-slate-500 mx-auto mb-3" />
              <h3 className="text-base font-bold text-white">No numbers match this capability</h3>
              <p className="text-xs text-slate-400 mt-1">
                Try selecting "All Capabilities" or choose another country.
              </p>
            </div>
          )}
        </div>
      )}

      {/* RENTAL PRICING PLANS MODAL (Matches lib/features/numbers/screens/number_pricing_plans_screen.dart 1-to-1) */}
      {selectedNumberToRent && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-sm animate-fade-in">
          <div className="w-full max-w-lg bg-obsidian-card border border-obsidian-border rounded-3xl p-6 sm:p-8 shadow-2xl relative max-h-[90vh] overflow-y-auto">
            <button
              onClick={() => setSelectedNumberToRent(null)}
              className="absolute top-5 right-5 text-slate-400 hover:text-white"
            >
              <X className="w-6 h-6" />
            </button>

            <div className="text-center">
              <div className="w-14 h-14 rounded-2xl bg-brand-500/10 border border-brand-500/30 text-brand-400 flex items-center justify-center mx-auto mb-3">
                <Smartphone className="w-7 h-7" />
              </div>
              <h2 className="text-2xl font-extrabold text-white">Rental Pricing Plans</h2>
              <p className="text-xs text-slate-400 mt-1">
                Choose your billing duration for {selectedNumberToRent.phoneNumber}
              </p>
            </div>

            {/* Number Identity Banner */}
            <div className="mt-5 p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border flex items-center justify-between">
              <div>
                <span className="text-[11px] font-bold text-slate-400 uppercase tracking-wider block">
                  Dedicated Line
                </span>
                <span className="text-lg font-mono font-extrabold text-white">
                  {selectedNumberToRent.phoneNumber}
                </span>
                <span className="text-xs text-slate-400 block mt-0.5">
                  {selectedNumberToRent.countryName} • Tier-1 Telnyx Route
                </span>
              </div>
              <span className="px-2.5 py-1 rounded-full text-xs font-bold bg-emerald-500/10 text-emerald-400 border border-emerald-500/20">
                ✓ Verified
              </span>
            </div>

            {/* Billing Period Selector (Monthly $3.99, Weekly $1.50, Daily $0.35) */}
            <div className="mt-5 space-y-3">
              <span className="text-xs font-bold text-slate-300 uppercase tracking-wider block">
                Select Billing Duration:
              </span>

              {/* Monthly Plan */}
              <div
                onClick={() => setSelectedPeriod('monthly')}
                className={`p-4 rounded-2xl border cursor-pointer transition-all flex items-center justify-between ${
                  selectedPeriod === 'monthly'
                    ? 'bg-brand-500/10 border-brand-500 shadow-md shadow-brand-500/10'
                    : 'bg-obsidian-surface border-obsidian-border hover:border-slate-600'
                }`}
              >
                <div className="flex items-center gap-3">
                  <div className={`w-5 h-5 rounded-full border-2 flex items-center justify-center ${
                    selectedPeriod === 'monthly' ? 'border-brand-500 bg-brand-500' : 'border-slate-500'
                  }`}>
                    {selectedPeriod === 'monthly' && <div className="w-2 h-2 rounded-full bg-obsidian-bg" />}
                  </div>
                  <div>
                    <div className="flex items-center gap-2">
                      <span className="text-sm font-bold text-white">Monthly (30 Days)</span>
                      <span className="px-2 py-0.5 rounded-full text-[10px] font-extrabold bg-brand-500 text-obsidian-bg">
                        BEST VALUE
                      </span>
                    </div>
                    <span className="text-xs text-slate-400">Save 40% compared to daily renewal</span>
                  </div>
                </div>
                <div className="text-right">
                  <span className="text-lg font-extrabold text-brand-400 font-mono">
                    {formatPrice(selectedNumberToRent.monthlyPrice || 3.99)}
                  </span>
                  <span className="text-[11px] text-slate-400 block font-mono">
                    ≈ {formatGhs(convertUsdToGhs(selectedNumberToRent.monthlyPrice || 3.99))}
                  </span>
                </div>
              </div>

              {/* Weekly Plan */}
              <div
                onClick={() => setSelectedPeriod('weekly')}
                className={`p-4 rounded-2xl border cursor-pointer transition-all flex items-center justify-between ${
                  selectedPeriod === 'weekly'
                    ? 'bg-brand-500/10 border-brand-500 shadow-md shadow-brand-500/10'
                    : 'bg-obsidian-surface border-obsidian-border hover:border-slate-600'
                }`}
              >
                <div className="flex items-center gap-3">
                  <div className={`w-5 h-5 rounded-full border-2 flex items-center justify-center ${
                    selectedPeriod === 'weekly' ? 'border-brand-500 bg-brand-500' : 'border-slate-500'
                  }`}>
                    {selectedPeriod === 'weekly' && <div className="w-2 h-2 rounded-full bg-obsidian-bg" />}
                  </div>
                  <div>
                    <span className="text-sm font-bold text-white">Weekly (7 Days)</span>
                    <span className="text-xs text-slate-400 block">Standard short-term project rental</span>
                  </div>
                </div>
                <div className="text-right">
                  <span className="text-lg font-extrabold text-brand-400 font-mono">
                    {formatPrice(selectedNumberToRent.weeklyPrice || 1.50)}
                  </span>
                  <span className="text-[11px] text-slate-400 block font-mono">
                    ≈ {formatGhs(convertUsdToGhs(selectedNumberToRent.weeklyPrice || 1.50))}
                  </span>
                </div>
              </div>

              {/* Daily Plan */}
              <div
                onClick={() => setSelectedPeriod('daily')}
                className={`p-4 rounded-2xl border cursor-pointer transition-all flex items-center justify-between ${
                  selectedPeriod === 'daily'
                    ? 'bg-brand-500/10 border-brand-500 shadow-md shadow-brand-500/10'
                    : 'bg-obsidian-surface border-obsidian-border hover:border-slate-600'
                }`}
              >
                <div className="flex items-center gap-3">
                  <div className={`w-5 h-5 rounded-full border-2 flex items-center justify-center ${
                    selectedPeriod === 'daily' ? 'border-brand-500 bg-brand-500' : 'border-slate-500'
                  }`}>
                    {selectedPeriod === 'daily' && <div className="w-2 h-2 rounded-full bg-obsidian-bg" />}
                  </div>
                  <div>
                    <span className="text-sm font-bold text-white">Daily (24 Hours)</span>
                    <span className="text-xs text-slate-400 block">Single day temporary virtual line</span>
                  </div>
                </div>
                <div className="text-right">
                  <span className="text-lg font-extrabold text-brand-400 font-mono">
                    {formatPrice(selectedNumberToRent.dailyPrice || 0.35)}
                  </span>
                  <span className="text-[11px] text-slate-400 block font-mono">
                    ≈ {formatGhs(convertUsdToGhs(selectedNumberToRent.dailyPrice || 0.35))}
                  </span>
                </div>
              </div>
            </div>

            {/* Wallet & Gateway Payment Info */}
            {(() => {
              const currentPrice = getSelectedPriceUsd();
              const currentGhs = convertUsdToGhs(currentPrice);
              const hasSufficientWallet = walletBalance >= currentPrice;

              return (
                <>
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

                  {/* Mobile App Callout in Rental Modal */}
                  <div className="mt-3.5 p-3 rounded-xl bg-brand-500/10 border border-brand-500/20 flex items-start gap-2.5 text-xs">
                    <Smartphone className="w-4 h-4 shrink-0 text-brand-400 mt-0.5" />
                    <div>
                      <strong className="text-white block font-semibold">Simsdey Mobile App Required for Calls & SMS:</strong>
                      <span className="text-slate-300 text-[11px] leading-relaxed block mt-0.5">
                        After renting this line, open or install the Simsdey Mobile App on your iPhone or Android to dial outbound calls and send/read 2-way SMS messages.
                      </span>
                    </div>
                  </div>

                  {actionError && (
                    <div className="mt-3 p-3 rounded-xl bg-red-500/10 border border-red-500/30 text-red-400 text-xs font-semibold">
                      {actionError}
                    </div>
                  )}

                  {/* Action Buttons */}
                  <div className="mt-6 flex flex-col gap-3">
                    <button
                      disabled={isRenting}
                      onClick={handleConfirmRental}
                      className="w-full py-3.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold hover:bg-brand-400 transition-all flex items-center justify-center gap-2 shadow-lg shadow-brand-500/20 disabled:opacity-50 text-sm"
                    >
                      {isRenting ? (
                        <>
                          <RefreshCw className="w-5 h-5 animate-spin" />
                          <span>Connecting to Telnyx Carrier...</span>
                        </>
                      ) : hasSufficientWallet ? (
                        <>
                          <Zap className="w-5 h-5" />
                          <span>Pay with Wallet ({formatPrice(currentPrice)})</span>
                        </>
                      ) : (
                        <>
                          <CreditCard className="w-5 h-5" />
                          <span>Make Payment</span>
                        </>
                      )}
                    </button>
                    <button
                      onClick={() => setSelectedNumberToRent(null)}
                      className="w-full py-2 text-xs font-bold text-slate-400 hover:text-white"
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

      {/* Mobile App Required for Calls & Messages Modal */}
      {appModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/85 backdrop-blur-sm animate-fade-in">
          <div className="w-full max-w-md bg-[#0F172A] border border-white/15 rounded-3xl p-6 sm:p-8 shadow-2xl relative">
            <button
              onClick={() => {
                setAppModalOpen(false);
                setActiveNumberItem(null);
              }}
              className="absolute top-5 right-5 text-slate-400 hover:text-white transition-colors"
            >
              <X className="w-6 h-6" />
            </button>

            <div className="w-14 h-14 rounded-2xl bg-brand-500/15 border border-brand-500/30 text-brand-400 flex items-center justify-center mb-4 shadow-lg shadow-brand-500/10">
              {appModalReason === 'sms' ? (
                <MessageSquare className="w-7 h-7" />
              ) : appModalReason === 'rental_complete' ? (
                <CheckCircle2 className="w-7 h-7 text-emerald-400" />
              ) : (
                <PhoneCall className="w-7 h-7" />
              )}
            </div>

            <h3 className="text-xl font-display font-extrabold text-white">
              {appModalReason === 'rental_complete'
                ? 'Line Reserved Successfully!'
                : appModalReason === 'sms'
                ? 'Two-Way SMS on Simsdey App'
                : 'Phone Calling on Simsdey App'}
            </h3>

            <p className="text-xs text-slate-300 mt-1.5 leading-relaxed">
              {appModalReason === 'rental_complete' ? (
                <>
                  Your virtual number <strong className="text-white font-mono">{activeNumberItem?.phoneNumber}</strong> is ready. Download our mobile app to place calls and send/read SMS messages.
                </>
              ) : (
                <>
                  Voice calling and two-way SMS with <strong className="text-white font-mono">{activeNumberItem?.phoneNumber || 'your number'}</strong> are powered by Simsdey's mobile WebRTC engine and push notification services.
                </>
              )}
            </p>

            {/* Feature Highlights */}
            <div className="my-5 p-4 rounded-2xl bg-[#090D16] border border-white/10 space-y-2.5 text-xs">
              <div className="flex items-center gap-2.5 text-slate-300">
                <span className="w-5 h-5 rounded-full bg-brand-500/15 text-brand-400 flex items-center justify-center text-[10px] font-bold shrink-0">✓</span>
                <span>Native WebRTC dialer for crystal-clear outgoing & incoming calls</span>
              </div>
              <div className="flex items-center gap-2.5 text-slate-300">
                <span className="w-5 h-5 rounded-full bg-brand-500/15 text-brand-400 flex items-center justify-center text-[10px] font-bold shrink-0">✓</span>
                <span>Live push notifications for incoming SMS & verification OTPs</span>
              </div>
              <div className="flex items-center gap-2.5 text-slate-300">
                <span className="w-5 h-5 rounded-full bg-brand-500/15 text-brand-400 flex items-center justify-center text-[10px] font-bold shrink-0">✓</span>
                <span>Direct integration with your device's audio & contact book</span>
              </div>
            </div>

            {/* Download Buttons */}
            <div className="space-y-2.5">
              <span className="text-[10px] font-bold text-slate-400 uppercase tracking-wider block mb-1">
                Install Official App:
              </span>
              <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
                {/* Apple App Store */}
                <a
                  href={downloadLinks.appStoreUrl || 'https://apps.apple.com/app/simsdey'}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="flex items-center justify-center gap-2 px-4 py-3 rounded-xl bg-black border border-white/20 hover:border-brand-500/60 hover:bg-neutral-900 transition-all text-white font-bold text-xs shadow-md"
                >
                  <svg className="w-5 h-5 fill-current" viewBox="0 0 24 24">
                    <path d="M18.71 19.5c-.83 1.24-1.71 2.45-3.05 2.47-1.34.03-1.77-.79-3.29-.79-1.53 0-2 .77-3.27.82-1.31.05-2.3-1.32-3.14-2.53C4.25 17 2.94 12.45 4.7 9.39c.87-1.52 2.43-2.48 4.12-2.51 1.28-.02 2.5.87 3.29.87.78 0 2.26-1.07 3.81-.91.65.03 2.47.26 3.64 1.98-.09.06-2.17 1.28-2.15 3.81.03 3.02 2.65 4.03 2.68 4.04-.03.07-.42 1.44-1.38 2.83M15.97 6.37c.62-.75 1.04-1.8 0.92-2.85-.9.04-2 .6-2.65 1.35-.58.66-1.08 1.73-.95 2.75 1.01.08 2.06-.5 2.68-1.25z"/>
                  </svg>
                  <span>App Store</span>
                </a>

                {/* Google Play Store */}
                <a
                  href={downloadLinks.playStoreUrl || 'https://play.google.com/store/apps/details?id=com.simsdey.app'}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="flex items-center justify-center gap-2 px-4 py-3 rounded-xl bg-black border border-white/20 hover:border-brand-500/60 hover:bg-neutral-900 transition-all text-white font-bold text-xs shadow-md"
                >
                  <svg className="w-5 h-5" viewBox="0 0 24 24">
                    <path fill="#4285F4" d="M3.61 2.39L13.9 12.68 3.82 22.76c-.13-.24-.21-.52-.21-.83V2.83c0-.15.02-.3.06-.44h-.06z"/>
                    <path fill="#FBBC04" d="M17.65 8.93l-3.75 3.75 3.75 3.75 4.22-2.42c.87-.5.87-1.32 0-1.82l-4.22-3.26z"/>
                    <path fill="#34A853" d="M3.82 22.76l10.08-10.08 3.75 3.75-12.44 7.15c-.47.27-.96.22-1.39-.82z"/>
                    <path fill="#EA4335" d="M3.61 2.39c.43-1.04.92-1.09 1.39-.82l12.65 7.36-3.75 3.75L3.61 2.39z"/>
                  </svg>
                  <span>Google Play</span>
                </a>
              </div>
            </div>

            <button
              onClick={() => {
                setAppModalOpen(false);
                setActiveNumberItem(null);
              }}
              className="w-full mt-5 py-2.5 rounded-xl bg-white/10 hover:bg-white/15 text-white font-bold text-xs transition-colors"
            >
              Close
            </button>
          </div>
        </div>
      )}
    </div>
  );
}
