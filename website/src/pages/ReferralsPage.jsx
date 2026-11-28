import React, { useState } from 'react';
import { Gift, Copy, Check, Users, Sparkles, DollarSign, ArrowRight, Share2 } from 'lucide-react';
import { QRCodeSVG } from 'qrcode.react';
import confetti from 'canvas-confetti';
import { useAuth } from '../context/AuthContext';
import AuthModal from '../components/AuthModal';

export default function ReferralsPage() {
  const { currentUser, userProfile, formatPrice } = useAuth();
  const [copied, setCopied] = useState(false);
  const [authModalOpen, setAuthModalOpen] = useState(false);
  const [appliedPartner, setAppliedPartner] = useState(false);

  const referralCode = userProfile?.referralCode || (currentUser ? `SIMS${currentUser.uid.substring(0, 4).toUpperCase()}` : 'SIMSDEY');
  const shareUrl = `https://simsdey.com?ref=${referralCode}`;

  const handleCopy = () => {
    navigator.clipboard.writeText(shareUrl);
    setCopied(true);
    confetti({
      particleCount: 50,
      spread: 60,
      colors: ['#84cc16', '#a3e635'],
    });
    setTimeout(() => setCopied(false), 2000);
  };

  return (
    <div className="max-w-5xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
      
      {/* Banner */}
      <div className="p-8 sm:p-12 rounded-3xl bg-gradient-to-br from-brand-600 via-brand-500 to-lime-400 text-obsidian-bg text-center relative overflow-hidden mb-12 shadow-2xl">
        <div className="inline-flex items-center gap-1.5 px-3.5 py-1 rounded-full bg-black/20 text-black text-xs font-black uppercase tracking-wider mb-4">
          <Gift className="w-3.5 h-3.5" />
          <span>The #1 Growth Engine</span>
        </div>
        <h1 className="font-display font-extrabold text-4xl sm:text-6xl text-black tracking-tight max-w-2xl mx-auto">
          Give $3.00, Get $3.00.
        </h1>
        <p className="text-black/80 font-medium text-sm sm:text-base max-w-xl mx-auto mt-3">
          Give your friends $3.00 in free Simsdey wallet credit on their first order. When they complete it, you get $3.00 straight to your wallet.
        </p>

        {/* Action */}
        <div className="mt-8 max-w-md mx-auto flex items-center gap-2 p-2 rounded-2xl bg-black/25 backdrop-blur-md border border-black/10">
          <input
            readOnly
            value={shareUrl}
            className="w-full bg-transparent px-3 text-black font-mono font-bold text-xs select-all focus:outline-none"
          />
          <button
            onClick={currentUser ? handleCopy : () => setAuthModalOpen(true)}
            className="px-5 py-2.5 rounded-xl bg-black text-brand-400 font-extrabold text-xs shrink-0 flex items-center gap-1.5 hover:bg-neutral-900 transition-colors"
          >
            {copied ? <Check className="w-3.5 h-3.5" /> : <Copy className="w-3.5 h-3.5" />}
            <span>{copied ? 'Copied Link' : 'Copy Link'}</span>
          </button>
        </div>
      </div>

      {/* 3 Step Visual */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-6 mb-12">
        <div className="p-6 rounded-2xl bg-obsidian-card border border-obsidian-border text-center">
          <div className="w-10 h-10 rounded-xl bg-brand-500/10 text-brand-400 font-bold text-sm flex items-center justify-center mx-auto mb-3">1</div>
          <h4 className="font-bold text-white text-base">Share Your Link</h4>
          <p className="text-xs text-slate-400 mt-1">Send your link to friends, travel groups, or digital nomad forums.</p>
        </div>
        <div className="p-6 rounded-2xl bg-obsidian-card border border-obsidian-border text-center">
          <div className="w-10 h-10 rounded-xl bg-brand-500/10 text-brand-400 font-bold text-sm flex items-center justify-center mx-auto mb-3">2</div>
          <h4 className="font-bold text-white text-base">They Get $3 Off</h4>
          <p className="text-xs text-slate-400 mt-1">They immediately save $3.00 on their first travel eSIM or number order.</p>
        </div>
        <div className="p-6 rounded-2xl bg-obsidian-card border border-obsidian-border text-center">
          <div className="w-10 h-10 rounded-xl bg-brand-500/10 text-brand-400 font-bold text-sm flex items-center justify-center mx-auto mb-3">3</div>
          <h4 className="font-bold text-white text-base">You Get $3 Cash</h4>
          <p className="text-xs text-slate-400 mt-1">Funds land in your wallet ready to withdraw to Mobile Money or Bank.</p>
        </div>
      </div>

      {/* Creator & Affiliate Program */}
      <div className="p-8 sm:p-10 rounded-3xl bg-obsidian-card border border-brand-500/30 flex flex-col md:flex-row items-center justify-between gap-8">
        <div>
          <span className="px-2.5 py-0.5 rounded text-[10px] font-extrabold uppercase bg-brand-500/20 text-brand-400">
            For Influencers & Travel Creators
          </span>
          <h3 className="font-display font-extrabold text-2xl text-white mt-2">
            Simsdey Creator Partner Program (10% Lifetime RevShare)
          </h3>
          <p className="text-xs sm:text-sm text-slate-400 max-w-xl mt-2 leading-relaxed">
            Are you a travel vlogger, nomad community admin, or agency? Join our official affiliate tier to earn a permanent 10% commission on all subsequent eSIM renewals your audience buys.
          </p>
        </div>

        <button
          onClick={() => {
            if (!currentUser) return setAuthModalOpen(true);
            setAppliedPartner(true);
            confetti();
          }}
          className="px-6 py-3.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 shrink-0 transition-all shadow-lg shadow-brand-500/10"
        >
          {appliedPartner ? '✓ Partner Request Submitted' : 'Apply for Creator Tier (10%)'}
        </button>
      </div>

      <AuthModal isOpen={authModalOpen} onClose={() => setAuthModalOpen(false)} />

    </div>
  );
}
