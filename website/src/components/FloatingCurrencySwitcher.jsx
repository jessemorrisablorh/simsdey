import React, { useState } from 'react';
import { ChevronUp, Headphones } from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import FloatingSupportChat from './FloatingSupportChat';
import CurrencySelectorModal from './CurrencySelectorModal';

export default function FloatingCurrencySwitcher() {
  const { activeCurrency } = useAuth();
  const [isOpen, setIsOpen] = useState(false);
  const [chatOpen, setChatOpen] = useState(false);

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
      <CurrencySelectorModal isOpen={isOpen} onClose={() => setIsOpen(false)} />
    </>
  );
}
