import React, { useState, useEffect } from 'react';
import { ShoppingBag, Globe, Smartphone, Search, RefreshCw, CheckCircle2, Clock, XCircle } from 'lucide-react';
import { collection, onSnapshot } from 'firebase/firestore';
import { useSearchParams } from 'react-router-dom';
import { db } from '../../firebase';
import { useAuth } from '../../context/AuthContext';

export default function AdminOrdersPage() {
  const [searchParams, setSearchParams] = useSearchParams();
  const initialTab = searchParams.get('tab') === 'sms' ? 'sms' : 'esim';
  const [activeTab, setActiveTab] = useState(initialTab); // 'esim' or 'sms'

  useEffect(() => {
    const t = searchParams.get('tab');
    if (t === 'esim' || t === 'sms') {
      setActiveTab(t);
    }
  }, [searchParams]);
  const [esimOrders, setEsimOrders] = useState([]);
  const [smsActivations, setSmsActivations] = useState([]);
  const [search, setSearch] = useState('');
  const [loading, setLoading] = useState(true);

  const { formatPrice } = useAuth();

  useEffect(() => {
    // 1. Listen to eSIM orders
    const unsubEsim = onSnapshot(collection(db, 'esim_orders'), (snap) => {
      const list = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      list.sort((a, b) => {
        const timeA = a.purchasedAt?.toMillis ? a.purchasedAt.toMillis() : (a.purchasedAt ? new Date(a.purchasedAt).getTime() : Date.now());
        const timeB = b.purchasedAt?.toMillis ? b.purchasedAt.toMillis() : (b.purchasedAt ? new Date(b.purchasedAt).getTime() : Date.now());
        return timeB - timeA;
      });
      setEsimOrders(list);
    }, (err) => console.warn('eSIM stream:', err));

    // 2. Listen to SMS activations
    const unsubSms = onSnapshot(collection(db, 'sms_activations'), (snap) => {
      const list = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      list.sort((a, b) => {
        const timeA = a.createdAt?.toMillis ? a.createdAt.toMillis() : Date.now();
        const timeB = b.createdAt?.toMillis ? b.createdAt.toMillis() : Date.now();
        return timeB - timeA;
      });
      setSmsActivations(list);
      setLoading(false);
    }, (err) => {
      console.warn('SMS activations stream:', err);
      setLoading(false);
    });

    return () => {
      unsubEsim();
      unsubSms();
    };
  }, []);

  const filteredEsims = esimOrders.filter((o) => {
    const q = search.toLowerCase();
    return (
      (o.planName && o.planName.toLowerCase().includes(q)) ||
      (o.countryName && o.countryName.toLowerCase().includes(q)) ||
      (o.userEmail && o.userEmail.toLowerCase().includes(q)) ||
      (o.iccid && o.iccid.includes(q))
    );
  });

  const filteredSms = smsActivations.filter((s) => {
    const q = search.toLowerCase();
    return (
      (s.serviceName && s.serviceName.toLowerCase().includes(q)) ||
      (s.countryName && s.countryName.toLowerCase().includes(q)) ||
      (s.phoneNumber && s.phoneNumber.includes(q)) ||
      (s.userEmail && s.userEmail.toLowerCase().includes(q)) ||
      (s.smsCode && s.smsCode.includes(q))
    );
  });

  return (
    <div className="space-y-6">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="font-display font-extrabold text-2xl sm:text-3xl text-white">
            eSIM & Number Order Stream
          </h1>
          <p className="text-slate-400 text-xs sm:text-sm mt-0.5">
            Audit live automated eSIM profile activations and SMS OTP carrier routing.
          </p>
        </div>

        {/* Tab Toggle */}
        <div className="flex p-1 bg-obsidian-card border border-obsidian-border rounded-xl self-start sm:self-auto">
          <button
            onClick={() => {
              setActiveTab('esim');
              setSearchParams({ tab: 'esim' }, { replace: true });
            }}
            className={`px-4 py-2 rounded-lg text-xs font-bold transition-all ${
              activeTab === 'esim' ? 'bg-brand-500 text-obsidian-bg' : 'text-slate-400 hover:text-white'
            }`}
          >
            eSIM Orders ({esimOrders.length})
          </button>
          <button
            onClick={() => {
              setActiveTab('sms');
              setSearchParams({ tab: 'sms' }, { replace: true });
            }}
            className={`px-4 py-2 rounded-lg text-xs font-bold transition-all ${
              activeTab === 'sms' ? 'bg-brand-500 text-obsidian-bg' : 'text-slate-400 hover:text-white'
            }`}
          >
            SMS Activations ({smsActivations.length})
          </button>
        </div>
      </div>

      {/* Search Input */}
      <div className="relative max-w-md">
        <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
        <input
          type="text"
          placeholder={activeTab === 'esim' ? 'Search by email, ICCID, country...' : 'Search by number, code, service...'}
          value={search}
          onChange={(e) => setSearch(e.target.value)}
          className="w-full bg-obsidian-card border border-obsidian-border rounded-xl pl-10 pr-4 py-2 text-xs text-white placeholder-slate-500 focus:outline-none focus:border-brand-500 transition-colors"
        />
      </div>

      {/* Content Stream */}
      {activeTab === 'esim' ? (
        <div className="bg-obsidian-card border border-obsidian-border rounded-2xl overflow-hidden divide-y divide-obsidian-border">
          {filteredEsims.length === 0 ? (
            <div className="p-12 text-center text-slate-500 text-xs font-semibold">
              No matching eSIM orders found in Firestore
            </div>
          ) : (
            filteredEsims.map((order) => (
              <div key={order.id} className="p-4 sm:p-5 flex flex-col sm:flex-row sm:items-center justify-between gap-4 hover:bg-obsidian-surface/40 transition-colors">
                <div className="flex items-start gap-3.5">
                  <div className="w-10 h-10 rounded-xl bg-brand-500/10 border border-brand-500/20 text-brand-400 flex items-center justify-center shrink-0">
                    <Globe className="w-5 h-5" />
                  </div>
                  <div>
                    <div className="flex items-center gap-2">
                      <span className="font-bold text-white text-sm">{order.planName}</span>
                      <span className="text-[10px] font-mono px-2 py-0.5 rounded-md bg-obsidian-surface text-slate-300 border border-obsidian-border">
                        {order.countryCode}
                      </span>
                    </div>
                    <div className="text-xs text-slate-400 mt-0.5">
                      User: {order.userEmail || order.userId?.substring(0, 10)} • ICCID: <span className="font-mono text-slate-300">{order.iccid}</span>
                    </div>
                  </div>
                </div>

                <div className="text-right sm:self-center shrink-0">
                  <span className="font-display font-extrabold text-base text-brand-400 block">
                    ${(order.price || order.priceUsd || 0).toFixed(2)}
                  </span>
                  <span className="text-[10px] font-mono text-emerald-400 uppercase font-bold">
                    {order.status || 'Active'}
                  </span>
                </div>
              </div>
            ))
          )}
        </div>
      ) : (
        <div className="bg-obsidian-card border border-obsidian-border rounded-2xl overflow-hidden divide-y divide-obsidian-border">
          {filteredSms.length === 0 ? (
            <div className="p-12 text-center text-slate-500 text-xs font-semibold">
              No matching SMS activations found in Firestore
            </div>
          ) : (
            filteredSms.map((act) => {
              const isReceived = act.status === 'completed' && act.smsCode;
              const isWaiting = act.status === 'waitingForSms' || act.status === 'waiting';

              return (
                <div key={act.id} className="p-4 sm:p-5 flex flex-col sm:flex-row sm:items-center justify-between gap-4 hover:bg-obsidian-surface/40 transition-colors">
                  <div className="flex items-start gap-3.5">
                    <div className="w-10 h-10 rounded-xl bg-obsidian-surface border border-obsidian-border flex items-center justify-center text-xl shrink-0">
                      {act.countryFlag || '📱'}
                    </div>
                    <div>
                      <div className="flex items-center gap-2">
                        <span className="font-bold text-white text-sm">{act.serviceName}</span>
                        <span className="font-mono text-xs font-bold text-brand-400 bg-obsidian-surface px-2 py-0.5 rounded-md border border-obsidian-border">
                          {act.phoneNumber}
                        </span>
                      </div>
                      <div className="text-xs text-slate-400 mt-0.5">
                        User: {act.userEmail || act.userId?.substring(0, 10)} • Supplier: {act.supplierId || 'herosms'}
                      </div>
                    </div>
                  </div>

                  <div className="flex items-center gap-4 text-right sm:self-center shrink-0">
                    {isReceived && (
                      <div className="px-3 py-1 rounded-xl bg-brand-500/15 border border-brand-500/30 text-white font-mono font-bold text-sm">
                        OTP: {act.smsCode}
                      </div>
                    )}
                    {isWaiting && (
                      <div className="text-xs font-bold text-amber-400 flex items-center gap-1.5 animate-pulse">
                        <Clock className="w-3.5 h-3.5" />
                        <span>Waiting...</span>
                      </div>
                    )}
                    <div>
                      <span className="font-display font-extrabold text-base text-brand-400 block">
                        ${(act.priceUsd || 0).toFixed(2)}
                      </span>
                      <span className="text-[10px] text-slate-500 uppercase font-bold">
                        {act.status}
                      </span>
                    </div>
                  </div>
                </div>
              );
            })
          )}
        </div>
      )}
    </div>
  );
}
