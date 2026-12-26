import React, { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Share2,
  Coins,
  Wallet,
  CreditCard,
  Gift,
  Smartphone,
  QrCode,
  Headphones,
  ShieldAlert,
  FileText,
  LogOut,
  LogIn,
  ChevronRight,
  Check,
} from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import AuthModal from '../AuthModal';
import CurrencySelectorModal from '../CurrencySelectorModal';
import MyEsimsModal from '../MyEsimsModal';
import MobileAppBar from './MobileAppBar';

function SectionHeader({ title }) {
  return (
    <div className="px-1 text-[11px] font-extrabold tracking-wider text-slate-400 uppercase">
      {title}
    </div>
  );
}

function ProfileTile({ icon: Icon, iconBg, title, subtitle, trailing, onClick }) {
  return (
    <button
      type="button"
      onClick={onClick}
      className="w-full px-4 py-3.5 flex items-center gap-3.5 text-left hover:bg-white/5 active:bg-white/10 transition-colors"
    >
      <div className={`w-9 h-9 rounded-xl flex items-center justify-center shrink-0 ${iconBg}`}>
        <Icon className="w-[18px] h-[18px]" />
      </div>
      <div className="flex-1 min-w-0">
        <div className="text-[13px] font-semibold text-white truncate">{title}</div>
        {subtitle && (
          <div className="text-[11px] text-slate-400 truncate mt-0.5">{subtitle}</div>
        )}
      </div>
      <div className="flex items-center gap-2 shrink-0">
        {trailing}
        <ChevronRight className="w-4 h-4 text-slate-500" />
      </div>
    </button>
  );
}

/**
 * 1-to-1 Mobile Web mirror of Flutter's lib/features/profile/screens/profile_screen.dart
 */
