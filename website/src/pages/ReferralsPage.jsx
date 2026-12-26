import React, { useState, useEffect } from 'react';
import { Link } from 'react-router-dom';
import {
  Gift,
  Copy,
  Check,
  Users,
  Sparkles,
  DollarSign,
  Share2,
  QrCode,
  CheckCircle2,
  Clock,
  AlertCircle,
  X,
} from 'lucide-react';
import { QRCodeSVG } from 'qrcode.react';
import confetti from 'canvas-confetti';
import { useAuth } from '../context/AuthContext';
import AuthModal from '../components/AuthModal';
import useIsMobileViewport from '../hooks/useIsMobileViewport';
import MobileAppBar from '../components/mobile/MobileAppBar';
import {
  MIN_REFERRAL_ORDER_USD,
  WELCOME_BONUS_USD,
  MAX_REFERRAL_REWARD_USD,
  ensureUserReferralProfile,
  subscribeToReferralData,
  redeemReferralCode,
  applyForAffiliate,
} from '../services/referralService';

export default function ReferralsPage() {
  const isMobile = useIsMobileViewport();
  const { currentUser, userProfile, formatPrice } = useAuth();
  const [referralData, setReferralData] = useState(null);
  const [copiedLink, setCopiedLink] = useState(false);
  const [copiedCode, setCopiedCode] = useState(false);
  const [showQr, setShowQr] = useState(false);
  const [authModalOpen, setAuthModalOpen] = useState(false);
  const [authInitialMode, setAuthInitialMode] = useState('register');

  // Redeem a friend's code state
  const [redeemInput, setRedeemInput] = useState(() => {
    try {
      return localStorage.getItem('simsdey_pending_ref') || '';
    } catch (_) {
      return '';
    }
  });
  const [redeeming, setRedeeming] = useState(false);
  const [redeemStatus, setRedeemStatus] = useState(null);

  // Affiliate Modal state
  const [affiliateModalOpen, setAffiliateModalOpen] = useState(false);
  const [channelLink, setChannelLink] = useState('');
  const [audienceCount, setAudienceCount] = useState('');
  const [affiliateConsent, setAffiliateConsent] = useState(false);
  const [applyingAffiliate, setApplyingAffiliate] = useState(false);

  useEffect(() => {
    if (!currentUser) {
      setReferralData(null);
      return;
    }

    ensureUserReferralProfile(
      currentUser.uid,
      userProfile?.fullName || currentUser.displayName || 'Traveler',
      userProfile?.referralCode || ''
    );

    const unsub = subscribeToReferralData(currentUser.uid, (data) => {
      setReferralData(data);
    });

    return () => unsub();
  }, [currentUser, userProfile?.fullName, userProfile?.referralCode]);

  const referralCode =
    referralData?.referralCode ||
    userProfile?.referralCode ||
    (currentUser ? `SIMS-VIP-${currentUser.uid.substring(0, 4).toUpperCase()}` : 'SIMSDEY');

  const shareUrl = `https://simsdey.com?ref=${referralCode}`;
  const bonusCredit = Number(userProfile?.referralBonusCredit || 0);
  const hasReferredBy = Boolean(userProfile?.referredBy);
  const isAffiliate = Boolean(referralData?.isAffiliate);

  const handleCopyLink = () => {
    navigator.clipboard.writeText(shareUrl);
    setCopiedLink(true);
    confetti({ particleCount: 50, spread: 60, colors: ['#84cc16', '#a3e635'] });
    setTimeout(() => setCopiedLink(false), 2000);
  };

  const handleCopyCode = () => {
    navigator.clipboard.writeText(referralCode);
    setCopiedCode(true);
    confetti({ particleCount: 40, spread: 50, colors: ['#84cc16', '#10b981'] });
    setTimeout(() => setCopiedCode(false), 2000);
  };

  const handleNativeShare = async () => {
    const shareText = `Get $${WELCOME_BONUS_USD.toFixed(2)} welcome bonus on Simsdey for your next travel eSIM or US/UK verification number! Use my invite code: ${referralCode}`;
    if (navigator.share) {
      try {
        await navigator.share({
          title: `Here is $${WELCOME_BONUS_USD.toFixed(2)} welcome bonus on Simsdey!`,
          text: shareText,
          url: shareUrl,
        });
        return;
      } catch (_) {}
    }
    handleCopyLink();
  };

  const handleRedeemCode = async (e) => {
    e.preventDefault();
    if (!currentUser) {
      setAuthInitialMode('register');
      setAuthModalOpen(true);
      return;
    }
    if (!redeemInput.trim()) return;

    setRedeeming(true);
    setRedeemStatus(null);
    const res = await redeemReferralCode({
      code: redeemInput,
      refereeUserId: currentUser.uid,
      refereeName: userProfile?.fullName || currentUser.displayName || 'Friend',
      refereeEmail: currentUser.email || '',
    });
    setRedeeming(false);

    if (res.success) {
      setRedeemStatus({ type: 'success', text: res.message });
      try {
        sessionStorage.removeItem('simsdey_pending_ref');
        localStorage.removeItem('simsdey_pending_ref');
      } catch (_) {}
      confetti({ particleCount: 70, spread: 70, colors: ['#84cc16', '#22c55e'] });
    } else {
      setRedeemStatus({ type: 'error', text: res.message });
    }
  };

  const handleAffiliateSubmit = async (e) => {
    e.preventDefault();
    if (!currentUser || !channelLink.trim() || !affiliateConsent) return;
    setApplyingAffiliate(true);
    try {
      await applyForAffiliate({
        userId: currentUser.uid,
        channelOrProfileLink: channelLink,
        estimatedAudience: audienceCount,
      });
      setAffiliateModalOpen(false);
      confetti({ particleCount: 80, spread: 80, colors: ['#84cc16', '#a3e635'] });
    } catch (err) {
      console.error('Affiliate apply error:', err);
    } finally {
      setApplyingAffiliate(false);
    }
  };

  const referralsList = referralData?.referrals || [];

  return (
    <div className={isMobile ? 'min-h-screen bg-[#090D16]' : ''}>
      {isMobile && <MobileAppBar title="Refer & Earn ($3)" fallbackTo="/" />}
    <div className={isMobile ? 'max-w-lg mx-auto px-4 py-5' : 'max-w-5xl mx-auto px-4 sm:px-6 lg:px-8 py-12'}>
      {/* Active Referral Welcome Credit Banner */}
      {currentUser && bonusCredit > 0 && (
        <div className="mb-6 p-4 rounded-2xl bg-emerald-500/10 border border-emerald-500/30 flex items-center justify-between gap-4">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-xl bg-emerald-500/20 text-emerald-400 flex items-center justify-center shrink-0">
              <Gift className="w-5 h-5" />
            </div>
            <div>
              <h4 className="font-bold text-emerald-400 text-sm">
                {formatPrice(bonusCredit)} Referral Welcome Credit Active!
              </h4>
              <p className="text-xs text-slate-300 mt-0.5">
                Your discount automatically applies at checkout on your next qualifying order of {formatPrice(MIN_REFERRAL_ORDER_USD)}+ (${MIN_REFERRAL_ORDER_USD.toFixed(0)}+ USD).
              </p>
            </div>
          </div>
        </div>
      )}

      {/* Hero Banner */}
      <div className="p-8 sm:p-12 rounded-3xl bg-gradient-to-br from-brand-600 via-brand-500 to-lime-400 text-obsidian-bg text-center relative overflow-hidden mb-8 shadow-2xl">
        <div className="inline-flex items-center gap-1.5 px-3.5 py-1 rounded-full bg-black/20 text-black text-xs font-black uppercase tracking-wider mb-4">
          <Gift className="w-3.5 h-3.5" aria-hidden="true" />
          <span>Referral &amp; Creator Program</span>
        </div>
        <h1 className="font-display font-extrabold text-4xl sm:text-6xl text-black tracking-tight max-w-2xl mx-auto">
          Earn on Every First Order.
        </h1>
        <p className="text-black/80 font-medium text-sm sm:text-base max-w-xl mx-auto mt-3">
          Friends get ${WELCOME_BONUS_USD.toFixed(2)} off ${MIN_REFERRAL_ORDER_USD.toFixed(0)}+ eSIM orders, and you earn a one-time ${formatPrice(0.10)}–${formatPrice(MAX_REFERRAL_REWARD_USD)} wallet reward the moment they make their first purchase (even Quick OTPs!).
        </p>

        {/* Shareable Invite Code & Link Controls */}
        <div className="mt-8 max-w-lg mx-auto space-y-3">
          <div className="flex items-center gap-2 p-2 rounded-2xl bg-black/25 backdrop-blur-md border border-black/15">
            <span className="px-3 text-[11px] font-bold uppercase text-black/70 shrink-0">
              Code:
            </span>
            <input
              readOnly
              value={referralCode}
              className="w-full bg-transparent text-black font-mono font-extrabold text-sm tracking-widest select-all focus:outline-none"
            />
            <button
              onClick={
                currentUser
                  ? handleCopyCode
                  : () => {
                      setAuthInitialMode('register');
                      setAuthModalOpen(true);
                    }
              }
              className="px-4 py-2 rounded-xl bg-black text-brand-400 font-extrabold text-xs shrink-0 flex items-center gap-1.5 hover:bg-neutral-900 transition-colors"
            >
              {copiedCode ? <Check className="w-3.5 h-3.5" /> : <Copy className="w-3.5 h-3.5" />}
              <span>{copiedCode ? 'Copied' : 'Copy Code'}</span>
            </button>
          </div>

          <div className="flex items-center gap-2 p-2 rounded-2xl bg-black/20 backdrop-blur-md border border-black/10">
            <input
              readOnly
              value={shareUrl}
              className="w-full bg-transparent px-3 text-black font-mono font-bold text-xs select-all focus:outline-none"
            />
            <button
              onClick={
                currentUser
                  ? handleCopyLink
                  : () => {
                      setAuthInitialMode('register');
                      setAuthModalOpen(true);
                    }
              }
              className="px-4 py-2.5 rounded-xl bg-black text-brand-400 font-extrabold text-xs shrink-0 flex items-center gap-1.5 hover:bg-neutral-900 transition-colors"
            >
              {copiedLink ? <Check className="w-3.5 h-3.5" /> : <Copy className="w-3.5 h-3.5" />}
              <span>{copiedLink ? 'Copied Link' : 'Copy Link'}</span>
            </button>
            <button
              onClick={
                currentUser
                  ? handleNativeShare
                  : () => {
                      setAuthInitialMode('register');
                      setAuthModalOpen(true);
                    }
              }
              title="Share"
              className="p-2.5 rounded-xl bg-black/80 text-white hover:bg-black transition-colors shrink-0"
            >
              <Share2 className="w-4 h-4" />
            </button>
            <button
              onClick={() => setShowQr(!showQr)}
              title="Show Invite QR Code"
              className="p-2.5 rounded-xl bg-black/80 text-white hover:bg-black transition-colors shrink-0"
            >
              <QrCode className="w-4 h-4" />
            </button>
          </div>

          {showQr && (
            <div className="mt-4 p-4 rounded-2xl bg-white inline-flex flex-col items-center shadow-xl">
              <QRCodeSVG value={shareUrl} size={140} />
              <span className="text-[11px] font-mono font-bold text-black mt-2">{referralCode}</span>
            </div>
          )}
        </div>
      </div>

      {/* Live Metrics Dashboard (Signed-in Users) */}
      {currentUser && (
        <div className="grid grid-cols-2 md:grid-cols-4 gap-4 mb-8">
          <div className="p-5 rounded-2xl bg-obsidian-card border border-obsidian-border">
            <div className="flex items-center justify-between text-slate-400 text-xs mb-1">
              <span>Friends Invited</span>
              <Users className="w-4 h-4 text-brand-400" />
            </div>
            <div className="font-display font-extrabold text-2xl text-white">
              {referralData?.totalInvited ?? 0}
            </div>
          </div>

          <div className="p-5 rounded-2xl bg-obsidian-card border border-obsidian-border">
            <div className="flex items-center justify-between text-slate-400 text-xs mb-1">
              <span>Completed Orders</span>
              <CheckCircle2 className="w-4 h-4 text-emerald-400" />
            </div>
            <div className="font-display font-extrabold text-2xl text-white">
              {referralData?.totalConverted ?? 0}
            </div>
          </div>

          <div className="p-5 rounded-2xl bg-obsidian-card border border-obsidian-border">
            <div className="flex items-center justify-between text-slate-400 text-xs mb-1">
              <span>Pending Rewards</span>
              <Clock className="w-4 h-4 text-amber-400" />
            </div>
            <div className="font-display font-extrabold text-2xl text-amber-400">
              {formatPrice(referralData?.pendingRewardsUsd ?? 0)}
            </div>
          </div>

          <div className="p-5 rounded-2xl bg-obsidian-card border border-obsidian-border">
            <div className="flex items-center justify-between text-slate-400 text-xs mb-1">
              <span>Total Earned</span>
              <DollarSign className="w-4 h-4 text-brand-400" />
            </div>
            <div className="font-display font-extrabold text-2xl text-brand-400">
              {formatPrice(referralData?.totalEarnedUsd ?? 0)}
            </div>
          </div>
        </div>
      )}

      {/* Redeem a Friend's Code (for signed-in users without a sponsor yet) */}
      {(!currentUser || !hasReferredBy) && (
        <div className="mb-10 p-6 rounded-3xl bg-obsidian-card border border-obsidian-border">
          <div className="flex flex-col md:flex-row md:items-center justify-between gap-4">
            <div>
              <h3 className="font-bold text-white text-base flex items-center gap-2">
                <Sparkles className="w-4 h-4 text-brand-400" />
                <span>Have a Friend's Invite Code?</span>
              </h3>
              <p className="text-xs text-slate-400 mt-1">
                Enter an invite code to unlock a {formatPrice(WELCOME_BONUS_USD)} welcome discount on your next {formatPrice(MIN_REFERRAL_ORDER_USD)}+ order.
              </p>
            </div>
            <form onSubmit={handleRedeemCode} className="flex items-center gap-2 w-full md:w-auto">
              <input
                type="text"
                placeholder="e.g. SIMS-ALE-8F2B"
                value={redeemInput}
                onChange={(e) => setRedeemInput(e.target.value.toUpperCase())}
                className="flex-1 md:w-56 px-4 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white font-mono text-xs uppercase tracking-wider focus:border-brand-500 focus:outline-none"
              />
              <button
                type="submit"
                disabled={redeeming}
                className="px-5 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-colors shrink-0 disabled:opacity-50"
              >
                {redeeming ? 'Claiming...' : `Claim $${WELCOME_BONUS_USD.toFixed(2)} Bonus`}
              </button>
            </form>
          </div>
          {redeemStatus && (
            <div
              className={`mt-3 p-3 rounded-xl text-xs font-semibold flex items-center gap-2 ${
                redeemStatus.type === 'success'
                  ? 'bg-emerald-500/10 text-emerald-400 border border-emerald-500/30'
                  : 'bg-rose-500/10 text-rose-400 border border-rose-500/30'
              }`}
            >
              {redeemStatus.type === 'success' ? (
                <CheckCircle2 className="w-4 h-4 shrink-0" />
              ) : (
                <AlertCircle className="w-4 h-4 shrink-0" />
              )}
              <span>{redeemStatus.text}</span>
            </div>
          )}
        </div>
      )}

      {/* 3 Step Visual */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-6 mb-10">
        <div className="p-6 rounded-2xl bg-obsidian-card border border-obsidian-border text-center">
          <div className="w-10 h-10 rounded-xl bg-brand-500/10 text-brand-400 font-bold text-sm flex items-center justify-center mx-auto mb-3">
            1
          </div>
          <h4 className="font-bold text-white text-base">Share Your Link</h4>
          <p className="text-xs text-slate-400 mt-1">
            Send your link to friends, travel groups, or digital nomad forums.
          </p>
        </div>
        <div className="p-6 rounded-2xl bg-obsidian-card border border-obsidian-border text-center">
          <div className="w-10 h-10 rounded-xl bg-brand-500/10 text-brand-400 font-bold text-sm flex items-center justify-center mx-auto mb-3">
            2
          </div>
          <h4 className="font-bold text-white text-base">They Buy Any Service</h4>
          <p className="text-xs text-slate-400 mt-1">
            Whether they buy a Quick OTP, virtual number, or a ${MIN_REFERRAL_ORDER_USD.toFixed(0)}+ eSIM (${WELCOME_BONUS_USD.toFixed(2)} off), their first order unlocks your payout.
          </p>
        </div>
        <div className="p-6 rounded-2xl bg-obsidian-card border border-obsidian-border text-center">
          <div className="w-10 h-10 rounded-xl bg-brand-500/10 text-brand-400 font-bold text-sm flex items-center justify-center mx-auto mb-3">
            3
          </div>
          <h4 className="font-bold text-white text-base">Earn $0.10–${MAX_REFERRAL_REWARD_USD.toFixed(2)} Instantly</h4>
          <p className="text-xs text-slate-400 mt-1">
            You receive a one-time wallet reward ($0.10 on OTPs, $0.25–$0.50 on numbers/small plans, ${MAX_REFERRAL_REWARD_USD.toFixed(2)} on $12+ eSIMs) right after their first order.
          </p>
        </div>
      </div>

      {/* Invited Friends History */}
      {currentUser && (
        <div className="mb-10 p-6 rounded-3xl bg-obsidian-card border border-obsidian-border">
          <h3 className="font-bold text-white text-base mb-4">Invited Friends History</h3>
          {referralsList.length === 0 ? (
            <div className="p-6 rounded-2xl bg-obsidian-bg/60 border border-obsidian-border/60 text-center text-xs text-slate-400">
              No referrals yet. Share your code above to start earning cash!
            </div>
          ) : (
            <div className="space-y-2.5">
              {referralsList.map((entry, idx) => (
                <div
                  key={entry.refereeUserId || idx}
                  className="p-3.5 rounded-2xl bg-obsidian-bg border border-obsidian-border flex items-center justify-between gap-3"
                >
                  <div className="flex items-center gap-3 min-w-0">
                    <div className="w-9 h-9 rounded-full bg-brand-500/15 text-brand-400 font-extrabold text-sm flex items-center justify-center shrink-0">
                      {(entry.refereeName || 'F').charAt(0).toUpperCase()}
                    </div>
                    <div className="min-w-0">
                      <div className="font-bold text-white text-sm truncate">
                        {entry.refereeName || 'Friend'}
                      </div>
                      <div className="text-[11px] text-slate-400 truncate">
                        {entry.hasPurchased ? 'First purchase completed' : 'Joined • Waiting for 1st purchase'}
                      </div>
                    </div>
                  </div>
                  <span
                    className={`px-3 py-1 rounded-full text-[11px] font-bold shrink-0 ${
                      entry.hasPurchased
                        ? 'bg-emerald-500/15 text-emerald-400 border border-emerald-500/30'
                        : 'bg-amber-500/15 text-amber-400 border border-amber-500/30'
                    }`}
                  >
                    {entry.hasPurchased
                      ? `+${formatPrice(entry.rewardEarnedUsd || 0.10)} Rewarded`
                      : 'Pending (1st order)'}
                  </span>
                </div>
              ))}
            </div>
          )}
        </div>
      )}

      {/* Creator & Affiliate Program */}
      <div className="p-8 sm:p-10 rounded-3xl bg-obsidian-card border border-brand-500/30 flex flex-col md:flex-row items-center justify-between gap-8">
        <div>
          <span className="px-2.5 py-0.5 rounded text-[10px] font-extrabold uppercase bg-brand-500/20 text-brand-400">
            {isAffiliate ? '✓ Verified Creator Partner' : 'For Influencers & Travel Creators'}
          </span>
          <h3 className="font-display font-extrabold text-2xl text-white mt-2">
            Simsdey Creator Partner Program (10% Lifetime RevShare)
          </h3>
          <p className="text-xs sm:text-sm text-slate-400 max-w-xl mt-2 leading-relaxed">
            {isAffiliate
              ? `Your account is approved for the 10% Lifetime Creator Partner Tier! You earn a $${MAX_REFERRAL_REWARD_USD.toFixed(2)} max first-order bonus + 10% commission on all purchases and renewals made by users who sign up with your code.`
              : 'Are you a travel vlogger, nomad community admin, or agency? Join our official affiliate tier to earn a permanent 10% commission on all subsequent eSIM & number orders your audience buys.'}
          </p>
        </div>

        {isAffiliate ? (
          <div className="px-6 py-3.5 rounded-xl bg-emerald-500/15 border border-emerald-500/40 text-emerald-400 font-extrabold text-xs shrink-0 flex items-center gap-2">
            <CheckCircle2 className="w-4 h-4" />
            <span>10% RevShare Active</span>
          </div>
        ) : (
          <button
            onClick={() => {
              if (!currentUser) {
                setAuthInitialMode('register');
                return setAuthModalOpen(true);
              }
              setAffiliateModalOpen(true);
            }}
            className="px-6 py-3.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 shrink-0 transition-all shadow-lg shadow-brand-500/10"
          >
            Apply for Creator Tier (10%)
          </button>
        )}
      </div>

      {/* Affiliate Application Modal */}
      {affiliateModalOpen && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-sm"
          onClick={() => setAffiliateModalOpen(false)}
        >
          <div
            role="dialog"
            aria-modal="true"
            aria-labelledby="affiliate-modal-heading"
            onClick={(e) => e.stopPropagation()}
            className="bg-obsidian-card border border-obsidian-border rounded-3xl max-w-md w-full p-6 relative shadow-2xl"
          >
            <button
              type="button"
              onClick={() => setAffiliateModalOpen(false)}
              aria-label="Close affiliate application modal"
              className="absolute top-5 right-5 p-2 rounded-xl text-slate-300 hover:text-white hover:bg-obsidian-border"
            >
              <X className="w-5 h-5" />
            </button>
            <h3 id="affiliate-modal-heading" className="font-display font-extrabold text-xl text-white">
              Creator &amp; Affiliate Partner
            </h3>
            <p className="text-xs text-slate-300 mt-1">
              Earn 10% commission on eligible audience purchases, withdrawable to Mobile Money or Bank.
            </p>
            <form onSubmit={handleAffiliateSubmit} className="mt-5 space-y-4">
              <div>
                <label htmlFor="affiliate-channel-link" className="block text-xs font-semibold text-slate-200 mb-1.5">
                  Social Profile / Channel Link (TikTok, IG, YouTube)
                </label>
                <input
                  id="affiliate-channel-link"
                  type="url"
                  required
                  placeholder="https://youtube.com/@yourchannel"
                  value={channelLink}
                  onChange={(e) => setChannelLink(e.target.value)}
                  className="w-full px-4 py-3 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs placeholder:text-slate-400 focus:border-brand-500 focus:outline-none"
                />
              </div>
              <div>
                <label htmlFor="affiliate-audience-count" className="block text-xs font-semibold text-slate-200 mb-1.5">
                  Estimated Audience / Follower Count
                </label>
                <input
                  id="affiliate-audience-count"
                  type="text"
                  required
                  placeholder="e.g. 2,500 monthly readers or 5K YouTube subscribers"
                  value={audienceCount}
                  onChange={(e) => setAudienceCount(e.target.value)}
                  className="w-full px-4 py-3 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs placeholder:text-slate-400 focus:border-brand-500 focus:outline-none"
                />
              </div>
              <div className="flex items-start gap-2.5">
                <input
                  id="affiliate-consent"
                  type="checkbox"
                  required
                  checked={affiliateConsent}
                  onChange={(e) => setAffiliateConsent(e.target.checked)}
                  className="mt-0.5 h-4 w-4 rounded border-obsidian-border bg-obsidian-bg text-brand-500 focus:ring-brand-500 cursor-pointer shrink-0"
                />
                <label htmlFor="affiliate-consent" className="text-[11px] text-slate-300 leading-relaxed cursor-pointer">
                  I agree to the{' '}
                  <Link to="/terms" onClick={() => setAffiliateModalOpen(false)} className="text-brand-400 underline hover:text-brand-300">
                    Terms &amp; Conditions
                  </Link>{' '}
                  and{' '}
                  <Link to="/privacy" onClick={() => setAffiliateModalOpen(false)} className="text-brand-400 underline hover:text-brand-300">
                    Privacy Policy
                  </Link>{' '}
                  for affiliate payout review.
                </label>
              </div>
              <button
                type="submit"
                disabled={applyingAffiliate || !affiliateConsent}
                className="w-full py-3.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-colors disabled:opacity-50"
              >
                {applyingAffiliate ? 'Submitting...' : 'Submit Affiliate Application'}
              </button>
            </form>
          </div>
        </div>
      )}

      <AuthModal
        isOpen={authModalOpen}
        onClose={() => setAuthModalOpen(false)}
        initialMode={authInitialMode}
      />
    </div>
    </div>
  );
}
