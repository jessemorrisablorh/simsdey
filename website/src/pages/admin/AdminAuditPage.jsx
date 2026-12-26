import React, { useEffect, useMemo, useState } from 'react';
import {
  Activity,
  AlertTriangle,
  ArrowDownLeft,
  ArrowUpRight,
  CheckCircle2,
  ClipboardList,
  Clock,
  DollarSign,
  Download,
  Eye,
  Globe,
  Headphones,
  MessageSquare,
  PhoneCall,
  Search,
  ShieldAlert,
  ShieldCheck,
  ShoppingBag,
  Smartphone,
  UserPlus,
  Users,
  Wallet,
  X,
} from 'lucide-react';
import { collection, onSnapshot } from 'firebase/firestore';
import { useSearchParams } from 'react-router-dom';
import { db } from '../../firebase';
import AdminUserDetailsModal from '../../components/AdminUserDetailsModal';

/**
 * Normalizes Firestore Timestamp, ISO string, or numeric epoch into milliseconds.
 */
function parseTimeMs(val) {
  if (!val) return 0;
  if (typeof val === 'number') return val > 1e12 ? val : val * 1000;
  if (typeof val?.toMillis === 'function') return val.toMillis();
  if (typeof val?.seconds === 'number') return val.seconds * 1000;
  const parsed = Date.parse(String(val));
  return Number.isFinite(parsed) ? parsed : 0;
}

function formatTimestamp(ms) {
  if (!ms) return 'Timestamp unavailable';
  return new Date(ms).toLocaleString(undefined, {
    month: 'short',
    day: 'numeric',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
  });
}

function formatRelative(ms) {
  if (!ms) return '';
  const diffSec = Math.max(0, Math.floor((Date.now() - ms) / 1000));
  if (diffSec < 60) return `${diffSec}s ago`;
  const diffMin = Math.floor(diffSec / 60);
  if (diffMin < 60) return `${diffMin}m ago`;
  const diffHr = Math.floor(diffMin / 60);
  if (diffHr < 24) return `${diffHr}h ago`;
  const diffDays = Math.floor(diffHr / 24);
  return `${diffDays}d ago`;
}

const CATEGORY_TABS = [
  { id: 'all', label: 'All Activity' },
  { id: 'signups', label: 'Signups' },
  { id: 'purchases', label: 'Purchases' },
  { id: 'wallet', label: 'Wallet & Ledger' },
  { id: 'comms', label: 'Calls & SMS' },
  { id: 'security', label: 'Support & Security' },
];

