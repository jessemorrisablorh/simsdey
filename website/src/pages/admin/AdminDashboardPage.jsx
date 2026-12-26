import React, { useState, useEffect, useMemo } from 'react';
import {
  Users,
  DollarSign,
  Globe,
  TrendingUp,
  Activity,
  AlertTriangle,
  RefreshCw,
  Zap,
  Key,
  ArrowRight,
  Headphones,
  MessageSquare,
  Building,
  Smartphone,
  Check,
  X,
  BarChart3,
  PhoneCall,
  UserPlus,
  Wallet,
  Clock,
  ClipboardList
} from 'lucide-react';
import { collection, onSnapshot, query, orderBy, doc, addDoc, setDoc, increment, serverTimestamp } from 'firebase/firestore';
import { db } from '../../firebase';
import { useAuth } from '../../context/AuthContext';
import { Link } from 'react-router-dom';
import { subscribeToProviderConfigs } from '../../services/providerConfigService';

export default function AdminDashboardPage() {
  const { currentUser, formatPrice } = useAuth();
  const [stats, setStats] = useState({
    totalUsers: 0,
    totalEsims: 0,
    totalNumbers: 0,
    totalActivations: 0,
    esimRevenue: 0.0,
    numbersRevenue: 0.0,
    smsRevenue: 0.0,
    grossRevenue: 0.0,
    supplierCosts: 0.0,
    netProfit: 0.0,
    escrowBalance: 0.0,
  });
  const [withdrawnProfit, setWithdrawnProfit] = useState(0.0);
  const [providers, setProviders] = useState([]);
  const [recentChats, setRecentChats] = useState([]);
  const [liveCollections, setLiveCollections] = useState({
    users: [],
    esims: [],
    numbers: [],
    activations: [],
    transactions: [],
    callsCount: 0,
    messagesCount: 0,
  });
  const [loading, setLoading] = useState(true);
  const [ga4Report, setGa4Report] = useState(null);
  const [ga4Loading, setGa4Loading] = useState(false);

  const fetchGa4Report = async (forceRefresh = false) => {
    if (!currentUser) return;
    setGa4Loading(true);
    try {
      const token = await currentUser.getIdToken();
      const qs = forceRefresh ? '&refresh=1' : '';
      const res = await fetch(`/api/proxy.php?action=ga4_report${qs}`, {
        headers: { Authorization: `Bearer ${token}`, Accept: 'application/json' },
      });
      const json = await res.json().catch(() => null);
      if (json) {
        setGa4Report(json);
      } else {
        setGa4Report({ status: false, message: `Unable to load GA4 report (HTTP ${res.status}).` });
      }
    } catch (err) {
      setGa4Report({ status: false, message: err?.message || 'Network error fetching GA4 analytics.' });
    } finally {
      setGa4Loading(false);
    }
  };

  useEffect(() => {
    if (currentUser) {
      fetchGa4Report(false);
    }
  }, [currentUser]);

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
    }, () => { });

    // 2. Real-time aggregated financial & live statistics queries from Firestore
    const unsubUsers = onSnapshot(collection(db, 'users'), (snap) => {
      const list = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      setStats((prev) => ({ ...prev, totalUsers: snap.size }));
      setLiveCollections((prev) => ({ ...prev, users: list }));
    });

    const unsubEsims = onSnapshot(collection(db, 'esim_orders'), (snap) => {
      let esimRev = 0;
      let esimCost = 0;
      const list = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      list.forEach((data) => {
        const price = Number(data.netPaidUsd ?? data.price ?? data.priceUsd ?? 0);
        const cost = Number(data.providerCost ?? data.wholesaleCost ?? 0);
        esimRev += price;
        esimCost += cost;
      });

      setLiveCollections((prev) => ({ ...prev, esims: list }));
      setStats((prev) => {
        const gross = esimRev + (prev.smsRevenue || 0) + (prev.numbersRevenue || 0);
        const costs = esimCost + (prev.smsCosts || 0) + (prev.numbersCosts || 0);
        return {
          ...prev,
          totalEsims: snap.size,
          esimRevenue: esimRev,
          esimCosts: esimCost,
          grossRevenue: Number(gross.toFixed(2)),
          supplierCosts: Number(costs.toFixed(2)),
          netProfit: Number((gross - costs).toFixed(2)),
        };
      });
      setLoading(false);
    });

    const unsubNumbers = onSnapshot(collection(db, 'phone_numbers'), (snap) => {
      let numRev = 0;
      let numCost = 0;
      const list = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      list.forEach((data) => {
        const price = Number(data.netPaidUsd ?? data.purchasePrice ?? 0);
        const cost = Number(data.providerCost ?? data.wholesaleCost ?? 0);
        numRev += price;
        numCost += cost;
      });

      setLiveCollections((prev) => ({ ...prev, numbers: list }));
      setStats((prev) => {
        const gross = (prev.esimRevenue || 0) + (prev.smsRevenue || 0) + numRev;
        const costs = (prev.esimCosts || 0) + (prev.smsCosts || 0) + numCost;
        return {
          ...prev,
          totalNumbers: snap.size,
          numbersRevenue: numRev,
          numbersCosts: numCost,
          grossRevenue: Number(gross.toFixed(2)),
          supplierCosts: Number(costs.toFixed(2)),
          netProfit: Number((gross - costs).toFixed(2)),
        };
      });
    });

    const unsubActivations = onSnapshot(collection(db, 'sms_activations'), (snap) => {
      let smsRev = 0;
      let smsCost = 0;
      const list = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      list.forEach((data) => {
        if (data.status === 'refunded') return;
        const price = Number(data.priceUsd || 0);
        const cost = Number(data.supplierCost ?? data.providerCost ?? 0);
        smsRev += price;
        smsCost += cost;
      });

      setLiveCollections((prev) => ({ ...prev, activations: list }));
      setStats((prev) => {
        const gross = (prev.esimRevenue || 0) + smsRev + (prev.numbersRevenue || 0);
        const costs = (prev.esimCosts || 0) + smsCost + (prev.numbersCosts || 0);
        return {
          ...prev,
          totalActivations: snap.size,
          smsRevenue: smsRev,
          smsCosts: smsCost,
          grossRevenue: Number(gross.toFixed(2)),
          supplierCosts: Number(costs.toFixed(2)),
          netProfit: Number((gross - costs).toFixed(2)),
        };
      });
    });

    const unsubTransactions = onSnapshot(collection(db, 'transactions'), (snap) => {
      const list = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      setLiveCollections((prev) => ({ ...prev, transactions: list }));
    }, () => { });

    const unsubCalls = onSnapshot(collection(db, 'calls'), (snap) => {
      setLiveCollections((prev) => ({ ...prev, callsCount: snap.size }));
    }, () => { });

    const unsubMessages = onSnapshot(collection(db, 'messages'), (snap) => {
      setLiveCollections((prev) => ({ ...prev, messagesCount: snap.size }));
    }, () => { });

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
    }, () => { });

    return () => {
      unsubProviders();
      unsubSupport();
      unsubUsers();
      unsubEsims();
      unsubNumbers();
      unsubActivations();
      unsubTransactions();
      unsubCalls();
      unsubMessages();
      unsubWallets();
      unsubProfitDoc();
    };
  }, []);

  const liveStats = useMemo(() => {
    const parseMs = (val) => {
      if (!val) return 0;
      if (typeof val === 'number') return val > 1e12 ? val : val * 1000;
      if (typeof val?.toMillis === 'function') return val.toMillis();
      if (typeof val?.seconds === 'number') return val.seconds * 1000;
      const p = Date.parse(String(val));
      return Number.isFinite(p) ? p : 0;
    };

    const now = Date.now();
    const dayAgo = now - 24 * 60 * 60 * 1000;

    const userMap = new Map();
    let users24h = 0;
    let verifiedUsers = 0;
    liveCollections.users.forEach((u) => {
      userMap.set(u.id, u);
      const ts = parseMs(u.datesignup || u.createdAt || u.updatedAt);
      if (ts >= dayAgo) users24h += 1;
      if (u.verificationStatus === 'verified' || u.isVerified) verifiedUsers += 1;
    });

    let completedOtps = 0;
    let waitingOtps = 0;
    let refundedOtps = 0;
    let todayRevenue = 0;
    let todayPurchases = 0;
    let totalDepositsUsd = 0;

    const dayBuckets = [];
    for (let i = 6; i >= 0; i--) {
      const d = new Date(now - i * 86400000);
      const key = d.toISOString().slice(0, 10);
      const label = d.toLocaleDateString(undefined, { weekday: 'short' });
      dayBuckets.push({ key, label, revenue: 0, count: 0 });
    }
    const bucketMap = new Map(dayBuckets.map((b) => [b.key, b]));

    const addRevenuePoint = (ts, amt) => {
      if (ts >= dayAgo) {
        todayRevenue += amt;
        todayPurchases += 1;
      }
      if (ts > 0) {
        const key = new Date(ts).toISOString().slice(0, 10);
        const b = bucketMap.get(key);
        if (b) {
          b.revenue += amt;
          b.count += 1;
        }
      }
    };

    const recentFeed = [];

    liveCollections.users.forEach((u) => {
      const ts = parseMs(u.datesignup || u.createdAt || u.updatedAt);
      recentFeed.push({
        id: `u-${u.id}`,
        kind: 'Signup',
        actor: u.fullName || u.email || 'Customer',
        email: u.email || '',
        detail: u.country ? `Joined from ${u.country}` : 'Registered account',
        amount: null,
        ts,
      });
    });

    liveCollections.esims.forEach((o) => {
      const ts = parseMs(o.purchasedAt || o.createdAt);
      const amt = Number(o.netPaidUsd ?? o.price ?? o.priceUsd ?? 0);
      addRevenuePoint(ts, amt);
      const u = userMap.get(o.userId);
      recentFeed.push({
        id: `e-${o.id}`,
        kind: 'eSIM',
        actor: u?.fullName || o.userEmail || 'Customer',
        email: u?.email || o.userEmail || '',
        detail: o.planName || o.countryName || 'eSIM Data Plan',
        amount: amt,
        ts,
      });
    });

    liveCollections.numbers.forEach((n) => {
      const ts = parseMs(n.purchasedAt || n.createdAt);
      const amt = Number(n.netPaidUsd ?? n.purchasePrice ?? 0);
      addRevenuePoint(ts, amt);
      const u = userMap.get(n.userId);
      recentFeed.push({
        id: `n-${n.id}`,
        kind: 'Number',
        actor: u?.fullName || n.userEmail || 'Customer',
        email: u?.email || n.userEmail || '',
        detail: `${n.phoneNumber || 'Virtual Number'} (${n.billingPeriod || 'monthly'})`,
        amount: amt,
        ts,
      });
    });

    liveCollections.activations.forEach((s) => {
      if (s.status === 'completed') completedOtps += 1;
      else if (s.status === 'waitingForSms' || s.status === 'waiting') waitingOtps += 1;
      else if (s.status === 'refunded') refundedOtps += 1;

      const ts = parseMs(s.createdAt || s.receivedAt);
      const amt = s.status === 'refunded' ? 0 : Number(s.priceUsd || 0);
      if (s.status !== 'refunded') addRevenuePoint(ts, amt);
      const u = userMap.get(s.userId);
      recentFeed.push({
        id: `s-${s.id}`,
        kind: 'OTP',
        actor: u?.fullName || s.userEmail || 'Customer',
        email: u?.email || s.userEmail || '',
        detail: `${s.serviceName || 'OTP'} (${s.countryCode || ''})`,
        amount: Number(s.priceUsd || 0),
        ts,
      });
    });

    liveCollections.transactions.forEach((tx) => {
      if (tx.type === 'deposit') {
        totalDepositsUsd += Number(tx.amount || 0);
      }
    });

    recentFeed.sort((a, b) => (b.ts || 0) - (a.ts || 0));
    const maxDailyRev = Math.max(1, ...dayBuckets.map((b) => b.revenue));

    return {
      users24h,
      verifiedUsers,
      activeNumbers: liveCollections.numbers.filter((n) => (n.status || 'active') === 'active').length,
      completedOtps,
      waitingOtps,
      refundedOtps,
      todayRevenue,
      todayPurchases,
      totalDepositsUsd,
      dayBuckets,
      maxDailyRev,
      recentFeed: recentFeed.slice(0, 6),
    };
  }, [liveCollections]);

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
              Net margin after deducting all wholesale telecom supplier costs (eSIM Access, Telnyx, Hero-SMS, 5SIM) from customer purchases.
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
            <Link
              to="/admin/audit?tab=purchases"
              className="p-2.5 -m-2.5 rounded-xl hover:bg-obsidian-surface/60 transition-colors block group"
            >
              <span className="text-slate-500 font-bold block uppercase text-[10px] group-hover:text-slate-300">Gross Revenue</span>
              <span className="text-base font-extrabold text-white mt-0.5 block">
                ${stats.grossRevenue.toFixed(2)}
              </span>
            </Link>
            <Link
              to="/admin/audit?tab=purchases"
              className="p-2.5 -m-2.5 rounded-xl hover:bg-obsidian-surface/60 transition-colors block group"
            >
              <span className="text-slate-500 font-bold block uppercase text-[10px] group-hover:text-slate-300">Wholesale Costs</span>
              <span className="text-base font-extrabold text-red-400 mt-0.5 block">
                ${stats.supplierCosts.toFixed(2)}
              </span>
            </Link>
            <Link
              to="/admin/users"
              className="p-2.5 -m-2.5 rounded-xl hover:bg-obsidian-surface/60 transition-colors block group"
            >
              <span className="text-slate-500 font-bold block uppercase text-[10px] group-hover:text-slate-300">Customer Escrow</span>
              <span className="text-base font-extrabold text-amber-400 mt-0.5 block">
                ${stats.escrowBalance.toFixed(2)}
              </span>
            </Link>
            <Link
              to="/admin/pricing"
              className="p-2.5 -m-2.5 rounded-xl hover:bg-obsidian-surface/60 transition-colors block group"
            >
              <span className="text-slate-500 font-bold block uppercase text-[10px] group-hover:text-slate-300">Profit Margin</span>
              <span className="text-base font-extrabold text-emerald-400 mt-0.5 block">
                {stats.grossRevenue > 0 ? ((stats.netProfit / stats.grossRevenue) * 100).toFixed(0) : '0'}%
              </span>
            </Link>
          </div>
        </div>

        {/* KPI Cards Grid */}
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-5">
          <Link
            to="/admin/users"
            className="p-5 rounded-2xl bg-obsidian-card border border-obsidian-border hover:border-brand-500/50 transition-all block group"
          >
            <div className="flex items-center justify-between text-slate-400 text-xs font-semibold mb-3">
              <span>Total Registered Users</span>
              <Users className="w-4 h-4 text-brand-500 group-hover:scale-110 transition-transform" />
            </div>
            <div className="font-display font-extrabold text-3xl text-white">
              {stats.totalUsers}
            </div>
            <div className="text-[11px] text-emerald-400 mt-2 flex items-center justify-between">
              <span className="flex items-center gap-1"><TrendingUp className="w-3 h-3" /> Live user profiles</span>
              <ArrowRight className="w-3 h-3 opacity-60 group-hover:translate-x-0.5 transition-transform" />
            </div>
          </Link>

          <Link
            to="/admin/orders?tab=esim"
            className="p-5 rounded-2xl bg-obsidian-card border border-obsidian-border hover:border-brand-500/50 transition-all block group"
          >
            <div className="flex items-center justify-between text-slate-400 text-xs font-semibold mb-3">
              <span>Active eSIM Orders</span>
              <Globe className="w-4 h-4 text-brand-500 group-hover:scale-110 transition-transform" />
            </div>
            <div className="font-display font-extrabold text-3xl text-white">
              {stats.totalEsims}
            </div>
            <div className="text-[11px] text-brand-400 mt-2 flex items-center justify-between">
              <span>Automated LPA provisioning</span>
              <ArrowRight className="w-3 h-3 opacity-60 group-hover:translate-x-0.5 transition-transform" />
            </div>
          </Link>

          <Link
            to="/admin/orders?tab=sms"
            className="p-5 rounded-2xl bg-obsidian-card border border-obsidian-border hover:border-brand-500/50 transition-all block group"
          >
            <div className="flex items-center justify-between text-slate-400 text-xs font-semibold mb-3">
              <span>SMS OTP Activations</span>
              <Activity className="w-4 h-4 text-brand-500 group-hover:scale-110 transition-transform" />
            </div>
            <div className="font-display font-extrabold text-3xl text-white">
              {stats.totalActivations}
            </div>
            <div className="text-[11px] text-emerald-400 mt-2 flex items-center justify-between">
              <span>Multi-supplier failover active</span>
              <ArrowRight className="w-3 h-3 opacity-60 group-hover:translate-x-0.5 transition-transform" />
            </div>
          </Link>

          <Link
            to="/admin/providers"
            className="p-5 rounded-2xl bg-obsidian-card border border-obsidian-border hover:border-brand-500/50 transition-all block group"
          >
            <div className="flex items-center justify-between text-slate-400 text-xs font-semibold mb-3">
              <span>Active Carrier Providers</span>
              <Zap className="w-4 h-4 text-brand-500 group-hover:scale-110 transition-transform" />
            </div>
            <div className="font-display font-extrabold text-3xl text-white">
              {providers.filter((p) => p.status === 'active').length} / {providers.length}
            </div>
            <div className="text-[11px] text-brand-400 mt-2 flex items-center justify-between">
              <span>Telecom gateways armed</span>
              <ArrowRight className="w-3 h-3 opacity-60 group-hover:translate-x-0.5 transition-transform" />
            </div>
          </Link>
        </div>

        {/* Live Platform Statistics */}
        <div className="p-6 rounded-3xl bg-obsidian-card border border-obsidian-border space-y-6">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
            <div className="flex items-center gap-3">
              <div className="w-9 h-9 rounded-xl bg-brand-500/10 border border-brand-500/30 flex items-center justify-center text-brand-400">
                <BarChart3 className="w-5 h-5" />
              </div>
              <div>
                <h2 className="text-base font-extrabold text-white">Live Statistics</h2>
                <p className="text-xs text-slate-400 mt-0.5">Real-time web & mobile telemetry across signups, purchases, and telecom usage</p>
              </div>
            </div>
            <Link
              to="/admin/audit"
              className="text-xs font-bold text-brand-400 hover:underline flex items-center gap-1.5 self-start sm:self-auto"
            >
              <ClipboardList className="w-3.5 h-3.5" />
              <span>Open Full Audit</span>
              <ArrowRight className="w-3.5 h-3.5" />
            </Link>
          </div>

          {/* Live Metric Breakdown Cards */}
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
            <Link
              to="/admin/audit?tab=signups"
              className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border hover:border-brand-500/50 transition-all block group"
            >
              <div className="flex items-center justify-between text-xs text-slate-400 font-semibold mb-1.5">
                <span>24h Activity & Signups</span>
                <UserPlus className="w-4 h-4 text-emerald-400" />
              </div>
              <div className="font-display font-extrabold text-2xl text-white">
                +{liveStats.users24h} <span className="text-xs font-bold text-slate-400">new users</span>
              </div>
              <div className="text-[11px] text-slate-400 mt-1 flex items-center justify-between">
                <span>{liveStats.verifiedUsers} KYC verified • {liveStats.todayPurchases} orders today</span>
                <ArrowRight className="w-3 h-3 text-slate-500 group-hover:text-brand-400" />
              </div>
            </Link>

            <Link
              to="/admin/audit?tab=wallet"
              className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border hover:border-brand-500/50 transition-all block group"
            >
              <div className="flex items-center justify-between text-xs text-slate-400 font-semibold mb-1.5">
                <span>24h Service Revenue</span>
                <TrendingUp className="w-4 h-4 text-brand-400" />
              </div>
              <div className="font-display font-extrabold text-2xl text-brand-400">
                ${liveStats.todayRevenue.toFixed(2)}
              </div>
              <div className="text-[11px] text-slate-400 mt-1 flex items-center justify-between">
                <span className="flex items-center gap-1">
                  <Wallet className="w-3 h-3 text-amber-400" />
                  <span>Total deposits: ${liveStats.totalDepositsUsd.toFixed(2)}</span>
                </span>
                <ArrowRight className="w-3 h-3 text-slate-500 group-hover:text-brand-400" />
              </div>
            </Link>

            <Link
              to="/admin/audit?tab=purchases"
              className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border hover:border-brand-500/50 transition-all block group"
            >
              <div className="flex items-center justify-between text-xs text-slate-400 font-semibold mb-1.5">
                <span>Virtual Numbers & OTPs</span>
                <Smartphone className="w-4 h-4 text-sky-400" />
              </div>
              <div className="font-display font-extrabold text-2xl text-white">
                {stats.totalNumbers || 0} <span className="text-xs font-bold text-slate-400">numbers</span>
              </div>
              <div className="text-[11px] text-slate-400 mt-1 flex items-center justify-between">
                <span>{liveStats.activeNumbers} active • {liveStats.completedOtps} OTPs • {liveStats.waitingOtps} waiting</span>
                <ArrowRight className="w-3 h-3 text-slate-500 group-hover:text-brand-400" />
              </div>
            </Link>

            <Link
              to="/admin/audit?tab=comms"
              className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border hover:border-brand-500/50 transition-all block group"
            >
              <div className="flex items-center justify-between text-xs text-slate-400 font-semibold mb-1.5">
                <span>Calls & Messaging</span>
                <PhoneCall className="w-4 h-4 text-orange-400" />
              </div>
              <div className="font-display font-extrabold text-2xl text-white">
                {liveCollections.callsCount + liveCollections.messagesCount}
              </div>
              <div className="text-[11px] text-slate-400 mt-1 flex items-center justify-between">
                <span>{liveCollections.callsCount} voice calls • {liveCollections.messagesCount} SMS logs</span>
                <ArrowRight className="w-3 h-3 text-slate-500 group-hover:text-brand-400" />
              </div>
            </Link>
          </div>

          {/* 7-Day Revenue Chart & Live Feed */}
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
            {/* 7-Day Live Revenue Bars */}
            <Link
              to="/admin/audit?tab=purchases"
              className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border hover:border-brand-500/50 transition-all flex flex-col justify-between group"
            >
              <div className="flex items-center justify-between mb-4">
                <div>
                  <span className="text-xs font-extrabold text-white block group-hover:text-brand-400 transition-colors">
                    7-Day Service Revenue
                  </span>
                  <span className="text-[11px] text-slate-400">eSIMs, Virtual Numbers & SMS Activations</span>
                </div>
                <span className="text-[11px] font-mono text-brand-400 font-bold">
                  eSIM ${Number(stats.esimRevenue || 0).toFixed(2)} • Num ${Number(stats.numbersRevenue || 0).toFixed(2)} • OTP ${Number(stats.smsRevenue || 0).toFixed(2)}
                </span>
              </div>

              <div className="grid grid-cols-7 gap-2 items-end h-36 pt-4">
                {liveStats.dayBuckets.map((b) => {
                  const pct = Math.max(8, Math.round((b.revenue / liveStats.maxDailyRev) * 100));
                  return (
                    <div key={b.key} className="flex flex-col items-center justify-end h-full gap-1.5">
                      <span className="text-[10px] font-mono text-slate-400 group-hover:text-brand-400">
                        ${b.revenue.toFixed(0)}
                      </span>
                      <div className="w-full max-w-[32px] flex-1 flex items-end">
                        <div
                          className="w-full rounded-t-lg bg-brand-500/80 group-hover:bg-brand-400 transition-all"
                          style={{ height: `${b.revenue > 0 ? pct : 6}%`, opacity: b.revenue > 0 ? 1 : 0.25 }}
                          title={`${b.key}: $${b.revenue.toFixed(2)} (${b.count} orders)`}
                        />
                      </div>
                      <span className="text-[10px] font-bold text-slate-400">{b.label}</span>
                    </div>
                  );
                })}
              </div>
            </Link>

            {/* Live Recent Signups & Purchases */}
            <div className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border">
              <div className="flex items-center justify-between mb-3">
                <span className="text-xs font-extrabold text-white">Live Signups & Purchases Feed</span>
                <Link to="/admin/audit" className="text-[11px] font-bold text-brand-400 hover:underline">
                  View All Events →
                </Link>
              </div>

              {liveStats.recentFeed.length === 0 ? (
                <div className="py-10 text-center text-xs text-slate-500">
                  Waiting for live customer events...
                </div>
              ) : (
                <div className="space-y-2">
                  {liveStats.recentFeed.map((item) => {
                    const targetTab = item.kind === 'Signup' ? 'signups' : 'purchases';
                    const qParam = item.email ? `&q=${encodeURIComponent(item.email)}` : '';
                    return (
                      <Link
                        key={item.id}
                        to={`/admin/audit?tab=${targetTab}${qParam}`}
                        className="px-3 py-2 rounded-xl bg-obsidian-card border border-obsidian-border/70 hover:border-brand-500/50 transition-colors flex items-center justify-between gap-3"
                      >
                        <div className="min-w-0">
                          <div className="flex items-center gap-2">
                            <span className={`px-1.5 py-0.5 rounded text-[9px] font-extrabold uppercase ${
                              item.kind === 'Signup'
                                ? 'bg-emerald-500/15 text-emerald-400'
                                : 'bg-brand-500/15 text-brand-400'
                            }`}>
                              {item.kind}
                            </span>
                            <span className="text-xs font-bold text-white truncate">{item.actor}</span>
                          </div>
                          <p className="text-[11px] text-slate-400 truncate mt-0.5">
                            {item.detail} {item.email ? `• ${item.email}` : ''}
                          </p>
                        </div>

                        <div className="text-right shrink-0">
                          {item.amount !== null && item.amount !== undefined && (
                            <span className="text-xs font-extrabold text-brand-400 block">
                              ${Number(item.amount).toFixed(2)}
                            </span>
                          )}
                          <span className="text-[10px] text-slate-500 flex items-center justify-end gap-1">
                            <Clock className="w-2.5 h-2.5" />
                            {item.ts ? new Date(item.ts).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }) : 'Live'}
                          </span>
                        </div>
                      </Link>
                    );
                  })}
                </div>
              )}
            </div>
          </div>
        </div>

        {/* Google Analytics 4 (Web + iOS + Android) */}
        <div className="p-6 rounded-3xl bg-obsidian-card border border-obsidian-border shadow-xl">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 mb-5">
            <div className="flex items-center gap-3">
              <div className="w-9 h-9 rounded-xl bg-brand-500/10 border border-brand-500/30 flex items-center justify-center text-brand-400">
                <BarChart3 className="w-5 h-5" />
              </div>
              <div>
                <h2 className="text-base font-extrabold text-white">Google Analytics 4 (Web &amp; Mobile Traffic)</h2>
                <p className="text-xs text-slate-400 mt-0.5">
                  Property {ga4Report?.propertyId || '571571755'} • Unified Web, iOS &amp; Android telemetry
                </p>
              </div>
            </div>

            <div className="flex items-center gap-2.5">
              {ga4Report?.status && (
                <div className="px-3 py-1.5 rounded-full bg-emerald-500/10 border border-emerald-500/30 text-emerald-400 text-xs font-extrabold flex items-center gap-1.5">
                  <span className="w-2 h-2 rounded-full bg-emerald-400 animate-pulse" />
                  <span>{ga4Report.realtimeActiveUsers ?? 0} active now</span>
                </div>
              )}
              <button
                type="button"
                onClick={() => fetchGa4Report(true)}
                disabled={ga4Loading}
                className="px-3 py-1.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-xs font-bold text-slate-200 hover:border-brand-500/50 transition-colors flex items-center gap-1.5 cursor-pointer disabled:opacity-60"
              >
                <RefreshCw className={`w-3.5 h-3.5 text-brand-400 ${ga4Loading ? 'animate-spin' : ''}`} />
                <span>{ga4Loading ? 'Syncing...' : 'Refresh GA4'}</span>
              </button>
            </div>
          </div>

          {!ga4Report && ga4Loading ? (
            <div className="py-8 text-center text-xs text-slate-400">Loading Google Analytics 4 metrics...</div>
          ) : ga4Report?.status ? (
            <div className="space-y-5">
              <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
                <div className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border">
                  <span className="text-[11px] font-semibold text-slate-400 block">Active Users (7d)</span>
                  <span className="font-display font-extrabold text-2xl text-white mt-1 block">
                    {(ga4Report.summary7d?.activeUsers ?? 0).toLocaleString()}
                  </span>
                  <span className="text-[11px] text-slate-400 mt-1 block">
                    {(ga4Report.summary7d?.sessions ?? 0).toLocaleString()} sessions
                  </span>
                </div>
                <div className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border">
                  <span className="text-[11px] font-semibold text-slate-400 block">Active Users (30d)</span>
                  <span className="font-display font-extrabold text-2xl text-white mt-1 block">
                    {(ga4Report.summary30d?.activeUsers ?? 0).toLocaleString()}
                  </span>
                  <span className="text-[11px] text-slate-400 mt-1 block">
                    {(ga4Report.summary30d?.sessions ?? 0).toLocaleString()} sessions
                  </span>
                </div>
                <div className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border">
                  <span className="text-[11px] font-semibold text-slate-400 block">Page &amp; Screen Views (30d)</span>
                  <span className="font-display font-extrabold text-2xl text-brand-400 mt-1 block">
                    {(ga4Report.summary30d?.screenPageViews ?? 0).toLocaleString()}
                  </span>
                  <span className="text-[11px] text-slate-400 mt-1 block">
                    {(ga4Report.summary30d?.eventCount ?? 0).toLocaleString()} total events
                  </span>
                </div>
                <div className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border">
                  <span className="text-[11px] font-semibold text-slate-400 block">Tracked Purchases (30d)</span>
                  <span className="font-display font-extrabold text-2xl text-emerald-400 mt-1 block">
                    {(ga4Report.summary30d?.conversions ?? 0).toLocaleString()}
                  </span>
                  <span className="text-[11px] text-slate-400 mt-1 block">eSIM, Numbers &amp; OTP orders</span>
                </div>
              </div>

              <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
                <div className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border">
                  <h3 className="text-xs font-extrabold text-white mb-3">Top Pages &amp; Screens (30d)</h3>
                  {(!ga4Report.topPages || ga4Report.topPages.length === 0) ? (
                    <p className="text-xs text-slate-500">No page views recorded yet.</p>
                  ) : (
                    <div className="space-y-2">
                      {ga4Report.topPages.map((row) => (
                        <div key={row.name} className="flex items-center justify-between gap-2 text-xs">
                          <span className="text-slate-200 font-mono truncate">{row.name}</span>
                          <span className="text-brand-400 font-bold shrink-0">{row.views.toLocaleString()} views</span>
                        </div>
                      ))}
                    </div>
                  )}
                </div>

                <div className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border">
                  <h3 className="text-xs font-extrabold text-white mb-3">Top Countries (30d)</h3>
                  {(!ga4Report.topCountries || ga4Report.topCountries.length === 0) ? (
                    <p className="text-xs text-slate-500">No country data recorded yet.</p>
                  ) : (
                    <div className="space-y-2">
                      {ga4Report.topCountries.map((row) => (
                        <div key={row.name} className="flex items-center justify-between gap-2 text-xs">
                          <span className="text-slate-200 truncate">{row.name}</span>
                          <span className="text-emerald-400 font-bold shrink-0">{row.users.toLocaleString()} users</span>
                        </div>
                      ))}
                    </div>
                  )}
                </div>

                <div className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border">
                  <h3 className="text-xs font-extrabold text-white mb-3">Platforms (30d)</h3>
                  {(!ga4Report.platforms || ga4Report.platforms.length === 0) ? (
                    <p className="text-xs text-slate-500">No platform data recorded yet.</p>
                  ) : (
                    <div className="space-y-2">
                      {ga4Report.platforms.map((row) => (
                        <div key={row.name} className="flex items-center justify-between gap-2 text-xs">
                          <span className="text-slate-200 uppercase font-bold truncate">{row.name}</span>
                          <span className="text-sky-400 font-bold shrink-0">
                            {row.users.toLocaleString()} users • {row.sessions.toLocaleString()} sess
                          </span>
                        </div>
                      ))}
                    </div>
                  )}
                </div>
              </div>
            </div>
          ) : (
            <div className="p-4 rounded-2xl bg-amber-500/10 border border-amber-500/30 text-xs text-amber-200 space-y-1.5">
              <div className="font-extrabold text-amber-300 flex items-center gap-2">
                <AlertTriangle className="w-4 h-4 shrink-0" />
                <span>
                  {ga4Report?.configured === false
                    ? 'Service Account JSON Key Needed'
                    : ga4Report?.permissionPending
                      ? 'GA4 Property Viewer Permission Pending'
                      : 'GA4 Report Notice'}
                </span>
              </div>
              <p className="text-slate-300 leading-relaxed">
                {ga4Report?.message || 'Unable to load GA4 Data API metrics right now.'}
              </p>
            </div>
          )}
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
            <Link
              to="/admin/support"
              className="py-10 text-center text-slate-400 text-xs bg-obsidian-surface/40 rounded-2xl border border-obsidian-border/50 hover:border-brand-500/40 transition-all block"
            >
              <MessageSquare className="w-7 h-7 text-slate-600 mx-auto mb-2" />
              <p className="font-bold text-slate-300">No active customer tickets</p>
              <p className="text-[11px] text-slate-500 mt-1">When users send a message in the mobile app or website, tickets will show up here instantly.</p>
            </Link>
          ) : (
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
              {recentChats.map((chat) => (
                <Link
                  key={chat.id}
                  to="/admin/support"
                  className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border hover:border-brand-500/40 transition-all flex flex-col justify-between block"
                >
                  <div>
                    <div className="flex items-center justify-between mb-2">
                      <span className="font-extrabold text-xs text-white">
                        {chat.userName || 'Customer ' + chat.id.substring(0, 6)}
                      </span>
                      <span
                        className={`text-[9px] px-2 py-0.5 rounded-full font-extrabold uppercase ${chat.status === 'resolved'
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
                    <span className="px-3 py-1 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-[11px] flex items-center gap-1">
                      <span>Reply</span>
                      <ArrowRight className="w-3 h-3" />
                    </span>
                  </div>
                </Link>
              ))}
            </div>
          )}
        </div>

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
                      className={`py-2 px-3 rounded-xl text-xs font-bold border transition-all flex items-center justify-center gap-1.5 ${payoutMethod === 'bank'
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
                      className={`py-2 px-3 rounded-xl text-xs font-bold border transition-all flex items-center justify-center gap-1.5 ${payoutMethod === 'momo'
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
                      className={`py-2 px-3 rounded-xl text-xs font-bold border transition-all flex items-center justify-center gap-1.5 ${payoutMethod === 'crypto'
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
