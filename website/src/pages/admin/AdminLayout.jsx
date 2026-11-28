import React from 'react';
import { Link, Outlet, useLocation, useNavigate } from 'react-router-dom';
import { 
  LayoutDashboard, 
  Users, 
  Send, 
  ShoppingBag, 
  DollarSign, 
  ArrowLeft, 
  ShieldCheck, 
  LogOut,
  Key,
  Percent,
  Headphones
} from 'lucide-react';
import { useAuth } from '../../context/AuthContext';

export default function AdminLayout() {
  const { currentUser, userProfile, logout, isAdmin } = useAuth();
  const location = useLocation();
  const navigate = useNavigate();

  const links = [
    { label: 'Overview Dashboard', to: '/admin', icon: LayoutDashboard },
    { label: 'Live Support Care', to: '/admin/support', icon: Headphones },
    { label: 'Providers & API Keys', to: '/admin/providers', icon: Key },
    { label: 'Markup & Pricing', to: '/admin/pricing', icon: Percent },
    { label: 'User Accounts', to: '/admin/users', icon: Users },
    { label: 'Push & Broadcast Hub', to: '/admin/broadcast', icon: Send },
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
