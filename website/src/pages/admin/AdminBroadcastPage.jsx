import React, { useState } from 'react';
import { 
  Send, 
  Sparkles, 
  Smartphone, 
  Check, 
  AlertCircle, 
  Clock, 
  Users, 
  Filter,
  CheckCircle2
} from 'lucide-react';
import { collection, addDoc, serverTimestamp, getDocs, doc, setDoc } from 'firebase/firestore';
import { db } from '../../firebase';
import { useAuth } from '../../context/AuthContext';

export default function AdminBroadcastPage() {
  const { currentUser } = useAuth();
  
  const [title, setTitle] = useState('');
  const [body, setBody] = useState('');
  const [targetRole, setTargetRole] = useState('users'); // 'users', 'admins', 'all'
  const [category, setCategory] = useState('promotional');
  const [actionRoute, setActionRoute] = useState('/esim');
  const [previewMode, setPreviewMode] = useState('ios'); // 'ios' or 'android'
  const [isSending, setIsSending] = useState(false);
  const [sentSuccess, setSentSuccess] = useState(false);

  // 1-Tap Autocomplete Templates
  const templates = [
    {
      name: '✈️ 50% Off Flash Sale',
      title: 'Limited Offer: 50% Off Global eSIMs! ✈️',
      body: 'Travel the world connected! Enjoy 50% discount on 5GB & 10GB regional eSIM plans for the next 48 hours.',
      category: 'promotional',
      route: '/esim',
    },
    {
      name: '💰 Deposit Bonus ($3)',
      title: 'Top Up $20+ Today & Get $3 Free Cash! 🎁',
      body: 'Top up your Simsdey wallet with $20 or more and receive an instant $3.00 bonus credit directly in your balance.',
      category: 'promotional',
      route: '/wallet',
    },
    {
      name: '📱 Numbers Restocked',
      title: 'Fresh US & UK Virtual Numbers Restocked 📱',
      body: 'Need private numbers for WhatsApp, Telegram, or business? Fresh non-VoIP carrier numbers are live now.',
      category: 'number',
      route: '/numbers',
    },
    {
      name: '🛠️ Core Network Upgrade',
      title: 'Notice: Routine Core Network Upgrade 🛠️',
      body: 'We are performing server optimizations tonight between 02:00 - 03:00 UTC. Active eSIM data remains uninterrupted.',
      category: 'security',
      route: '',
    },
  ];

  const handleApplyTemplate = (t) => {
    setTitle(t.title);
    setBody(t.body);
    setCategory(t.category);
    setActionRoute(t.route);
  };

  const handleBroadcast = async (e) => {
    e.preventDefault();
    if (!title.trim() || !body.trim()) return alert('Please enter both title and body.');

    setIsSending(true);
    try {
      // 1. Fetch matching user recipients
      const usersSnap = await getDocs(collection(db, 'users'));
      const targetDocs = usersSnap.docs.filter((uDoc) => {
        const u = uDoc.data();
        if (targetRole === 'admins') return u.role === 'admin';
        if (targetRole === 'users') return u.role !== 'admin';
        return true;
      });

      // 2. Save broadcast audit record with authentic recipient count
      await addDoc(collection(db, 'broadcast_notifications'), {
        title: title.trim(),
        body: body.trim(),
        targetRole,
        type: category,
        actionRoute,
        recipientCount: targetDocs.length,
        sentByAdminEmail: currentUser?.email || 'admin@simsdey.com',
        sentAt: serverTimestamp(),
      });

      // 3. Dispatch to users' notification collections
      const batchPromises = targetDocs.map(async (uDoc) => {
        const notifRef = collection(db, 'users', uDoc.id, 'notifications');
        return addDoc(notifRef, {
          title: title.trim(),
          body: body.trim(),
          type: category,
          actionRoute,
          isRead: false,
          createdAt: serverTimestamp(),
        });
      });

      await Promise.all(batchPromises);

      setSentSuccess(true);
      setTitle('');
      setBody('');
      setTimeout(() => setSentSuccess(false), 4000);
    } catch (err) {
      console.error(err);
      alert(`Broadcast failed: ${err.message}`);
    } finally {
      setIsSending(false);
    }
  };

  return (
    <div className="space-y-6 max-w-5xl">
      
      {/* Title */}
      <div>
        <h1 className="font-display font-extrabold text-2xl sm:text-3xl text-white">
          Push & Broadcast Notification Hub
        </h1>
        <p className="text-slate-400 text-xs sm:text-sm mt-0.5">
          Dispatch background mobile push alerts, promotional offers, and in-app updates to all customer devices.
        </p>
      </div>

      {sentSuccess && (
        <div className="p-4 rounded-2xl bg-emerald-500/20 border border-emerald-500/40 text-emerald-400 text-xs font-bold flex items-center gap-2 animate-fade-in">
          <CheckCircle2 className="w-5 h-5 shrink-0" />
          <span>Broadcast dispatched successfully! In-app notifications and push alerts delivered.</span>
        </div>
      )}

      {/* 1-Tap Preset Templates */}
      <div className="p-5 rounded-2xl bg-obsidian-card border border-obsidian-border">
        <label className="block text-xs font-bold text-white mb-2 flex items-center gap-1.5">
          <Sparkles className="w-4 h-4 text-brand-500" />
          <span>1-Tap Campaign Templates</span>
        </label>
        <div className="flex flex-wrap gap-2">
          {templates.map((t) => (
            <button
              key={t.name}
              type="button"
              onClick={() => handleApplyTemplate(t)}
              className="px-3 py-1.5 rounded-xl bg-obsidian-bg border border-obsidian-border hover:border-brand-500/50 text-xs font-semibold text-slate-300 hover:text-white transition-colors"
            >
              {t.name}
            </button>
          ))}
        </div>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6">
        
        {/* Left: Compose Form */}
        <div className="lg:col-span-7">
          <form onSubmit={handleBroadcast} className="p-6 rounded-3xl bg-obsidian-card border border-obsidian-border space-y-4">
            
            {/* Target Audience */}
            <div>
              <label className="block text-xs font-bold text-white mb-2">Target Audience</label>
              <div className="grid grid-cols-3 gap-2">
                {[
                  { role: 'users', label: 'All Customers' },
                  { role: 'admins', label: 'Admins & Staff' },
                  { role: 'all', label: 'Everyone (All)' },
                ].map((aud) => (
                  <button
                    key={aud.role}
                    type="button"
                    onClick={() => setTargetRole(aud.role)}
                    className={`py-2 px-3 rounded-xl border text-xs font-bold text-center transition-colors ${
                      targetRole === aud.role
                        ? 'bg-brand-500/20 border-brand-500 text-brand-400'
                        : 'bg-obsidian-bg border-obsidian-border text-slate-400 hover:text-white'
                    }`}
                  >
                    {aud.label}
                  </button>
                ))}
              </div>
            </div>

            {/* Title */}
            <div>
              <div className="flex justify-between items-center mb-1">
                <label className="text-xs font-bold text-slate-300">Push Title</label>
                <span className="text-[10px] text-slate-500">{title.length}/65</span>
              </div>
              <input
                type="text"
                required
                maxLength={65}
                placeholder="e.g. 50% Off Global eSIM Plans! ✈️"
                value={title}
                onChange={(e) => setTitle(e.target.value)}
                className="w-full px-4 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs placeholder:text-slate-500 focus:outline-none focus:border-brand-500"
              />
            </div>

            {/* Message Body */}
            <div>
              <div className="flex justify-between items-center mb-1">
                <label className="text-xs font-bold text-slate-300">Push Message Body</label>
                <span className="text-[10px] text-slate-500">{body.length}/250</span>
              </div>
              <textarea
                rows={3}
                required
                maxLength={250}
                placeholder="Type the message that will appear on lock screens and notifications..."
                value={body}
                onChange={(e) => setBody(e.target.value)}
                className="w-full px-4 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs placeholder:text-slate-500 focus:outline-none focus:border-brand-500 resize-none"
              />
            </div>

            {/* Deep Link */}
            <div>
              <label className="block text-xs font-bold text-slate-300 mb-1">On Tap Destination Route</label>
              <select
                value={actionRoute}
                onChange={(e) => setActionRoute(e.target.value)}
                className="w-full px-4 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs"
              >
                <option value="/esim">eSIM Marketplace (/esim)</option>
                <option value="/numbers">Virtual Numbers Store (/numbers)</option>
                <option value="/wallet">Wallet & Deposits (/wallet)</option>
                <option value="/referrals">Referrals Program (/referrals)</option>
                <option value="/compatibility">Device Compatibility (/compatibility)</option>
              </select>
            </div>

            <button
              type="submit"
              disabled={isSending}
              className="w-full py-3.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all flex items-center justify-center gap-2 shadow-lg shadow-brand-500/20 active:scale-95 disabled:opacity-50 mt-4"
            >
              <Send className="w-4 h-4" />
              <span>{isSending ? 'Delivering...' : 'Send Broadcast Push Notification'}</span>
            </button>
          </form>
        </div>

        {/* Right: Live Interactive Mockup */}
        <div className="lg:col-span-5 space-y-4">
          <div className="p-6 rounded-3xl bg-obsidian-card border border-obsidian-border">
            <div className="flex items-center justify-between mb-4">
              <span className="text-xs font-bold text-brand-400 flex items-center gap-1.5">
                <Smartphone className="w-4 h-4 text-brand-500" /> Live Device Preview
              </span>
              <div className="flex gap-1 bg-obsidian-bg p-1 rounded-lg border border-obsidian-border text-[10px] font-bold">
                <button
                  type="button"
                  onClick={() => setPreviewMode('ios')}
                  className={`px-2 py-0.5 rounded ${previewMode === 'ios' ? 'bg-brand-500 text-black' : 'text-slate-400'}`}
                >
                  iOS
                </button>
                <button
                  type="button"
                  onClick={() => setPreviewMode('android')}
                  className={`px-2 py-0.5 rounded ${previewMode === 'android' ? 'bg-brand-500 text-black' : 'text-slate-400'}`}
                >
                  Android
                </button>
              </div>
            </div>

            {/* Simulated Banner */}
            {previewMode === 'ios' ? (
              <div className="p-4 rounded-2xl bg-white/10 backdrop-blur-md border border-white/15 text-left shadow-2xl">
                <div className="flex items-start gap-3">
                  <img src="/logo.png" alt="Simsdey" className="w-8 h-8 rounded-lg shrink-0" />
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center justify-between">
                      <span className="text-[11px] font-bold text-slate-300">Simsdey</span>
                      <span className="text-[10px] text-slate-400">now</span>
                    </div>
                    <div className="font-bold text-white text-xs truncate mt-0.5">
                      {title || 'Your Notification Title Here'}
                    </div>
                    <div className="text-[11px] text-slate-300 line-clamp-2 mt-0.5 leading-snug">
                      {body || 'Notification message content will be displayed here on user lock screens.'}
                    </div>
                  </div>
                </div>
              </div>
            ) : (
              <div className="p-4 rounded-xl bg-obsidian-bg border border-obsidian-border text-left shadow-lg">
                <div className="flex items-center gap-1.5 text-[10px] text-slate-400 mb-2">
                  <img src="/logo.png" alt="Simsdey" className="w-4 h-4 rounded" />
                  <span className="font-semibold text-slate-300">Simsdey Telecom</span>
                  <span>•</span>
                  <span>Just now</span>
                </div>
                <div className="font-bold text-white text-xs">
                  {title || 'Your Notification Title Here'}
                </div>
                <div className="text-[11px] text-slate-300 line-clamp-2 mt-0.5">
                  {body || 'Notification message content will be displayed here on user lock screens.'}
                </div>
              </div>
            )}

            <div className="mt-4 p-3 rounded-xl bg-obsidian-bg border border-obsidian-border text-[11px] text-slate-400 flex items-center justify-between">
              <span>Delivery Channel:</span>
              <span className="font-bold text-brand-400">FCM + In-App Socket</span>
            </div>
          </div>
        </div>

      </div>

    </div>
  );
}
