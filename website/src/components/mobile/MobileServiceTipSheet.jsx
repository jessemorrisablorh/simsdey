import React, { useState, useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Lightbulb,
  X,
  Cpu,
  MailCheck,
  Smartphone,
  Wifi,
  Zap,
  PhoneCall,
  CheckCircle2,
  Info,
  ArrowRight,
} from 'lucide-react';

const TAB_DATA = [
  {
    id: 0,
    label: 'eSIM Data',
    icon: Cpu,
    badge: '✈️ Travel Data • 190+ Countries',
    title: 'eSIM (Digital Travel Data)',
    accentColor: 'text-emerald-400',
    badgeBg: 'bg-emerald-500/15 border-emerald-500/30 text-emerald-400',
    whatTitle: 'What is an eSIM?',
    whatIcon: Wifi,
    whatDesc:
      'An eSIM is an embedded digital SIM profile downloaded straight to your phone via QR code. It gives you instant high-speed local 4G/5G mobile internet in foreign countries without swapping physical plastic SIM cards.',
    whenTitle: 'When to choose an eSIM:',
    whenItems: [
      'You are traveling abroad for vacation, study, or business.',
      'You need cellular data for Google Maps, Uber, browsing, and social media.',
      'You want to avoid expensive international roaming fees from your home carrier.',
      'You want to keep your personal physical SIM active for calls while using cheap local data.',
    ],
    steps: [
      'Select your destination country and preferred data package (1GB, 3GB, 5GB, 10GB+).',
      'Scan the provided QR code or enter the LPA code in Settings > Cellular/Mobile Data.',
      'Turn on Data Roaming for the eSIM line when you arrive at your destination.',
    ],
    noticeTitle: 'Good to know about eSIMs:',
    noticeItems: [
      'Most eSIM packages are Data-Only (they do not include a traditional phone number).',
      'WhatsApp, Telegram, FaceTime, and banking apps keep working using eSIM data.',
      'Your phone must be carrier-unlocked and support eSIM technology.',
    ],
    ctaLabel: 'Browse eSIM Countries',
    ctaTo: '/esim',
  },
  {
    id: 1,
    label: 'Verify OTP',
    icon: MailCheck,
    badge: '⚡ Instant 15-Min OTP • Auto Refund',
    title: 'Verify (Quick SMS OTP)',
    accentColor: 'text-brand-400',
    badgeBg: 'bg-brand-500/15 border-brand-500/30 text-brand-400',
    whatTitle: 'What is Verify OTP?',
    whatIcon: Zap,
    whatDesc:
      'Verify gives you an instant single-use phone number from real non-VoIP carrier pools specifically to receive one SMS verification code (WhatsApp, Telegram, Google, OpenAI, TikTok, etc.).',
    whenTitle: 'When to choose Verify OTP:',
    whenItems: [
      'You only need a quick one-time verification code to register or verify an app.',
      'You do not want to pay for a full weekly or monthly phone line.',
      'You want automatic wallet refund protection if no SMS arrives within 15 minutes.',
    ],
    steps: [
      'Choose your country and the app/service you want to verify.',
      'Copy the assigned temporary number and paste it into the app requesting OTP.',
      'Read your verification code live under Active Numbers—or get auto-refunded if none arrives.',
    ],
    noticeTitle: 'Good to know about Verify OTP:',
    noticeItems: [
      'Activations stay active for 15 minutes to receive your SMS code.',
      'Unused expired activations are automatically credited back to your Simsdey wallet.',
      'For long-term 2FA or ongoing SMS/voice calls, rent a dedicated line under Numbers.',
    ],
    ctaLabel: 'Open Verify Marketplace',
    ctaTo: '/verify',
  },
  {
    id: 2,
    label: 'Numbers',
    icon: Smartphone,
    badge: '📞 Dedicated Line • Daily / Weekly / Monthly',
    title: 'Private Virtual Numbers',
    accentColor: 'text-sky-400',
    badgeBg: 'bg-sky-500/15 border-sky-500/30 text-sky-400',
    whatTitle: 'What is a Virtual Number?',
    whatIcon: PhoneCall,
    whatDesc:
      'A dedicated private US or Canada carrier phone line assigned exclusively to your account for 24 hours, 7 days, or 30 days (with optional auto-renew).',
    whenTitle: 'When to choose a Virtual Number:',
    whenItems: [
      'You need a permanent or recurring second line for business, travel, or banking 2FA.',
      'You want unlimited incoming SMS & OTPs on the same private number.',
      'You want included outbound call minutes and SMS (plus in-app VoIP via Simsdey mobile app).',
    ],
    steps: [
      'Browse live available US or Canada numbers and pick Daily, Weekly, or Monthly.',
      'Complete instant checkout using your Simsdey Wallet or Paystack.',
      'Manage auto-renew, routing, and active credits from your Numbers screen.',
    ],
    noticeTitle: 'Good to know about Virtual Numbers:',
    noticeItems: [
      'Monthly plans include 20 Call Mins + 25 Outbound SMS; Weekly includes 10 + 10.',
      'Only you have access to messages and calls on your rented number.',
      'Release anytime or toggle Auto-Renew from your active line card.',
    ],
    ctaLabel: 'Browse Virtual Numbers',
    ctaTo: '/numbers',
  },
];

/**
 * 1-to-1 Mobile Web mirror of Flutter's lib/shared/widgets/service_tip_sheet.dart
 */
