import React, { useState } from 'react';
import { CheckCircle2, XCircle, Search, Smartphone, HelpCircle, ArrowRight } from 'lucide-react';
import { COMPATIBLE_DEVICES } from '../data/catalogConstants';
import { Link } from 'react-router-dom';
import useIsMobileViewport from '../hooks/useIsMobileViewport';
import MobileAppBar from '../components/mobile/MobileAppBar';

export default function CompatibilityPage() {
  const isMobile = useIsMobileViewport();
  const [search, setSearch] = useState('');

  const filteredBrands = COMPATIBLE_DEVICES.map((group) => {
    const matchesModels = group.models.filter(m => 
      m.toLowerCase().includes(search.toLowerCase()) || 
      group.brand.toLowerCase().includes(search.toLowerCase())
    );
    return {
      ...group,
      models: matchesModels,
    };
  }).filter(group => group.models.length > 0);

  return (
    <div className={isMobile ? 'min-h-screen bg-[#090D16]' : ''}>
      {isMobile && <MobileAppBar title="Device Compatibility" fallbackTo="/" />}
    <div className={isMobile ? 'max-w-lg mx-auto px-4 py-5' : 'max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 py-12'}>
      
      {/* Title */}
      <div className="text-center mb-10">
        <div className="inline-flex items-center gap-2 px-3.5 py-1 rounded-full bg-brand-500/10 border border-brand-500/30 text-brand-400 text-xs font-bold mb-3">
          <CheckCircle2 className="w-3.5 h-3.5" />
          <span>Definitive Hardware Check</span>
        </div>
        <h1 className="font-display font-extrabold text-3xl sm:text-5xl text-white">
          Is Your Device eSIM Compatible?
        </h1>
        <p className="text-slate-400 text-xs sm:text-sm max-w-xl mx-auto mt-2">
          Search your phone model below to confirm hardware eSIM support before ordering your travel plan.
        </p>

        {/* Search */}
        <div className="mt-8 max-w-lg mx-auto relative">
          <Search className="w-5 h-5 text-slate-400 absolute left-4 top-3.5" aria-hidden="true" />
          <label htmlFor="device-compatibility-search" className="sr-only">
            Search phone model or brand
          </label>
          <input
            id="device-compatibility-search"
            type="text"
            placeholder="Type your model (e.g. iPhone 15, Galaxy S23, Pixel 8...)"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-12 pr-4 py-3.5 rounded-2xl bg-obsidian-card border border-obsidian-border text-white text-sm placeholder:text-slate-400 focus:outline-none focus:border-brand-500 shadow-xl"
          />
        </div>
      </div>

      {/* Results */}
      <div className="space-y-6">
        {filteredBrands.map((group) => (
          <div key={group.brand} className="p-6 rounded-3xl bg-obsidian-card border border-obsidian-border">
            <div className="flex items-center justify-between pb-4 border-b border-obsidian-border mb-4">
              <h3 className="font-display font-bold text-lg text-white">{group.brand}</h3>
              <span className={`px-2.5 py-1 rounded-full text-xs font-bold flex items-center gap-1.5 ${
                group.compatible
                  ? 'bg-emerald-500/15 text-emerald-400 border border-emerald-500/30'
                  : 'bg-red-500/15 text-red-400 border border-red-500/30'
              }`}>
                {group.compatible ? <CheckCircle2 className="w-3.5 h-3.5" /> : <XCircle className="w-3.5 h-3.5" />}
                {group.compatible ? 'eSIM Compatible' : 'Not Supported'}
              </span>
            </div>

            <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
              {group.models.map((m) => (
                <div key={m} className="p-3 rounded-xl bg-obsidian-bg flex items-center gap-2.5 text-xs text-slate-200">
                  {group.compatible ? (
                    <CheckCircle2 className="w-4 h-4 text-brand-500 shrink-0" />
                  ) : (
                    <XCircle className="w-4 h-4 text-red-400 shrink-0" />
                  )}
                  <span>{m}</span>
                </div>
              ))}
            </div>
          </div>
        ))}
      </div>

      {/* Manual Check Tip */}
      <div className="mt-12 p-6 rounded-3xl bg-obsidian-surface border border-obsidian-border/80 flex flex-col sm:flex-row items-center justify-between gap-6">
        <div className="flex items-start gap-3">
          <HelpCircle className="w-5 h-5 text-brand-500 shrink-0 mt-0.5" />
          <div className="text-xs text-slate-300">
            <span className="font-bold text-white block text-sm mb-0.5">Quick Dialpad Check:</span>
            Dial <span className="font-mono text-brand-400 font-bold">*#06#</span> on your phone. If an <span className="font-mono text-brand-400">EID</span> number appears alongside IMEI, your phone natively supports eSIMs!
          </div>
        </div>

        <Link
          to="/esim"
          className="px-6 py-3 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 shrink-0 flex items-center gap-1.5"
        >
          <span>Find an eSIM</span>
          <ArrowRight className="w-4 h-4" />
        </Link>
      </div>

    </div>
    </div>
  );
}
