import React, { useState } from 'react';
import { Link, useLocation } from 'react-router-dom';
import { 
  Globe, 
  Smartphone, 
  CheckCircle2, 
  Gift, 
  Wallet, 
  ShieldAlert, 
  User, 
  LogOut, 
  Menu, 
  X, 
  Zap,
  ChevronDown
} from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import AuthModal from './AuthModal';

export default function Navbar() {
  const { currentUser, userProfile, walletBalance, logout, isAdmin, formatPrice } = useAuth();
  const location = useLocation();
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
  const [authModalOpen, setAuthModalOpen] = useState(false);
  const [userDropdownOpen, setUserDropdownOpen] = useState(false);

  const navLinks = [
    { label: 'eSIM Marketplace', to: '/esim', icon: Globe },
    { label: 'Verify', to: '/verify', icon: Zap, badge: 'OTP' },
    { label: 'Virtual Numbers', to: '/numbers', icon: Smartphone },
    { label: 'Device Checker', to: '/compatibility', icon: CheckCircle2 },
    { label: 'Refer & Earn ($3)', to: '/referrals', icon: Gift },
    { label: 'Wallet', to: '/wallet', icon: Wallet },
  ];

  const isActive = (path) => location.pathname === path;

  return (
    <>
      <header className="sticky top-0 z-40 bg-[#090D16]/90 backdrop-blur-md shadow-[0_12px_32px_-4px_rgba(0,0,0,0.7)]">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 h-20 flex items-center justify-between">
          
          {/* Brand Logo */}
          <Link to="/" className="flex items-center gap-3 group">
            <div className="w-10 h-10 rounded-xl bg-obsidian-card p-1 border border-brand-500/30 group-hover:border-brand-500 transition-colors flex items-center justify-center shadow-lg shadow-brand-500/10">
              <img src="/logo.png" alt="Simsdey" className="w-full h-full object-cover rounded-lg" />
            </div>
            <span className="font-display font-extrabold text-2xl tracking-tight text-white group-hover:text-brand-400 transition-colors">
              Simsdey<span className="text-brand-500">.</span>
            </span>
          </Link>

          {/* Desktop Navigation Links */}
          <nav className="hidden lg:flex items-center gap-1 xl:gap-2">
            {navLinks.map((link) => {
              const Icon = link.icon;
              return (
                <Link
                  key={link.to}
                  to={link.to}
                  className={`px-3 py-2 rounded-xl text-sm font-semibold flex items-center gap-2 transition-all ${
                    isActive(link.to)
                      ? 'bg-brand-500/15 text-brand-400 border border-brand-500/30'
                      : 'text-slate-300 hover:text-white hover:bg-obsidian-card'
                  }`}
                >
                  <Icon className="w-4 h-4 text-brand-500" />
                  <span>{link.label}</span>
                  {link.badge && (
                    <span className="px-1.5 py-0.5 rounded-full text-[10px] font-extrabold bg-brand-500 text-obsidian-bg uppercase tracking-wider">
                      {link.badge}
                    </span>
                  )}
                </Link>
              );
            })}
          </nav>

          {/* Right Controls: User Greeting Trigger (Signed In) or Sign In Button (Signed Out) */}
          <div className="hidden sm:flex items-center gap-3">
            {currentUser ? (
              <div className="relative">
                {/* Waving Emoji + Username Container acts as the interactive Dropdown Trigger */}
                <button
                  onClick={() => setUserDropdownOpen(!userDropdownOpen)}
                  aria-expanded={userDropdownOpen}
                  aria-haspopup="menu"
                  className="flex items-center gap-2.5 px-3.5 py-1.5 rounded-2xl bg-obsidian-card/70 border border-obsidian-border/80 hover:border-brand-500/50 hover:bg-obsidian-card transition-all shadow-sm group text-left cursor-pointer active:scale-95"
                >
                  <div className="w-8 h-8 rounded-full bg-brand-500/20 border border-brand-500/30 flex items-center justify-center text-sm shadow-sm select-none group-hover:scale-110 transition-transform">
                    👋
                  </div>
                  <div className="flex flex-col text-left">
                    <span className="text-xs font-extrabold text-white leading-tight flex items-center gap-1.5">
                      <span>Hello, {((userProfile?.fullName || currentUser.displayName || currentUser.email.split('@')[0]) || '').trim().split(' ')[0]}</span>
                      <ChevronDown className={`w-3.5 h-3.5 text-slate-400 group-hover:text-brand-400 transition-transform ${userDropdownOpen ? 'rotate-180' : ''}`} />
                    </span>
                    <span className="text-[10px] text-slate-400 font-medium leading-none mt-0.5">
                      Welcome to Simsdey
                    </span>
                  </div>
                </button>

                {/* Dropdown Menu */}
                {userDropdownOpen && (
                  <div className="absolute right-0 mt-2 w-56 bg-obsidian-card border border-obsidian-border rounded-2xl shadow-2xl p-2 z-50 animate-fade-in">
                    <div className="px-3 py-2 border-b border-obsidian-border/60">
                      <p className="text-sm font-bold text-white truncate">
                        {userProfile?.fullName || currentUser.displayName || 'User'}
                      </p>
                      <p className="text-xs text-slate-400 truncate">{currentUser.email}</p>
                      <span className="inline-block mt-1 px-2 py-0.5 rounded text-[10px] font-bold uppercase bg-brand-500/20 text-brand-400">
                        {isAdmin ? 'Admin' : 'Customer'}
                      </span>
                    </div>

                    <Link
                      to="/wallet"
                      onClick={() => setUserDropdownOpen(false)}
                      className="w-full text-left px-3 py-2 text-xs font-semibold text-slate-200 hover:bg-obsidian-cardHover rounded-xl flex items-center gap-2 mt-1"
                    >
                      <Wallet className="w-4 h-4 text-brand-500" />
                      Manage Wallet ({formatPrice(walletBalance)})
                    </Link>

                    {isAdmin && (
                      <Link
                        to="/admin"
                        onClick={() => setUserDropdownOpen(false)}
                        className="w-full text-left px-3 py-2 text-xs font-semibold text-orange-400 hover:bg-orange-500/10 rounded-xl flex items-center gap-2"
                      >
                        <ShieldAlert className="w-4 h-4" />
                        Admin Dashboard
                      </Link>
                    )}

                    <button
                      onClick={() => {
                        logout();
                        setUserDropdownOpen(false);
                      }}
                      className="w-full text-left px-3 py-2 text-xs font-semibold text-red-400 hover:bg-red-500/10 rounded-xl flex items-center gap-2 mt-1 cursor-pointer"
                    >
                      <LogOut className="w-4 h-4" />
                      Sign Out
                    </button>
                  </div>
                )}
              </div>
            ) : (
              /* Signed Out: Only show Sign In / Register button */
              <button
                onClick={() => setAuthModalOpen(true)}
                className="px-5 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all shadow-lg shadow-brand-500/20 active:scale-95"
              >
                Sign In / Register
              </button>
            )}
          </div>

          {/* Mobile Menu Button */}
          <div className="flex lg:hidden items-center gap-2">
            <button
              type="button"
              onClick={() => setMobileMenuOpen(!mobileMenuOpen)}
              aria-label={mobileMenuOpen ? 'Close navigation menu' : 'Open navigation menu'}
              aria-expanded={mobileMenuOpen}
              className="p-2 rounded-xl bg-obsidian-card border border-obsidian-border text-slate-200 hover:text-white"
            >
              {mobileMenuOpen ? <X className="w-6 h-6" /> : <Menu className="w-6 h-6" />}
            </button>
          </div>

        </div>

        {/* Mobile Slide-out Menu */}
        {mobileMenuOpen && (
          <div className="lg:hidden bg-obsidian-bg/95 border-b border-obsidian-border px-4 pt-3 pb-6 space-y-2">
            {/* User Greeting (Mobile) - Only shown when user is signed in */}
            {currentUser && (
              <div className="p-3 rounded-2xl bg-obsidian-card border border-obsidian-border mb-3">
                <div className="flex items-center gap-3">
                  <div className="w-9 h-9 rounded-full bg-brand-500/20 border border-brand-500/30 flex items-center justify-center text-base select-none">
                    👋
                  </div>
                  <div className="flex flex-col text-left">
                    <span className="text-sm font-extrabold text-white leading-tight">
                      Hello, {((userProfile?.fullName || currentUser.displayName || currentUser.email.split('@')[0]) || '').trim().split(' ')[0]}
                    </span>
                    <span className="text-xs text-slate-400 font-medium leading-none mt-0.5">
                      Welcome to Simsdey
                    </span>
                  </div>
                </div>

                <div className="mt-3 pt-3 border-t border-obsidian-border/60 flex items-center justify-between">
                  <span className="text-xs text-slate-300 font-medium">
                    Wallet: <strong className="text-brand-400 font-bold">{formatPrice(walletBalance)}</strong>
                  </span>
                  <button
                    onClick={() => {
                      logout();
                      setMobileMenuOpen(false);
                    }}
                    className="text-xs font-bold text-red-400 hover:text-red-300 flex items-center gap-1"
                  >
                    <LogOut className="w-3.5 h-3.5" />
                    <span>Sign Out</span>
                  </button>
                </div>
              </div>
            )}

            {navLinks.map((link) => {
              const Icon = link.icon;
              return (
                <Link
                  key={link.to}
                  to={link.to}
                  onClick={() => setMobileMenuOpen(false)}
                  className={`w-full px-4 py-3 rounded-xl text-sm font-semibold flex items-center justify-between ${
                    isActive(link.to)
                      ? 'bg-brand-500/15 text-brand-400 border border-brand-500/30'
                      : 'text-slate-200 hover:bg-obsidian-card'
                  }`}
                >
                  <div className="flex items-center gap-3">
                    <Icon className="w-5 h-5 text-brand-500" />
                    <span>{link.label}</span>
                  </div>
                  {link.badge && (
                    <span className="px-2 py-0.5 rounded-full text-[10px] font-extrabold bg-brand-500 text-obsidian-bg uppercase tracking-wider">
                      {link.badge}
                    </span>
                  )}
                </Link>
              );
            })}

            {currentUser && isAdmin && (
              <Link
                to="/admin"
                onClick={() => setMobileMenuOpen(false)}
                className="w-full px-4 py-3 rounded-xl text-sm font-bold text-orange-400 bg-orange-500/10 border border-orange-500/30 flex items-center gap-3"
              >
                <ShieldAlert className="w-5 h-5 text-orange-400" />
                <span>Admin Dashboard</span>
              </Link>
            )}

            {!currentUser && (
              <button
                onClick={() => {
                  setAuthModalOpen(true);
                  setMobileMenuOpen(false);
                }}
                className="w-full mt-3 py-3 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-sm shadow-lg shadow-brand-500/20 active:scale-95"
              >
                Sign In / Register
              </button>
            )}
          </div>
        )}
      </header>

      {/* Auth Modal */}
      <AuthModal isOpen={authModalOpen} onClose={() => setAuthModalOpen(false)} />
    </>
  );
}
