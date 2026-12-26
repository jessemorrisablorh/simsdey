import React, { useState, useEffect } from 'react';
import {
  X,
  User,
  ShieldCheck,
  ShieldAlert,
  Wallet,
  DollarSign,
  TrendingUp,
  ArrowDownLeft,
  ArrowUpRight,
  Smartphone,
  Globe,
  PhoneCall,
  MessageSquare,
  History,
  Copy,
  Check,
  Ban,
  CheckCircle2,
  Calendar,
  Layers,
  Plus,
  Minus,
  AlertTriangle,
  RefreshCw,
  Clock,
  Sparkles
} from 'lucide-react';
import { 
  doc, 
  onSnapshot, 
  collection, 
  query, 
  where, 
  getDocs, 
  updateDoc, 
  setDoc, 
  getDoc,
  serverTimestamp,
  addDoc
} from 'firebase/firestore';
import { db } from '../firebase';
import { convertUsdToGhs, formatGhs } from '../services/paystackService';

export default function AdminUserDetailsModal({ user, onClose, onUserUpdated }) {
  const [activeTab, setActiveTab] = useState('overview'); // 'overview', 'services', 'audit'
  const [servicesSubTab, setServicesSubTab] = useState('all'); // 'all', 'esim', 'numbers', 'sms', 'calls'
  const [auditFilter, setAuditFilter] = useState('all'); // 'all', 'financial', 'services', 'calls'

  // User live state
  const [wallet, setWallet] = useState({ balance: 0.0, isFrozen: false });
  const [transactions, setTransactions] = useState([]);
  const [esims, setEsims] = useState([]);
  const [numbers, setNumbers] = useState([]);
  const [activations, setActivations] = useState([]);
  const [calls, setCalls] = useState([]);

  // Adjust balance modal state
  const [showAdjustModal, setShowAdjustModal] = useState(false);
  const [adjustmentAmount, setAdjustmentAmount] = useState('');
  const [adjustmentType, setAdjustmentType] = useState('credit');
  const [adjustmentReason, setAdjustmentReason] = useState('Admin manual audit adjustment');
  const [isAdjusting, setIsAdjusting] = useState(false);
  const [adjustSuccessMsg, setAdjustSuccessMsg] = useState('');

  // Status toggle state
  const [isTogglingStatus, setIsTogglingStatus] = useState(false);
  const [copiedId, setCopiedId] = useState(false);

  const userId = user?.id;

  // Real-time Firestore Listeners
  useEffect(() => {
    if (!userId) return;

    // 1. Live Wallet
    const unsubWallet = onSnapshot(doc(db, 'wallets', userId), (snap) => {
      if (snap.exists()) {
        setWallet(snap.data());
      } else {
        setWallet({ balance: 0.0, isFrozen: false });
      }
    }, () => {});

    // 2. Transactions
    const qTx = query(collection(db, 'transactions'), where('userId', '==', userId));
    const unsubTx = onSnapshot(qTx, (snap) => {
      const list = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      list.sort((a, b) => {
        const timeA = a.createdAt?.seconds ? a.createdAt.seconds * 1000 : new Date(a.createdAt || 0).getTime();
        const timeB = b.createdAt?.seconds ? b.createdAt.seconds * 1000 : new Date(b.createdAt || 0).getTime();
        return timeB - timeA;
      });
      setTransactions(list);
    }, () => {});

    // 3. eSIM Orders
    const qEsim = query(collection(db, 'esim_orders'), where('userId', '==', userId));
    const unsubEsim = onSnapshot(qEsim, (snap) => {
      setEsims(snap.docs.map((d) => ({ id: d.id, ...d.data() })));
    }, () => {});

    // 4. Rented Numbers (Firestore collection: phone_numbers)
    const qNumbers = query(collection(db, 'phone_numbers'), where('userId', '==', userId));
    const unsubNumbers = onSnapshot(qNumbers, (snap) => {
      setNumbers(snap.docs.map((d) => ({ id: d.id, ...d.data() })));
    }, () => {});

    // 5. SMS Activations
    const qSms = query(collection(db, 'sms_activations'), where('userId', '==', userId));
    const unsubSms = onSnapshot(qSms, (snap) => {
      setActivations(snap.docs.map((d) => ({ id: d.id, ...d.data() })));
    }, () => {});

    // 6. Call Records (Firestore collection: calls)
    const qCalls = query(collection(db, 'calls'), where('userId', '==', userId));
    const unsubCalls = onSnapshot(qCalls, (snap) => {
      setCalls(snap.docs.map((d) => ({ id: d.id, ...d.data() })));
    }, () => {});

    return () => {
      unsubWallet();
      unsubTx();
      unsubEsim();
      unsubNumbers();
      unsubSms();
      unsubCalls();
    };
  }, [userId]);

  if (!user) return null;

  // Copy User ID
  const handleCopyId = () => {
    navigator.clipboard.writeText(user.id);
    setCopiedId(true);
    setTimeout(() => setCopiedId(false), 2000);
  };

  // Adjust Wallet Balance
  const handleConfirmAdjustment = async (e) => {
    e.preventDefault();
    const amt = parseFloat(adjustmentAmount);
    if (!amt || amt <= 0) return alert('Please enter a valid adjustment amount.');

    setIsAdjusting(true);
    setAdjustSuccessMsg('');

    try {
      const walletRef = doc(db, 'wallets', user.id);
      const snap = await getDoc(walletRef);
      const currentBal = snap.exists() ? Number(snap.data().balance || 0) : 0;
      const newBal = adjustmentType === 'credit' ? currentBal + amt : Math.max(0, currentBal - amt);

      await setDoc(walletRef, {
        userId: user.id,
        balance: Number(newBal.toFixed(2)),
        lastUpdatedAt: serverTimestamp(),
      }, { merge: true });

      // Record audit transaction
      await addDoc(collection(db, 'transactions'), {
        userId: user.id,
        type: adjustmentType === 'credit' ? 'deposit' : 'withdrawal',
        amount: amt,
        description: `Admin Manual Adjustment: ${adjustmentReason} (${adjustmentType === 'credit' ? '+' : '-'}$${amt})`,
        status: 'completed',
        createdAt: serverTimestamp(),
        reference: `admin_adj_${Date.now()}`,
      });

      setAdjustSuccessMsg(`Successfully ${adjustmentType === 'credit' ? 'credited' : 'debited'} $${amt.toFixed(2)}. New balance: $${newBal.toFixed(2)}`);
      setTimeout(() => {
        setShowAdjustModal(false);
        setAdjustmentAmount('');
        setAdjustSuccessMsg('');
      }, 1500);
    } catch (err) {
      alert('Failed to adjust balance: ' + err.message);
    } finally {
      setIsAdjusting(false);
    }
  };

  // Toggle Account Status (Suspend / Unsuspend)
  const handleToggleStatus = async () => {
    const isSuspended = user.status === 'suspended';
    const newStatus = isSuspended ? 'active' : 'suspended';
    const confirmMsg = isSuspended
      ? `Restore active access for ${user.fullName || user.email}?`
      : `Are you sure you want to suspend ${user.fullName || user.email}? User will be blocked from accessing telecom services.`;

    if (!window.confirm(confirmMsg)) return;

    setIsTogglingStatus(true);
    try {
      await updateDoc(doc(db, 'users', user.id), {
        status: newStatus,
        updatedAt: serverTimestamp(),
      });
      if (onUserUpdated) onUserUpdated({ ...user, status: newStatus });
    } catch (err) {
      alert('Failed to update status: ' + err.message);
    } finally {
      setIsTogglingStatus(false);
    }
  };

  // Financial Metrics
  let totalDeposited = 0;
  let totalSpent = 0;
  transactions.forEach((tx) => {
    const amt = Number(tx.amount || 0);
    if (tx.type === 'deposit') {
      totalDeposited += amt;
    } else if (['purchase', 'esimPurchase', 'numberRental', 'smsCharge', 'callCharge', 'withdrawal'].includes(tx.type)) {
      totalSpent += amt;
    }
  });

  const activeEsimCount = esims.filter((e) => e.status === 'active' || e.status === 'IN_USE').length;
  const activeNumberCount = numbers.filter((n) => n.status === 'active' || n.isActive).length;
  const activeSmsCount = activations.filter((a) => a.status === 'waiting_code' || a.status === 'waitingForSms').length;

  // Combined Audit Items
  const auditEntries = [];

  transactions.forEach((tx) => {
    auditEntries.push({
      id: tx.id || `tx-${Math.random()}`,
      title: tx.type === 'deposit' ? 'Wallet Deposit' : 'Service Payment',
      category: 'financial',
      description: tx.description || 'Wallet transaction',
      timestamp: tx.createdAt?.seconds ? tx.createdAt.seconds * 1000 : new Date(tx.createdAt || Date.now()).getTime(),
      amount: tx.type === 'deposit' ? `+$${Number(tx.amount || 0).toFixed(2)}` : `-$${Number(tx.amount || 0).toFixed(2)}`,
      status: tx.status || 'completed',
      isCredit: tx.type === 'deposit',
      icon: tx.type === 'deposit' ? ArrowDownLeft : ArrowUpRight,
    });
  });

  esims.forEach((e) => {
    auditEntries.push({
      id: e.id || `esim-${Math.random()}`,
      title: `eSIM Package (${e.planName || 'Data Plan'})`,
      category: 'services',
      description: `ICCID: ${e.iccid || 'Auto-Provisioned'} • ${e.countryCode || 'Global'}`,
      timestamp: e.createdAt?.seconds ? e.createdAt.seconds * 1000 : new Date(e.createdAt || Date.now()).getTime(),
      amount: e.purchasePrice ? `-$${Number(e.purchasePrice).toFixed(2)}` : null,
      status: e.status || 'active',
      isCredit: false,
      icon: Globe,
    });
  });

  numbers.forEach((n) => {
    auditEntries.push({
      id: n.id || `num-${Math.random()}`,
      title: `Virtual Number (${n.phoneNumber})`,
      category: 'services',
      description: `${n.countryName || n.countryCode || 'US'} • SMS & Voice Armed`,
      timestamp: n.createdAt?.seconds ? n.createdAt.seconds * 1000 : new Date(n.createdAt || Date.now()).getTime(),
      amount: n.monthlyPrice ? `-$${Number(n.monthlyPrice).toFixed(2)}` : null,
      status: n.status || 'active',
      isCredit: false,
      icon: Smartphone,
    });
  });

  activations.forEach((a) => {
    auditEntries.push({
      id: a.id || `act-${Math.random()}`,
      title: `SMS OTP (${a.serviceName || 'Service'})`,
      category: 'services',
      description: `Target: ${a.phoneNumber || 'Number'} ${a.smsCode ? `• OTP: ${a.smsCode}` : '• Awaiting SMS'}`,
      timestamp: a.createdAt?.seconds ? a.createdAt.seconds * 1000 : new Date(a.createdAt || Date.now()).getTime(),
      amount: a.priceUsd ? `-$${Number(a.priceUsd).toFixed(2)}` : null,
      status: a.status || 'completed',
      isCredit: false,
      icon: MessageSquare,
    });
  });

  calls.forEach((c) => {
    auditEntries.push({
      id: c.id || `call-${Math.random()}`,
      title: `VoIP Voice Call (${c.isOutgoing ? 'Outbound' : 'Inbound'})`,
      category: 'calls',
      description: `${c.toNumber || c.fromNumber || 'Destination'} • Duration: ${c.durationSeconds || 0}s`,
      timestamp: c.startedAt?.seconds ? c.startedAt.seconds * 1000 : new Date(c.startedAt || Date.now()).getTime(),
      amount: c.totalCost ? `-$${Number(c.totalCost).toFixed(2)}` : null,
      status: c.status || 'completed',
      isCredit: false,
      icon: PhoneCall,
    });
  });

  auditEntries.sort((a, b) => b.timestamp - a.timestamp);

  const filteredAudit = auditEntries.filter((item) => {
    if (auditFilter === 'all') return true;
    return item.category === auditFilter;
  });

  const isSuspended = user.status === 'suspended';
  const isKycVerified = user.verificationStatus === 'verified' || user.isVerified;

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-3 sm:p-6 bg-black/80 backdrop-blur-md animate-fade-in overflow-y-auto">
      <div className="bg-obsidian-card border border-obsidian-border rounded-3xl max-w-4xl w-full p-6 sm:p-8 shadow-2xl relative max-h-[92vh] flex flex-col my-auto overflow-hidden">
        
        {/* Top Close Button */}
        <button
          onClick={onClose}
          className="absolute top-5 right-5 p-2 rounded-xl text-slate-400 hover:text-white hover:bg-obsidian-surface transition-colors"
          title="Close details"
        >
          <X className="w-5 h-5" />
        </button>

        {/* 1. Header Profile Banner */}
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 pb-6 border-b border-obsidian-border/80 shrink-0">
          <div className="flex items-center gap-4">
            <div className="w-14 h-14 rounded-2xl bg-brand-500/10 border border-brand-500/30 flex items-center justify-center text-brand-400 font-extrabold text-xl shrink-0 shadow-inner">
              {(user.fullName || user.email || 'U').substring(0, 2).toUpperCase()}
            </div>
            <div>
              <div className="flex items-center gap-2 flex-wrap">
                <h2 className="text-lg sm:text-xl font-extrabold text-white">
                  {user.fullName || 'Anonymous Customer'}
                </h2>
                <span className={`px-2.5 py-0.5 rounded-full text-[10px] font-extrabold uppercase border ${
                  isSuspended
                    ? 'bg-red-500/10 text-red-400 border-red-500/30'
                    : 'bg-emerald-500/10 text-emerald-400 border-emerald-500/30'
                }`}>
                  {isSuspended ? 'Suspended' : 'Active Account'}
                </span>
                <span className={`px-2.5 py-0.5 rounded-full text-[10px] font-extrabold uppercase border ${
                  isKycVerified
                    ? 'bg-blue-500/10 text-blue-400 border-blue-500/30'
                    : 'bg-amber-500/10 text-amber-400 border-amber-500/30'
                }`}>
                  {isKycVerified ? 'KYC Verified' : 'KYC Pending'}
                </span>
                {user.role === 'admin' && (
                  <span className="px-2.5 py-0.5 rounded-full text-[10px] font-extrabold uppercase bg-brand-500/20 text-brand-400 border border-brand-500/40">
                    Administrator
                  </span>
                )}
              </div>

              <div className="flex items-center gap-3 mt-1 text-xs text-slate-400 flex-wrap">
                <span className="font-mono text-slate-300">{user.email}</span>
                {user.phoneNumber && (
                  <>
                    <span>•</span>
                    <span className="font-mono">{user.phoneNumber}</span>
                  </>
                )}
                <span>•</span>
                <span>Country: <strong className="text-slate-200">{user.country || 'GH'}</strong></span>
              </div>

              {/* User ID with Copy */}
              <div className="mt-1.5 flex items-center gap-2 text-[11px] text-slate-500 font-mono">
                <span>UID: {user.id}</span>
                <button
                  onClick={handleCopyId}
                  className="hover:text-brand-400 transition-colors flex items-center gap-1"
                  title="Copy User ID"
                >
                  {copiedId ? <Check className="w-3 h-3 text-brand-400" /> : <Copy className="w-3 h-3" />}
                  <span>{copiedId ? 'Copied' : 'Copy'}</span>
                </button>
              </div>
            </div>
          </div>

          {/* Quick Header Actions */}
          <div className="flex items-center gap-2 self-start sm:self-center">
            <button
              onClick={() => setShowAdjustModal(true)}
              className="px-3.5 py-2 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all flex items-center gap-1.5 shadow-md shadow-brand-500/20 active:scale-95"
            >
              <DollarSign className="w-3.5 h-3.5" />
              <span>Adjust Balance</span>
            </button>

            <button
              disabled={isTogglingStatus}
              onClick={handleToggleStatus}
              className={`px-3 py-2 rounded-xl text-xs font-bold border transition-all flex items-center gap-1.5 active:scale-95 disabled:opacity-50 ${
                isSuspended
                  ? 'bg-emerald-500/10 text-emerald-400 border-emerald-500/30 hover:bg-emerald-500/20'
                  : 'bg-red-500/10 text-red-400 border-red-500/30 hover:bg-red-500/20'
              }`}
            >
              {isSuspended ? <CheckCircle2 className="w-3.5 h-3.5" /> : <Ban className="w-3.5 h-3.5" />}
              <span>{isSuspended ? 'Restore Access' : 'Suspend'}</span>
            </button>
          </div>
        </div>

        {/* 2. Navigation Tab Bar */}
        <div className="flex items-center gap-2 my-4 border-b border-obsidian-border shrink-0">
          <button
            onClick={() => setActiveTab('overview')}
            className={`px-4 py-2.5 text-xs font-extrabold border-b-2 flex items-center gap-2 transition-all ${
              activeTab === 'overview'
                ? 'border-brand-500 text-brand-400'
                : 'border-transparent text-slate-400 hover:text-slate-200'
            }`}
          >
            <Layers className="w-4 h-4" />
            <span>Overview & Wallet</span>
          </button>

          <button
            onClick={() => setActiveTab('services')}
            className={`px-4 py-2.5 text-xs font-extrabold border-b-2 flex items-center gap-2 transition-all ${
              activeTab === 'services'
                ? 'border-brand-500 text-brand-400'
                : 'border-transparent text-slate-400 hover:text-slate-200'
            }`}
          >
            <Smartphone className="w-4 h-4" />
            <span>Active Services ({activeEsimCount + activeNumberCount + activeSmsCount})</span>
          </button>

          <button
            onClick={() => setActiveTab('audit')}
            className={`px-4 py-2.5 text-xs font-extrabold border-b-2 flex items-center gap-2 transition-all ${
              activeTab === 'audit'
                ? 'border-brand-500 text-brand-400'
                : 'border-transparent text-slate-400 hover:text-slate-200'
            }`}
          >
            <History className="w-4 h-4" />
            <span>Full Audit Log ({auditEntries.length})</span>
          </button>
        </div>

        {/* 3. Tab Body Content */}
        <div className="overflow-y-auto flex-1 pr-1 space-y-5">
          
          {/* TAB 1: OVERVIEW */}
          {activeTab === 'overview' && (
            <div className="space-y-5">
              {/* Wallet & Balance Hero */}
              <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
                <div className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border flex flex-col justify-between">
                  <div className="flex items-center justify-between text-xs text-slate-400 font-semibold mb-2">
                    <span>Live Wallet Balance</span>
                    <Wallet className="w-4 h-4 text-brand-400" />
                  </div>
                  <div>
                    <span className="font-display font-extrabold text-2xl text-white">
                      ${Number(wallet.balance || 0).toFixed(2)}
                    </span>
                    <span className="text-[11px] text-slate-400 block mt-0.5 font-mono">
                      ≈ {formatGhs(convertUsdToGhs(Number(wallet.balance || 0)))}
                    </span>
                  </div>
                  <div className="mt-3 pt-2 border-t border-obsidian-border/60 flex items-center justify-between text-[11px]">
                    <span className="text-slate-500">Status:</span>
                    <span className={wallet.isFrozen ? 'text-red-400 font-bold' : 'text-emerald-400 font-bold'}>
                      {wallet.isFrozen ? 'Locked / Frozen' : 'Active Funds'}
                    </span>
                  </div>
                </div>

                <div className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border flex flex-col justify-between">
                  <div className="flex items-center justify-between text-xs text-slate-400 font-semibold mb-2">
                    <span>Total Deposited</span>
                    <ArrowDownLeft className="w-4 h-4 text-emerald-400" />
                  </div>
                  <div>
                    <span className="font-display font-extrabold text-2xl text-emerald-400">
                      ${totalDeposited.toFixed(2)}
                    </span>
                    <span className="text-[11px] text-slate-400 block mt-0.5">
                      Paystack MoMo & Cards
                    </span>
                  </div>
                  <div className="mt-3 pt-2 border-t border-obsidian-border/60 text-[11px] text-slate-400">
                    {transactions.filter((t) => t.type === 'deposit').length} lifetime top-ups
                  </div>
                </div>

                <div className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border flex flex-col justify-between">
                  <div className="flex items-center justify-between text-xs text-slate-400 font-semibold mb-2">
                    <span>Total Service Spend</span>
                    <TrendingUp className="w-4 h-4 text-brand-400" />
                  </div>
                  <div>
                    <span className="font-display font-extrabold text-2xl text-white">
                      ${totalSpent.toFixed(2)}
                    </span>
                    <span className="text-[11px] text-slate-400 block mt-0.5">
                      eSIMs, numbers & OTPs
                    </span>
                  </div>
                  <div className="mt-3 pt-2 border-t border-obsidian-border/60 text-[11px] text-slate-400">
                    {esims.length + numbers.length + activations.length} total orders
                  </div>
                </div>
              </div>

              {/* Active Services Snapshot Badges */}
              <div className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border">
                <div className="flex items-center justify-between mb-3">
                  <span className="text-xs font-bold text-slate-300 uppercase tracking-wider">
                    Active Subscriptions Snapshot
                  </span>
                  <button
                    onClick={() => setActiveTab('services')}
                    className="text-xs font-bold text-brand-400 hover:underline"
                  >
                    View Details & LPA Codes →
                  </button>
                </div>
                <div className="grid grid-cols-3 gap-3 text-center">
                  <div className="p-3 rounded-xl bg-obsidian-card border border-obsidian-border">
                    <Globe className="w-5 h-5 text-brand-400 mx-auto mb-1" />
                    <span className="text-base font-extrabold text-white block">{activeEsimCount}</span>
                    <span className="text-[10px] text-slate-400 uppercase font-bold">Active eSIMs</span>
                  </div>
                  <div className="p-3 rounded-xl bg-obsidian-card border border-obsidian-border">
                    <Smartphone className="w-5 h-5 text-emerald-400 mx-auto mb-1" />
                    <span className="text-base font-extrabold text-white block">{activeNumberCount}</span>
                    <span className="text-[10px] text-slate-400 uppercase font-bold">Rented Numbers</span>
                  </div>
                  <div className="p-3 rounded-xl bg-obsidian-card border border-obsidian-border">
                    <MessageSquare className="w-5 h-5 text-amber-400 mx-auto mb-1" />
                    <span className="text-base font-extrabold text-white block">{activeSmsCount}</span>
                    <span className="text-[10px] text-slate-400 uppercase font-bold">Pending OTPs</span>
                  </div>
                </div>
              </div>

              {/* Security & KYC Metadata */}
              <div className="p-4 rounded-2xl bg-obsidian-surface border border-obsidian-border space-y-3 text-xs">
                <span className="text-xs font-bold text-slate-300 uppercase tracking-wider block mb-2">
                  Compliance & Security Profile
                </span>
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 text-slate-300">
                  <div className="flex items-center justify-between p-2.5 rounded-xl bg-obsidian-card border border-obsidian-border">
                    <span className="text-slate-400">Account Role:</span>
                    <span className="font-bold uppercase text-brand-400">{user.role || 'customer'}</span>
                  </div>
                  <div className="flex items-center justify-between p-2.5 rounded-xl bg-obsidian-card border border-obsidian-border">
                    <span className="text-slate-400">Identity Verification:</span>
                    <span className="font-bold text-emerald-400">
                      {isKycVerified ? 'Verified Government ID' : 'Unverified (Tier 1)'}
                    </span>
                  </div>
                  <div className="flex items-center justify-between p-2.5 rounded-xl bg-obsidian-card border border-obsidian-border">
                    <span className="text-slate-400">Country of Residence:</span>
                    <span className="font-bold text-white">{user.country || 'Ghana (GH)'}</span>
                  </div>
                  <div className="flex items-center justify-between p-2.5 rounded-xl bg-obsidian-card border border-obsidian-border">
                    <span className="text-slate-400">Affiliate Referral Code:</span>
                    <span className="font-mono font-bold text-brand-400">{user.referralCode || 'None'}</span>
                  </div>
                </div>
              </div>
            </div>
          )}

          {/* TAB 2: SERVICES */}
          {activeTab === 'services' && (
            <div className="space-y-4">
              {/* Sub tabs */}
              <div className="flex gap-2 pb-2 overflow-x-auto">
                {['all', 'esim', 'numbers', 'sms', 'calls'].map((tab) => (
                  <button
                    key={tab}
                    onClick={() => setServicesSubTab(tab)}
                    className={`px-3 py-1.5 rounded-xl text-xs font-extrabold uppercase transition-all ${
                      servicesSubTab === tab
                        ? 'bg-brand-500 text-obsidian-bg'
                        : 'bg-obsidian-surface text-slate-400 hover:text-white border border-obsidian-border'
                    }`}
                  >
                    {tab === 'all' ? 'All Services' : tab}
                  </button>
                ))}
              </div>

              {/* eSIMs List */}
              {(servicesSubTab === 'all' || servicesSubTab === 'esim') && (
                <div className="space-y-2">
                  <span className="text-xs font-bold text-slate-400 uppercase tracking-wider block">
                    eSIM Data Profiles ({esims.length})
                  </span>
                  {esims.length === 0 ? (
                    <div className="p-4 rounded-xl bg-obsidian-surface border border-obsidian-border text-center text-xs text-slate-400">
                      No eSIM packages purchased yet.
                    </div>
                  ) : (
                    esims.map((e) => (
                      <div key={e.id} className="p-3.5 rounded-xl bg-obsidian-surface border border-obsidian-border flex items-center justify-between gap-3">
                        <div className="flex items-center gap-3">
                          <div className="p-2 rounded-lg bg-brand-500/10 text-brand-400 border border-brand-500/30">
                            <Globe className="w-4 h-4" />
                          </div>
                          <div>
                            <span className="font-bold text-white text-xs block">{e.planName || 'Global eSIM Package'}</span>
                            <span className="text-[10px] text-slate-400 font-mono">
                              ICCID: {e.iccid || 'In Provisioning'} • {e.countryCode || 'Global'}
                            </span>
                          </div>
                        </div>
                        <div className="text-right">
                          <span className={`px-2 py-0.5 rounded text-[10px] font-extrabold uppercase ${
                            e.status === 'active' || e.status === 'IN_USE'
                              ? 'bg-emerald-500/20 text-emerald-400'
                              : 'bg-slate-800 text-slate-400'
                          }`}>
                            {e.status || 'Active'}
                          </span>
                          <span className="text-[10px] text-slate-400 block mt-1 font-mono">
                            ${Number(e.purchasePrice || 0).toFixed(2)}
                          </span>
                        </div>
                      </div>
                    ))
                  )}
                </div>
              )}

              {/* Numbers List */}
              {(servicesSubTab === 'all' || servicesSubTab === 'numbers') && (
                <div className="space-y-2 pt-2">
                  <span className="text-xs font-bold text-slate-400 uppercase tracking-wider block">
                    Virtual Phone Numbers ({numbers.length})
                  </span>
                  {numbers.length === 0 ? (
                    <div className="p-4 rounded-xl bg-obsidian-surface border border-obsidian-border text-center text-xs text-slate-400">
                      No rented phone numbers on file.
                    </div>
                  ) : (
                    numbers.map((n) => (
                      <div key={n.id} className="p-3.5 rounded-xl bg-obsidian-surface border border-obsidian-border flex items-center justify-between gap-3">
                        <div className="flex items-center gap-3">
                          <div className="p-2 rounded-lg bg-emerald-500/10 text-emerald-400 border border-emerald-500/30">
                            <Smartphone className="w-4 h-4" />
                          </div>
                          <div>
                            <span className="font-mono font-bold text-white text-xs block">{n.phoneNumber}</span>
                            <span className="text-[10px] text-slate-400">
                              {n.countryName || n.countryCode || 'US'} • SMS & Voice Armed
                            </span>
                          </div>
                        </div>
                        <div className="text-right">
                          <span className="px-2 py-0.5 rounded text-[10px] font-extrabold uppercase bg-emerald-500/20 text-emerald-400">
                            {n.status || 'Active'}
                          </span>
                          <span className="text-[10px] text-slate-400 block mt-1 font-mono">
                            ${Number(n.monthlyPrice || 4.99).toFixed(2)}/mo
                          </span>
                        </div>
                      </div>
                    ))
                  )}
                </div>
              )}

              {/* SMS Activations List */}
              {(servicesSubTab === 'all' || servicesSubTab === 'sms') && (
                <div className="space-y-2 pt-2">
                  <span className="text-xs font-bold text-slate-400 uppercase tracking-wider block">
                    SMS OTP Verifications ({activations.length})
                  </span>
                  {activations.length === 0 ? (
                    <div className="p-4 rounded-xl bg-obsidian-surface border border-obsidian-border text-center text-xs text-slate-400">
                      No SMS verification orders.
                    </div>
                  ) : (
                    activations.map((a) => (
                      <div key={a.id} className="p-3.5 rounded-xl bg-obsidian-surface border border-obsidian-border flex items-center justify-between gap-3">
                        <div className="flex items-center gap-3">
                          <div className="p-2 rounded-lg bg-amber-500/10 text-amber-400 border border-amber-500/30">
                            <MessageSquare className="w-4 h-4" />
                          </div>
                          <div>
                            <span className="font-bold text-white text-xs block">{a.serviceName} ({a.phoneNumber})</span>
                            {a.smsCode ? (
                              <span className="text-xs font-extrabold text-brand-400 font-mono mt-0.5 block">
                                Received Code: {a.smsCode}
                              </span>
                            ) : (
                              <span className="text-[10px] text-amber-400 mt-0.5 block">
                                Waiting for incoming SMS OTP...
                              </span>
                            )}
                          </div>
                        </div>
                        <div className="text-right">
                          <span className="px-2 py-0.5 rounded text-[10px] font-extrabold uppercase bg-brand-500/20 text-brand-400">
                            {a.status || 'Completed'}
                          </span>
                          <span className="text-[10px] text-slate-400 block mt-1 font-mono">
                            ${Number(a.priceUsd || 0).toFixed(2)}
                          </span>
                        </div>
                      </div>
                    ))
                  )}
                </div>
              )}
            </div>
          )}

          {/* TAB 3: FULL AUDIT LOG */}
          {activeTab === 'audit' && (
            <div className="space-y-4">
              {/* Filter Pills */}
              <div className="flex items-center gap-2 pb-2 border-b border-obsidian-border overflow-x-auto">
                <span className="text-[11px] font-bold text-slate-400 uppercase mr-1">Filter Audit:</span>
                {['all', 'financial', 'services', 'calls'].map((f) => (
                  <button
                    key={f}
                    onClick={() => setAuditFilter(f)}
                    className={`px-3 py-1 rounded-xl text-xs font-extrabold uppercase transition-all ${
                      auditFilter === f
                        ? 'bg-brand-500 text-obsidian-bg'
                        : 'bg-obsidian-surface text-slate-400 hover:text-white border border-obsidian-border'
                    }`}
                  >
                    {f}
                  </button>
                ))}
              </div>

              {/* Audit Timeline */}
              {filteredAudit.length === 0 ? (
                <div className="p-8 text-center text-slate-400 text-xs bg-obsidian-surface rounded-2xl border border-obsidian-border">
                  No activity matching selected filter.
                </div>
              ) : (
                <div className="space-y-2">
                  {filteredAudit.map((item) => {
                    const IconComp = item.icon || Clock;
                    const dateStr = new Date(item.timestamp).toLocaleString();

                    return (
                      <div
                        key={item.id}
                        className="p-3.5 rounded-xl bg-obsidian-surface border border-obsidian-border flex items-center justify-between gap-3 hover:border-slate-700 transition-colors"
                      >
                        <div className="flex items-center gap-3">
                          <div className={`p-2 rounded-xl border shrink-0 ${
                            item.isCredit
                              ? 'bg-emerald-500/10 text-emerald-400 border-emerald-500/30'
                              : 'bg-slate-800 text-slate-300 border-slate-700'
                          }`}>
                            <IconComp className="w-4 h-4" />
                          </div>
                          <div>
                            <div className="flex items-center gap-2">
                              <span className="font-bold text-white text-xs">{item.title}</span>
                              <span className="px-2 py-0.5 rounded text-[9px] font-extrabold uppercase bg-obsidian-card text-slate-400 border border-obsidian-border">
                                {item.category}
                              </span>
                            </div>
                            <span className="text-[11px] text-slate-400 block mt-0.5 truncate max-w-md">
                              {item.description}
                            </span>
                            <span className="text-[10px] text-slate-500 block mt-0.5 font-mono">
                              {dateStr}
                            </span>
                          </div>
                        </div>

                        {item.amount && (
                          <div className="text-right shrink-0">
                            <span className={`font-mono font-bold text-xs ${
                              item.isCredit ? 'text-emerald-400' : 'text-slate-200'
                            }`}>
                              {item.amount}
                            </span>
                            <span className="text-[9px] uppercase font-bold text-slate-400 block mt-0.5">
                              {item.status}
                            </span>
                          </div>
                        )}
                      </div>
                    );
                  })}
                </div>
              )}
            </div>
          )}

        </div>

        {/* Adjust Balance Nested Modal */}
        {showAdjustModal && (
          <div className="fixed inset-0 z-60 flex items-center justify-center p-4 bg-black/85 backdrop-blur-sm animate-fade-in">
            <div className="bg-obsidian-card border border-obsidian-border rounded-3xl max-w-sm w-full p-6 relative shadow-2xl">
              <button
                onClick={() => setShowAdjustModal(false)}
                className="absolute top-4 right-4 p-2 text-slate-400 hover:text-white"
              >
                <X className="w-5 h-5" />
              </button>

              <h3 className="font-display font-bold text-lg text-white mb-1">
                Adjust Customer Balance
              </h3>
              <p className="text-xs text-slate-400 mb-4 truncate">
                {user.fullName} ({user.email})
              </p>

              {adjustSuccessMsg && (
                <div className="mb-4 p-3 rounded-xl bg-emerald-500/10 border border-emerald-500/30 text-emerald-400 text-xs font-semibold flex items-center gap-2">
                  <CheckCircle2 className="w-4 h-4 shrink-0 text-emerald-400" />
                  <span>{adjustSuccessMsg}</span>
                </div>
              )}

              <form onSubmit={handleConfirmAdjustment} className="space-y-4">
                <div className="flex gap-2">
                  <button
                    type="button"
                    onClick={() => setAdjustmentType('credit')}
                    className={`flex-1 py-2.5 rounded-xl text-xs font-extrabold border flex items-center justify-center gap-1.5 transition-all ${
                      adjustmentType === 'credit'
                        ? 'bg-emerald-500 text-obsidian-bg border-emerald-500 shadow-md shadow-emerald-500/20'
                        : 'bg-obsidian-surface text-slate-300 border-obsidian-border'
                    }`}
                  >
                    <Plus className="w-3.5 h-3.5" /> Credit (+)
                  </button>
                  <button
                    type="button"
                    onClick={() => setAdjustmentType('debit')}
                    className={`flex-1 py-2.5 rounded-xl text-xs font-extrabold border flex items-center justify-center gap-1.5 transition-all ${
                      adjustmentType === 'debit'
                        ? 'bg-red-500 text-white border-red-500 shadow-md shadow-red-500/20'
                        : 'bg-obsidian-surface text-slate-300 border-obsidian-border'
                    }`}
                  >
                    <Minus className="w-3.5 h-3.5" /> Debit (-)
                  </button>
                </div>

                <div>
                  <label className="block text-xs font-bold text-slate-300 mb-1">
                    Amount ($ USD)
                  </label>
                  <input
                    type="number"
                    step="0.01"
                    min="0.10"
                    placeholder="10.00"
                    required
                    value={adjustmentAmount}
                    onChange={(e) => setAdjustmentAmount(e.target.value)}
                    className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-sm font-bold font-mono focus:border-brand-500 focus:outline-none"
                  />
                </div>

                <div>
                  <label className="block text-xs font-bold text-slate-300 mb-1">
                    Compliance Audit Reason
                  </label>
                  <input
                    type="text"
                    required
                    value={adjustmentReason}
                    onChange={(e) => setAdjustmentReason(e.target.value)}
                    placeholder="e.g. Goodwill refund, promotional credit"
                    className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs focus:border-brand-500 focus:outline-none"
                  />
                </div>

                <div className="pt-2 flex gap-3">
                  <button
                    type="button"
                    onClick={() => setShowAdjustModal(false)}
                    className="flex-1 py-2.5 rounded-xl bg-obsidian-surface text-slate-300 font-bold text-xs hover:bg-slate-800"
                  >
                    Cancel
                  </button>
                  <button
                    type="submit"
                    disabled={isAdjusting}
                    className="flex-1 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all flex items-center justify-center gap-1.5 shadow-md shadow-brand-500/20 disabled:opacity-50"
                  >
                    {isAdjusting ? (
                      <RefreshCw className="w-3.5 h-3.5 animate-spin" />
                    ) : (
                      <Check className="w-3.5 h-3.5 stroke-[3]" />
                    )}
                    <span>Apply Adjustment</span>
                  </button>
                </div>
              </form>
            </div>
          </div>
        )}

      </div>
    </div>
  );
}
