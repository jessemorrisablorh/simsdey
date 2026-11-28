import React, { useState, useEffect } from 'react';
import { 
  Users, 
  DollarSign, 
  Globe, 
  Send, 
  TrendingUp, 
  Activity, 
  CheckCircle2, 
  AlertTriangle,
  RefreshCw,
  ArrowUpRight,
  ShieldCheck,
  Zap,
  Key,
  Settings2,
  ArrowRight,
  Headphones,
  MessageSquare,
  Building,
  Smartphone,
  Check,
  X
} from 'lucide-react';
import { collection, onSnapshot, query, orderBy, doc, addDoc, setDoc, increment, serverTimestamp } from 'firebase/firestore';
import { db } from '../../firebase';
import { useAuth } from '../../context/AuthContext';
import { Link } from 'react-router-dom';
import { subscribeToProviderConfigs } from '../../services/providerConfigService';
import AdminUserDetailsModal from '../../components/AdminUserDetailsModal';

export default function AdminDashboardPage() {
  const { currentUser, formatPrice } = useAuth();
  const [stats, setStats] = useState({
    totalUsers: 0,
    totalEsims: 0,
    totalActivations: 0,
    grossRevenue: 0.0,
    supplierCosts: 0.0,
    netProfit: 0.0,
    escrowBalance: 0.0,
  });
  const [withdrawnProfit, setWithdrawnProfit] = useState(0.0);
  const [providers, setProviders] = useState([]);
  const [recentChats, setRecentChats] = useState([]);
  const [recentUsers, setRecentUsers] = useState([]);
  const [selectedUserForModal, setSelectedUserForModal] = useState(null);
  const [loading, setLoading] = useState(true);

  // Profit Withdrawal Modal States
  const [withdrawModalOpen, setWithdrawModalOpen] = useState(false);
  const [withdrawAmount, setWithdrawAmount] = useState('');
  const [payoutMethod, setPayoutMethod] = useState('bank'); // 'bank' | 'momo' | 'crypto'
  const [bankDetails, setBankDetails] = useState({ bankName: '', accountNumber: '', accountHolder: '' });
  const [momoDetails, setMomoDetails] = useState({ network: 'MTN', phoneNumber: '' });
  const [cryptoDetails, setCryptoDetails] = useState({ network: 'TRC20', walletAddress: '' });
  const [isProcessingWithdrawal, setIsProcessingWithdrawal] = useState(false);
  const [withdrawalSuccess, setWithdrawalSuccess] = useState('');
  const [withdrawalError, setWithdrawalError] = useState('');

  useEffect(() => {
    // 1. Subscribe to providers
    const unsubProviders = subscribeToProviderConfigs((configs) => {
      setProviders(configs);
    });

    // 2. Subscribe to recent support tickets
    const qSupport = query(collection(db, 'support_chats'), orderBy('lastMessageAt', 'desc'));
    const unsubSupport = onSnapshot(qSupport, (snap) => {
      setRecentChats(snap.docs.map((d) => ({ id: d.id, ...d.data() })).slice(0, 4));
    }, () => {});

    // 2. Real-time aggregated financial queries from Firestore
    const unsubUsers = onSnapshot(collection(db, 'users'), (snap) => {
      const userList = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      userList.sort((a, b) => {
        const timeA = a.createdAt?.seconds ? a.createdAt.seconds * 1000 : new Date(a.createdAt || 0).getTime();
        const timeB = b.createdAt?.seconds ? b.createdAt.seconds * 1000 : new Date(b.createdAt || 0).getTime();
        return timeB - timeA;
      });
      setRecentUsers(userList.slice(0, 4));
      setStats((prev) => ({ ...prev, totalUsers: snap.size }));
    });

    const unsubEsims = onSnapshot(collection(db, 'esim_orders'), (snap) => {
      let esimRev = 0;
      let esimCost = 0;
      snap.docs.forEach((d) => {
        const data = d.data();
        const price = Number(data.price || data.priceUsd || 0);
        const cost = Number(data.providerCost || price * 0.55);
        esimRev += price;
        esimCost += cost;
      });

      setStats((prev) => {
        const gross = esimRev + (prev.smsRevenue || 0);
        const costs = esimCost + (prev.smsCosts || 0);
        return {
          ...prev,
          totalEsims: snap.size,
          esimRevenue: esimRev,
          esimCosts: esimCost,
          grossRevenue: gross,
          supplierCosts: costs,
          netProfit: Number((gross - costs).toFixed(2)),
        };
      });
      setLoading(false);
    });

    const unsubActivations = onSnapshot(collection(db, 'sms_activations'), (snap) => {
      let smsRev = 0;
      let smsCost = 0;
      snap.docs.forEach((d) => {
        const data = d.data();
        const price = Number(data.priceUsd || 0);
        const cost = Number(data.supplierCost || price * 0.60);
        smsRev += price;
        smsCost += cost;
      });

      setStats((prev) => {
        const gross = (prev.esimRevenue || 0) + smsRev;
        const costs = (prev.esimCosts || 0) + smsCost;
        return {
          ...prev,
          totalActivations: snap.size,
          smsRevenue: smsRev,
          smsCosts: smsCost,
          grossRevenue: gross,
          supplierCosts: costs,
          netProfit: Number((gross - costs).toFixed(2)),
        };
      });
    });

    const unsubWallets = onSnapshot(collection(db, 'wallets'), (snap) => {
      let escrow = 0;
      snap.docs.forEach((d) => {
        escrow += Number(d.data().balance || 0);
      });
      setStats((prev) => ({ ...prev, escrowBalance: Number(escrow.toFixed(2)) }));
    });

    const unsubProfitDoc = onSnapshot(doc(db, 'admin_stats', 'profit'), (snap) => {
      if (snap.exists()) {
        const withdrawn = Number(snap.data().withdrawnProfit || 0);
        setWithdrawnProfit(withdrawn);
      }
    }, () => {});

    return () => {
      unsubProviders();
      unsubSupport();
      unsubUsers();
      unsubEsims();
      unsubActivations();
      unsubWallets();
      unsubProfitDoc();
    };
  }, []);

  const withdrawableProfit = Math.max(0, stats.netProfit - withdrawnProfit);

  const handleWithdrawProfit = async (e) => {
    e.preventDefault();
    setWithdrawalError('');
    setWithdrawalSuccess('');
    const amt = parseFloat(withdrawAmount);
    if (!amt || amt <= 0) {
      setWithdrawalError('Please enter a valid amount.');
      return;
    }
    if (amt > withdrawableProfit + 0.001) {
      setWithdrawalError(`Requested amount exceeds available profit ($${withdrawableProfit.toFixed(2)} USD).`);
      return;
    }

    setIsProcessingWithdrawal(true);
    try {
      await addDoc(collection(db, 'admin_withdrawals'), {
        adminId: currentUser?.uid || 'admin',
        adminEmail: currentUser?.email || 'admin@simsdey.com',
        amountUsd: amt,
        payoutMethod,
        details: payoutMethod === 'bank' ? bankDetails : payoutMethod === 'momo' ? momoDetails : cryptoDetails,
        status: 'completed',
        createdAt: serverTimestamp(),
      });

      // Increment cloud profit ledger
      const profitDocRef = doc(db, 'admin_stats', 'profit');
      await setDoc(profitDocRef, {
        withdrawnProfit: increment(amt),
        lastWithdrawalAmount: amt,
        lastWithdrawalAt: serverTimestamp(),
      }, { merge: true });

      setWithdrawalSuccess(`Profit withdrawal of $${amt.toFixed(2)} USD executed successfully!`);
      setWithdrawAmount('');
      setTimeout(() => {
        setWithdrawModalOpen(false);
        setWithdrawalSuccess('');
      }, 2000);
    } catch (err) {
      setWithdrawalError('Withdrawal failed: ' + err.message);
    } finally {
      setIsProcessingWithdrawal(false);
    }
  };

  return (
    <div className="space-y-8">
      {/* Top Banner */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="font-display font-extrabold text-2xl sm:text-3xl text-white">
            Platform Performance & Financials
          </h1>
          <p className="text-slate-400 text-xs sm:text-sm mt-1">
            Real-time telecommunications gross revenue, carrier wholesale costs, and live service volumes.
          </p>
        </div>

        <div className="flex items-center gap-2 px-3 py-1.5 rounded-full bg-emerald-500/10 border border-emerald-500/30 text-emerald-400 text-xs font-bold self-start sm:self-auto">
          <span className="w-2 h-2 rounded-full bg-emerald-400 animate-pulse" />
          <span>Live Cloud Firestore Stream</span>
        </div>
      </div>

      {/* 1. ADMIN NET PROFIT WALLET CARD (Matches Flutter _buildAdminProfitWalletCard) */}
      <div className="p-6 sm:p-8 rounded-3xl bg-gradient-to-br from-obsidian-card via-obsidian-card to-obsidian-surface border border-obsidian-border shadow-2xl relative overflow-hidden">
        <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-6">
          <div>
            <span className="text-[11px] uppercase tracking-wider font-extrabold text-brand-400 block mb-1">
              Net Withdrawable Platform Profit
            </span>
            <div className="font-display font-extrabold text-4xl sm:text-5xl text-white tracking-tight">
              ${withdrawableProfit.toFixed(2)}{' '}
              <span className="text-sm font-bold text-slate-400">USD</span>
            </div>
            <p className="text-xs text-slate-400 mt-2 max-w-md">
              Net margin after deducting all wholesale telecom supplier costs (eSIM Access, Telnyx, SMSPool) from customer purchases.
              {withdrawnProfit > 0 && (
                <span className="text-slate-500 block mt-1">
                  (${withdrawnProfit.toFixed(2)} USD already withdrawn to bank/MoMo).
                </span>
              )}
            </p>
          </div>

          <div className="flex flex-wrap gap-3">
            <button
              onClick={() => {
                setWithdrawAmount(withdrawableProfit > 0 ? withdrawableProfit.toFixed(2) : '');
                setWithdrawModalOpen(true);
              }}
              className="px-5 py-3 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all flex items-center gap-2 shadow-lg shadow-brand-500/20 active:scale-95 cursor-pointer"
            >
              <DollarSign className="w-4 h-4 text-obsidian-bg stroke-[3]" />
              <span>Withdraw Profit</span>
            </button>
            <Link
              to="/admin/providers"
              className="px-5 py-3 rounded-xl bg-obsidian-surface border border-obsidian-border text-white font-bold text-xs hover:border-slate-500 transition-all flex items-center gap-2"
            >
              <Key className="w-4 h-4 text-brand-400" />
              <span>Manage API Keys</span>
            </Link>
            <Link
              to="/admin/pricing"
              className="px-5 py-3 rounded-xl bg-obsidian-surface border border-obsidian-border text-white font-bold text-xs hover:border-slate-500 transition-all flex items-center gap-2"
            >
              <span>Pricing Rules</span>
              <ArrowRight className="w-4 h-4" />
            </Link>
          </div>
        </div>

        {/* Financial Breakdown Pills */}
        <div className="mt-8 pt-6 border-t border-obsidian-border grid grid-cols-2 sm:grid-cols-4 gap-4 text-xs">
          <div>
            <span className="text-slate-500 font-bold block uppercase text-[10px]">Gross Revenue</span>
            <span className="text-base font-extrabold text-white mt-0.5 block">
              ${stats.grossRevenue.toFixed(2)}
            </span>
          </div>
          <div>
            <span className="text-slate-500 font-bold block uppercase text-[10px]">Wholesale Costs</span>
            <span className="text-base font-extrabold text-red-400 mt-0.5 block">
              ${stats.supplierCosts.toFixed(2)}
            </span>
          </div>
          <div>
            <span className="text-slate-500 font-bold block uppercase text-[10px]">Customer Escrow</span>
            <span className="text-base font-extrabold text-amber-400 mt-0.5 block">
              ${stats.escrowBalance.toFixed(2)}
            </span>
          </div>
          <div>
            <span className="text-slate-500 font-bold block uppercase text-[10px]">Profit Margin</span>
            <span className="text-base font-extrabold text-emerald-400 mt-0.5 block">
              {stats.grossRevenue > 0 ? ((stats.netProfit / stats.grossRevenue) * 100).toFixed(0) : '0'}%
            </span>
          </div>
        </div>
      </div>

      {/* KPI Cards Grid */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-5">
        <div className="p-5 rounded-2xl bg-obsidian-card border border-obsidian-border">
          <div className="flex items-center justify-between text-slate-400 text-xs font-semibold mb-3">
            <span>Total Registered Users</span>
            <Users className="w-4 h-4 text-brand-500" />
          </div>
          <div className="font-display font-extrabold text-3xl text-white">
            {stats.totalUsers}
          </div>
          <div className="text-[11px] text-emerald-400 mt-2 flex items-center gap-1">
            <TrendingUp className="w-3 h-3" /> Live user profiles
          </div>
        </div>

        <div className="p-5 rounded-2xl bg-obsidian-card border border-obsidian-border">
          <div className="flex items-center justify-between text-slate-400 text-xs font-semibold mb-3">
            <span>Active eSIM Orders</span>
            <Globe className="w-4 h-4 text-brand-500" />
          </div>
          <div className="font-display font-extrabold text-3xl text-white">
            {stats.totalEsims}
          </div>
          <div className="text-[11px] text-brand-400 mt-2">
            Automated LPA provisioning
          </div>
        </div>

        <div className="p-5 rounded-2xl bg-obsidian-card border border-obsidian-border">
          <div className="flex items-center justify-between text-slate-400 text-xs font-semibold mb-3">
            <span>SMS OTP Activations</span>
            <Activity className="w-4 h-4 text-brand-500" />
          </div>
          <div className="font-display font-extrabold text-3xl text-white">
            {stats.totalActivations}
          </div>
          <div className="text-[11px] text-emerald-400 mt-2">
            Multi-supplier failover active
          </div>
        </div>

        <div className="p-5 rounded-2xl bg-obsidian-card border border-obsidian-border">
          <div className="flex items-center justify-between text-slate-400 text-xs font-semibold mb-3">
            <span>Active Carrier Providers</span>
            <Zap className="w-4 h-4 text-brand-500" />
          </div>
          <div className="font-display font-extrabold text-3xl text-white">
            {providers.filter((p) => p.status === 'active').length} / {providers.length}
          </div>
          <div className="text-[11px] text-brand-400 mt-2">
            Telecom gateways armed
          </div>
        </div>
      </div>

      {/* Live Carrier Health Grid */}
      <div className="p-6 rounded-3xl bg-obsidian-card border border-obsidian-border">
        <div className="flex items-center justify-between mb-5">
          <div>
            <h2 className="text-base font-extrabold text-white">Carrier Gateways & Status</h2>
            <p className="text-xs text-slate-400 mt-0.5">Live routing health from Cloud Firestore provider_configs</p>
          </div>
          <Link
            to="/admin/providers"
            className="text-xs font-bold text-brand-400 hover:underline flex items-center gap-1"
          >
            Configure All Keys <ArrowRight className="w-3.5 h-3.5" />
          </Link>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          {providers.map((p) => (
            <div
              key={p.id}
              className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border flex items-center justify-between"
            >
              <div>
                <span className="font-bold text-xs text-white block">{p.displayName}</span>
                <span className="text-[10px] text-slate-400 font-mono mt-0.5 block">
                  {p.providerName}
                </span>
              </div>
              <span
                className={`px-2.5 py-1 rounded-full text-[10px] font-extrabold uppercase border ${
                  p.status === 'active'
                    ? 'bg-emerald-500/10 text-emerald-400 border-emerald-500/30'
                    : p.status === 'testing'
                    ? 'bg-amber-500/10 text-amber-400 border-amber-500/30'
                    : 'bg-slate-800 text-slate-400 border-slate-700'
                }`}
              >
                {p.status}
              </span>
            </div>
          ))}
        </div>
      </div>

      {/* Live Customer Care & Support Inquiries */}
      <div className="p-6 rounded-3xl bg-obsidian-card border border-obsidian-border shadow-xl">
        <div className="flex items-center justify-between mb-5">
          <div className="flex items-center gap-3">
            <div className="w-9 h-9 rounded-xl bg-brand-500/10 border border-brand-500/30 flex items-center justify-center text-brand-400">
              <Headphones className="w-5 h-5" />
            </div>
            <div>
              <h2 className="text-base font-extrabold text-white">Live Customer Inquiries & Chats</h2>
              <p className="text-xs text-slate-400 mt-0.5">Real-time customer care requests originating from the mobile app</p>
            </div>
          </div>
          <Link
            to="/admin/support"
            className="text-xs font-bold text-brand-400 hover:underline flex items-center gap-1.5"
          >
            <span>Open Support Hub</span>
            <ArrowRight className="w-3.5 h-3.5" />
          </Link>
        </div>

        {recentChats.length === 0 ? (
          <div className="py-10 text-center text-slate-400 text-xs bg-obsidian-surface/40 rounded-2xl border border-obsidian-border/50">
            <MessageSquare className="w-7 h-7 text-slate-600 mx-auto mb-2" />
            <p className="font-bold text-slate-300">No active customer tickets</p>
            <p className="text-[11px] text-slate-500 mt-1">When users send a message in the mobile app, tickets will show up here instantly.</p>
          </div>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            {recentChats.map((chat) => (
              <div
                key={chat.id}
                className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border hover:border-brand-500/40 transition-all flex flex-col justify-between"
              >
                <div>
                  <div className="flex items-center justify-between mb-2">
                    <span className="font-extrabold text-xs text-white">
                      {chat.userName || 'Customer ' + chat.id.substring(0, 6)}
                    </span>
                    <span
                      className={`text-[9px] px-2 py-0.5 rounded-full font-extrabold uppercase ${
                        chat.status === 'resolved'
                          ? 'bg-slate-800 text-slate-400'
                          : 'bg-emerald-500/20 text-emerald-400 border border-emerald-500/30'
                      }`}
                    >
                      {chat.status || 'open'}
                    </span>
                  </div>
                  <p className="text-xs text-slate-300 line-clamp-2">
                    {chat.lastMessage || 'Customer started conversation.'}
                  </p>
                </div>

                <div className="mt-4 pt-3 border-t border-obsidian-border/50 flex items-center justify-between">
                  <span className="text-[10px] text-slate-500 font-mono">
                    {chat.userEmail || `User: ${chat.id.substring(0, 8)}`}
                  </span>
                  <Link
                    to="/admin/support"
                    className="px-3 py-1 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-[11px] hover:bg-brand-400 transition-all flex items-center gap-1"
                  >
                    <span>Reply</span>
                    <ArrowRight className="w-3 h-3" />
                  </Link>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>

      {/* Live Registered Customers & Services Section */}
      <div className="p-6 rounded-3xl bg-obsidian-card border border-obsidian-border shadow-xl">
        <div className="flex items-center justify-between mb-5">
          <div className="flex items-center gap-3">
            <div className="w-9 h-9 rounded-xl bg-brand-500/10 border border-brand-500/30 flex items-center justify-center text-brand-400">
              <Users className="w-5 h-5" />
            </div>
            <div>
              <h2 className="text-base font-extrabold text-white">Registered Customers & Active Accounts</h2>
              <p className="text-xs text-slate-400 mt-0.5">Click any customer to inspect their full telecom services, wallet balance, and audit timeline</p>
            </div>
          </div>
          <Link
            to="/admin/users"
            className="text-xs font-bold text-brand-400 hover:underline flex items-center gap-1.5"
          >
            <span>View All ({stats.totalUsers})</span>
            <ArrowRight className="w-3.5 h-3.5" />
          </Link>
        </div>

        {recentUsers.length === 0 ? (
          <div className="py-8 text-center text-slate-400 text-xs bg-obsidian-surface/40 rounded-2xl border border-obsidian-border/50">
            No registered users yet.
          </div>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            {recentUsers.map((u) => {
              const isKyc = u.verificationStatus === 'verified' || u.isVerified;
              const isSuspended = u.status === 'suspended';

              return (
                <div
                  key={u.id}
                  onClick={() => setSelectedUserForModal(u)}
                  className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border hover:border-brand-500/40 transition-all cursor-pointer flex items-center justify-between gap-3 group"
                >
                  <div className="flex items-center gap-3">
                    <div className="w-10 h-10 rounded-xl bg-brand-500/10 border border-brand-500/30 flex items-center justify-center text-brand-400 font-extrabold text-xs shrink-0 group-hover:scale-105 transition-transform">
                      {(u.fullName || u.email || 'U').substring(0, 2).toUpperCase()}
                    </div>
                    <div>
                      <div className="flex items-center gap-2">
                        <span className="font-extrabold text-xs text-white group-hover:text-brand-400 transition-colors">
                          {u.fullName || 'Anonymous Customer'}
                        </span>
                        <span className={`px-2 py-0.5 rounded text-[9px] font-extrabold uppercase border ${
                          isKyc
                            ? 'bg-blue-500/10 text-blue-400 border-blue-500/30'
                            : 'bg-amber-500/10 text-amber-400 border-amber-500/30'
                        }`}>
                          {isKyc ? 'KYC' : 'Pending'}
                        </span>
                      </div>
                      <span className="text-[11px] text-slate-400 font-mono block mt-0.5">
                        {u.email}
                      </span>
                      <span className="text-[10px] text-slate-500 block mt-0.5">
                        Country: <strong className="text-slate-300">{u.country || 'GH'}</strong> • Role: <strong className="text-slate-300">{u.role || 'customer'}</strong>
                      </span>
                    </div>
                  </div>

                  <div className="text-right shrink-0">
                    <span className={`px-2 py-0.5 rounded-full text-[10px] font-extrabold uppercase border ${
                      isSuspended
                        ? 'bg-red-500/10 text-red-400 border-red-500/30'
                        : 'bg-emerald-500/10 text-emerald-400 border-emerald-500/30'
                    }`}>
                      {isSuspended ? 'Suspended' : 'Active'}
                    </span>
                    <button
                      onClick={(e) => {
                        e.stopPropagation();
                        setSelectedUserForModal(u);
                      }}
                      className="mt-2 text-[11px] font-extrabold text-brand-400 hover:text-brand-300 flex items-center gap-1 ml-auto"
                    >
                      <span>Full Audit</span>
                      <ArrowRight className="w-3 h-3" />
                    </button>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>

      {/* User Details Modal (Matches Mobile App Screen) */}
      {selectedUserForModal && (
        <AdminUserDetailsModal
          user={selectedUserForModal}
          onClose={() => setSelectedUserForModal(null)}
          onUserUpdated={(updated) => {
            setSelectedUserForModal(updated);
            setRecentUsers((prev) => prev.map((u) => (u.id === updated.id ? { ...u, ...updated } : u)));
          }}
        />
      )}

      {/* PROFIT WITHDRAWAL MODAL (Matches Flutter AdminWithdrawProfitDialog) */}
      {withdrawModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-sm animate-fade-in">
          <div className="w-full max-w-lg bg-obsidian-card border border-obsidian-border rounded-3xl p-6 sm:p-8 shadow-2xl relative max-h-[90vh] overflow-y-auto">
            <button
              onClick={() => {
                setWithdrawModalOpen(false);
                setWithdrawalError('');
                setWithdrawalSuccess('');
              }}
              className="absolute top-5 right-5 text-slate-400 hover:text-white transition-colors"
            >
              <X className="w-6 h-6" />
            </button>

            <div className="flex items-center gap-3 mb-2">
              <div className="p-2.5 rounded-xl bg-brand-500/15 text-brand-400 border border-brand-500/30">
                <DollarSign className="w-6 h-6" />
              </div>
              <div>
                <h2 className="text-xl font-extrabold text-white">
                  Withdraw Platform Profit
                </h2>
                <p className="text-xs text-slate-400">
                  Transfer realized net profit from telecom margins to your corporate account.
                </p>
              </div>
            </div>

            {/* Available Balance Banner */}
            <div className="my-5 p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border flex items-center justify-between">
              <div>
                <span className="text-[10px] uppercase font-bold text-slate-400 block">
                  Net Available for Withdrawal
                </span>
                <span className="font-display font-extrabold text-2xl text-white">
                  ${withdrawableProfit.toFixed(2)} <span className="text-xs text-slate-400 font-bold">USD</span>
                </span>
              </div>
              <div className="text-right">
                <span className="text-[10px] text-slate-500 block uppercase font-bold">Total Withdrawn</span>
                <span className="text-xs font-mono font-bold text-slate-300">
                  ${withdrawnProfit.toFixed(2)} USD
                </span>
              </div>
            </div>

            {withdrawalSuccess && (
              <div className="mb-4 p-3 rounded-xl bg-emerald-500/10 border border-emerald-500/30 text-emerald-400 text-xs font-semibold flex items-center gap-2">
                <Check className="w-4 h-4 text-emerald-400 shrink-0" />
                <span>{withdrawalSuccess}</span>
              </div>
            )}

            {withdrawalError && (
              <div className="mb-4 p-3 rounded-xl bg-red-500/10 border border-red-500/30 text-red-400 text-xs font-semibold flex items-center gap-2">
                <AlertTriangle className="w-4 h-4 text-red-400 shrink-0" />
                <span>{withdrawalError}</span>
              </div>
            )}

            <form onSubmit={handleWithdrawProfit} className="space-y-4">
              {/* Amount Input */}
              <div>
                <label className="text-xs font-bold text-slate-300 block mb-1.5">
                  Withdrawal Amount (USD)
                </label>
                <div className="relative">
                  <span className="absolute left-3.5 top-1/2 -translate-y-1/2 text-slate-400 font-bold">$</span>
                  <input
                    type="number"
                    step="0.01"
                    min="1"
                    max={withdrawableProfit}
                    value={withdrawAmount}
                    onChange={(e) => setWithdrawAmount(e.target.value)}
                    placeholder="0.00"
                    className="w-full pl-8 pr-4 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-sm font-bold focus:outline-none focus:border-brand-500 font-mono"
                    required
                  />
                </div>

                {/* Quick Percent Buttons */}
                <div className="flex gap-2 mt-2">
                  {[0.25, 0.50, 1.0].map((pct) => (
                    <button
                      key={pct}
                      type="button"
                      onClick={() => setWithdrawAmount((withdrawableProfit * pct).toFixed(2))}
                      className="px-3 py-1 rounded-lg bg-obsidian-surface hover:bg-slate-800 border border-obsidian-border text-[11px] font-bold text-slate-300 transition-colors"
                    >
                      {pct * 100}% (${(withdrawableProfit * pct).toFixed(2)})
                    </button>
                  ))}
                </div>
              </div>

              {/* Payout Method Selection */}
              <div>
                <label className="text-xs font-bold text-slate-300 block mb-1.5">
                  Payout Method
                </label>
                <div className="grid grid-cols-3 gap-2">
                  <button
                    type="button"
                    onClick={() => setPayoutMethod('bank')}
                    className={`py-2 px-3 rounded-xl text-xs font-bold border transition-all flex items-center justify-center gap-1.5 ${
                      payoutMethod === 'bank'
                        ? 'bg-brand-500/15 border-brand-500 text-brand-400'
                        : 'bg-obsidian-surface border-obsidian-border text-slate-400 hover:text-white'
                    }`}
                  >
                    <Building className="w-3.5 h-3.5" />
                    <span>Bank Transfer</span>
                  </button>

                  <button
                    type="button"
                    onClick={() => setPayoutMethod('momo')}
                    className={`py-2 px-3 rounded-xl text-xs font-bold border transition-all flex items-center justify-center gap-1.5 ${
                      payoutMethod === 'momo'
                        ? 'bg-brand-500/15 border-brand-500 text-brand-400'
                        : 'bg-obsidian-surface border-obsidian-border text-slate-400 hover:text-white'
                    }`}
                  >
                    <Smartphone className="w-3.5 h-3.5" />
                    <span>Mobile Money</span>
                  </button>

                  <button
                    type="button"
                    onClick={() => setPayoutMethod('crypto')}
                    className={`py-2 px-3 rounded-xl text-xs font-bold border transition-all flex items-center justify-center gap-1.5 ${
                      payoutMethod === 'crypto'
                        ? 'bg-brand-500/15 border-brand-500 text-brand-400'
                        : 'bg-obsidian-surface border-obsidian-border text-slate-400 hover:text-white'
                    }`}
                  >
                    <Zap className="w-3.5 h-3.5" />
                    <span>Crypto (USDT)</span>
                  </button>
                </div>
              </div>

              {/* Method Specific Fields */}
              {payoutMethod === 'bank' && (
                <div className="p-3.5 rounded-xl bg-obsidian-surface border border-obsidian-border space-y-3">
                  <div>
                    <label className="text-[11px] font-bold text-slate-400 block mb-1">Bank Name</label>
                    <input
                      type="text"
                      value={bankDetails.bankName}
                      onChange={(e) => setBankDetails({ ...bankDetails, bankName: e.target.value })}
                      placeholder="e.g. Standard Chartered / Ecobank / Chase"
                      className="w-full px-3 py-2 rounded-lg bg-obsidian-card border border-obsidian-border text-xs text-white"
                      required
                    />
                  </div>
                  <div>
                    <label className="text-[11px] font-bold text-slate-400 block mb-1">Account Number / IBAN</label>
                    <input
                      type="text"
                      value={bankDetails.accountNumber}
                      onChange={(e) => setBankDetails({ ...bankDetails, accountNumber: e.target.value })}
                      placeholder="Enter account number"
                      className="w-full px-3 py-2 rounded-lg bg-obsidian-card border border-obsidian-border text-xs text-white font-mono"
                      required
                    />
                  </div>
                  <div>
                    <label className="text-[11px] font-bold text-slate-400 block mb-1">Account Holder Full Name</label>
                    <input
                      type="text"
                      value={bankDetails.accountHolder}
                      onChange={(e) => setBankDetails({ ...bankDetails, accountHolder: e.target.value })}
                      placeholder="Corporate or Individual name"
                      className="w-full px-3 py-2 rounded-lg bg-obsidian-card border border-obsidian-border text-xs text-white"
                      required
                    />
                  </div>
                </div>
              )}

              {payoutMethod === 'momo' && (
                <div className="p-3.5 rounded-xl bg-obsidian-surface border border-obsidian-border space-y-3">
                  <div>
                    <label className="text-[11px] font-bold text-slate-400 block mb-1">Mobile Money Carrier</label>
                    <select
                      value={momoDetails.network}
                      onChange={(e) => setMomoDetails({ ...momoDetails, network: e.target.value })}
                      className="w-full px-3 py-2 rounded-lg bg-obsidian-card border border-obsidian-border text-xs text-white"
                    >
                      <option value="MTN">MTN MoMo</option>
                      <option value="Telecel">Telecel Cash / Vodafone</option>
                      <option value="AirtelTigo">AirtelTigo Money</option>
                      <option value="MPesa">M-Pesa (Kenya/Tanzania)</option>
                    </select>
                  </div>
                  <div>
                    <label className="text-[11px] font-bold text-slate-400 block mb-1">Phone Number</label>
                    <input
                      type="tel"
                      value={momoDetails.phoneNumber}
                      onChange={(e) => setMomoDetails({ ...momoDetails, phoneNumber: e.target.value })}
                      placeholder="e.g. +233 24 000 0000"
                      className="w-full px-3 py-2 rounded-lg bg-obsidian-card border border-obsidian-border text-xs text-white font-mono"
                      required
                    />
                  </div>
                </div>
              )}

              {payoutMethod === 'crypto' && (
                <div className="p-3.5 rounded-xl bg-obsidian-surface border border-obsidian-border space-y-3">
                  <div>
                    <label className="text-[11px] font-bold text-slate-400 block mb-1">USDT Network</label>
                    <select
                      value={cryptoDetails.network}
                      onChange={(e) => setCryptoDetails({ ...cryptoDetails, network: e.target.value })}
                      className="w-full px-3 py-2 rounded-lg bg-obsidian-card border border-obsidian-border text-xs text-white"
                    >
                      <option value="TRC20">Tron (USDT-TRC20) - Low Fee</option>
                      <option value="ERC20">Ethereum (USDT-ERC20)</option>
                      <option value="BEP20">BNB Smart Chain (USDT-BEP20)</option>
                      <option value="SOL">Solana (USDT-SPL)</option>
                    </select>
                  </div>
                  <div>
                    <label className="text-[11px] font-bold text-slate-400 block mb-1">USDT Receiving Address</label>
                    <input
                      type="text"
                      value={cryptoDetails.walletAddress}
                      onChange={(e) => setCryptoDetails({ ...cryptoDetails, walletAddress: e.target.value })}
                      placeholder="Paste USDT address"
                      className="w-full px-3 py-2 rounded-lg bg-obsidian-card border border-obsidian-border text-xs text-white font-mono"
                      required
                    />
                  </div>
                </div>
              )}

              <div className="pt-2 flex gap-3">
                <button
                  type="button"
                  onClick={() => setWithdrawModalOpen(false)}
                  className="flex-1 py-3 rounded-xl bg-obsidian-surface text-slate-300 font-bold text-xs hover:bg-slate-800 transition-colors"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  disabled={isProcessingWithdrawal || withdrawableProfit <= 0}
                  className="flex-1 py-3 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all flex items-center justify-center gap-2 shadow-lg shadow-brand-500/20 disabled:opacity-50"
                >
                  {isProcessingWithdrawal ? (
                    <RefreshCw className="w-4 h-4 animate-spin" />
                  ) : (
                    <DollarSign className="w-4 h-4 stroke-[3]" />
                  )}
                  <span>Confirm Withdrawal</span>
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