export default function AdminAuditPage() {
  const [users, setUsers] = useState([]);
  const [esimOrders, setEsimOrders] = useState([]);
  const [phoneNumbers, setPhoneNumbers] = useState([]);
  const [smsActivations, setSmsActivations] = useState([]);
  const [transactions, setTransactions] = useState([]);
  const [calls, setCalls] = useState([]);
  const [messages, setMessages] = useState([]);
  const [supportChats, setSupportChats] = useState([]);
  const [verifications, setVerifications] = useState([]);
  const [fraudAlerts, setFraudAlerts] = useState([]);
  const [adminWithdrawals, setAdminWithdrawals] = useState([]);
  const [loading, setLoading] = useState(true);

  const [searchParams, setSearchParams] = useSearchParams();
  const initialTab = searchParams.get('tab') || 'all';
  const initialQuery = searchParams.get('q') || '';

  const [activeTab, setActiveTab] = useState(
    CATEGORY_TABS.some((t) => t.id === initialTab) ? initialTab : 'all'
  );
  const [search, setSearch] = useState(initialQuery);
  const [selectedEvent, setSelectedEvent] = useState(null);
  const [inspectUser, setInspectUser] = useState(null);

  useEffect(() => {
    const t = searchParams.get('tab');
    const q = searchParams.get('q');
    if (t && CATEGORY_TABS.some((tab) => tab.id === t)) {
      setActiveTab(t);
    }
    if (q !== null) {
      setSearch(q);
    }
  }, [searchParams]);

  useEffect(() => {
    const subs = [];

    const listen = (colName, setter, markLoaded = false) => {
      const unsub = onSnapshot(
        collection(db, colName),
        (snap) => {
          setter(snap.docs.map((d) => ({ id: d.id, ...d.data() })));
          if (markLoaded) setLoading(false);
        },
        (err) => {
          console.warn(`[FullAudit] ${colName} stream warning:`, err?.message || err);
          if (markLoaded) setLoading(false);
        }
      );
      subs.push(unsub);
    };

    listen('users', setUsers, true);
    listen('esim_orders', setEsimOrders);
    listen('phone_numbers', setPhoneNumbers);
    listen('sms_activations', setSmsActivations);
    listen('transactions', setTransactions);
    listen('calls', setCalls);
    listen('messages', setMessages);
    listen('support_chats', setSupportChats);
    listen('verification_requests', setVerifications);
    listen('fraud_alerts', setFraudAlerts);
    listen('admin_withdrawals', setAdminWithdrawals);

    return () => {
      subs.forEach((fn) => {
        try {
          fn();
        } catch (_) {}
      });
    };
  }, []);

  const userMap = useMemo(() => {
    const map = new Map();
    users.forEach((u) => {
      map.set(u.id, u);
    });
    return map;
  }, [users]);

  const resolveUser = (uid, fallbackEmail = '', fallbackName = '') => {
    const found = uid ? userMap.get(uid) : null;
    return {
      userDoc: found || null,
      uid: uid || found?.id || '',
      name: found?.fullName || found?.displayName || fallbackName || 'Customer',
      email: found?.email || fallbackEmail || (uid ? `UID: ${uid.slice(0, 10)}` : 'System'),
      country: found?.country || '',
    };
  };

  const auditEvents = useMemo(() => {
    const events = [];

    // 1. User Signups (captures both mobile `datesignup` & web `createdAt`)
    users.forEach((u) => {
      const ts = parseTimeMs(u.datesignup || u.createdAt || u.updatedAt);
      const platform = u.platform || (u.datesignup ? 'Mobile App' : 'Web / App');
      events.push({
        key: `user-${u.id}`,
        category: 'signups',
        typeLabel: 'New User Signup',
        sourceLabel: platform,
        title: `${u.fullName || u.email || 'New Customer'} signed up`,
        subtitle: `${u.email || 'No email'} • Country: ${u.country || '—'} • Role: ${u.role || 'customer'}`,
        userId: u.id,
        userName: u.fullName || 'Anonymous Customer',
        userEmail: u.email || '',
        amountUsd: null,
        status: u.status || 'active',
        timestamp: ts,
        raw: u,
        collection: 'users',
      });
    });

    // 2. eSIM Purchases
    esimOrders.forEach((o) => {
      const ts = parseTimeMs(o.purchasedAt || o.createdAt || o.updatedAt);
      const actor = resolveUser(o.userId, o.userEmail, o.userName);
      const amount = Number(o.netPaidUsd ?? o.price ?? o.priceUsd ?? 0);
      const cost = Number(o.providerCost ?? 0);
      events.push({
        key: `esim-${o.id}`,
        category: 'purchases',
        typeLabel: 'eSIM Purchase',
        sourceLabel: o.paymentMethod === 'paystack' ? 'Paystack Checkout' : 'Wallet Checkout',
        title: `${actor.name} purchased eSIM: ${o.planName || o.countryName || 'Global Data Plan'}`,
        subtitle: `${actor.email} • Country: ${o.countryName || o.countryCode || 'Global'} • ICCID: ${o.iccid || 'Pending'}`,
        userId: actor.uid,
        userName: actor.name,
        userEmail: actor.email,
        amountUsd: amount,
        costUsd: cost,
        status: o.status || 'active',
        timestamp: ts,
        raw: o,
        collection: 'esim_orders',
      });
    });

    // 3. Virtual Number Rentals
    phoneNumbers.forEach((n) => {
      const ts = parseTimeMs(n.purchasedAt || n.createdAt || n.updatedAt);
      const actor = resolveUser(n.userId, n.userEmail);
      const amount = Number(n.netPaidUsd ?? n.purchasePrice ?? 0);
      const cost = Number(n.providerCost ?? 0);
      events.push({
        key: `num-${n.id}`,
        category: 'purchases',
        typeLabel: 'Virtual Number Rental',
        sourceLabel: (n.provider || 'telnyx').toUpperCase(),
        title: `${actor.name} rented number ${n.phoneNumber || ''}`,
        subtitle: `${actor.email} • ${n.countryName || n.countryCode || ''} • Plan: ${n.billingPeriod || 'monthly'}`,
        userId: actor.uid,
        userName: actor.name,
        userEmail: actor.email,
        amountUsd: amount,
        costUsd: cost,
        status: n.status || 'active',
        timestamp: ts,
        raw: n,
        collection: 'phone_numbers',
      });
    });

    // 4. SMS OTP Verifications
    smsActivations.forEach((s) => {
      const ts = parseTimeMs(s.createdAt || s.receivedAt || s.refundedAt);
      const actor = resolveUser(s.userId, s.userEmail);
      const amount = Number(s.priceUsd ?? 0);
      const cost = Number(s.supplierCost ?? 0);
      events.push({
        key: `otp-${s.id}`,
        category: 'purchases',
        typeLabel: 'SMS OTP Activation',
        sourceLabel: (s.supplierId || 'herosms').toUpperCase(),
        title: `${actor.name} ordered ${s.serviceName || 'OTP'} (${s.countryCode || ''})`,
        subtitle: `${actor.email} • Number: ${s.phoneNumber || '—'}${s.smsCode ? ` • OTP: ${s.smsCode}` : ''}`,
        userId: actor.uid,
        userName: actor.name,
        userEmail: actor.email,
        amountUsd: amount,
        costUsd: cost,
        status: s.status || 'waitingForSms',
        timestamp: ts,
        raw: s,
        collection: 'sms_activations',
      });
    });

    // 5. Wallet & Payment Transactions
    transactions.forEach((tx) => {
      const ts = parseTimeMs(tx.createdAt || tx.timestamp);
      const actor = resolveUser(tx.userId);
      const amount = Number(tx.amount ?? 0);
      const txType = tx.type || 'transaction';
      events.push({
        key: `tx-${tx.id}`,
        category: 'wallet',
        typeLabel: `Wallet: ${txType}`,
        sourceLabel: tx.paymentMethod || tx.referenceId || 'Ledger',
        title: `${actor.name}: ${tx.description || txType}`,
        subtitle: `${actor.email} • Ref: ${tx.referenceId || tx.id}`,
        userId: actor.uid,
        userName: actor.name,
        userEmail: actor.email,
        amountUsd: amount,
        isCredit: txType === 'deposit' || txType === 'refund' || txType === 'promotionCredit',
        status: tx.status || 'completed',
        timestamp: ts,
        raw: tx,
        collection: 'transactions',
      });
    });

    // 6. Voice Calls
    calls.forEach((c) => {
      const ts = parseTimeMs(c.startedAt || c.createdAt || c.timestamp);
      const actor = resolveUser(c.userId);
      const directionLabel = c.direction || (c.isOutgoing === false ? 'incoming' : 'outbound');
      events.push({
        key: `call-${c.id}`,
        category: 'comms',
        typeLabel: 'Voice Call',
        sourceLabel: directionLabel,
        title: `${actor.name} called ${c.contactName || c.toNumber || 'destination'}`,
        subtitle: `${actor.email} • ${c.fromNumber || ''} → ${c.toNumber || ''} • Duration: ${c.durationSeconds || c.duration || 0}s`,
        userId: actor.uid,
        userName: actor.name,
        userEmail: actor.email,
        amountUsd: Number(c.totalCost ?? c.cost ?? 0),
        status: c.status || 'completed',
        timestamp: ts,
        raw: c,
        collection: 'calls',
      });
    });

    // 7. SMS Messages
    messages.forEach((m) => {
      const ts = parseTimeMs(m.timestamp || m.createdAt);
      const actor = resolveUser(m.userId);
      events.push({
        key: `msg-${m.id}`,
        category: 'comms',
        typeLabel: 'SMS Message',
        sourceLabel: m.direction || 'outgoing',
        title: `${actor.name} SMS: ${m.senderNumber || ''} → ${m.recipientNumber || ''}`,
        subtitle: `${actor.email} • "${String(m.text || '').slice(0, 80)}${String(m.text || '').length > 80 ? '...' : ''}"`,
        userId: actor.uid,
        userName: actor.name,
        userEmail: actor.email,
        amountUsd: Number(m.cost ?? 0),
        status: m.status || 'delivered',
        timestamp: ts,
        raw: m,
        collection: 'messages',
      });
    });

    // 8. Support Chats
    supportChats.forEach((sc) => {
      const ts = parseTimeMs(sc.lastMessageAt || sc.createdAt);
      const actor = resolveUser(sc.id, sc.userEmail, sc.userName);
      events.push({
        key: `support-${sc.id}`,
        category: 'security',
        typeLabel: 'Support Inquiry',
        sourceLabel: 'Live Care',
        title: `${actor.name} messaged Support`,
        subtitle: `${actor.email} • "${String(sc.lastMessage || 'Opened conversation').slice(0, 90)}"`,
        userId: actor.uid,
        userName: actor.name,
        userEmail: actor.email,
        amountUsd: null,
        status: sc.status || 'open',
        timestamp: ts,
        raw: sc,
        collection: 'support_chats',
      });
    });

    // 9. KYC Verification Requests
    verifications.forEach((vr) => {
      const ts = parseTimeMs(vr.submittedAt || vr.createdAt || vr.updatedAt);
      const actor = resolveUser(vr.userId, vr.email, vr.fullName);
      events.push({
        key: `kyc-${vr.id}`,
        category: 'security',
        typeLabel: 'KYC Verification',
        sourceLabel: vr.documentType || 'Identity',
        title: `${actor.name} submitted KYC verification`,
        subtitle: `${actor.email} • Document: ${vr.documentType || 'ID'}`,
        userId: actor.uid,
        userName: actor.name,
        userEmail: actor.email,
        amountUsd: null,
        status: vr.status || 'pending',
        timestamp: ts,
        raw: vr,
        collection: 'verification_requests',
      });
    });

    // 10. Fraud Alerts
    fraudAlerts.forEach((fa) => {
      const ts = parseTimeMs(fa.createdAt || fa.detectedAt);
      const actor = resolveUser(fa.userId);
      events.push({
        key: `fraud-${fa.id}`,
        category: 'security',
        typeLabel: 'Fraud / Velocity Alert',
        sourceLabel: fa.severity || 'high',
        title: `Alert for ${actor.name}: ${fa.reason || fa.type || 'Suspicious activity'}`,
        subtitle: `${actor.email} • ${fa.details || ''}`,
        userId: actor.uid,
        userName: actor.name,
        userEmail: actor.email,
        amountUsd: null,
        status: fa.status || 'flagged',
        timestamp: ts,
        raw: fa,
        collection: 'fraud_alerts',
      });
    });

    // 11. Admin Withdrawals
    adminWithdrawals.forEach((aw) => {
      const ts = parseTimeMs(aw.createdAt);
      events.push({
        key: `adminw-${aw.id}`,
        category: 'security',
        typeLabel: 'Admin Profit Withdrawal',
        sourceLabel: aw.payoutMethod || 'payout',
        title: `Admin ${aw.adminEmail || 'admin'} withdrew platform profit`,
        subtitle: `Method: ${String(aw.payoutMethod || '').toUpperCase()}`,
        userId: aw.adminId || '',
        userName: aw.adminEmail || 'Admin',
        userEmail: aw.adminEmail || '',
        amountUsd: Number(aw.amountUsd ?? 0),
        status: aw.status || 'completed',
        timestamp: ts,
        raw: aw,
        collection: 'admin_withdrawals',
      });
    });

    events.sort((a, b) => (b.timestamp || 0) - (a.timestamp || 0));
    return events;
  }, [
    users,
    esimOrders,
    phoneNumbers,
    smsActivations,
    transactions,
    calls,
    messages,
    supportChats,
    verifications,
    fraudAlerts,
    adminWithdrawals,
    userMap,
  ]);

  const metrics = useMemo(() => {
    const now = Date.now();
    const dayAgo = now - 24 * 60 * 60 * 1000;
    const signups24h = auditEvents.filter((e) => e.category === 'signups' && e.timestamp >= dayAgo).length;
    const purchases = auditEvents.filter((e) => e.category === 'purchases');
    const purchaseTotalUsd = purchases.reduce((sum, e) => sum + Number(e.amountUsd || 0), 0);
    const walletCreditsUsd = transactions
      .filter((t) => t.type === 'deposit')
      .reduce((sum, t) => sum + Number(t.amount || 0), 0);

    return {
      totalEvents: auditEvents.length,
      signups24h,
      totalSignups: users.length,
      totalPurchases: purchases.length,
      purchaseTotalUsd,
      walletCreditsUsd,
    };
  }, [auditEvents, transactions, users.length]);

  const filteredEvents = useMemo(() => {
    const q = search.trim().toLowerCase();
    return auditEvents.filter((ev) => {
      if (activeTab !== 'all' && ev.category !== activeTab) return false;
      if (!q) return true;
      return (
        ev.title.toLowerCase().includes(q) ||
        ev.subtitle.toLowerCase().includes(q) ||
        ev.typeLabel.toLowerCase().includes(q) ||
        (ev.userName && ev.userName.toLowerCase().includes(q)) ||
        (ev.userEmail && ev.userEmail.toLowerCase().includes(q)) ||
        (ev.userId && ev.userId.toLowerCase().includes(q)) ||
        (ev.status && String(ev.status).toLowerCase().includes(q))
      );
    });
  }, [auditEvents, activeTab, search]);

  const handleExportCsv = () => {
    const escape = (val) => `"${String(val ?? '').replace(/"/g, '""')}"`;
    const rows = [
      ['Timestamp', 'Category', 'Event Type', 'Source', 'User Name', 'User Email', 'User ID', 'Title', 'Details', 'Amount USD', 'Status'],
      ...filteredEvents.map((ev) => [
        ev.timestamp ? new Date(ev.timestamp).toISOString() : '',
        ev.category,
        ev.typeLabel,
        ev.sourceLabel,
        ev.userName,
        ev.userEmail,
        ev.userId,
        ev.title,
        ev.subtitle,
        ev.amountUsd !== null && ev.amountUsd !== undefined ? Number(ev.amountUsd).toFixed(2) : '',
        ev.status,
      ]),
    ];
    const csv = rows.map((r) => r.map(escape).join(',')).join('\n');
    const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `simsdey-full-audit-${new Date().toISOString().slice(0, 10)}.csv`;
    a.click();
    URL.revokeObjectURL(url);
  };

  const renderIcon = (ev) => {
    if (ev.category === 'signups') return <UserPlus className="w-4 h-4 text-emerald-400" />;
    if (ev.collection === 'esim_orders') return <Globe className="w-4 h-4 text-brand-400" />;
    if (ev.collection === 'phone_numbers') return <PhoneCall className="w-4 h-4 text-sky-400" />;
    if (ev.collection === 'sms_activations') return <Smartphone className="w-4 h-4 text-violet-400" />;
    if (ev.category === 'wallet') {
      return ev.isCredit
        ? <ArrowDownLeft className="w-4 h-4 text-emerald-400" />
        : <ArrowUpRight className="w-4 h-4 text-amber-400" />;
    }
    if (ev.collection === 'calls') return <PhoneCall className="w-4 h-4 text-orange-400" />;
    if (ev.collection === 'messages') return <MessageSquare className="w-4 h-4 text-cyan-400" />;
    if (ev.collection === 'support_chats') return <Headphones className="w-4 h-4 text-brand-400" />;
    if (ev.collection === 'fraud_alerts') return <ShieldAlert className="w-4 h-4 text-red-400" />;
    return <ShieldCheck className="w-4 h-4 text-slate-300" />;
  };

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-4">
        <div>
          <h1 className="font-display font-extrabold text-2xl sm:text-3xl text-white flex items-center gap-2.5">
            <ClipboardList className="w-7 h-7 text-brand-400" />
            <span>Full Platform Audit</span>
          </h1>
          <p className="text-slate-400 text-xs sm:text-sm mt-1">
            Live unified audit trail of all website & mobile app signups, service purchases, wallet ledger movements, calls, SMS, and support events.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2.5">
          <div className="flex items-center gap-2 px-3 py-1.5 rounded-full bg-emerald-500/10 border border-emerald-500/30 text-emerald-400 text-xs font-bold">
            <span className="w-2 h-2 rounded-full bg-emerald-400 animate-pulse" />
            <span>Live Multi-App Stream</span>
          </div>

          <button
            onClick={handleExportCsv}
            className="px-4 py-2 rounded-xl bg-obsidian-card border border-obsidian-border hover:border-brand-500/50 text-xs font-bold text-slate-200 hover:text-white flex items-center gap-1.5 transition-colors cursor-pointer"
          >
            <Download className="w-3.5 h-3.5 text-brand-400" />
            <span>Export CSV</span>
          </button>
        </div>
      </div>

      {/* Audit Summary Metrics */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <div className="p-4 rounded-2xl bg-obsidian-card border border-obsidian-border">
          <div className="flex items-center justify-between text-xs text-slate-400 font-semibold mb-1.5">
            <span>Total Audited Events</span>
            <Activity className="w-4 h-4 text-brand-400" />
          </div>
          <div className="font-display font-extrabold text-2xl text-white">{metrics.totalEvents}</div>
          <div className="text-[11px] text-slate-400 mt-1">Across web & mobile Firestore</div>
        </div>

        <div className="p-4 rounded-2xl bg-obsidian-card border border-obsidian-border">
          <div className="flex items-center justify-between text-xs text-slate-400 font-semibold mb-1.5">
            <span>User Signups</span>
            <Users className="w-4 h-4 text-emerald-400" />
          </div>
          <div className="font-display font-extrabold text-2xl text-white">
            {metrics.totalSignups}
            <span className="text-xs font-bold text-emerald-400 ml-2">+{metrics.signups24h} in 24h</span>
          </div>
          <div className="text-[11px] text-slate-400 mt-1">Web & mobile registrations</div>
        </div>

        <div className="p-4 rounded-2xl bg-obsidian-card border border-obsidian-border">
          <div className="flex items-center justify-between text-xs text-slate-400 font-semibold mb-1.5">
            <span>Services Purchased</span>
            <ShoppingBag className="w-4 h-4 text-brand-400" />
          </div>
          <div className="font-display font-extrabold text-2xl text-white">{metrics.totalPurchases}</div>
          <div className="text-[11px] text-brand-400 mt-1 font-semibold">
            ${metrics.purchaseTotalUsd.toFixed(2)} USD total volume
          </div>
        </div>

        <div className="p-4 rounded-2xl bg-obsidian-card border border-obsidian-border">
          <div className="flex items-center justify-between text-xs text-slate-400 font-semibold mb-1.5">
            <span>Wallet Deposits</span>
            <Wallet className="w-4 h-4 text-amber-400" />
          </div>
          <div className="font-display font-extrabold text-2xl text-white">
            ${metrics.walletCreditsUsd.toFixed(2)}
          </div>
          <div className="text-[11px] text-slate-400 mt-1">Verified top-ups & funding</div>
        </div>
      </div>

      {/* Category Filters & Search */}
      <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-3 bg-obsidian-card border border-obsidian-border p-3 rounded-2xl">
        <div className="flex flex-wrap gap-1.5">
          {CATEGORY_TABS.map((tab) => {
            const count =
              tab.id === 'all'
                ? auditEvents.length
                : auditEvents.filter((e) => e.category === tab.id).length;
            return (
              <button
                key={tab.id}
                onClick={() => {
                  setActiveTab(tab.id);
                  const next = new URLSearchParams(searchParams);
                  if (tab.id === 'all') next.delete('tab');
                  else next.set('tab', tab.id);
                  setSearchParams(next, { replace: true });
                }}
                className={`px-3 py-1.5 rounded-xl text-xs font-bold transition-all cursor-pointer ${
                  activeTab === tab.id
                    ? 'bg-brand-500 text-obsidian-bg'
                    : 'text-slate-400 hover:text-white hover:bg-obsidian-surface'
                }`}
              >
                {tab.label} ({count})
              </button>
            );
          })}
        </div>

        <div className="relative w-full lg:w-80">
          <Search className="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            placeholder="Search user, email, service, ICCID, reference..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-9 pr-3 py-2 rounded-xl bg-obsidian-surface border border-obsidian-border text-xs text-white placeholder:text-slate-500 focus:outline-none focus:border-brand-500"
          />
        </div>
      </div>

      {/* Unified Live Audit Feed */}
      <div className="rounded-3xl bg-obsidian-card border border-obsidian-border overflow-hidden shadow-xl">
        {loading ? (
          <div className="p-12 text-center text-slate-400 text-xs">
            Connecting to real-time platform audit streams...
          </div>
        ) : filteredEvents.length === 0 ? (
          <div className="p-12 text-center text-slate-500 text-xs font-semibold">
            No matching audit events found for the selected filter.
          </div>
        ) : (
          <div className="divide-y divide-obsidian-border/60">
            {filteredEvents.slice(0, 250).map((ev) => {
              const matchedUser = ev.userId ? userMap.get(ev.userId) : null;
              return (
                <div
                  key={ev.key}
                  onClick={() => setSelectedEvent(ev)}
                  className="p-4 sm:p-5 flex flex-col md:flex-row md:items-center justify-between gap-4 hover:bg-obsidian-surface/50 transition-colors cursor-pointer"
                >
                  <div className="flex items-start gap-3.5 min-w-0">
                    <div className="w-10 h-10 rounded-xl bg-obsidian-surface border border-obsidian-border flex items-center justify-center shrink-0 mt-0.5">
                      {renderIcon(ev)}
                    </div>
                    <div className="min-w-0">
                      <div className="flex flex-wrap items-center gap-2">
                        <span className="text-[10px] font-extrabold uppercase tracking-wider px-2 py-0.5 rounded-md bg-obsidian-surface border border-obsidian-border text-brand-400">
                          {ev.typeLabel}
                        </span>
                        <span className="text-[10px] font-mono text-slate-400">
                          {ev.sourceLabel}
                        </span>
                        <span className="text-[10px] text-slate-500 flex items-center gap-1">
                          <Clock className="w-3 h-3" />
                          {ev.timestamp ? `${formatRelative(ev.timestamp)} • ${formatTimestamp(ev.timestamp)}` : 'Pending timestamp'}
                        </span>
                      </div>
                      <p className="font-bold text-sm text-white mt-1 break-words">{ev.title}</p>
                      <p className="text-xs text-slate-400 mt-0.5 break-words">{ev.subtitle}</p>
                    </div>
                  </div>

                  <div className="flex items-center justify-between md:justify-end gap-3 shrink-0">
                    {ev.amountUsd !== null && ev.amountUsd !== undefined && (
                      <div className="text-right">
                        <span className={`font-display font-extrabold text-sm block ${
                          ev.isCredit ? 'text-emerald-400' : 'text-brand-400'
                        }`}>
                          {ev.isCredit ? '+' : ''}${Number(ev.amountUsd || 0).toFixed(2)}
                        </span>
                        {typeof ev.costUsd === 'number' && ev.costUsd > 0 && (
                          <span className="text-[10px] text-slate-500 font-mono">
                            Cost: ${ev.costUsd.toFixed(2)}
                          </span>
                        )}
                      </div>
                    )}

                    <span className={`px-2.5 py-1 rounded-full text-[10px] font-extrabold uppercase border ${
                      ['completed', 'active', 'delivered', 'verified'].includes(String(ev.status).toLowerCase())
                        ? 'bg-emerald-500/10 text-emerald-400 border-emerald-500/30'
                        : ['refunded', 'suspended', 'flagged', 'failed'].includes(String(ev.status).toLowerCase())
                          ? 'bg-red-500/10 text-red-400 border-red-500/30'
                          : 'bg-amber-500/10 text-amber-400 border-amber-500/30'
                    }`}>
                      {ev.status}
                    </span>

                    {matchedUser && (
                      <button
                        type="button"
                        onClick={(e) => {
                          e.stopPropagation();
                          setInspectUser(matchedUser);
                        }}
                        className="px-2.5 py-1.5 rounded-lg bg-obsidian-bg border border-obsidian-border text-[11px] font-bold text-slate-300 hover:text-white hover:border-brand-500/50 flex items-center gap-1 transition-colors"
                      >
                        <Eye className="w-3.5 h-3.5 text-brand-400" />
                        <span>User</span>
                      </button>
                    )}
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>

      {/* Event Detail Modal */}
      {selectedEvent && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-sm">
          <div className="w-full max-w-xl bg-obsidian-card border border-obsidian-border rounded-3xl p-6 shadow-2xl relative max-h-[85vh] overflow-y-auto">
            <button
              onClick={() => setSelectedEvent(null)}
              className="absolute top-5 right-5 text-slate-400 hover:text-white"
            >
              <X className="w-5 h-5" />
            </button>

            <div className="flex items-center gap-3 mb-4">
              <div className="w-10 h-10 rounded-xl bg-obsidian-surface border border-obsidian-border flex items-center justify-center">
                {renderIcon(selectedEvent)}
              </div>
              <div>
                <span className="text-[10px] font-extrabold uppercase tracking-wider text-brand-400 block">
                  {selectedEvent.typeLabel} • {selectedEvent.collection}
                </span>
                <h2 className="font-bold text-base text-white">{selectedEvent.title}</h2>
              </div>
            </div>

            <div className="grid grid-cols-2 gap-3 text-xs mb-4">
              <div className="p-3 rounded-xl bg-obsidian-surface border border-obsidian-border">
                <span className="text-[10px] text-slate-400 uppercase font-bold block">Customer</span>
                <span className="text-white font-bold mt-0.5 block">{selectedEvent.userName}</span>
                <span className="text-slate-400 font-mono text-[11px] block break-all">{selectedEvent.userEmail}</span>
              </div>
              <div className="p-3 rounded-xl bg-obsidian-surface border border-obsidian-border">
                <span className="text-[10px] text-slate-400 uppercase font-bold block">Amount & Status</span>
                <span className="text-brand-400 font-extrabold text-sm mt-0.5 block">
                  {selectedEvent.amountUsd !== null && selectedEvent.amountUsd !== undefined
                    ? `$${Number(selectedEvent.amountUsd).toFixed(2)} USD`
                    : 'Non-monetary event'}
                </span>
                <span className="text-slate-300 uppercase text-[11px] font-bold">{selectedEvent.status}</span>
              </div>
            </div>

            <div className="p-3 rounded-xl bg-obsidian-bg border border-obsidian-border mb-4">
              <span className="text-[10px] text-slate-400 uppercase font-bold block mb-1.5">
                Full Record Payload
              </span>
              <pre className="text-[11px] font-mono text-slate-300 whitespace-pre-wrap break-all max-h-60 overflow-y-auto">
                {JSON.stringify(selectedEvent.raw, null, 2)}
              </pre>
            </div>

            <div className="flex justify-end gap-2">
              {selectedEvent.userId && userMap.get(selectedEvent.userId) && (
                <button
                  onClick={() => {
                    const u = userMap.get(selectedEvent.userId);
                    setSelectedEvent(null);
                    setInspectUser(u);
                  }}
                  className="px-4 py-2 rounded-xl bg-brand-500 text-obsidian-bg text-xs font-extrabold hover:bg-brand-400 transition-colors"
                >
                  Open Customer Full Profile & Audit
                </button>
              )}
              <button
                onClick={() => setSelectedEvent(null)}
                className="px-4 py-2 rounded-xl bg-obsidian-surface border border-obsidian-border text-xs font-bold text-slate-300 hover:text-white"
              >
                Close
              </button>
            </div>
          </div>
        </div>
      )}

      {/* User Drilldown Modal */}
      {inspectUser && (
        <AdminUserDetailsModal
          user={inspectUser}
          onClose={() => setInspectUser(null)}
          onUserUpdated={() => {}}
        />
      )}
    </div>
  );
}
