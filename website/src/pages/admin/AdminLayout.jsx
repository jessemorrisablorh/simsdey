import React, { useState } from 'react';
import { Link, Outlet, useLocation, useNavigate } from 'react-router-dom';
import { 
  LayoutDashboard, 
  Users, 
  Send, 
  ShoppingBag, 
  ArrowLeft, 
  ShieldCheck, 
  LogOut,
  Key,
  Percent,
  Headphones,
  ClipboardList,
  Mail
} from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import AuthModal from '../../components/AuthModal';

export default function AdminLayout() {
  const { currentUser, userProfile, loading, logout, isAdmin } = useAuth();
  const [authModalOpen, setAuthModalOpen] = useState(false);
  const location = useLocation();
  const navigate = useNavigate();

  if (loading) {
    return (
      <div className="min-h-screen bg-[#06080F] flex items-center justify-center text-slate-300 text-sm font-semibold">
        Verifying administrator session...
      </div>
    );
  }

  if (!currentUser || !isAdmin) {
    return (
      <div className="min-h-screen bg-[#06080F] flex items-center justify-center p-6">
        <div className="max-w-md w-full rounded-3xl bg-obsidian-card border border-red-500/30 p-8 text-center shadow-2xl">
          <div className="w-14 h-14 rounded-2xl bg-red-500/10 border border-red-500/30 flex items-center justify-center mx-auto mb-4">
            <ShieldCheck className="w-7 h-7 text-red-400" />
          </div>
          <h1 className="font-display font-extrabold text-xl text-white">
            Administrator Access Required
          </h1>
          <p className="text-xs text-slate-400 mt-2 leading-relaxed">
            {currentUser
              ? `Signed in as ${currentUser.email}. This portal is restricted to verified Simsdey administrators.`
              : 'Please sign in with an administrator account to access the Simsdey Admin Suite.'}
          </p>
          <div className="mt-6 flex gap-3">
            {!currentUser && (
              <button
                onClick={() => setAuthModalOpen(true)}
                className="flex-1 py-2.5 px-4 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-colors"
              >
                Admin Sign In
              </button>
            )}
            <Link
              to="/"
              className="flex-1 py-2.5 px-4 rounded-xl bg-obsidian-surface border border-obsidian-border text-slate-200 font-extrabold text-xs hover:text-white transition-colors"
            >
              Return Home
            </Link>
            {currentUser && (
              <button
                onClick={() => {
                  logout();
                  navigate('/');
                }}
                className="py-2.5 px-4 rounded-xl bg-obsidian-surface border border-obsidian-border text-red-400 font-bold text-xs hover:bg-red-500/10 transition-colors"
              >
                Sign Out
              </button>
            )}
          </div>
        </div>
        <AuthModal isOpen={authModalOpen} onClose={() => setAuthModalOpen(false)} />
      </div>
    );
  }

  const links = [
    { label: 'Overview Dashboard', to: '/admin', icon: LayoutDashboard },
    { label: 'Live Support Care', to: '/admin/support', icon: Headphones },
    { label: 'Providers & API Keys', to: '/admin/providers', icon: Key },
    { label: 'Markup & Pricing', to: '/admin/pricing', icon: Percent },
    { label: 'User Accounts', to: '/admin/users', icon: Users },
    { label: 'Push & Broadcast Hub', to: '/admin/broadcast', icon: Send },
    { label: 'Welcome Email', to: '/admin/welcome-email', icon: Mail },
    { label: 'eSIM & Number Orders', to: '/admin/orders', icon: ShoppingBag },
  ];

  const isActive = (path) => location.pathname === path;

  return (
    <div className="min-h-screen bg-[#06080F] flex flex-col md:flex-row">
      
      {/* Admin Sidebar */}
      <aside className="w-full md:w-64 bg-obsidian-card border-r border-obsidian-border p-5 flex flex-col justify-between shrink-0">
        <div>
          {/* Logo / Badge */}
          <div className="flex items-center gap-3 pb-6 border-b border-obsidian-border/80 mb-6">
            <img src="/logo.png" alt="Simsdey" className="w-9 h-9 rounded-xl border border-brand-500/40" />
            <div>
              <span className="font-display font-extrabold text-lg text-white">Simsdey</span>
              <span className="block text-[10px] uppercase font-bold text-orange-400 tracking-wider">
                Admin SaaS Suite
              </span>
            </div>
          </div>

          {/* Navigation Links */}
          <nav className="space-y-1.5">
            {links.map((link) => {
              const Icon = link.icon;
              return (
                <Link
                  key={link.to}
                  to={link.to}
                  className={`w-full px-3.5 py-2.5 rounded-xl text-xs font-bold flex items-center gap-2.5 transition-colors ${
                    isActive(link.to)
                      ? 'bg-brand-500 text-obsidian-bg shadow-lg shadow-brand-500/10'
                      : 'text-slate-300 hover:bg-obsidian-cardHover hover:text-white'
                  }`}
                >
                  <Icon className="w-4 h-4 shrink-0" />
                  <span>{link.label}</span>
                </Link>
              );
            })}
          </nav>
        </div>

        {/* Footer / Switch to Client */}
        <div className="pt-6 border-t border-obsidian-border/80 space-y-2 mt-6">
          <Link
            to="/admin/audit"
            className={`w-full px-3.5 py-2.5 rounded-xl text-xs font-bold flex items-center gap-2 transition-colors ${
              isActive('/admin/audit')
                ? 'bg-brand-500 text-obsidian-bg shadow-lg shadow-brand-500/10'
                : 'bg-obsidian-bg border border-obsidian-border text-slate-300 hover:text-white'
            }`}
          >
            <ClipboardList className={`w-4 h-4 shrink-0 ${isActive('/admin/audit') ? 'text-obsidian-bg' : 'text-brand-400'}`} />
            <span>Full Audit</span>
          </Link>

          <Link
            to="/"
            className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-xs font-bold text-slate-300 hover:text-white flex items-center gap-2 transition-colors"
          >
            <ArrowLeft className="w-4 h-4 text-brand-400" />
            <span>Back to Client View</span>
          </Link>

          <button
            onClick={() => {
              logout();
              navigate('/');
            }}
            className="w-full px-3.5 py-2.5 rounded-xl text-xs font-bold text-red-400 hover:bg-red-500/10 flex items-center gap-2 transition-colors"
          >
            <LogOut className="w-4 h-4" />
            <span>Admin Sign Out</span>
          </button>
        </div>
      </aside>

      {/* Main Content Area */}
      <main className="flex-1 p-6 sm:p-10 overflow-y-auto">
        <Outlet />
      </main>

    </div>
  );
}
