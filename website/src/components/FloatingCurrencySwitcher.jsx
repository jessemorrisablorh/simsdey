import React, { useState } from 'react';
import { Globe, Search, Check, X, ChevronUp, Headphones } from 'lucide-react';
import { useAuth, CURRENCIES } from '../context/AuthContext';
import FloatingSupportChat from './FloatingSupportChat';

export default function FloatingCurrencySwitcher() {
  const { activeCurrency, setActiveCurrency } = useAuth();
  const [isOpen, setIsOpen] = useState(false);
  const [chatOpen, setChatOpen] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');

  const currencyList = Object.values(CURRENCIES);

  const filteredCurrencies = currencyList.filter((c) => {
    if (!searchQuery.trim()) return true;
    const q = searchQuery.toLowerCase().trim();
    return (
      c.code.toLowerCase().includes(q) ||
      c.name.toLowerCase().includes(q) ||
      c.symbol.toLowerCase().includes(q)
    );
  });

  const handleSelect = (curr) => {
    setActiveCurrency(curr);
    setIsOpen(false);
    setSearchQuery('');
  };

  return (
    <>
      {/* Floating Action Stack (Live Support + Currency Switcher Float Together) */}
      <div className="fixed bottom-6 right-6 z-40 flex flex-col items-end gap-2.5">
        {/* 1. Live Support Trigger Pill */}
        <button
          type="button"
          onClick={() => setChatOpen(!chatOpen)}
          aria-label="Open live chat support"
          className="group flex items-center gap-2 px-3.5 py-2.5 rounded-full bg-[#0F172A]/90 hover:bg-[#1E293B] border border-white/15 hover:border-brand-500/60 text-white shadow-2xl backdrop-blur-md transition-all duration-200 hover:scale-105 active:scale-95 shadow-black/50"
        >
          <div className="relative flex items-center justify-center">
            <Headphones className="w-4 h-4 text-brand-400 group-hover:scale-110 transition-transform" />
            <span className="absolute -top-0.5 -right-0.5 w-2 h-2 rounded-full bg-brand-500 animate-pulse" />
          </div>
          <span className="text-xs font-extrabold text-white group-hover:text-brand-400 transition-colors tracking-wide">
            Live Support
          </span>
        </button>

        {/* 2. Currency Switcher Trigger Pill */}
        <button
          type="button"
          onClick={() => setIsOpen(true)}
          aria-label="Switch display currency"
          className="group flex items-center gap-2.5 px-3.5 py-2.5 rounded-full bg-[#0F172A]/90 hover:bg-[#1E293B] border border-white/15 hover:border-brand-500/60 text-white shadow-2xl backdrop-blur-md transition-all duration-200 hover:scale-105 active:scale-95 shadow-black/50"
        >
          <span className="text-lg leading-none select-none">{activeCurrency.flag}</span>
          <div className="flex items-center gap-1.5 text-xs font-extrabold tracking-wide">
            <span className="text-white group-hover:text-brand-400 transition-colors">
              {activeCurrency.code}
            </span>
            <span className="text-slate-400 font-normal">({activeCurrency.symbol})</span>
          </div>
          <ChevronUp className="w-3.5 h-3.5 text-slate-400 group-hover:text-brand-400 transition-transform group-hover:-translate-y-0.5" />
        </button>
      </div>

      {/* Floating Support Chat Window */}
      <FloatingSupportChat isOpen={chatOpen} setIsOpen={setChatOpen} />

      {/* Currency Selection Modal (Matches Mobile App CurrencySelectionSheet) */}
      {isOpen && (
        <div className="fixed inset-0 z-50 flex items-end sm:items-center justify-center p-0 sm:p-4 bg-black/80 backdrop-blur-sm animate-fade-in">
          <div 
            className="w-full max-w-md bg-[#0F172A] border border-white/10 rounded-t-3xl sm:rounded-3xl shadow-2xl max-h-[85vh] flex flex-col overflow-hidden animate-slide-up"
            role="dialog"
            aria-modal="true"
          >
            {/* Modal Drag Handle (for mobile sheet feel) */}
            <div className="flex justify-center pt-3 pb-1 sm:hidden">
              <div className="w-10 h-1 rounded-full bg-white/20" />
            </div>

            {/* Header */}
            <div className="p-5 sm:p-6 pb-3 border-b border-white/10 flex items-start justify-between">
              <div>
                <h3 className="text-lg font-bold text-white flex items-center gap-2">
                  <Globe className="w-5 h-5 text-brand-400" />
                  Choose Currency
                </h3>
                <p className="text-xs text-slate-400 mt-1 leading-relaxed">
                  All prices and balances convert in real-time from USD based on your selection.
                </p>
              </div>
              <button
                type="button"
                onClick={() => {
                  setIsOpen(false);
                  setSearchQuery('');
                }}
                className="p-1.5 rounded-xl hover:bg-white/10 text-slate-400 hover:text-white transition-colors ml-2"
                aria-label="Close"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            {/* Search Input Field */}
            <div className="p-4 border-b border-white/10 bg-[#090D16]/60">
              <div className="relative">
                <Search className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-slate-400 pointer-events-none" />
                <input
                  type="text"
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                  placeholder="Search currency (e.g. GHS, Naira, EUR, $)..."
                  className="w-full pl-10 pr-9 py-2.5 rounded-xl bg-[#131D31] border border-white/10 text-xs text-white placeholder-slate-400 focus:outline-none focus:border-brand-500 font-medium"
                  autoFocus
                />
                {searchQuery && (
                  <button
                    type="button"
                    onClick={() => setSearchQuery('')}
                    className="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-white"
                  >
                    <X className="w-3.5 h-3.5" />
                  </button>
                )}
              </div>
            </div>

            {/* Currencies List */}
            <div className="flex-1 overflow-y-auto divide-y divide-white/5 p-2 max-h-[50vh]">
              {filteredCurrencies.length === 0 ? (
                <div className="p-8 text-center text-xs text-slate-400">
                  No currencies match "{searchQuery}"
                </div>
              ) : (
                filteredCurrencies.map((curr) => {
                  const isSelected = activeCurrency.code === curr.code;
                  return (
                    <button
                      key={curr.code}
                      type="button"
                      onClick={() => handleSelect(curr)}
                      className={`w-full p-3.5 rounded-xl flex items-center justify-between transition-all text-left ${
                        isSelected
                          ? 'bg-brand-500/10 border border-brand-500/30'
                          : 'hover:bg-white/5'
                      }`}
                    >
                      <div className="flex items-center gap-3">
                        <span className="text-2xl leading-none">{curr.flag}</span>
                        <div>
                          <div className="flex items-center gap-2">
                            <span className="text-xs font-bold text-white">
                              {curr.name}
                            </span>
                            <span className="text-[11px] font-mono font-bold text-brand-400 bg-brand-500/10 px-1.5 py-0.5 rounded">
                              {curr.code}
                            </span>
                          </div>
                          <span className="text-[11px] text-slate-400 mt-0.5 block">
                            Symbol: <strong className="text-slate-300">{curr.symbol}</strong>
                            {curr.code !== 'USD' && (
                              <span className="ml-2 text-slate-500">
                                (1 USD = {curr.rate} {curr.code})
                              </span>
                            )}
                          </span>
                        </div>
                      </div>

                      {isSelected && (
                        <div className="w-6 h-6 rounded-full bg-brand-500 text-obsidian-bg flex items-center justify-center shrink-0 shadow-md shadow-brand-500/20">
                          <Check className="w-3.5 h-3.5 stroke-[3]" />
                        </div>
                      )}
                    </button>
                  );
                })
              )}
            </div>

            {/* Footer Notice */}
            <div className="p-3 bg-[#090D16] border-t border-white/10 text-center text-[11px] text-slate-400">
              Active Currency: <strong className="text-brand-400">{activeCurrency.name} ({activeCurrency.code} {activeCurrency.symbol})</strong>
            </div>
          </div>
        </div>
      )}
    </>
  );
}