export default function MobileProfileScreen() {
  const navigate = useNavigate();
  const {
    currentUser,
    userProfile,
    activeCurrency,
    walletBalance,
    formatPrice,
    logout,
    isAdmin,
  } = useAuth();

  const [currencyOpen, setCurrencyOpen] = useState(false);
  const [myEsimsOpen, setMyEsimsOpen] = useState(false);
  const [authModalOpen, setAuthModalOpen] = useState(false);
  const [sharedNotice, setSharedNotice] = useState(false);

  const displayName = currentUser
    ? userProfile?.fullName || currentUser.displayName || 'Simsdey Traveler'
    : 'Guest Visitor';
  const initial = displayName.trim().charAt(0).toUpperCase() || 'S';

  const handleShare = async () => {
    const shareData = {
      title: 'Simsdey Global eSIM & Virtual Numbers',
      text: 'Get instant travel eSIM data and private virtual phone numbers on Simsdey.',
      url: window.location.origin,
    };
    try {
      if (navigator.share) {
        await navigator.share(shareData);
      } else {
        await navigator.clipboard.writeText(window.location.origin);
        setSharedNotice(true);
        setTimeout(() => setSharedNotice(false), 2000);
      }
    } catch (_) {}
  };

  return (
    <div className="min-h-screen bg-[#090D16] text-slate-100 pb-10">
      <MobileAppBar
        title="My Profile"
        fallbackTo="/"
        actions={
          <button
            type="button"
            onClick={handleShare}
            aria-label="Share Simsdey"
            className="p-2 rounded-xl text-slate-200 hover:text-white hover:bg-white/10 transition-colors"
          >
            {sharedNotice ? (
              <Check className="w-5 h-5 text-brand-400" />
            ) : (
              <Share2 className="w-5 h-5" />
            )}
          </button>
        }
      />

      <div className="px-5 py-4 space-y-5 max-w-lg mx-auto">
        {/* 1. User Profile Header Card */}
        <div className="p-5 rounded-[20px] bg-[#131D31] border border-[#1E293B] shadow-xl">
          <div className="flex items-center gap-4">
            <div className="w-16 h-16 rounded-full bg-brand-500/15 border border-brand-500/30 flex items-center justify-center font-display font-extrabold text-2xl text-brand-400 shrink-0">
              {initial}
            </div>
            <div className="flex-1 min-w-0">
              <h2 className="font-display font-bold text-lg text-white truncate">
                {displayName}
              </h2>
              <p className="text-xs text-slate-400 truncate mt-0.5">
                {currentUser ? currentUser.email : 'Sign in to sync wallet, eSIMs & numbers'}
              </p>
              <div className="mt-2 flex items-center gap-2">
                <span
                  className={`px-2 py-0.5 rounded-full text-[10px] font-bold uppercase ${
                    currentUser?.emailVerified
                      ? 'bg-emerald-500/15 text-emerald-400 border border-emerald-500/30'
                      : 'bg-brand-500/15 text-brand-400 border border-brand-500/30'
                  }`}
                >
                  {currentUser
                    ? currentUser.emailVerified
                      ? 'Verified'
                      : 'Active'
                    : 'Guest'}
                </span>
                {isAdmin && (
                  <span className="px-2 py-0.5 rounded-full text-[10px] font-bold uppercase bg-orange-500/15 text-orange-400 border border-orange-500/30">
                    Admin
                  </span>
                )}
              </div>
            </div>
          </div>

          {!currentUser && (
            <button
              type="button"
              onClick={() => setAuthModalOpen(true)}
              className="mt-4 w-full py-3 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs flex items-center justify-center gap-2 shadow-lg shadow-brand-500/20"
            >
              <LogIn className="w-4 h-4" />
              <span>Sign In / Create Account</span>
            </button>
          )}
        </div>

        {/* 2. Account & Security */}
        <div className="space-y-2.5">
          <SectionHeader title="Account & Billing" />
          <div className="rounded-2xl bg-[#131D31] border border-[#1E293B] divide-y divide-[#1E293B] overflow-hidden">
            <ProfileTile
              icon={Coins}
              iconBg="bg-brand-500/15 text-brand-400"
              title="Display Currency"
              subtitle={`${activeCurrency.flag} ${activeCurrency.name} (${activeCurrency.code} ${activeCurrency.symbol})`}
              trailing={
                <span className="px-2 py-0.5 rounded-lg bg-brand-500/15 text-brand-400 text-[11px] font-bold">
                  {activeCurrency.code}
                </span>
              }
              onClick={() => setCurrencyOpen(true)}
            />
            <ProfileTile
              icon={Wallet}
              iconBg="bg-sky-500/15 text-sky-400"
              title="Wallet & Billing"
              subtitle={`Balance: ${formatPrice(walletBalance)} • Funds & receipts`}
              onClick={() => navigate('/wallet')}
            />
            <ProfileTile
              icon={CreditCard}
              iconBg="bg-emerald-500/15 text-emerald-400"
              title="Withdrawal Methods"
              subtitle="Manage MoMo and bank accounts for payouts"
              onClick={() => navigate('/wallet?action=withdraw')}
            />
          </div>
        </div>

        {/* 3. Growth & Rewards */}
        <div className="space-y-2.5">
          <SectionHeader title="Growth & Rewards" />
          <div className="rounded-2xl bg-[#131D31] border border-[#1E293B] overflow-hidden">
            <ProfileTile
              icon={Gift}
              iconBg="bg-brand-500/15 text-brand-400"
              title="Refer & Earn ($3 Bonus)"
              subtitle="Invite friends or earn 10% affiliate commission"
              trailing={
                <span className="px-2 py-0.5 rounded-lg bg-brand-500/15 text-brand-400 text-[11px] font-bold">
                  $3 Bonus
                </span>
              }
              onClick={() => navigate('/referrals')}
            />
          </div>
        </div>

        {/* 4. Telecom Tools */}
        <div className="space-y-2.5">
          <SectionHeader title="Telecom & Tools" />
          <div className="rounded-2xl bg-[#131D31] border border-[#1E293B] divide-y divide-[#1E293B] overflow-hidden">
            <ProfileTile
              icon={Smartphone}
              iconBg="bg-sky-500/15 text-sky-400"
              title="eSIM Compatibility Scanner"
              subtitle="Check if your phone supports eSIM profiles"
              onClick={() => navigate('/compatibility')}
            />
            <ProfileTile
              icon={QrCode}
              iconBg="bg-amber-500/15 text-amber-400"
              title="My eSIM QR Vault"
              subtitle="View installed eSIM QR codes & LPA details"
              onClick={() => {
                if (!currentUser) {
                  setAuthModalOpen(true);
                  return;
                }
                setMyEsimsOpen(true);
              }}
            />
            {isAdmin && (
              <ProfileTile
                icon={ShieldAlert}
                iconBg="bg-orange-500/15 text-orange-400"
                title="Admin Dashboard"
                subtitle="Manage providers, pricing, users & orders"
                onClick={() => navigate('/admin')}
              />
            )}
          </div>
        </div>

        {/* 5. Support & Legal */}
        <div className="space-y-2.5">
          <SectionHeader title="Support & Legal" />
          <div className="rounded-2xl bg-[#131D31] border border-[#1E293B] divide-y divide-[#1E293B] overflow-hidden">
            <ProfileTile
              icon={Headphones}
              iconBg="bg-brand-500/15 text-brand-400"
              title="Live Chat Support"
              subtitle="Chat directly with our support team in real-time"
              trailing={
                <span className="flex items-center gap-1.5 text-[11px] font-bold text-emerald-400">
                  <span className="w-2 h-2 rounded-full bg-emerald-400" />
                  Online
                </span>
              }
              onClick={() =>
                window.dispatchEvent(new CustomEvent('simsdey:open-support-chat'))
              }
            />
            <ProfileTile
              icon={Share2}
              iconBg="bg-amber-500/15 text-amber-400"
              title="Share Simsdey"
              subtitle="Share Simsdey link with friends & travelers"
              onClick={handleShare}
            />
            <ProfileTile
              icon={FileText}
              iconBg="bg-slate-500/20 text-slate-300"
              title="Terms, Privacy & Refund Policy"
              subtitle="Read legal & auto-refund guarantees"
              onClick={() => navigate('/terms')}
            />
          </div>
        </div>

        {/* 6. Sign Out */}
        {currentUser && (
          <button
            type="button"
            onClick={async () => {
              await logout();
              navigate('/');
            }}
            className="w-full py-3.5 rounded-2xl border border-red-500/60 text-red-400 font-bold text-xs flex items-center justify-center gap-2 hover:bg-red-500/10 active:scale-95 transition-all"
          >
            <LogOut className="w-4 h-4" />
            <span>Sign Out</span>
          </button>
        )}

        {/* App Version Footer */}
        <div className="pt-2 pb-4 flex flex-col items-center gap-2 text-center">
          <img
            src="/logo.png"
            alt="Simsdey"
            className="w-7 h-7 rounded-lg object-cover"
          />
          <span className="text-[11px] text-slate-500 font-medium">
            Simsdey Telecom • Mobile Web
          </span>
        </div>
      </div>

      <CurrencySelectorModal
        isOpen={currencyOpen}
        onClose={() => setCurrencyOpen(false)}
      />
      <MyEsimsModal isOpen={myEsimsOpen} onClose={() => setMyEsimsOpen(false)} />
      <AuthModal isOpen={authModalOpen} onClose={() => setAuthModalOpen(false)} />
    </div>
  );
}
