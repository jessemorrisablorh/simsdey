import React, { useState, useEffect } from 'react';
import { Link } from 'react-router-dom';
import { Cookie, ShieldCheck, X } from 'lucide-react';

export const COOKIE_CONSENT_KEY = 'simsdey_cookie_consent';

export function hasOptionalStorageConsent() {
  try {
    return localStorage.getItem(COOKIE_CONSENT_KEY) === 'all';
  } catch (_) {
    return false;
  }
}

export default function CookieConsentBanner() {
  const [visible, setVisible] = useState(false);

  useEffect(() => {
    try {
      const saved = localStorage.getItem(COOKIE_CONSENT_KEY);
      if (!saved) {
        setVisible(true);
      }
    } catch (_) {
      setVisible(true);
    }

    const handleOpenSettings = () => setVisible(true);
    window.addEventListener('simsdey:open-cookie-settings', handleOpenSettings);
    return () => window.removeEventListener('simsdey:open-cookie-settings', handleOpenSettings);
  }, []);

  const handleAcceptAll = () => {
    try {
      localStorage.setItem(COOKIE_CONSENT_KEY, 'all');
    } catch (_) {}
    window.dispatchEvent(
      new CustomEvent('simsdey:consent-updated', { detail: { consent: 'all' } })
    );
    setVisible(false);
  };

  const handleEssentialOnly = () => {
    try {
      localStorage.setItem(COOKIE_CONSENT_KEY, 'essential');
      localStorage.removeItem('simsdey_currency');
      localStorage.removeItem('simsdey_pending_ref');
    } catch (_) {}
    window.dispatchEvent(
      new CustomEvent('simsdey:consent-updated', { detail: { consent: 'essential' } })
    );
    setVisible(false);
  };

  if (!visible) return null;

  return (
    <div
      role="region"
      aria-label="Cookie and storage consent"
      className="fixed bottom-20 lg:bottom-4 left-4 right-4 sm:right-auto sm:max-w-md z-50 rounded-2xl bg-[#0F172A]/95 backdrop-blur-xl border border-obsidian-border p-4 sm:p-5 shadow-2xl shadow-black/70"
    >
      <div className="flex items-start justify-between gap-3">
        <div className="flex items-center gap-2 text-brand-400 font-bold text-xs uppercase tracking-wider">
          <Cookie className="w-4 h-4 shrink-0" aria-hidden="true" />
          <span>Cookie &amp; Storage Notice</span>
        </div>
        <button
          type="button"
          onClick={handleEssentialOnly}
          aria-label="Dismiss cookie notice and keep essential storage only"
          className="p-1 rounded-lg text-slate-300 hover:text-white hover:bg-white/10 transition-colors"
        >
          <X className="w-4 h-4" />
        </button>
      </div>

      <p className="mt-2 text-xs text-slate-200 leading-relaxed">
        Simsdey uses strictly necessary browser storage for account sign-in, security, and Paystack checkout, plus optional storage for your selected currency, invite link, and Google/Firebase Analytics when you choose &ldquo;Accept All&rdquo;. We do not use advertising trackers.{' '}
        <Link to="/cookies" className="text-brand-400 font-semibold underline hover:text-brand-300">
          Cookie Policy
        </Link>
        .
      </p>

      <div className="mt-4 flex flex-wrap items-center gap-2.5">
        <button
          type="button"
          onClick={handleAcceptAll}
          className="flex-1 min-w-[120px] px-4 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-colors cursor-pointer"
        >
          Accept All
        </button>
        <button
          type="button"
          onClick={handleEssentialOnly}
          className="flex-1 min-w-[120px] px-4 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white font-bold text-xs hover:border-brand-500/50 transition-colors flex items-center justify-center gap-1.5 cursor-pointer"
        >
          <ShieldCheck className="w-3.5 h-3.5 text-emerald-400" aria-hidden="true" />
          <span>Essential Only</span>
        </button>
      </div>
    </div>
  );
}
