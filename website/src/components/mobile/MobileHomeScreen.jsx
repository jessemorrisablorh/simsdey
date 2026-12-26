import React, { useState, useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Bell,
  Settings,
  ShieldAlert,
  Wallet,
  Plus,
  Cpu,
  Smartphone,
  Gift,
  QrCode,
  MailCheck,
  RefreshCw,
  Check,
  LogIn,
} from 'lucide-react';
import { collection, query, where, onSnapshot } from 'firebase/firestore';
import { sendEmailVerification } from 'firebase/auth';
import { db } from '../../firebase';
import { useAuth } from '../../context/AuthContext';
import { formatDataAllowance } from '../../utils/formatters';
import AuthModal from '../AuthModal';
import ESimInstallModal from '../ESimInstallModal';
import MyEsimsModal from '../MyEsimsModal';
import CurrencySelectorModal from '../CurrencySelectorModal';
import MobileAppBar from './MobileAppBar';
import MobileNotificationsSheet, { useNotificationsFeed } from './MobileNotificationsSheet';

/**
 * 1-to-1 Mobile Web mirror of Flutter's lib/features/home/screens/home_screen.dart
 */
export default function MobileHomeScreen() {
  const navigate = useNavigate();
  const {
    currentUser,
    userProfile,
    walletBalance,
    activeCurrency,
    formatPrice,
    isAdmin,
  } = useAuth();

  const [esims, setEsims] = useState([]);
  const [loadingEsims, setLoadingEsims] = useState(false);
  const [selectedOrder, setSelectedOrder] = useState(null);
  const [myEsimsOpen, setMyEsimsOpen] = useState(false);
  const [authModalOpen, setAuthModalOpen] = useState(false);
  const [notifOpen, setNotifOpen] = useState(false);
  const [currencyOpen, setCurrencyOpen] = useState(false);
  const [verifyFeedback, setVerifyFeedback] = useState('');

  const notifFeed = useNotificationsFeed();

  useEffect(() => {
    if (!currentUser?.uid) {
      setEsims([]);
      setLoadingEsims(false);
      return;
    }

    setLoadingEsims(true);
    const q = query(
      collection(db, 'esim_orders'),
      where('userId', '==', currentUser.uid)
    );

    const unsub = onSnapshot(
      q,
      (snap) => {
        const list = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
        list.sort((a, b) => {
          const ta = a.purchasedAt?.toMillis?.() || new Date(a.purchasedAt || 0).getTime() || 0;
          const tb = b.purchasedAt?.toMillis?.() || new Date(b.purchasedAt || 0).getTime() || 0;
          return tb - ta;
        });
        setEsims(list);
        setLoadingEsims(false);
      },
      () => setLoadingEsims(false)
    );

    return () => unsub();
  }, [currentUser?.uid]);

  const firstName = currentUser
    ? (
        userProfile?.fullName ||
        currentUser.displayName ||
        currentUser.email?.split('@')[0] ||
        'Traveler'
      )
        .trim()
        .split(' ')[0]
    : '';

  const handleAddMoney = () => {
    if (!currentUser) {
      setAuthModalOpen(true);
      return;
    }
    navigate('/wallet?action=deposit');
  };

  const handleWithdraw = () => {
    if (!currentUser) {
      setAuthModalOpen(true);
      return;
    }
    navigate('/wallet?action=withdraw');
  };

  const handleResendVerification = async () => {
    if (!currentUser) return;
    try {
      await sendEmailVerification(currentUser);
      setVerifyFeedback(`Verification link resent to ${currentUser.email}!`);
    } catch (_) {
      setVerifyFeedback('Verification email recently sent. Please check your inbox.');
    }
  };

  const handleCheckVerified = async () => {
    if (!currentUser) return;
    try {
      await currentUser.reload();
      if (currentUser.emailVerified) {
        setVerifyFeedback('Email verified! Purchases unlocked.');
      } else {
        setVerifyFeedback('Not verified yet. Open the link in your email inbox.');
      }
    } catch (_) {}
  };

  return (
    <div className="min-h-screen bg-[#090D16] text-slate-100">
      {/* Native Home AppBar (Hello + Admin + Bell + Settings) */}
      <MobileAppBar
        showBack={false}
        left={
          <div className="flex items-center gap-2.5 min-w-0">
            <div className="w-[34px] h-[34px] rounded-full bg-brand-500/15 border border-brand-500/30 flex items-center justify-center text-base shrink-0 select-none">
              👋
            </div>
            <div className="min-w-0">
              <div className="text-sm font-extrabold text-white truncate leading-tight">
                {firstName ? `Hello, ${firstName}` : 'Hello'}
              </div>
              <div className="text-[11px] text-slate-400 truncate leading-tight">
                Welcome to Simsdey
              </div>
            </div>
          </div>
        }
        actions={
          <div className="flex items-center gap-0.5">
            {!currentUser && (
              <button
                type="button"
                onClick={() => setAuthModalOpen(true)}
                className="mr-1 px-3 py-1.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-[11px] flex items-center gap-1 active:scale-95 transition-transform"
              >
                <LogIn className="w-3.5 h-3.5" />
                <span>Sign In</span>
              </button>
            )}
            {isAdmin && (
              <button
                type="button"
                onClick={() => navigate('/admin')}
                aria-label="Admin Portal"
                className="p-2 rounded-xl text-brand-400 hover:bg-white/10 transition-colors"
              >
                <ShieldAlert className="w-[21px] h-[21px]" />
              </button>
            )}
            <button
              type="button"
              onClick={() => setNotifOpen(true)}
              aria-label="Notifications"
              className="relative p-2 rounded-xl text-slate-200 hover:text-white hover:bg-white/10 transition-colors"
            >
              <Bell className="w-[21px] h-[21px]" />
              {notifFeed.unreadCount > 0 && (
                <span className="absolute top-1.5 right-1.5 min-w-[16px] h-4 px-1 rounded-full bg-brand-500 text-obsidian-bg text-[10px] font-extrabold flex items-center justify-center leading-none">
                  {notifFeed.unreadCount > 9 ? '9+' : notifFeed.unreadCount}
                </span>
              )}
            </button>
            <button
              type="button"
              onClick={() => navigate('/profile')}
              aria-label="Settings"
              className="p-2 rounded-xl text-slate-200 hover:text-white hover:bg-white/10 transition-colors"
            >
              <Settings className="w-[21px] h-[21px]" />
            </button>
          </div>
        }
      />

      <div className="px-5 py-4 space-y-5 max-w-lg mx-auto">
        {/* Email Verification Banner (matches Flutter home_screen.dart) */}
        {currentUser && !currentUser.emailVerified && (
          <div className="p-4 rounded-2xl bg-[#1E293B] border border-amber-500/50 shadow-lg space-y-2.5">
            <div className="flex items-start justify-between gap-2">
              <div className="flex items-center gap-2.5 min-w-0">
                <div className="p-2 rounded-full bg-amber-500/20 text-amber-400 shrink-0">
                  <MailCheck className="w-4 h-4" />
                </div>
                <div className="min-w-0">
                  <p className="text-xs font-bold text-white">Action Required: Verify Email</p>
                  <p className="text-[11px] text-slate-400 truncate">
                    Link sent to {currentUser.email}
                  </p>
                </div>
              </div>
              <span className="px-2 py-0.5 rounded bg-red-500/15 border border-red-500/30 text-red-400 text-[9px] font-extrabold uppercase tracking-wider shrink-0">
                Verify
              </span>
            </div>
            {verifyFeedback && (
              <p className="text-[11px] text-brand-400 font-semibold">{verifyFeedback}</p>
            )}
            <div className="grid grid-cols-2 gap-2.5">
              <button
                type="button"
                onClick={handleResendVerification}
                className="py-2 rounded-xl border border-white/25 text-white text-xs font-semibold flex items-center justify-center gap-1.5"
              >
                <RefreshCw className="w-3.5 h-3.5" />
                Resend Link
              </button>
              <button
                type="button"
                onClick={handleCheckVerified}
                className="py-2 rounded-xl bg-brand-500 text-obsidian-bg text-xs font-bold flex items-center justify-center gap-1.5"
              >
                <Check className="w-3.5 h-3.5" />
                I&apos;ve Verified
              </button>
            </div>
          </div>
        )}

        {/* 1. Premium Wallet Card (exact match to Flutter HomeScreen._buildWalletCard) */}
        <div className="relative overflow-hidden rounded-[20px] bg-gradient-to-br from-[#090D16] to-[#1E293B] border border-[#23354E]/80 shadow-2xl shadow-black/50 p-[22px]">
          {/* Decorative lime circles */}
          <div className="pointer-events-none absolute -top-11 -right-11 w-[170px] h-[170px] rounded-full bg-brand-500/10" />
          <div className="pointer-events-none absolute -top-4 right-9 w-[90px] h-[90px] rounded-full bg-brand-500/15" />
          <div className="pointer-events-none absolute top-6 -right-4 w-[110px] h-[110px] rounded-full border-[1.5px] border-brand-500/20" />
          <div className="pointer-events-none absolute -bottom-9 right-[70px] w-20 h-20 rounded-full bg-brand-500/10" />

          <div className="relative z-10">
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2.5">
                <div className="p-[7px] rounded-[10px] bg-brand-500/15 text-brand-400">
                  <Wallet className="w-[18px] h-[18px]" />
                </div>
                <span className="text-[11px] font-medium text-white/75 tracking-wide">
                  Available Balance
                </span>
              </div>

              <button
                type="button"
                onClick={() => setCurrencyOpen(true)}
                className="px-2.5 py-1 rounded-full bg-white/10 hover:bg-white/15 border border-white/10 text-[11px] font-bold text-white flex items-center gap-1.5 transition-colors"
              >
                <span>{activeCurrency.flag}</span>
                <span>{activeCurrency.code}</span>
              </button>
            </div>

            <div className="mt-3.5 font-display font-extrabold text-[34px] leading-none tracking-tight text-white">
              {formatPrice(walletBalance)}
            </div>

            <div className="mt-5 grid grid-cols-2 gap-3">
              <button
                type="button"
                onClick={handleAddMoney}
                className="py-3 rounded-xl bg-brand-500 text-obsidian-bg font-bold text-xs flex items-center justify-center gap-1.5 shadow-lg shadow-brand-500/20 active:scale-95 transition-transform"
              >
                <Plus className="w-4 h-4 stroke-[2.5]" />
                <span>Add Money</span>
              </button>
              <button
                type="button"
                onClick={handleWithdraw}
                className="py-3 rounded-xl border border-white/30 text-white font-bold text-xs hover:bg-white/5 active:scale-95 transition-all"
              >
                Withdraw
              </button>
            </div>
          </div>
        </div>

        {/* 2. Quick Power Tools Strip (matches Flutter _buildQuickActionStrip) */}
        <div className="grid grid-cols-4 gap-2">
          <button
            type="button"
            onClick={() => navigate('/compatibility')}
            className="py-2.5 px-1 rounded-[14px] bg-[#131D31] border border-[#1E293B] flex flex-col items-center gap-1.5 active:scale-95 transition-transform"
          >
            <div className="p-2 rounded-full bg-brand-500/15 text-brand-400">
              <Smartphone className="w-5 h-5" />
            </div>
            <span className="text-[11px] font-semibold text-white truncate max-w-full">
              Scan Phone
            </span>
          </button>

          <button
            type="button"
            onClick={() => navigate('/esim')}
            className="py-2.5 px-1 rounded-[14px] bg-[#131D31] border border-[#1E293B] flex flex-col items-center gap-1.5 active:scale-95 transition-transform"
          >
            <div className="p-2 rounded-full bg-amber-500/15 text-amber-400">
              <Cpu className="w-5 h-5" />
            </div>
            <span className="text-[11px] font-semibold text-white truncate max-w-full">
              eSIM Store
            </span>
          </button>

          <button
            type="button"
            onClick={() => navigate('/referrals')}
            className="py-2.5 px-1 rounded-[14px] bg-[#131D31] border border-[#1E293B] flex flex-col items-center gap-1.5 active:scale-95 transition-transform"
          >
            <div className="p-2 rounded-full bg-emerald-500/15 text-emerald-400">
              <Gift className="w-5 h-5" />
            </div>
            <span className="text-[11px] font-semibold text-white truncate max-w-full">
              Give $3
            </span>
          </button>

          <button
            type="button"
            onClick={() => {
              if (!currentUser) {
                setAuthModalOpen(true);
                return;
              }
              setMyEsimsOpen(true);
            }}
            className="py-2.5 px-1 rounded-[14px] bg-[#131D31] border border-[#1E293B] flex flex-col items-center gap-1.5 active:scale-95 transition-transform"
          >
            <div className="p-2 rounded-full bg-sky-500/15 text-sky-400">
              <QrCode className="w-5 h-5" />
            </div>
            <span className="text-[11px] font-semibold text-white truncate max-w-full">
              QR Vault
            </span>
          </button>
        </div>

        {/* 3. My Purchased eSIMs Header */}
        <div className="pt-1 flex items-center justify-between gap-2">
          <div className="flex items-center gap-2 min-w-0">
            <Cpu className="w-5 h-5 text-brand-400 shrink-0" />
            <h2 className="font-display font-extrabold text-[17px] text-white truncate">
              My Purchased eSIMs
            </h2>
          </div>
          {esims.length > 0 && (
            <span className="px-2.5 py-0.5 rounded-full bg-brand-500/15 text-brand-400 text-[11px] font-bold shrink-0">
              {esims.length} Active
            </span>
          )}
        </div>

        {/* 4. Purchased eSIMs List or Empty State */}
        {loadingEsims ? (
          <div className="py-12 flex justify-center">
            <div className="w-7 h-7 rounded-full border-2 border-brand-500 border-t-transparent animate-spin" />
          </div>
        ) : esims.length === 0 ? (
          <div className="py-8 px-5 rounded-[18px] bg-[#131D31] border border-[#1E293B] text-center space-y-3">
            <div className="w-14 h-14 rounded-2xl bg-brand-500/10 border border-brand-500/20 text-brand-400 flex items-center justify-center mx-auto">
              <Cpu className="w-7 h-7" />
            </div>
            <h3 className="font-display font-bold text-base text-white">
              No eSIMs purchased yet
            </h3>
            <p className="text-xs text-slate-400 leading-relaxed max-w-xs mx-auto">
              Purchase high-speed global mobile data plans in over 190+ countries with instant digital activation.
            </p>
            <button
              type="button"
              onClick={() => navigate('/esim')}
              className="mt-1 inline-flex items-center justify-center gap-2 px-6 py-3 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs shadow-lg shadow-brand-500/20 active:scale-95 transition-transform"
            >
              <Plus className="w-4 h-4" />
              <span>Purchase eSIM</span>
            </button>
          </div>
        ) : (
          <div className="space-y-3.5 pb-16">
            {esims.map((esim) => {
              const totalMb = Number(esim.dataAllowanceMb || 0);
              const remMb = Number(
                esim.dataRemainingMb !== undefined ? esim.dataRemainingMb : totalMb
              );
              const pct = totalMb > 0 ? Math.min(100, Math.max(0, (remMb / totalMb) * 100)) : 100;
              const expiresStr = esim.expiresAt
                ? new Date(esim.expiresAt?.toDate ? esim.expiresAt.toDate() : esim.expiresAt).toLocaleDateString()
                : `${esim.validityDays || 7} Days`;

              return (
                <div
                  key={esim.id}
                  className="p-[18px] rounded-[18px] bg-[#131D31] border border-[#1E293B] space-y-3.5"
                >
                  <div className="flex items-start justify-between gap-3">
                    <div className="flex items-center gap-3 min-w-0">
                      <div className="w-10 h-10 rounded-full bg-[#1E293B] flex items-center justify-center text-xl shrink-0">
                        {esim.flag || '🌍'}
                      </div>
                      <div className="min-w-0">
                        <h3 className="font-bold text-[15px] text-white truncate">
                          {esim.planName || 'eSIM Data Plan'}
                        </h3>
                        <p className="text-[11px] text-slate-400 truncate">
                          {esim.countryName || esim.countryCode} • ICCID: {esim.iccid || 'N/A'}
                        </p>
                      </div>
                    </div>
                    <span className="px-2 py-0.5 rounded-full text-[10px] font-extrabold bg-emerald-500/15 text-emerald-400 border border-emerald-500/30 uppercase shrink-0">
                      {esim.status || 'Active'}
                    </span>
                  </div>

                  <div>
                    <div className="flex items-center justify-between text-xs mb-1.5">
                      <span className="font-semibold text-white">
                        {formatDataAllowance(remMb)} remaining
                      </span>
                      <span className="text-[11px] text-slate-400">
                        {formatDataAllowance(totalMb)} total
                      </span>
                    </div>
                    <div className="h-1.5 rounded-full bg-[#1E293B] overflow-hidden">
                      <div
                        className="h-full rounded-full bg-brand-500"
                        style={{ width: `${pct}%` }}
                      />
                    </div>
                  </div>

                  <div className="flex items-center justify-between gap-2 pt-0.5">
                    <span className="text-[11px] text-slate-400 truncate">
                      Expires {expiresStr}
                    </span>
                    <button
                      type="button"
                      onClick={() => setSelectedOrder(esim)}
                      className="px-3 py-1.5 rounded-lg border border-brand-500/40 text-brand-400 hover:bg-brand-500/10 text-xs font-bold flex items-center gap-1.5 shrink-0"
                    >
                      <QrCode className="w-3.5 h-3.5" />
                      <span>View QR Code</span>
                    </button>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>

      {/* Floating Action Button matching HomeScreen when user already has >=1 eSIM */}
      {esims.length > 0 && (
        <button
          type="button"
          onClick={() => navigate('/esim')}
          className="fixed left-4 bottom-[86px] z-30 px-4 py-3 rounded-2xl bg-brand-500 text-obsidian-bg font-extrabold text-xs shadow-xl shadow-brand-500/25 flex items-center gap-2 active:scale-95 transition-transform"
        >
          <Plus className="w-4 h-4 stroke-[2.5]" />
          <span>Purchase eSIM</span>
        </button>
      )}

      <AuthModal isOpen={authModalOpen} onClose={() => setAuthModalOpen(false)} />
      <ESimInstallModal
        isOpen={Boolean(selectedOrder)}
        onClose={() => setSelectedOrder(null)}
        order={selectedOrder}
      />
      <MyEsimsModal isOpen={myEsimsOpen} onClose={() => setMyEsimsOpen(false)} />
      <CurrencySelectorModal
        isOpen={currencyOpen}
        onClose={() => setCurrencyOpen(false)}
      />
      <MobileNotificationsSheet
        isOpen={notifOpen}
        onClose={() => setNotifOpen(false)}
        feed={notifFeed}
      />
    </div>
  );
}
