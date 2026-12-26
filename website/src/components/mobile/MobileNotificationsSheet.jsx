import React, { useState, useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import {
  Bell,
  X,
  Wallet,
  Cpu,
  Smartphone,
  MessageSquare,
  Headphones,
  Shield,
  CheckCheck,
} from 'lucide-react';
import {
  collection,
  query,
  where,
  onSnapshot,
  doc,
  writeBatch,
} from 'firebase/firestore';
import { db } from '../../firebase';
import { useAuth } from '../../context/AuthContext';

function getIconMeta(type = '') {
  switch (type.toLowerCase()) {
    case 'deposit':
      return { Icon: Wallet, color: 'text-emerald-400 bg-emerald-500/15' };
    case 'esim':
      return { Icon: Cpu, color: 'text-brand-400 bg-brand-500/15' };
    case 'number':
      return { Icon: Smartphone, color: 'text-sky-400 bg-sky-500/15' };
    case 'sms':
      return { Icon: MessageSquare, color: 'text-purple-400 bg-purple-500/15' };
    case 'support':
      return { Icon: Headphones, color: 'text-amber-400 bg-amber-500/15' };
    case 'security':
      return { Icon: Shield, color: 'text-orange-400 bg-orange-500/15' };
    default:
      return { Icon: Bell, color: 'text-brand-400 bg-brand-500/15' };
  }
}

function formatTimeAgo(rawDate) {
  if (!rawDate) return 'Just now';
  const dt = rawDate?.toDate ? rawDate.toDate() : new Date(rawDate);
  if (Number.isNaN(dt.getTime())) return 'Just now';
  const diffSec = Math.max(0, Math.floor((Date.now() - dt.getTime()) / 1000));
  if (diffSec < 60) return 'Just now';
  if (diffSec < 3600) return `${Math.floor(diffSec / 60)}m ago`;
  if (diffSec < 86400) return `${Math.floor(diffSec / 3600)}h ago`;
  const days = Math.floor(diffSec / 86400);
  if (days < 7) return `${days}d ago`;
  return dt.toLocaleDateString();
}

export function useNotificationsFeed() {
  const { currentUser } = useAuth();
  const [items, setItems] = useState([]);

  useEffect(() => {
    if (!currentUser?.uid) {
      setItems([]);
      return;
    }

    let userSubItems = [];
    let topLevelItems = [];

    const mergeAndSet = () => {
      const byId = new Map();
      [...userSubItems, ...topLevelItems].forEach((n) => {
        byId.set(n.id, n);
      });
      const merged = Array.from(byId.values()).sort((a, b) => {
        const ta = a.createdAt?.toMillis?.() || new Date(a.createdAt || 0).getTime() || 0;
        const tb = b.createdAt?.toMillis?.() || new Date(b.createdAt || 0).getTime() || 0;
        return tb - ta;
      });
      setItems(merged);
    };

    const unsubSub = onSnapshot(
      collection(db, 'users', currentUser.uid, 'notifications'),
      (snap) => {
        userSubItems = snap.docs.map((d) => ({
          id: d.id,
          _source: 'sub',
          ...d.data(),
        }));
        mergeAndSet();
      },
      () => {}
    );

    const unsubTop = onSnapshot(
      query(collection(db, 'notifications'), where('userId', '==', currentUser.uid)),
      (snap) => {
        topLevelItems = snap.docs.map((d) => ({
          id: d.id,
          _source: 'top',
          ...d.data(),
        }));
        mergeAndSet();
      },
      () => {}
    );

    return () => {
      unsubSub();
      unsubTop();
    };
  }, [currentUser?.uid]);

  const unreadCount = items.filter((n) => !n.isRead).length;

  const markAllAsRead = async () => {
    if (!currentUser?.uid) return;
    const unread = items.filter((n) => !n.isRead);
    if (unread.length === 0) return;

    try {
      const batch = writeBatch(db);
      unread.forEach((n) => {
        const ref =
          n._source === 'sub'
            ? doc(db, 'users', currentUser.uid, 'notifications', n.id)
            : doc(db, 'notifications', n.id);
        batch.update(ref, { isRead: true });
      });
      await batch.commit();
    } catch (_) {}
  };

  return { items, unreadCount, markAllAsRead };
}

/**
 * 1-to-1 Mobile Web mirror of Flutter's NotificationsSheet
 */
export default function MobileNotificationsSheet({ isOpen, onClose, feed }) {
  const navigate = useNavigate();

  if (!isOpen) return null;

  const { items = [], unreadCount = 0, markAllAsRead } = feed || {};

  const handleItemClick = (item) => {
    onClose();
    const route = item.actionRoute;
    if (!route) return;
    if (route === '/my-numbers' || route === '/numbers') navigate('/numbers');
    else if (route === '/wallet') navigate('/wallet');
    else if (route === '/referrals') navigate('/referrals');
    else if (route === '/esim' || route === '/my-esims') navigate('/esim');
  };

  return (
    <div
      className="fixed inset-0 z-50 flex items-end justify-center bg-black/80 backdrop-blur-sm animate-fade-in"
      onClick={onClose}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-label="Notifications"
        className="w-full max-w-lg bg-[#131D31] border-t border-white/10 rounded-t-3xl shadow-2xl max-h-[78vh] flex flex-col overflow-hidden animate-slide-up"
        onClick={(e) => e.stopPropagation()}
      >
        {/* Drag handle */}
        <div className="flex justify-center pt-2.5 pb-1 shrink-0">
          <div className="w-10 h-1 rounded-full bg-white/20" />
        </div>

        {/* Header */}
        <div className="px-5 py-3 border-b border-white/10 flex items-center justify-between shrink-0">
          <div className="flex items-center gap-2.5">
            <Bell className="w-5 h-5 text-brand-400" />
            <h3 className="font-display font-bold text-lg text-white">Notifications</h3>
          </div>
          <div className="flex items-center gap-2">
            {unreadCount > 0 && (
              <button
                type="button"
                onClick={markAllAsRead}
                className="px-2.5 py-1 rounded-lg text-[11px] font-bold text-brand-400 hover:bg-brand-500/10 flex items-center gap-1"
              >
                <CheckCheck className="w-3.5 h-3.5" />
                Mark all read
              </button>
            )}
            <button
              type="button"
              onClick={onClose}
              aria-label="Close notifications"
              className="p-1.5 rounded-xl text-slate-400 hover:text-white hover:bg-white/10"
            >
              <X className="w-5 h-5" />
            </button>
          </div>
        </div>

        {/* List */}
        <div className="flex-1 overflow-y-auto divide-y divide-white/5">
          {items.length === 0 ? (
            <div className="py-14 px-6 text-center">
              <div className="w-12 h-12 rounded-2xl bg-white/5 text-slate-400 flex items-center justify-center mx-auto mb-3">
                <Bell className="w-6 h-6" />
              </div>
              <h4 className="font-bold text-sm text-white">No Notifications Yet</h4>
              <p className="text-xs text-slate-400 mt-1 max-w-xs mx-auto leading-relaxed">
                Real-time updates about your wallet, eSIMs, and virtual lines will appear here.
              </p>
            </div>
          ) : (
            items.map((item) => {
              const { Icon, color } = getIconMeta(item.type);
              return (
                <button
                  key={item.id}
                  type="button"
                  onClick={() => handleItemClick(item)}
                  className={`w-full text-left px-5 py-3.5 flex items-start gap-3 transition-colors hover:bg-white/5 ${
                    !item.isRead ? 'bg-brand-500/5' : ''
                  }`}
                >
                  <div className={`w-9 h-9 rounded-xl flex items-center justify-center shrink-0 ${color}`}>
                    <Icon className="w-4 h-4" />
                  </div>
                  <div className="flex-1 min-w-0">
                    <div className="flex items-center justify-between gap-2">
                      <span className="text-xs font-bold text-white truncate">
                        {item.title || 'Update'}
                      </span>
                      <span className="text-[10px] text-slate-400 shrink-0">
                        {formatTimeAgo(item.createdAt)}
                      </span>
                    </div>
                    <p className="text-[11px] text-slate-300 mt-0.5 leading-relaxed line-clamp-2">
                      {item.body || ''}
                    </p>
                  </div>
                  {!item.isRead && (
                    <span className="w-2 h-2 rounded-full bg-brand-500 shrink-0 mt-1.5" />
                  )}
                </button>
              );
            })
          )}
        </div>
      </div>
    </div>
  );
}
