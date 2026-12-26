import React, { useState, useEffect } from 'react';
import { useSearchParams } from 'react-router-dom';
import { 
  Globe, 
  Search, 
  Wifi, 
  Clock, 
  ChevronRight, 
  RefreshCw, 
  X, 
  MapPin, 
  Zap, 
  Radio, 
  Check, 
  Smartphone,
  SlidersHorizontal
} from 'lucide-react';
import confetti from 'canvas-confetti';
import { ALL_COUNTRIES, getCountryMedia, findMatchingCountry } from '../data/countries';
import { fetchEsimPlansWithSource, clearEsimPlansCache } from '../services/telecomService';
import { formatDataAllowance } from '../utils/formatters';
import { useAuth } from '../context/AuthContext';
import AuthModal from '../components/AuthModal';
import PaystackPaymentModal from '../components/PaystackPaymentModal';
import ESimInstallModal from '../components/ESimInstallModal';
import MyEsimsModal from '../components/MyEsimsModal';
import useIsMobileViewport from '../hooks/useIsMobileViewport';
import MobileAppBar from '../components/mobile/MobileAppBar';

/**
 * EsimMarketplacePage
 * 1-to-1 Web implementation of Flutter:
 * - lib/features/esim/screens/country_esim_plans_screen.dart
 * - lib/features/esim/screens/esim_marketplace_screen.dart
 * - lib/features/esim/screens/esim_country_screen.dart
 */