export default function MobileServiceTipSheet({ isOpen, onClose, initialTab = 0 }) {
  const [activeTab, setActiveTab] = useState(initialTab);
  const navigate = useNavigate();

  useEffect(() => {
    if (isOpen) {
      setActiveTab(initialTab >= 0 && initialTab <= 2 ? initialTab : 0);
    }
  }, [isOpen, initialTab]);

  if (!isOpen) return null;

  const current = TAB_DATA[activeTab] || TAB_DATA[0];
  const WhatIcon = current.whatIcon;

  return (
    <div
      className="fixed inset-0 z-50 flex items-end justify-center bg-black/80 backdrop-blur-sm animate-fade-in"
      onClick={onClose}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-label="Service Guide and Tips"
        className="w-full max-w-lg bg-[#0F172A] border-t border-white/10 rounded-t-3xl shadow-2xl h-[86vh] flex flex-col overflow-hidden animate-slide-up"
        onClick={(e) => e.stopPropagation()}
      >
        {/* Drag Handle */}
        <div className="flex justify-center pt-3 pb-1 shrink-0">
          <div className="w-11 h-1.5 rounded-full bg-white/20" />
        </div>

        {/* Header */}
        <div className="px-5 py-2.5 flex items-center justify-between shrink-0">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-full bg-amber-500/15 flex items-center justify-center shrink-0">
              <Lightbulb className="w-5 h-5 text-amber-400" />
            </div>
            <div>
              <h3 className="font-display font-bold text-white text-base leading-tight">
                Service Guide &amp; Tips
              </h3>
              <p className="text-[11px] text-slate-400">
                Understand what each service offers before buying
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close tips"
            className="p-2 rounded-xl text-slate-400 hover:text-white hover:bg-white/10 transition-colors"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        {/* Segmented Tabs */}
        <div className="px-5 pb-3 pt-1 shrink-0">
          <div className="grid grid-cols-3 gap-1 p-1 rounded-xl bg-[#1E293B]">
            {TAB_DATA.map((tab) => {
              const TabIcon = tab.icon;
              const isSelected = activeTab === tab.id;
              return (
                <button
                  key={tab.id}
                  type="button"
                  onClick={() => setActiveTab(tab.id)}
                  className={`py-2 px-2 rounded-lg text-[11px] font-bold flex flex-col items-center gap-1 transition-all ${
                    isSelected
                      ? 'bg-brand-500 text-obsidian-bg shadow'
                      : 'text-slate-300 hover:text-white'
                  }`}
                >
                  <TabIcon className="w-4 h-4" />
                  <span>{tab.label}</span>
                </button>
              );
            })}
          </div>
        </div>

        <div className="border-t border-white/10 shrink-0" />

        {/* Scrollable Content */}
        <div className="flex-1 overflow-y-auto p-5 space-y-3.5">
          {/* Badge Header */}
          <div className="space-y-1.5">
            <span className={`inline-block px-3 py-1 rounded-full border text-[11px] font-bold ${current.badgeBg}`}>
              {current.badge}
            </span>
            <h4 className="font-display font-extrabold text-lg text-white">
              {current.title}
            </h4>
          </div>

          {/* What is it */}
          <div className="p-4 rounded-2xl bg-[#131D31] border border-white/10 space-y-2">
            <div className="flex items-center gap-2">
              <WhatIcon className={`w-4 h-4 ${current.accentColor}`} />
              <span className="text-xs font-extrabold text-white">{current.whatTitle}</span>
            </div>
            <p className="text-xs text-slate-300 leading-relaxed">{current.whatDesc}</p>
          </div>

          {/* When to choose */}
          <div className="p-4 rounded-2xl bg-[#131D31] border border-white/10 space-y-2">
            <span className="text-xs font-extrabold text-white block">{current.whenTitle}</span>
            <ul className="space-y-1.5">
              {current.whenItems.map((item, idx) => (
                <li key={idx} className="flex items-start gap-2 text-xs text-slate-300">
                  <CheckCircle2 className="w-3.5 h-3.5 text-brand-400 shrink-0 mt-0.5" />
                  <span>{item}</span>
                </li>
              ))}
            </ul>
          </div>

          {/* How it works */}
          <div className="p-4 rounded-2xl bg-[#131D31] border border-white/10 space-y-2.5">
            <span className="text-xs font-extrabold text-white block">How it works:</span>
            <div className="space-y-2">
              {current.steps.map((step, idx) => (
                <div key={idx} className="flex items-start gap-2.5 text-xs text-slate-300">
                  <span className="w-5 h-5 rounded-full bg-brand-500 text-obsidian-bg font-extrabold text-[10px] flex items-center justify-center shrink-0 mt-0.5">
                    {idx + 1}
                  </span>
                  <span>{step}</span>
                </div>
              ))}
            </div>
          </div>

          {/* Notice Card */}
          <div className="p-4 rounded-2xl bg-sky-500/10 border border-sky-500/25 space-y-2">
            <div className="flex items-center gap-2 text-sky-400 text-xs font-extrabold">
              <Info className="w-4 h-4 shrink-0" />
              <span>{current.noticeTitle}</span>
            </div>
            <ul className="space-y-1.5 text-xs text-slate-300 list-disc pl-4">
              {current.noticeItems.map((pt, idx) => (
                <li key={idx}>{pt}</li>
              ))}
            </ul>
          </div>

          <button
            type="button"
            onClick={() => {
              onClose();
              navigate(current.ctaTo);
            }}
            className="w-full py-3.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs flex items-center justify-center gap-2 shadow-lg shadow-brand-500/20 active:scale-95 transition-transform"
          >
            <span>{current.ctaLabel}</span>
            <ArrowRight className="w-4 h-4" />
          </button>
        </div>
      </div>
    </div>
  );
}
