import React, { useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import {
  Globe,
  Search,
  Zap,
  ShieldCheck,
  Smartphone,
  Gift,
  ArrowRight,
  CheckCircle2,
  Flame,
  TrendingUp,
  ChevronRight,
  Wifi,
  Sparkles
} from 'lucide-react';
import { POPULAR_COUNTRIES } from '../data/catalogConstants';
import { ALL_COUNTRIES, findMatchingCountry } from '../data/countries';
import { useAuth } from '../context/AuthContext';
import useIsMobileViewport from '../hooks/useIsMobileViewport';
import MobileHomeScreen from '../components/mobile/MobileHomeScreen';

export default function HomePage() {
  const isMobile = useIsMobileViewport();
  const [searchQuery, setSearchQuery] = useState('');
  const [showSuggestions, setShowSuggestions] = useState(false);
  const navigate = useNavigate();
  const { formatPrice } = useAuth();

  if (isMobile) {
    return <MobileHomeScreen />;
  }

  const handleSearch = (e) => {
    if (e) e.preventDefault();
    const query = searchQuery.trim();
    if (query) {
      const match = findMatchingCountry(query);
      if (match) {
        navigate(`/esim?country=${match.code}&q=${encodeURIComponent(match.name)}`);
      } else {
        navigate(`/esim?q=${encodeURIComponent(query)}`);
      }
    } else {
      navigate('/esim');
    }
  };

  const handleSelectCountry = (country) => {
    setSearchQuery(country.name);
    setShowSuggestions(false);
    navigate(`/esim?country=${country.code}&q=${encodeURIComponent(country.name)}`);
  };

  // Instant suggestions from ALL_COUNTRIES when typing
  const searchSuggestions = searchQuery.trim()
    ? ALL_COUNTRIES.filter((c) => {
      const q = searchQuery.trim().toLowerCase();
      return c.name.toLowerCase().includes(q) || c.code.toLowerCase() === q;
    }).slice(0, 5)
    : [];

  const filteredCountries = POPULAR_COUNTRIES.filter(c =>
    c.name.toLowerCase().includes(searchQuery.toLowerCase()) ||
    c.code.toLowerCase().includes(searchQuery.toLowerCase())
  );

  return (
    <div className="min-h-screen">

      {/* Hero Section */}
      <section className="relative overflow-hidden pt-16 pb-24 md:pt-24 md:pb-36 bg-[#090D16]">
        {/* Full Cover Background Image - User Uploaded Green Spiral Labyrinth */}
        <div
          className="absolute inset-0 bg-cover bg-center md:bg-[center_45%] bg-no-repeat scale-100 transform pointer-events-none transition-all duration-700"
          style={{ backgroundImage: `url('/hero-bg.jpg')` }}
        />
        {/* Dark Obsidian Gradient Overlay - perfectly balanced for contrast & lush green visibility */}
        <div className="absolute inset-0 bg-gradient-to-b from-[#090D16]/80 via-[#090D16]/45 to-[#090D16] pointer-events-none" />
        <div className="absolute inset-0 bg-black/20 pointer-events-none" />

        {/* Glow Effects */}
        <div className="absolute top-1/4 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[600px] h-[350px] bg-brand-500/10 rounded-full blur-[140px] pointer-events-none -z-10" />
        <div className="absolute top-1/3 left-1/4 w-[300px] h-[200px] bg-emerald-500/5 rounded-full blur-[100px] pointer-events-none -z-10" />

        <div className="relative z-10 max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 text-center">

          {/* Badge */}
          <div className="inline-flex items-center gap-2 px-4 py-1.5 rounded-full bg-black/60 backdrop-blur-md border border-brand-500/40 text-brand-400 text-xs font-bold mb-8 shadow-xl shadow-brand-500/10 glow-lime animate-pulse">
            <Sparkles className="w-3.5 h-3.5 text-brand-500" />
            <span>Next-Gen Travel eSIMs & Private Numbers</span>
            <span className="w-1.5 h-1.5 rounded-full bg-brand-500"></span>
            <span className="text-white">190+ Countries</span>
          </div>

          {/* Headline */}
          <h1 className="font-display font-extrabold text-4xl sm:text-6xl lg:text-7xl tracking-tight text-white max-w-4xl mx-auto leading-[1.1] drop-shadow-[0_4px_24px_rgba(0,0,0,0.9)]">
            Global Cellular Freedom.<br />
            <span className="text-transparent bg-clip-text bg-gradient-to-r from-brand-400 via-brand-500 to-emerald-400">
              Zero Roaming Fees.
            </span>
          </h1>

          <p className="mt-6 text-base sm:text-lg text-slate-200 max-w-2xl mx-auto leading-relaxed drop-shadow-[0_2px_10px_rgba(0,0,0,0.9)] font-medium">
            Buy prepaid 5G/4G travel eSIM data with automated QR delivery on Simsdey. Buy private virtual phone numbers &amp; quick SMS verification OTPs worldwide.
          </p>

          {/* Quick Search Bar */}
          <div className="relative mt-10 max-w-2xl mx-auto z-30">
            <form onSubmit={handleSearch} role="search" aria-label="Search travel destinations">
              <div className="relative flex items-center p-2 rounded-2xl bg-black/60 backdrop-blur-xl border border-brand-500/50 shadow-2xl shadow-brand-500/15 focus-within:border-brand-500 transition-all">
                <Search className="w-6 h-6 text-brand-500 ml-3 shrink-0" aria-hidden="true" />
                <label htmlFor="hero-country-search" className="sr-only">
                  Search travel destination country
                </label>
                <input
                  id="hero-country-search"
                  type="text"
                  value={searchQuery}
                  onChange={(e) => {
                    setSearchQuery(e.target.value);
                    setShowSuggestions(true);
                  }}
                  onFocus={() => setShowSuggestions(true)}
                  placeholder="Where are you traveling? (e.g. USA, UK, Ghana, Japan...)"
                  className="w-full bg-transparent px-4 py-3 text-white placeholder:text-slate-300 focus:outline-none text-sm font-medium"
                />
                <button
                  type="submit"
                  className="px-6 py-3.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all flex items-center gap-1.5 shrink-0 shadow-lg shadow-brand-500/20 active:scale-95 cursor-pointer"
                >
                  <span>Find Plans</span>
                  <ArrowRight className="w-4 h-4" />
                </button>
              </div>
            </form>

            {/* Instant Floating Suggestions Dropdown */}
            {showSuggestions && searchSuggestions.length > 0 && (
              <>
                <div
                  className="fixed inset-0 z-30"
                  onClick={() => setShowSuggestions(false)}
                />
                <div className="absolute top-full left-0 right-0 mt-2 bg-obsidian-card/95 backdrop-blur-xl border border-obsidian-border rounded-2xl shadow-2xl overflow-hidden z-40 animate-fade-in p-1">
                  {searchSuggestions.map((country) => (
                    <button
                      key={country.code}
                      type="button"
                      onClick={() => handleSelectCountry(country)}
                      className="w-full px-4 py-3 flex items-center justify-between text-left hover:bg-brand-500/10 hover:border-brand-500/30 rounded-xl transition-colors group cursor-pointer"
                    >
                      <div className="flex items-center gap-3">
                        <span className="text-2xl">{country.flag}</span>
                        <div>
                          <span className="text-sm font-bold text-white group-hover:text-brand-400 transition-colors block">
                            {country.name}
                          </span>
                          <span className="text-[10px] text-slate-400 uppercase font-mono">
                            {country.code} • Local 5G/4G Travel eSIM
                          </span>
                        </div>
                      </div>
                      <ArrowRight className="w-4 h-4 text-slate-400 group-hover:text-brand-400 transition-transform group-hover:translate-x-1" aria-hidden="true" />
                    </button>
                  ))}
                </div>
              </>
            )}
          </div>

          {/* Fast Stats */}
          <div className="mt-12 grid grid-cols-2 md:grid-cols-4 gap-4 max-w-3xl mx-auto">
            <div className="p-4 rounded-2xl bg-black/55 backdrop-blur-md border border-white/10 hover:border-brand-500/40 transition-all shadow-lg">
              <div className="font-display font-extrabold text-2xl text-white">190+</div>
              <div className="text-xs text-slate-300 font-medium">Countries Covered</div>
            </div>
            <div className="p-4 rounded-2xl bg-black/55 backdrop-blur-md border border-white/10 hover:border-brand-500/40 transition-all shadow-lg">
              <div className="font-display font-extrabold text-2xl text-brand-400">Digital</div>
              <div className="text-xs text-slate-300 font-medium">Automated QR Delivery</div>
            </div>
            <div className="p-4 rounded-2xl bg-black/55 backdrop-blur-md border border-white/10 hover:border-brand-500/40 transition-all shadow-lg">
              <div className="font-display font-extrabold text-2xl text-white">Auto</div>
              <div className="text-xs text-slate-300 font-medium">OTP Wallet Credit Refund</div>
            </div>
            <div className="p-4 rounded-2xl bg-black/55 backdrop-blur-md border border-white/10 hover:border-brand-500/40 transition-all shadow-lg">
              <div className="font-display font-extrabold text-2xl text-brand-400">0$</div>
              <div className="text-xs text-slate-300 font-medium">Roaming Charges</div>
            </div>
          </div>

        </div>
      </section>

      {/* Popular Travel Destinations */}
      <section className="py-16 bg-obsidian-surface/40 border-y border-obsidian-border">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">

          <div className="flex flex-col sm:flex-row sm:items-end justify-between mb-10">
            <div>
              <div className="flex items-center gap-2 text-brand-400 text-xs font-bold tracking-wider uppercase mb-1">
                <Flame className="w-4 h-4 text-brand-500" />
                <span>Trending Worldwide</span>
              </div>
              <h2 className="font-display font-extrabold text-3xl text-white">
                Popular Travel Destinations
              </h2>
            </div>
            <Link
              to="/esim"
              className="mt-4 sm:mt-0 inline-flex items-center gap-1.5 text-xs font-extrabold text-brand-400 hover:text-brand-300"
            >
              View All 190+ Countries <ChevronRight className="w-4 h-4" />
            </Link>
          </div>

          <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 gap-4 sm:gap-6">
            {filteredCountries.slice(0, 8).map((country) => (
              <Link
                key={country.code}
                to={`/esim?country=${country.code}`}
                className="group p-5 rounded-2xl bg-obsidian-card border border-obsidian-border hover:border-brand-500/50 hover:bg-obsidian-cardHover transition-all flex flex-col justify-between"
              >
                <div className="flex items-start justify-between">
                  <span className="text-3xl">{country.flag}</span>
                  {country.popular && (
                    <span className="px-2 py-0.5 rounded text-[10px] font-extrabold uppercase bg-brand-500/20 text-brand-400 border border-brand-500/30">
                      Popular
                    </span>
                  )}
                </div>

                <div className="mt-4">
                  <h3 className="font-bold text-white text-base group-hover:text-brand-400 transition-colors">
                    {country.name}
                  </h3>
                  <p className="text-xs text-slate-400 mt-0.5">{country.regions}</p>
                </div>

                <div className="mt-4 pt-3 border-t border-obsidian-border/60 flex items-center justify-between">
                  <span className="text-xs text-slate-400">Live 5G/4G eSIMs</span>
                  <span className="font-display font-extrabold text-xs text-brand-400 flex items-center gap-1">
                    View Plans <ArrowRight className="w-3.5 h-3.5" />
                  </span>
                </div>
              </Link>
            ))}
          </div>

        </div>
      </section>

      {/* Three Pillars: Global Travel eSIMs, Private Virtual Numbers, and Instant SMS OTP Verification */}
      <section className="py-20">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">

          <div className="text-center max-w-3xl mx-auto mb-16">
            <div className="inline-flex items-center gap-2 px-3.5 py-1 rounded-full bg-brand-500/10 border border-brand-500/30 text-brand-400 text-xs font-bold mb-3 uppercase tracking-wider">
              Comprehensive Telecom Infrastructure
            </div>
            <h2 className="font-display font-extrabold text-3xl sm:text-4xl text-white">
              Three Pillars of Modern Connectivity
            </h2>
            <p className="text-slate-300 text-sm mt-3">
              Whether you need travel data roaming, dedicated virtual mobile lines, or single-use SMS OTP verifications, Simsdey automates delivery through live carrier APIs.
            </p>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-3 gap-6 lg:gap-8">

            {/* Pillar 1: Global Travel eSIMs */}
            <div className="p-7 sm:p-8 rounded-3xl bg-gradient-to-br from-obsidian-card via-obsidian-card to-obsidian-surface border border-obsidian-border relative overflow-hidden group hover:border-brand-500/40 transition-all flex flex-col justify-between">
              <div>
                <div className="w-12 h-12 rounded-2xl bg-brand-500/10 border border-brand-500/30 flex items-center justify-center text-brand-500 mb-6">
                  <Globe className="w-6 h-6" />
                </div>
                <h3 className="font-display font-extrabold text-xl text-white">
                  Global Travel eSIMs
                </h3>
                <p className="text-slate-400 text-xs sm:text-sm mt-2 leading-relaxed">
                  Skip airport SIM counters and roaming markups. Scan an instant QR code on your phone to connect to local 5G/4G LTE networks across 190+ countries.
                </p>

                <ul className="mt-6 space-y-2.5 text-xs text-slate-300">
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-4 h-4 text-brand-500 shrink-0" />
                    Instant LPA string & QR code delivery
                  </li>
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-4 h-4 text-brand-500 shrink-0" />
                    Keep WhatsApp physical SIM active
                  </li>
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-4 h-4 text-brand-500 shrink-0" />
                    Starting from 100MB with zero contracts
                  </li>
                </ul>
              </div>

              <div className="mt-8 pt-6 border-t border-obsidian-border/50">
                <Link
                  to="/esim"
                  className="w-full inline-flex items-center justify-center gap-2 px-5 py-3 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all shadow-lg shadow-brand-500/15"
                >
                  Buy Travel eSIM <ArrowRight className="w-4 h-4" />
                </Link>
              </div>
            </div>

            {/* Pillar 2: Private Virtual Numbers */}
            <div className="p-7 sm:p-8 rounded-3xl bg-gradient-to-br from-obsidian-card via-obsidian-card to-obsidian-surface border border-obsidian-border relative overflow-hidden group hover:border-brand-500/40 transition-all flex flex-col justify-between">
              <div>
                <div className="w-12 h-12 rounded-2xl bg-brand-500/10 border border-brand-500/30 flex items-center justify-center text-brand-500 mb-6">
                  <Smartphone className="w-6 h-6" />
                </div>
                <h3 className="font-display font-extrabold text-xl text-white">
                  Private Virtual Numbers
                </h3>
                <p className="text-slate-400 text-xs sm:text-sm mt-2 leading-relaxed">
                  Rent private non-VoIP mobile &amp; local numbers in the USA and Canada. Receive SMS verification &amp; texts with flexible daily, weekly, and monthly terms.
                </p>

                <ul className="mt-6 space-y-2.5 text-xs text-slate-300">
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-4 h-4 text-brand-500 shrink-0" />
                    Real US &amp; Canada carrier numbers
                  </li>
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-4 h-4 text-brand-500 shrink-0" />
                    Flexible daily, weekly &amp; monthly rentals
                  </li>
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-4 h-4 text-brand-500 shrink-0" />
                    Two-way SMS &amp; Voice Calls in the Mobile App
                  </li>
                </ul>
              </div>

              <div className="mt-8 pt-6 border-t border-obsidian-border/50">
                <Link
                  to="/numbers"
                  className="w-full inline-flex items-center justify-center gap-2 px-5 py-3 rounded-xl bg-obsidian-card border border-brand-500/50 text-brand-400 font-extrabold text-xs hover:bg-brand-500/10 transition-all"
                >
                  Buy Virtual Number <ArrowRight className="w-4 h-4" />
                </Link>
              </div>
            </div>

            {/* Pillar 3: Instant SMS OTP Verification */}
            <div className="p-7 sm:p-8 rounded-3xl bg-gradient-to-br from-obsidian-card via-obsidian-card to-obsidian-surface border border-obsidian-border relative overflow-hidden group hover:border-brand-500/40 transition-all flex flex-col justify-between">
              <div>
                <div className="w-12 h-12 rounded-2xl bg-brand-500/10 border border-brand-500/30 flex items-center justify-center text-brand-500 mb-6">
                  <Zap className="w-6 h-6" />
                </div>
                <h3 className="font-display font-extrabold text-xl text-white">
                  Instant SMS OTP Verification
                </h3>
                <p className="text-slate-400 text-xs sm:text-sm mt-2 leading-relaxed">
                  Single-use real cellular numbers to verify WhatsApp, Telegram, ChatGPT, Google, and banking apps with zero exposure of your personal SIM.
                </p>

                <ul className="mt-6 space-y-2.5 text-xs text-slate-300">
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-4 h-4 text-brand-500 shrink-0" aria-hidden="true" />
                    Automatic wallet refund if no SMS arrives
                  </li>
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-4 h-4 text-brand-500 shrink-0" aria-hidden="true" />
                    Supported across popular global messaging &amp; web apps
                  </li>
                  <li className="flex items-center gap-2">
                    <CheckCircle2 className="w-4 h-4 text-brand-500 shrink-0" aria-hidden="true" />
                    Carrier-grade non-VoIP verification numbers
                  </li>
                </ul>
              </div>

              <div className="mt-8 pt-6 border-t border-obsidian-border/50">
                <Link
                  to="/verify"
                  className="w-full inline-flex items-center justify-center gap-2 px-5 py-3 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all shadow-lg shadow-brand-500/15"
                >
                  <Zap className="w-4 h-4" />
                  <span>Buy Quick Verification OTP</span>
                </Link>
              </div>
            </div>

          </div>

        </div>
      </section>

      {/* Give $3, Get $3 Viral Growth Banner */}
      <section className="py-16">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="p-8 sm:p-12 rounded-3xl bg-gradient-to-r from-brand-600 via-brand-500 to-lime-400 text-obsidian-bg flex flex-col md:flex-row items-center justify-between gap-8 shadow-2xl shadow-brand-500/20">
            <div>
              <div className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-black/20 text-black text-[11px] font-black uppercase tracking-wider mb-3">
                <Gift className="w-3.5 h-3.5" />
                Viral Referral Engine
              </div>
              <h3 className="font-display font-extrabold text-3xl sm:text-4xl text-black leading-tight">
                Earn Instant Credit on Every Friend's 1st Order.
              </h3>
              <p className="text-black/80 font-medium text-sm sm:text-base mt-2 max-w-xl">
                Share your personal code with friends — they get $1.50 off $12+ eSIMs, and you earn an instant one-time reward ($0.10–$1.25) the moment they buy any OTP, number, or eSIM!
              </p>
            </div>

            <Link
              to="/referrals"
              className="px-8 py-4 rounded-2xl bg-black text-brand-400 font-extrabold text-sm hover:bg-neutral-900 transition-all shrink-0 flex items-center gap-2 shadow-xl shadow-black/30"
            >
              Start Earning Now <ArrowRight className="w-4 h-4" />
            </Link>
          </div>
        </div>
      </section>

      {/* SEO FAQ Section (Aligned with FAQPage JSON-LD) */}
      <section className="py-16 border-t border-obsidian-border bg-obsidian-surface/30" aria-labelledby="simsdey-faq-heading">
        <div className="max-w-5xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="text-center mb-10">
            <h2 id="simsdey-faq-heading" className="font-display font-extrabold text-2xl sm:text-3xl text-white">
              Frequently Asked Questions about Simsdey
            </h2>
            <p className="text-slate-400 text-sm mt-2">
              Everything you need to know to buy travel eSIMs, virtual phone numbers, and quick verification OTPs on Simsdey.
            </p>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-2 gap-5">
            <div className="p-6 rounded-2xl bg-obsidian-card border border-obsidian-border">
              <h3 className="font-bold text-white text-base">
                Where can I buy a travel eSIM online with instant QR delivery?
              </h3>
              <p className="text-slate-400 text-xs sm:text-sm mt-2 leading-relaxed">
                You can <Link to="/esim" className="text-brand-400 hover:underline font-semibold">buy a travel eSIM on Simsdey</Link> for 190+ destinations with instant LPA QR code and manual activation delivery—no physical SIM swap or roaming fees required.
              </p>
            </div>

            <div className="p-6 rounded-2xl bg-obsidian-card border border-obsidian-border">
              <h3 className="font-bold text-white text-base">
                How do I buy a virtual phone number on Simsdey?
              </h3>
              <p className="text-slate-400 text-xs sm:text-sm mt-2 leading-relaxed">
                Open the <Link to="/numbers" className="text-brand-400 hover:underline font-semibold">Simsdey Virtual Numbers marketplace</Link> to browse live US and Canada lines, pick a daily, weekly, or monthly rental plan, and use two-way SMS and VoIP calling.
              </p>
            </div>

            <div className="p-6 rounded-2xl bg-obsidian-card border border-obsidian-border">
              <h3 className="font-bold text-white text-base">
                Can I buy quick verification OTP numbers on Simsdey?
              </h3>
              <p className="text-slate-400 text-xs sm:text-sm mt-2 leading-relaxed">
                Yes. Visit <Link to="/verify" className="text-brand-400 hover:underline font-semibold">Simsdey Quick OTP Verification</Link> to buy single-use numbers for WhatsApp, Telegram, OpenAI, Google, and 100+ apps—with automatic wallet refund if no SMS arrives within 15 minutes.
              </p>
            </div>

            <div className="p-6 rounded-2xl bg-obsidian-card border border-obsidian-border">
              <h3 className="font-bold text-white text-base">
                Which smartphones support Simsdey travel eSIMs?
              </h3>
              <p className="text-slate-400 text-xs sm:text-sm mt-2 leading-relaxed">
                Most modern unlocked phones including iPhone XR and newer, Samsung Galaxy S20+, and Google Pixel 4+ support eSIM. Confirm your device in seconds with our <Link to="/compatibility" className="text-brand-400 hover:underline font-semibold">eSIM Compatibility Checker</Link>.
              </p>
            </div>
          </div>
        </div>
      </section>

    </div>
  );
}