export default function EsimMarketplacePage() {
  const isMobile = useIsMobileViewport();
  const [searchParams, setSearchParams] = useSearchParams();
  const [mobileStep, setMobileStep] = useState(() =>
    searchParams.get('country') || searchParams.get('q') ? 'plans' : 'countries'
  );

  // Helper to resolve country from query params (?country=GH or ?q=Ghana)
  const resolveCountryFromParams = () => {
    const countryParam = searchParams.get('country');
    const qParam = searchParams.get('q');
    const query = countryParam || qParam;
    if (query) {
      const match = findMatchingCountry(query);
      if (match) return match;
    }
    return ALL_COUNTRIES.find((c) => c.code === 'US') || ALL_COUNTRIES[0];
  };

  // Selected Country
  const [selectedCountry, setSelectedCountry] = useState(resolveCountryFromParams);

  // Filter country search input to match query
  const [countrySearch, setCountrySearch] = useState(() => {
    const qParam = searchParams.get('q') || searchParams.get('country');
    if (qParam) {
      const match = findMatchingCountry(qParam);
      return match ? match.name : qParam;
    }
    return '';
  });

  // Synchronize when searchParams change (e.g. from homepage search navigation)
  useEffect(() => {
    const countryParam = searchParams.get('country');
    const qParam = searchParams.get('q');
    const query = countryParam || qParam;
    if (query) {
      const match = findMatchingCountry(query);
      if (match) {
        setSelectedCountry(match);
        setCountrySearch(match.name);
      }
    }
  }, [searchParams]);

  const [selectedCategory, setSelectedCategory] = useState(null); // null = 'All Plans', 'local', 'regional', 'global'
  const [plans, setPlans] = useState([]);
  const [catalogSource, setCatalogSource] = useState('live_api'); // 'live_api' | 'error'
  const [catalogDiagnostic, setCatalogDiagnostic] = useState('');
  const [reloadNonce, setReloadNonce] = useState(0);
  const [isLoadingPlans, setIsLoadingPlans] = useState(false);
  const [fetchError, setFetchError] = useState(null);

  // Modals
  const [authModalOpen, setAuthModalOpen] = useState(false);
  const [selectedPlanForPayment, setSelectedPlanForPayment] = useState(null);
  const [activeInstalledOrder, setActiveInstalledOrder] = useState(null);
  const [myEsimsOpen, setMyEsimsOpen] = useState(false);
  const [showNetworkSheet, setShowNetworkSheet] = useState(false);

  const { currentUser, walletBalance, formatPrice, providerConfigsVersion } = useAuth();

  // Filter countries matching Flutter esim_country_screen.dart
  const filteredCountries = ALL_COUNTRIES.filter((c) => {
    if (!countrySearch.trim()) return true;
    const q = countrySearch.trim().toLowerCase();
    return c.name.toLowerCase().includes(q) || c.code.toLowerCase().includes(q);
  });

  // Country Media
  const media = getCountryMedia(selectedCountry.code, selectedCountry.name);

  // Fetch plans from live carrier API matching Flutter CountryEsimPlansScreen
  useEffect(() => {
    let isMounted = true;
    setIsLoadingPlans(true);
    setFetchError(null);

    fetchEsimPlansWithSource(selectedCountry.code, selectedCountry.name)
      .then((res) => {
        if (isMounted) {
          setPlans(res?.plans || []);
          setCatalogSource(res?.source || 'error');
          setCatalogDiagnostic(res?.diagnostic || '');
          setIsLoadingPlans(false);
        }
      })
      .catch((err) => {
        if (isMounted) {
          console.error('[EsimMarketplacePage] Fetch error:', err);
          setFetchError(err.message || 'Error loading plans');
          setPlans([]);
          setCatalogSource('error');
          setIsLoadingPlans(false);
        }
      });

    return () => { isMounted = false; };
  }, [selectedCountry, providerConfigsVersion, reloadNonce]);

  // Handle plan selection for checkout (open full price breakdown even before sign-in)
  const handleSelectPlan = (plan) => {
    setSelectedPlanForPayment({
      ...plan,
      countryName: selectedCountry.name,
      flag: selectedCountry.flag,
    });
  };

  // On payment success: trigger celebratory confetti & show ESimInstallModal
  const handlePaymentSuccess = (order) => {
    confetti({
      particleCount: 80,
      spread: 70,
      origin: { y: 0.6 },
      colors: ['#84cc16', '#a3e635', '#ffffff'],
    });
    setActiveInstalledOrder(order);
  };

  // Filter plans by category chip
  const displayedPlans = plans.filter((p) => {
    if (!selectedCategory) return true;
    return p.category === selectedCategory;
  });

  if (isMobile) {
    return (
      <div className="min-h-screen bg-[#090D16] text-slate-100 pb-10">
        <MobileAppBar
          title={
            mobileStep === 'countries'
              ? 'Available Countries'
              : `${selectedCountry.flag} ${selectedCountry.name}`
          }
          onBack={
            mobileStep === 'plans'
              ? () => {
                  setMobileStep('countries');
                  setSearchParams({});
                }
              : undefined
          }
          fallbackTo="/"
          actions={
            <button
              type="button"
              onClick={() => setMyEsimsOpen(true)}
              className="px-3 py-1.5 rounded-xl bg-[#131D31] border border-[#1E293B] text-white font-bold text-xs flex items-center gap-1.5"
            >
              <Smartphone className="w-3.5 h-3.5 text-brand-400" />
              <span>My eSIMs</span>
            </button>
          }
        />

        {mobileStep === 'countries' ? (
          <div className="px-4 py-3 space-y-3 max-w-lg mx-auto">
            {/* Search Bar (matches Flutter ESimCountryScreen) */}
            <div className="relative">
              <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" aria-hidden="true" />
              <input
                type="text"
                placeholder="Search country or region (e.g. USA, UK, Japan)..."
                value={countrySearch}
                onChange={(e) => setCountrySearch(e.target.value)}
                className="w-full bg-[#131D31] border border-[#1E293B] rounded-xl pl-10 pr-9 py-3 text-xs text-white placeholder-slate-400 focus:outline-none focus:border-brand-500"
              />
              {countrySearch && (
                <button
                  type="button"
                  onClick={() => setCountrySearch('')}
                  aria-label="Clear search"
                  className="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-white"
                >
                  <X className="w-4 h-4" />
                </button>
              )}
            </div>

            <div className="text-[11px] font-semibold text-slate-400 px-1">
              {filteredCountries.length} Destinations Available
            </div>

            <div className="divide-y divide-[#1E293B] rounded-2xl bg-[#131D31] border border-[#1E293B] overflow-hidden">
              {filteredCountries.length === 0 ? (
                <div className="py-12 text-center px-4 text-xs text-slate-400">
                  No destinations found for &ldquo;{countrySearch}&rdquo;.
                </div>
              ) : (
                filteredCountries.map((c) => (
                  <button
                    key={c.code}
                    type="button"
                    onClick={() => {
                      setSelectedCountry(c);
                      setSearchParams({ country: c.code });
                      setMobileStep('plans');
                    }}
                    className="w-full px-4 py-3.5 flex items-center justify-between gap-3 text-left hover:bg-white/5 active:bg-white/10 transition-colors"
                  >
                    <div className="flex items-center gap-3 min-w-0">
                      <span className="text-2xl leading-none shrink-0">{c.flag}</span>
                      <div className="min-w-0">
                        <div className="text-sm font-bold text-white truncate">{c.name}</div>
                        <div className="text-[11px] text-slate-400 truncate">
                          {c.code} • 4G / 5G High-Speed Coverage
                        </div>
                      </div>
                    </div>
                    <ChevronRight className="w-4 h-4 text-slate-400 shrink-0" />
                  </button>
                ))
              )}
            </div>
          </div>
        ) : (
          <div className="px-4 py-4 space-y-4 max-w-lg mx-auto">
            {/* Compact Country Hero */}
            <div className="relative rounded-2xl overflow-hidden border border-[#1E293B] h-40 flex flex-col justify-between p-4">
              <div
                className="absolute inset-0 bg-cover bg-center opacity-50"
                style={{ backgroundImage: `url(${media.imageUrl || '/hero-bg-v2.jpg'})` }}
              />
              <div className="absolute inset-0 bg-gradient-to-t from-black via-black/65 to-black/30" />
              <div className="relative z-10 flex items-center justify-between gap-2">
                <span className="px-2.5 py-1 rounded-full bg-black/60 border border-white/20 text-[10px] font-semibold text-white flex items-center gap-1">
                  <MapPin className="w-3 h-3 text-emerald-400" />
                  {media.landmarkName || `${selectedCountry.name} Roaming`}
                </span>
                <span className="px-2.5 py-1 rounded-full bg-black/60 border border-white/20 text-[10px] font-bold text-emerald-400 flex items-center gap-1">
                  <Wifi className="w-3 h-3" />
                  {media.speed}
                </span>
              </div>
              <div className="relative z-10 flex items-center justify-between gap-2">
                <div className="flex items-center gap-2.5 min-w-0">
                  <span className="text-3xl shrink-0">{selectedCountry.flag}</span>
                  <div className="min-w-0">
                    <h2 className="font-display font-extrabold text-xl text-white truncate">
                      {selectedCountry.name}
                    </h2>
                    <p className="text-[11px] text-emerald-400 font-semibold truncate">
                      {media.network || 'Tier-1 Local Carriers'}
                    </p>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => setMobileStep('countries')}
                  className="px-2.5 py-1.5 rounded-lg bg-white/10 text-[11px] font-bold text-white shrink-0"
                >
                  Change
                </button>
              </div>
            </div>

            {/* Category Chips */}
            <div className="flex gap-1.5 overflow-x-auto pb-1 scrollbar-none">
              {[
                { label: 'All Plans', value: null },
                { label: 'Local', value: 'local' },
                { label: 'Regional', value: 'regional' },
                { label: 'Global', value: 'global' },
              ].map((chip) => (
                <button
                  key={chip.label}
                  type="button"
                  onClick={() => setSelectedCategory(chip.value)}
                  className={`px-3.5 py-1.5 rounded-full text-xs font-bold whitespace-nowrap transition-all ${
                    selectedCategory === chip.value
                      ? 'bg-brand-500 text-obsidian-bg'
                      : 'bg-[#131D31] border border-[#1E293B] text-slate-300'
                  }`}
                >
                  {chip.label}
                </button>
              ))}
            </div>

            {/* Plans List */}
            {isLoadingPlans ? (
              <div className="py-16 flex justify-center">
                <div className="w-7 h-7 rounded-full border-2 border-brand-500 border-t-transparent animate-spin" />
              </div>
            ) : fetchError || displayedPlans.length === 0 ? (
              <div className="p-8 rounded-2xl bg-[#131D31] border border-[#1E293B] text-center space-y-3">
                <p className="text-xs text-slate-300">
                  {fetchError || catalogDiagnostic || `No live eSIM plans available for ${selectedCountry.name} right now.`}
                </p>
                <button
                  type="button"
                  onClick={() => {
                    clearEsimPlansCache();
                    setReloadNonce((n) => n + 1);
                  }}
                  className="px-4 py-2 rounded-xl bg-brand-500 text-obsidian-bg font-bold text-xs inline-flex items-center gap-1.5"
                >
                  <RefreshCw className="w-3.5 h-3.5" />
                  Retry
                </button>
              </div>
            ) : (
              <div className="space-y-3">
                {displayedPlans.map((plan) => (
                  <div
                    key={plan.id}
                    className="p-4 rounded-2xl bg-[#131D31] border border-[#1E293B] flex items-center justify-between gap-3"
                  >
                    <div className="min-w-0 flex-1 space-y-1">
                      <div className="flex items-center gap-2">
                        <span className="font-display font-extrabold text-lg text-white">
                          {formatDataAllowance(plan.dataAllowanceMb)}
                        </span>
                        <span className="px-2 py-0.5 rounded-full bg-brand-500/15 text-brand-400 text-[10px] font-bold uppercase">
                          {plan.validityDays} Days
                        </span>
                      </div>
                      <div className="text-xs text-slate-300 truncate">{plan.name}</div>
                      <div className="text-[11px] text-slate-400 flex items-center gap-2">
                        <span>{plan.speed || '4G/5G LTE'}</span>
                        <span>•</span>
                        <span>Data Only</span>
                      </div>
                    </div>

                    <button
                      type="button"
                      onClick={() => handleSelectPlan(plan)}
                      className="px-4 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs shrink-0 shadow-md shadow-brand-500/15 active:scale-95 transition-transform"
                    >
                      {formatPrice(plan.price)}
                    </button>
                  </div>
                ))}
              </div>
            )}
          </div>
        )}

        <AuthModal isOpen={authModalOpen} onClose={() => setAuthModalOpen(false)} />
        <PaystackPaymentModal
          isOpen={Boolean(selectedPlanForPayment)}
          onClose={() => setSelectedPlanForPayment(null)}
          plan={selectedPlanForPayment}
          onSuccess={handlePaymentSuccess}
        />
        <ESimInstallModal
          isOpen={Boolean(activeInstalledOrder)}
          onClose={() => setActiveInstalledOrder(null)}
          order={activeInstalledOrder}
        />
        <MyEsimsModal isOpen={myEsimsOpen} onClose={() => setMyEsimsOpen(false)} />
      </div>
    );
  }

  return (
    <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8 sm:py-10">
      
      {/* Top App Bar Header (Matching Flutter esim_marketplace_screen.dart lines 74-84) */}
      <div className="flex items-center justify-between pb-6 mb-8 border-b border-obsidian-border/70">
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 rounded-2xl bg-brand-500/10 border border-brand-500/20 text-brand-400 flex items-center justify-center">
            <Globe className="w-5 h-5" />
          </div>
          <div>
            <h1 className="font-display font-extrabold text-2xl sm:text-3xl text-white">
              Buy Travel eSIM Online
            </h1>
            <p className="text-xs text-slate-400 mt-0.5">
              190+ Countries • Instant Digital eSIM QR Delivery • Zero Roaming Fees
            </p>
          </div>
        </div>

        {/* Top-Right Action: 'My eSIMs' (Matching Flutter line 80) */}
        <button
          onClick={() => setMyEsimsOpen(true)}
          className="px-4 py-2.5 rounded-xl bg-obsidian-card border border-obsidian-border hover:border-brand-500/50 text-white font-bold text-xs flex items-center gap-2 transition-all hover:bg-obsidian-surface"
        >
          <Smartphone className="w-4 h-4 text-brand-400" />
          <span>My eSIMs</span>
        </button>
      </div>

      {/* Main Grid: Left Destination Selector / Right Country Plans View */}
      <div className="grid grid-cols-1 lg:grid-cols-12 gap-8 items-start">
        
        {/* LEFT COLUMN: Available Countries Selector (Matching Flutter esim_country_screen.dart) */}
        <div className="lg:col-span-4 bg-obsidian-card border border-obsidian-border rounded-[28px] p-5 sticky top-24">
          
          <div className="mb-3">
            <h2 className="text-xs font-black uppercase tracking-wider text-slate-400 mb-2">
              Available Countries
            </h2>

            {/* Search Country Bar (Matching Flutter line 67) */}
            <div className="relative mb-3">
              <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" aria-hidden="true" />
              <label htmlFor="esim-country-search" className="sr-only">
                Search destination country or region
              </label>
              <input
                id="esim-country-search"
                type="text"
                placeholder="Search country or region (e.g. USA, UK, Japan)..."
                value={countrySearch}
                onChange={(e) => setCountrySearch(e.target.value)}
                className="w-full bg-obsidian-surface border border-obsidian-border rounded-xl pl-10 pr-4 py-2.5 text-xs text-white placeholder-slate-400 focus:outline-none focus:border-brand-500 transition-colors"
              />
              {countrySearch && (
                <button
                  type="button"
                  onClick={() => {
                    setCountrySearch('');
                    setSearchParams({});
                  }}
                  className="absolute right-3 top-1/2 -translate-y-1/2 text-slate-300 hover:text-white"
                  title="Clear search"
                  aria-label="Clear country search"
                >
                  <X className="w-3.5 h-3.5" />
                </button>
              )}
            </div>

            {/* Active search filter notice */}
            {countrySearch && (
              <div className="flex items-center justify-between px-3 py-2 mb-2 rounded-xl bg-brand-500/10 border border-brand-500/30 text-xs">
                <span className="text-[11px] font-bold text-brand-400 truncate">
                  Filtered: "{countrySearch}"
                </span>
                <button
                  onClick={() => {
                    setCountrySearch('');
                    setSearchParams({});
                  }}
                  className="text-[10px] font-bold text-slate-300 hover:text-white underline shrink-0 ml-2 cursor-pointer"
                >
                  Show all 190+
                </button>
              </div>
            )}

            {/* Country Count Indicator (Matching Flutter line 108: '${filteredCountries.length} Destinations Available') */}
            <div className="flex items-center justify-between text-[11px] font-semibold text-slate-400 px-1 mb-2">
              <span>{filteredCountries.length} Destination{filteredCountries.length !== 1 ? 's' : ''} Available</span>
            </div>

            {/* Category Filter Chips (Matching Flutter esim_marketplace_screen.dart lines 119-125) */}
            <div className="flex gap-1.5 overflow-x-auto pb-2 scrollbar-none mb-3">
              {[
                { label: 'All Plans', value: null },
                { label: 'Local', value: 'local' },
                { label: 'Regional', value: 'regional' },
                { label: 'Global', value: 'global' },
              ].map((chip) => (
                <button
                  key={chip.label}
                  onClick={() => setSelectedCategory(chip.value)}
                  className={`px-3 py-1.5 rounded-lg text-xs font-bold whitespace-nowrap transition-all ${
                    selectedCategory === chip.value
                      ? 'bg-brand-500 text-obsidian-bg'
                      : 'bg-obsidian-surface text-slate-400 hover:text-white'
                  }`}
                >
                  {chip.label}
                </button>
              ))}
            </div>

            {/* Countries List */}
            <div className="space-y-1 max-h-[460px] overflow-y-auto pr-1">
              {filteredCountries.length === 0 ? (
                <div className="py-8 text-center px-4">
                  <p className="text-xs text-slate-400">No destinations found for "{countrySearch}".</p>
                  <button
                    onClick={() => {
                      setCountrySearch('');
                      setSearchParams({});
                    }}
                    className="mt-2 text-xs font-bold text-brand-400 hover:underline cursor-pointer"
                  >
                    View all 190+ countries
                  </button>
                </div>
              ) : (
                filteredCountries.map((c) => {
                  const isSelected = selectedCountry.code === c.code;
                  return (
                    <button
                      key={c.code}
                      onClick={() => {
                        setSelectedCountry(c);
                        setSearchParams({ country: c.code });
                      }}
                      className={`w-full p-3 rounded-2xl flex items-center justify-between transition-all ${
                        isSelected
                          ? 'bg-brand-500/20 border border-brand-500 text-white'
                          : 'bg-obsidian-surface/60 hover:bg-obsidian-surface text-slate-300 border border-transparent'
                      }`}
                    >
                      <div className="flex items-center gap-3">
                        <span className="text-2xl">{c.flag}</span>
                        <div className="text-left">
                          <span className="font-bold text-xs sm:text-sm block leading-tight">{c.name}</span>
                          <span className="text-[10px] text-slate-400 font-mono uppercase">{c.code}</span>
                        </div>
                      </div>
                      <ChevronRight className={`w-4 h-4 ${isSelected ? 'text-brand-400' : 'text-slate-400'}`} />
                    </button>
                  );
                })
              )}
            </div>

          </div>
        </div>

        {/* RIGHT COLUMN: Country Plans View (Matching Flutter country_esim_plans_screen.dart) */}
        <div className="lg:col-span-8">
          
          {/* 1. HERO HEADER CONTAINER (Matching Flutter lines 374-615) */}
          <div className="relative rounded-[28px] overflow-hidden border border-obsidian-border mb-6 h-60 sm:h-72 shadow-2xl flex flex-col justify-between p-6">
            
            {/* Background Landmark Image */}
            <div 
              className="absolute inset-0 bg-cover bg-center opacity-50"
              style={{ 
                backgroundImage: `url(${media.imageUrl || '/hero-bg-v2.jpg'})`,
              }}
            />

            {/* Rich Dark Gradient Overlay (Flutter lines 421-435) */}
            <div className="absolute inset-0 bg-gradient-to-t from-black via-black/70 to-black/30" />

            {/* Top Landmark Badge (Flutter lines 504-517) */}
            <div className="relative z-10 flex items-center justify-between">
              <span className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-black/60 backdrop-blur-md border border-white/20 text-white text-[11px] font-semibold">
                <MapPin className="w-3.5 h-3.5 text-emerald-400" />
                <span>{media.landmarkName || `${selectedCountry.name} Roaming`}</span>
              </span>

              <span className="px-3 py-1 rounded-full bg-black/60 backdrop-blur-md border border-white/20 text-[11px] font-bold text-emerald-400 flex items-center gap-1.5">
                <Wifi className="w-3.5 h-3.5" />
                <span>{media.speed}</span>
              </span>
            </div>

            {/* Bottom: Flag + Country Name + Partner Network (Flutter lines 525-608) */}
            <div className="relative z-10">
              <div className="flex items-center gap-3">
                <span className="text-4xl sm:text-5xl">{selectedCountry.flag}</span>
                <div>
                  <h2 className="font-display font-extrabold text-2xl sm:text-4xl text-white tracking-tight">
                    {selectedCountry.name}
                  </h2>
                  
                  {/* Green Pulse Dot + Network Name Row (Flutter lines 563-605) */}
                  <button
                    onClick={() => setShowNetworkSheet(true)}
                    className="inline-flex items-center gap-2 mt-1.5 px-2.5 py-1 rounded-lg bg-black/40 backdrop-blur-sm border border-white/10 hover:border-brand-500/40 transition-colors"
                  >
                    <span className="w-2 h-2 rounded-full bg-emerald-400 shadow-[0_0_8px_#34d399]" />
                    <span className="text-xs font-semibold text-white">
                      Primary Partner: {media.primaryNetwork}
                    </span>
                    <ChevronRight className="w-3.5 h-3.5 text-slate-400" />
                  </button>
                </div>
              </div>
            </div>

          </div>

          {/* 2. DATA PLANS TITLE BAR (Matching Flutter lines 260-305) */}
          <div className="flex flex-wrap items-center justify-between gap-2 mb-4 px-1">
            <div>
              <h3 className="font-display font-extrabold text-lg sm:text-xl text-white">
                Prepaid Data Packages
              </h3>
              <p className="text-xs text-slate-400">
                Digital eSIM QR Delivery • Carrier-dependent speeds
              </p>
            </div>

            {!isLoadingPlans && (
              <div className="flex items-center gap-2">
                {catalogSource === 'live_api' && (
                  <span className="px-2.5 py-1 rounded-full border text-[11px] font-bold flex items-center gap-1.5 bg-emerald-500/10 border-emerald-500/30 text-emerald-400">
                    <span className="w-1.5 h-1.5 rounded-full bg-emerald-400 animate-pulse" />
                    Live Carrier Feed
                  </span>
                )}
                <button
                  onClick={() => {
                    clearEsimPlansCache();
                    setReloadNonce((n) => n + 1);
                  }}
                  title="Refresh packages"
                  className="p-1.5 rounded-full bg-obsidian-card border border-obsidian-border text-slate-400 hover:text-brand-400 hover:border-brand-500/40 transition-colors"
                >
                  <RefreshCw className="w-3.5 h-3.5" />
                </button>
                <span className="px-3 py-1 rounded-full bg-brand-500/10 border border-brand-500/30 text-brand-400 font-bold text-xs">
                  {displayedPlans.length} plans
                </span>
              </div>
            )}
          </div>

          {/* 3. PLANS CONTENT OR EMPTY STATE */}
          {isLoadingPlans ? (
            <div className="py-24 text-center bg-obsidian-card rounded-[24px] border border-obsidian-border">
              <RefreshCw className="w-8 h-8 text-brand-400 animate-spin mx-auto mb-3" />
              <p className="text-sm font-bold text-slate-300">Loading available eSIM packages...</p>
              <p className="text-xs text-slate-400 mt-1">Connecting to global carrier network</p>
            </div>
          ) : displayedPlans.length === 0 ? (
            <div className="py-20 text-center bg-obsidian-card rounded-[24px] border border-obsidian-border p-6">
              <div className="w-12 h-12 rounded-2xl bg-slate-800 text-slate-500 flex items-center justify-center mx-auto mb-3">
                <Globe className="w-6 h-6" />
              </div>
              <h4 className="font-bold text-white text-base">
                {catalogDiagnostic ? 'Unable to load live carrier packages' : `No live eSIM found for ${selectedCountry.name}`}
              </h4>
              <p className="text-xs text-slate-400 mt-2 max-w-md mx-auto leading-relaxed">
                {catalogDiagnostic || `There are currently no active mobile data packages available in ${selectedCountry.name} (${selectedCountry.code}).`}
              </p>
              <button
                onClick={() => {
                  clearEsimPlansCache();
                  setReloadNonce((n) => n + 1);
                }}
                className="mt-4 px-4 py-2 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-colors inline-flex items-center gap-1.5"
              >
                <RefreshCw className="w-3.5 h-3.5" />
                <span>Refresh Live Inventory</span>
              </button>
            </div>
          ) : (
            /* Plan Cards List (Matching Flutter lines 621-699) */
            <div className="space-y-3.5">
              {displayedPlans.map((plan) => {
                const formattedAllowance = formatDataAllowance(plan.dataAllowanceMb);
                const displayPrice = formatPrice(plan.price);
                const isUnderOneGb = (plan.dataAllowanceMb || 1024) < 1024;

                return (
                  <div
                    key={plan.id}
                    className="p-5 sm:p-6 rounded-[22px] bg-obsidian-card border border-obsidian-border hover:border-brand-500/40 transition-all flex flex-col justify-between gap-4"
                  >
                    {/* Top Row: Plan Name & Price */}
                    <div className="flex items-start justify-between gap-3">
                      <div className="flex-1">
                        <div className="flex items-center gap-2 flex-wrap">
                          <h4 className="font-extrabold text-white text-base sm:text-lg leading-tight">
                            {plan.name}
                          </h4>
                          {isUnderOneGb && (
                            <span className="px-2 py-0.5 rounded-full text-[10px] font-extrabold uppercase bg-emerald-500/20 text-emerald-400 border border-emerald-500/30">
                              Starter Tier
                            </span>
                          )}
                        </div>
                        <p className="text-xs text-slate-400 mt-1">
                          {plan.countryName} • {plan.networkCoverage}
                        </p>
                      </div>

                      <div className="text-right shrink-0">
                        <span className="font-display font-extrabold text-xl sm:text-2xl text-brand-400 block leading-tight">
                          {displayPrice}
                        </span>
                        <span className="text-[11px] text-slate-400">
                          ${plan.price.toFixed(2)} USD
                        </span>
                      </div>
                    </div>

                    {/* Middle Row: Status Badges (Matching Flutter lines 671-686) */}
                    <div className="flex items-center gap-2 flex-wrap text-xs">
                      <span className="px-2.5 py-1 rounded-lg bg-brand-500/10 text-brand-400 border border-brand-500/20 font-bold">
                        {formattedAllowance}
                      </span>
                      <span className="px-2.5 py-1 rounded-lg bg-indigo-500/10 text-indigo-400 border border-indigo-500/20 font-bold">
                        {plan.validityDays} Days
                      </span>
                      <span className="px-2.5 py-1 rounded-lg bg-slate-800 text-slate-300 border border-slate-700 font-semibold">
                        {plan.networkCoverage}
                      </span>
                      {plan.supportedNetworks && plan.supportedNetworks.length > 0 && (
                        <span className="text-[11px] text-slate-400 ml-1">
                          Carriers: {plan.supportedNetworks.slice(0, 2).join(', ')}
                        </span>
                      )}
                    </div>

                    {/* Bottom Row: Buy Button (Matching Flutter line 691: 'Buy eSIM — $0.60') */}
                    <div className="pt-2 border-t border-obsidian-border/60 flex items-center justify-between">
                      <span className="text-[11px] text-slate-500 flex items-center gap-1 font-medium">
                        <Zap className="w-3.5 h-3.5 text-brand-400" />
                        Instant QR Code & SM-DP+ delivery
                      </span>

                      <button
                        onClick={() => handleSelectPlan(plan)}
                        className="px-6 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs sm:text-sm hover:bg-brand-400 active:scale-95 transition-all flex items-center gap-2 shadow-lg shadow-brand-500/20"
                      >
                        <Zap className="w-4 h-4 fill-current" />
                        <span>Buy eSIM — {displayPrice}</span>
                      </button>
                    </div>

                  </div>
                );
              })}
            </div>
          )}

        </div>

      </div>

      {/* MODAL 1: Network Details Sheet (Matching Flutter lines 83-231) */}
      {showNetworkSheet && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-md animate-fade-in"
          onClick={() => setShowNetworkSheet(false)}
        >
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="network-sheet-heading"
            onClick={(e) => e.stopPropagation()}
            className="bg-obsidian-surface border border-obsidian-border rounded-[24px] max-w-md w-full p-6 relative shadow-2xl"
          >
            <button
              type="button"
              onClick={() => setShowNetworkSheet(false)}
              aria-label="Close network coverage details"
              className="absolute top-5 right-5 p-2 rounded-xl text-slate-300 hover:text-white"
            >
              <X className="w-5 h-5" />
            </button>

            <div className="flex items-center gap-3 mb-4">
              <span className="text-3xl">{selectedCountry.flag}</span>
              <div>
                <h3 id="network-sheet-heading" className="font-extrabold text-white text-base">
                  {selectedCountry.name} Network Coverage
                </h3>
                <p className="text-xs text-slate-400">
                  Primary Partner: {media.primaryNetwork}
                </p>
              </div>
            </div>

            <div className="mt-4">
              <span className="text-xs font-bold text-slate-300 block mb-2">
                Supported Local Carriers
              </span>
              <div className="flex flex-wrap gap-2">
                {media.supportedNetworks.map((carrier) => (
                  <span
                    key={carrier}
                    className="px-3 py-1.5 rounded-xl bg-brand-500/10 text-brand-400 border border-brand-500/20 text-xs font-semibold flex items-center gap-1.5"
                  >
                    <Radio className="w-3.5 h-3.5" />
                    <span>{carrier}</span>
                  </span>
                ))}
              </div>
            </div>

            <div className="mt-4 p-3.5 rounded-xl bg-emerald-500/10 border border-emerald-500/30 text-emerald-400 text-xs flex items-center gap-2">
              <Wifi className="w-4 h-4 shrink-0" />
              <span>{media.speed} with seamless auto-switching on arrival. No physical SIM card or manual APN swap required.</span>
            </div>

            <button
              onClick={() => setShowNetworkSheet(false)}
              className="w-full mt-5 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-bold text-xs"
            >
              Done
            </button>
          </div>
        </div>
      )}

      {/* MODAL 2: Paystack Payment Modal (Matching Flutter PaystackPaymentSheet) */}
      {selectedPlanForPayment && (
        <PaystackPaymentModal
          isOpen={Boolean(selectedPlanForPayment)}
          onClose={() => setSelectedPlanForPayment(null)}
          plan={selectedPlanForPayment}
          onSuccess={handlePaymentSuccess}
          onRequireAuth={() => setAuthModalOpen(true)}
        />
      )}

      {/* MODAL 3: ESimInstallModal (Matching Flutter ESimInstallDialog) */}
      {activeInstalledOrder && (
        <ESimInstallModal
          isOpen={Boolean(activeInstalledOrder)}
          onClose={() => setActiveInstalledOrder(null)}
          order={activeInstalledOrder}
        />
      )}

      {/* MODAL 4: My eSIMs Modal (Matching Flutter MyEsimsScreen) */}
      <MyEsimsModal
        isOpen={myEsimsOpen}
        onClose={() => setMyEsimsOpen(false)}
      />

      {/* Auth Modal for unauthenticated users */}
      <AuthModal
        isOpen={authModalOpen}
        onClose={() => setAuthModalOpen(false)}
      />

    </div>
  );
}
