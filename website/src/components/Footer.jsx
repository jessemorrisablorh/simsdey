import React, { useState, useEffect } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { ShieldCheck, Zap, Globe, Heart, Smartphone } from 'lucide-react';
import { subscribeToAppDownloadLinks, subscribeToSupportEmail } from '../services/providerConfigService';
import { useAuth } from '../context/AuthContext';
import AuthModal from './AuthModal';

export default function Footer() {
  const { currentUser } = useAuth();
  const navigate = useNavigate();
  const [authModalOpen, setAuthModalOpen] = useState(false);
  const [supportEmail, setSupportEmail] = useState('support@simsdey.com');
  const [downloadLinks, setDownloadLinks] = useState({
    appStoreUrl: 'https://apps.apple.com/app/simsdey',
    playStoreUrl: 'https://play.google.com/store/apps/details?id=com.simsdey.app',
    instagramUrl: 'https://instagram.com',
    facebookUrl: 'https://facebook.com',
    xUrl: 'https://x.com',
  });

  useEffect(() => {
    const unsubLinks = subscribeToAppDownloadLinks((links) => {
      if (links) setDownloadLinks(links);
    });
    const unsubEmail = subscribeToSupportEmail((email) => {
      if (email) setSupportEmail(email);
    });
    return () => {
      unsubLinks();
      unsubEmail();
    };
  }, []);
  return (
    <footer className="bg-[#05070D] border-t border-obsidian-border pt-16 pb-12 text-slate-400 text-sm">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        
        {/* Top Trust Grid */}
        <div className="grid grid-cols-1 md:grid-cols-3 gap-6 pb-12 border-b border-obsidian-border/80">
          <div className="flex items-center gap-4 p-5 rounded-2xl bg-obsidian-card/50 border border-obsidian-border">
            <div className="p-3 rounded-xl bg-brand-500/10 text-brand-500">
              <Zap className="w-6 h-6" />
            </div>
            <div>
              <h4 className="font-bold text-white text-base">Instant eSIM Delivery</h4>
              <p className="text-xs text-slate-400 mt-0.5">Automated LPA QR & profile delivery in under 10 seconds.</p>
            </div>
          </div>

          <div className="flex items-center gap-4 p-5 rounded-2xl bg-obsidian-card/50 border border-obsidian-border">
            <div className="p-3 rounded-xl bg-brand-500/10 text-brand-500">
              <ShieldCheck className="w-6 h-6" />
            </div>
            <div>
              <h4 className="font-bold text-white text-base">100% Refund Guarantee</h4>
              <p className="text-xs text-slate-400 mt-0.5">Automatic refund to wallet if no SMS OTP code is delivered.</p>
            </div>
          </div>

          <div className="flex items-center gap-4 p-5 rounded-2xl bg-obsidian-card/50 border border-obsidian-border">
            <div className="p-3 rounded-xl bg-brand-500/10 text-brand-500">
              <Globe className="w-6 h-6" />
            </div>
            <div>
              <h4 className="font-bold text-white text-base">190+ Countries Covered</h4>
              <p className="text-xs text-slate-400 mt-0.5">Global Tier-1 telecom partners with 5G/4G LTE roaming.</p>
            </div>
          </div>
        </div>

        {/* Links Column */}
        <div className="grid grid-cols-1 md:grid-cols-4 gap-8 py-12">
          <div className="md:col-span-1">
            <div className="flex items-center gap-2 mb-4">
              <img src="/logo.png" alt="Simsdey" className="w-7 h-7 rounded-lg" />
              <span className="font-display font-extrabold text-lg text-white">Simsdey</span>
            </div>
            <p className="text-xs text-slate-400 leading-relaxed">
              Next-generation cellular platform powering travel eSIMs, non-VoIP virtual phone numbers, and instant SMS activations worldwide.
            </p>

            {/* Download Our App */}
            <div className="mt-6">
              <span className="text-[11px] font-bold text-white tracking-wider uppercase block mb-3">
                Download Our App
              </span>
              <div className="flex flex-col sm:flex-row md:flex-col lg:flex-row gap-2.5">
                {/* Apple App Store */}
                <a
                  href={downloadLinks.appStoreUrl || 'https://apps.apple.com/app/simsdey'}
                  target="_blank"
                  rel="noopener noreferrer"
                  aria-label="Download Simsdey on the Apple App Store"
                  className="flex items-center gap-2.5 px-3 py-2 rounded-xl bg-black border border-white/20 hover:border-brand-500/60 hover:bg-neutral-900 transition-all text-white group shadow-sm"
                >
                  <svg className="w-5 h-5 fill-current text-white shrink-0 group-hover:scale-105 transition-transform" viewBox="0 0 24 24">
                    <path d="M18.71 19.5c-.83 1.24-1.71 2.45-3.05 2.47-1.34.03-1.77-.79-3.29-.79-1.53 0-2 .77-3.27.82-1.31.05-2.3-1.32-3.14-2.53C4.25 17 2.94 12.45 4.7 9.39c.87-1.52 2.43-2.48 4.12-2.51 1.28-.02 2.5.87 3.29.87.78 0 2.26-1.07 3.81-.91.65.03 2.47.26 3.64 1.98-.09.06-2.17 1.28-2.15 3.81.03 3.02 2.65 4.03 2.68 4.04-.03.07-.42 1.44-1.38 2.83M15.97 6.37c.62-.75 1.04-1.8 0.92-2.85-.9.04-2 .6-2.65 1.35-.58.66-1.08 1.73-.95 2.75 1.01.08 2.06-.5 2.68-1.25z"/>
                  </svg>
                  <div className="flex flex-col text-left leading-none">
                    <span className="text-[9px] uppercase tracking-wider text-slate-400">Download on the</span>
                    <span className="text-xs font-bold text-white font-sans mt-0.5">App Store</span>
                  </div>
                </a>

                {/* Google Play Store */}
                <a
                  href={downloadLinks.playStoreUrl || 'https://play.google.com/store/apps/details?id=com.simsdey.app'}
                  target="_blank"
                  rel="noopener noreferrer"
                  aria-label="Get Simsdey on Google Play Store"
                  className="flex items-center gap-2.5 px-3 py-2 rounded-xl bg-black border border-white/20 hover:border-brand-500/60 hover:bg-neutral-900 transition-all text-white group shadow-sm"
                >
                  <svg className="w-5 h-5 shrink-0 group-hover:scale-105 transition-transform" viewBox="0 0 24 24">
                    <path fill="#4285F4" d="M3.61 2.39L13.9 12.68 3.82 22.76c-.13-.24-.21-.52-.21-.83V2.83c0-.15.02-.3.06-.44h-.06z"/>
                    <path fill="#FBBC04" d="M17.65 8.93l-3.75 3.75 3.75 3.75 4.22-2.42c.87-.5.87-1.32 0-1.82l-4.22-3.26z"/>
                    <path fill="#34A853" d="M3.82 22.76l10.08-10.08 3.75 3.75-12.44 7.15c-.47.27-.96.22-1.39-.82z"/>
                    <path fill="#EA4335" d="M3.61 2.39c.43-1.04.92-1.09 1.39-.82l12.65 7.36-3.75 3.75L3.61 2.39z"/>
                  </svg>
                  <div className="flex flex-col text-left leading-none">
                    <span className="text-[9px] uppercase tracking-wider text-slate-400">GET IT ON</span>
                    <span className="text-xs font-bold text-white font-sans mt-0.5">Google Play</span>
                  </div>
                </a>
              </div>
            </div>
          </div>

          <div>
            <h5 className="font-bold text-white text-xs uppercase tracking-wider mb-4">Marketplace</h5>
            <ul className="space-y-2 text-xs">
              <li><Link to="/esim" className="hover:text-brand-400 transition-colors">Travel eSIM Plans</Link></li>
              <li><Link to="/numbers" className="hover:text-brand-400 transition-colors">Virtual Numbers</Link></li>
              <li><Link to="/numbers?tab=verify" className="hover:text-brand-400 transition-colors">SMS OTP Verification</Link></li>
              <li><Link to="/compatibility" className="hover:text-brand-400 transition-colors">Device Compatibility Checker</Link></li>
            </ul>
          </div>

          <div>
            <h5 className="font-bold text-white text-xs uppercase tracking-wider mb-4">Earn & Growth</h5>
            <ul className="space-y-2 text-xs">
              <li><Link to="/referrals" className="hover:text-brand-400 transition-colors">Give $3, Get $3 Referral</Link></li>
              <li><Link to="/wallet" className="hover:text-brand-400 transition-colors">Wallet & Instant Cashouts</Link></li>
              <li>
                <button
                  type="button"
                  onClick={() => {
                    if (currentUser) {
                      navigate('/wallet');
                    } else {
                      setAuthModalOpen(true);
                    }
                  }}
                  className="hover:text-brand-400 transition-colors text-left cursor-pointer"
                >
                  Create Account
                </button>
              </li>
            </ul>
          </div>

          <div>
            <h5 className="font-bold text-white text-xs uppercase tracking-wider mb-4">Security & Support</h5>
            <ul className="space-y-2 text-xs mb-4">
              <li className="text-slate-400">24/7 Dedicated Support</li>
              <li>
                <a href={`mailto:${supportEmail}`} className="text-slate-400 hover:text-brand-400 transition-colors font-mono">
                  {supportEmail}
                </a>
              </li>
            </ul>

            {/* Social Media Icons */}
            <div className="pt-1">
              <span className="text-[10px] font-bold text-slate-400 uppercase tracking-wider block mb-2.5">
                Connect With Us
              </span>
              <div className="flex items-center gap-2.5">
                {/* Instagram */}
                <a
                  href={downloadLinks.instagramUrl || 'https://instagram.com'}
                  target="_blank"
                  rel="noopener noreferrer"
                  aria-label="Instagram"
                  className="w-8 h-8 rounded-full bg-brand-500 hover:bg-brand-400 text-obsidian-bg flex items-center justify-center transition-all duration-200 shadow-md shadow-brand-500/20 hover:scale-110 active:scale-95 group"
                >
                  <svg className="w-4 h-4 fill-current transition-transform group-hover:scale-105" viewBox="0 0 24 24">
                    <path d="M12 2.163c3.204 0 3.584.012 4.85.07 3.252.148 4.771 1.691 4.919 4.919.058 1.265.069 1.645.069 4.849 0 3.205-.012 3.584-.069 4.849-.149 3.225-1.664 4.771-4.919 4.919-1.266.058-1.644.07-4.85.07-3.204 0-3.584-.012-4.849-.07-3.26-.149-4.771-1.699-4.919-4.92-.058-1.265-.07-1.644-.07-4.849 0-3.204.013-3.583.07-4.849.149-3.227 1.664-4.771 4.919-4.919 1.266-.057 1.645-.069 4.849-.069zm0-2.163c-3.259 0-3.667.014-4.947.072-4.358.2-6.78 2.618-6.98 6.98-.059 1.281-.073 1.689-.073 4.948 0 3.259.014 3.668.072 4.948.2 4.358 2.618 6.78 6.98 6.98 1.281.058 1.689.072 4.948.072 3.259 0 3.668-.014 4.948-.072 4.354-.2 6.782-2.618 6.979-6.98.059-1.28.073-1.689.073-4.948 0-3.259-.014-3.667-.072-4.947-.196-4.354-2.617-6.78-6.979-6.98-1.281-.059-1.69-.073-4.949-.073zm0 5.838c-3.403 0-6.162 2.759-6.162 6.162s2.759 6.163 6.162 6.163 6.162-2.759 6.162-6.163c0-3.403-2.759-6.162-6.162-6.162zm0 10.162c-2.209 0-4-1.79-4-4 0-2.209 1.791-4 4-4s4 1.791 4 4c0 2.21-1.791 4-4 4zm6.406-11.845c-.796 0-1.441.645-1.441 1.44s.645 1.44 1.441 1.44c.795 0 1.439-.645 1.439-1.44s-.644-1.44-1.439-1.44z"/>
                  </svg>
                </a>

                {/* Facebook */}
                <a
                  href={downloadLinks.facebookUrl || 'https://facebook.com'}
                  target="_blank"
                  rel="noopener noreferrer"
                  aria-label="Facebook"
                  className="w-8 h-8 rounded-full bg-brand-500 hover:bg-brand-400 text-obsidian-bg flex items-center justify-center transition-all duration-200 shadow-md shadow-brand-500/20 hover:scale-110 active:scale-95 group"
                >
                  <svg className="w-4 h-4 fill-current transition-transform group-hover:scale-105" viewBox="0 0 24 24">
                    <path d="M24 12.073c0-6.627-5.373-12-12-12s-12 5.373-12 12c0 5.99 4.388 10.954 10.125 11.854v-8.385H7.078v-3.47h3.047V9.43c0-3.007 1.792-4.669 4.533-4.669 1.312 0 2.686.235 2.686.235v2.953H15.83c-1.491 0-1.956.925-1.956 1.874v2.25h3.328l-.532 3.47h-2.796v8.385C19.612 23.027 24 18.062 24 12.073z"/>
                  </svg>
                </a>

                {/* X */}
                <a
                  href={downloadLinks.xUrl || 'https://x.com'}
                  target="_blank"
                  rel="noopener noreferrer"
                  aria-label="X (formerly Twitter)"
                  className="w-8 h-8 rounded-full bg-brand-500 hover:bg-brand-400 text-obsidian-bg flex items-center justify-center transition-all duration-200 shadow-md shadow-brand-500/20 hover:scale-110 active:scale-95 group"
                >
                  <svg className="w-3.5 h-3.5 fill-current transition-transform group-hover:scale-105" viewBox="0 0 24 24">
                    <path d="M18.244 2.25h3.308l-7.227 8.26 8.502 11.24H16.17l-5.214-6.817L4.99 21.75H1.68l7.73-8.835L1.254 2.25H8.08l4.713 6.231zm-1.161 17.52h1.833L7.084 4.126H5.117z"/>
                  </svg>
                </a>
              </div>
            </div>
          </div>
        </div>

        {/* Bottom Bar */}
        <div className="pt-8 border-t border-obsidian-border/60 flex flex-col sm:flex-row items-center justify-between text-xs text-slate-500">
          <p>© {new Date().getFullYear()} Simsdey Global Connectivity Platform. All rights reserved.</p>
          <p className="flex items-center gap-1 mt-2 sm:mt-0">
            Engineered with <Heart className="w-3.5 h-3.5 text-brand-500 fill-brand-500" /> for global travelers & digital nomads.
          </p>
        </div>

      </div>

      {/* Register / Create Account Modal */}
      <AuthModal 
        isOpen={authModalOpen} 
        onClose={() => setAuthModalOpen(false)} 
        initialMode="register" 
      />
    </footer>
  );
}
