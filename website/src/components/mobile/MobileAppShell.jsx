import React, { useState, useEffect } from 'react';
import { Link, useLocation } from 'react-router-dom';
import { Cpu, MailCheck, Smartphone, Lightbulb } from 'lucide-react';
import MobileServiceTipSheet from './MobileServiceTipSheet';
import FloatingSupportChat from '../FloatingSupportChat';

/**
 * 1-to-1 Mobile Web mirror of Flutter's lib/features/navigation/main_scaffold.dart.
 * Renders the 3-tab bottom navigation bar (eSIM, Verify, Numbers) and the
 * floating Service Guide "Tip" button on primary tabs.
 */
export default function MobileAppShell({ children }) {
  const location = useLocation();
  const [tipOpen, setTipOpen] = useState(false);
  const [supportOpen, setSupportOpen] = useState(false);

  useEffect(() => {
    const openSupport = () => setSupportOpen(true);
    window.addEventListener('simsdey:open-support-chat', openSupport);
    return () => window.removeEventListener('simsdey:open-support-chat', openSupport);
  }, []);

  const path = location.pathname;
  const isMainTabRoute =
    path === '/' ||
    path === '/verify' ||
    path === '/sms-verification' ||
    path === '/numbers';

  const selectedIndex =
    path === '/verify' || path === '/sms-verification'
      ? 1
      : path === '/numbers'
      ? 2
      : 0;

  const tabs = [
    { index: 0, label: 'eSIM', to: '/', Icon: Cpu },
    { index: 1, label: 'Verify', to: '/verify', Icon: MailCheck },
    { index: 2, label: 'Numbers', to: '/numbers', Icon: Smartphone },
  ];

  return (
    <div className="min-h-screen flex flex-col bg-[#090D16] text-slate-100">
      <main
        id="main-content"
        tabIndex={-1}
        className={`flex-1 focus:outline-none ${isMainTabRoute ? 'pb-24' : 'pb-6'}`}
      >
        {children}
      </main>

      {/* Floating Tip Button on main shell tabs (matches Flutter MainScaffold) */}
      {isMainTabRoute && (
        <button
          type="button"
          onClick={() => setTipOpen(true)}
          aria-label="Service Guide and Tips"
          className="fixed right-4 bottom-[86px] z-30 w-[54px] h-[56px] rounded-[18px] bg-gradient-to-b from-[#1E293B] to-[#0F172A] border-[1.5px] border-amber-500/70 shadow-xl shadow-amber-500/15 flex flex-col items-center justify-center gap-0.5 active:scale-95 transition-transform"
        >
          <Lightbulb className="w-[21px] h-[21px] text-amber-400 fill-amber-400/20" />
          <span className="font-display text-[10.5px] font-extrabold text-white tracking-wide leading-none">
            Tip
          </span>
        </button>
      )}

      {/* 3-Tab Bottom Navigation Bar (eSIM | Verify | Numbers) */}
      {isMainTabRoute && (
        <nav
          aria-label="Primary mobile navigation"
          className="fixed bottom-0 inset-x-0 z-40 bg-[#090D16]/95 backdrop-blur-lg border-t border-[#1E293B] pb-[env(safe-area-inset-bottom)]"
        >
          <div className="grid grid-cols-3 h-[68px] max-w-lg mx-auto px-2">
            {tabs.map(({ index, label, to, Icon }) => {
              const isSelected = selectedIndex === index;
              return (
                <Link
                  key={to}
                  to={to}
                  className="flex flex-col items-center justify-center gap-1 group"
                >
                  <div
                    className={`px-5 py-1.5 rounded-full transition-colors flex items-center justify-center ${
                      isSelected
                        ? 'bg-brand-500/20 text-brand-400'
                        : 'text-slate-400 group-hover:text-slate-200'
                    }`}
                  >
                    <Icon className="w-[22px] h-[22px]" />
                  </div>
                  <span
                    className={`text-[11px] leading-none transition-colors ${
                      isSelected
                        ? 'font-bold text-brand-400'
                        : 'font-medium text-slate-400 group-hover:text-slate-200'
                    }`}
                  >
                    {label}
                  </span>
                </Link>
              );
            })}
          </div>
        </nav>
      )}

      <MobileServiceTipSheet
        isOpen={tipOpen}
        onClose={() => setTipOpen(false)}
        initialTab={selectedIndex}
      />

      <FloatingSupportChat isOpen={supportOpen} setIsOpen={setSupportOpen} />
    </div>
  );
}
