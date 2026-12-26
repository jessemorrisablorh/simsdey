import React, { useState, useEffect } from 'react';
import { collection, query, where, onSnapshot, orderBy } from 'firebase/firestore';
import { db } from '../firebase';
import { useAuth } from '../context/AuthContext';
import { X, QrCode, Wifi, Clock, ChevronRight } from 'lucide-react';
import { formatDataAllowance } from '../utils/formatters';
import ESimInstallModal from './ESimInstallModal';

/**
 * MyEsimsModal
 * Web implementation of Flutter:
 * lib/features/esim/screens/my_esims_screen.dart
 */
export default function MyEsimsModal({ isOpen, onClose }) {
  const { currentUser } = useAuth();
  const [orders, setOrders] = useState([]);
  const [isLoading, setIsLoading] = useState(true);
  const [selectedOrder, setSelectedOrder] = useState(null);

  useEffect(() => {
    if (!isOpen || !currentUser) {
      setOrders([]);
      setIsLoading(false);
      return;
    }

    setIsLoading(true);
    const q = query(
      collection(db, 'esim_orders'),
      where('userId', '==', currentUser.uid)
    );

    const unsubscribe = onSnapshot(q, (snapshot) => {
      const list = snapshot.docs.map((doc) => ({
        id: doc.id,
        ...doc.data(),
      }));
      // Sort client-side by purchasedAt descending
      list.sort((a, b) => {
        const timeA = a.purchasedAt?.toMillis?.() || new Date(a.purchasedAt || 0).getTime() || 0;
        const timeB = b.purchasedAt?.toMillis?.() || new Date(b.purchasedAt || 0).getTime() || 0;
        return timeB - timeA;
      });
      setOrders(list);
      setIsLoading(false);
    }, (err) => {
      console.error('[MyEsimsModal] Snapshot error:', err);
      setIsLoading(false);
    });

    return () => unsubscribe();
  }, [isOpen, currentUser]);

  if (!isOpen) return null;

  return (
    <>
    <div
      className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-md animate-fade-in"
      onClick={onClose}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="my-esims-heading"
        className="bg-obsidian-surface border border-obsidian-border rounded-[28px] max-w-xl w-full p-6 sm:p-7 relative shadow-2xl max-h-[85vh] flex flex-col"
        onClick={(e) => e.stopPropagation()}
      >
          {/* Header */}
          <div className="flex items-center justify-between pb-4 border-b border-obsidian-border/70 shrink-0">
            <div className="flex items-center gap-3">
              <div className="p-2.5 rounded-xl bg-brand-500/10 text-brand-400 border border-brand-500/20">
                <QrCode className="w-5 h-5" aria-hidden="true" />
              </div>
              <div>
                <h3 id="my-esims-heading" className="font-extrabold text-white text-base sm:text-lg">
                  My eSIMs
                </h3>
                <p className="text-xs text-slate-300 mt-0.5">
                  Manage your active profiles and QR install codes
                </p>
              </div>
            </div>
            <button
              type="button"
              onClick={onClose}
              aria-label="Close My eSIMs modal"
              className="p-2 rounded-xl text-slate-300 hover:text-white hover:bg-obsidian-card transition-colors"
            >
              <X className="w-5 h-5" />
            </button>
          </div>

          {/* Orders List */}
          <div className="mt-4 flex-1 overflow-y-auto space-y-3 pr-1">
            {isLoading ? (
              <div className="py-16 text-center text-slate-400 text-xs">
                Loading your eSIM orders...
              </div>
            ) : orders.length === 0 ? (
              <div className="py-16 text-center">
                <div className="w-12 h-12 rounded-2xl bg-slate-800 text-slate-400 flex items-center justify-center mx-auto mb-3">
                  <QrCode className="w-6 h-6" />
                </div>
                <h4 className="font-bold text-white text-sm">No eSIM plans yet</h4>
                <p className="text-xs text-slate-400 mt-1 max-w-xs mx-auto">
                  Browse destinations in the store to get high-speed mobile data for your travels.
                </p>
              </div>
            ) : (
              orders.map((order) => {
                const allowance = formatDataAllowance(order.dataAllowanceMb);
                return (
                  <div
                    key={order.id}
                    className="p-4 rounded-2xl bg-obsidian-card border border-obsidian-border hover:border-brand-500/40 transition-all flex items-center justify-between gap-4"
                  >
                    <div className="flex-1 min-w-0">
                      <div className="flex items-center gap-2">
                        <span className="font-bold text-white text-sm truncate">
                          {order.planName || 'eSIM Data Package'}
                        </span>
                        <span className="px-2 py-0.5 rounded-full text-[10px] font-extrabold bg-emerald-500/20 text-emerald-400 border border-emerald-500/30 uppercase">
                          {order.status || 'Active'}
                        </span>
                      </div>
                      <div className="flex items-center gap-3 text-xs text-slate-400 mt-1.5 flex-wrap">
                        <span className="font-semibold text-brand-400">{allowance}</span>
                        <span>•</span>
                        <span>{order.validityDays} Days</span>
                        <span>•</span>
                        <span className="font-mono text-[11px] text-slate-400">ICCID: {order.iccid ? `${order.iccid.slice(0, 10)}...` : 'N/A'}</span>
                      </div>
                    </div>

                    <button
                      onClick={() => setSelectedOrder(order)}
                      className="px-3.5 py-2 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-colors shrink-0 flex items-center gap-1.5"
                    >
                      <QrCode className="w-3.5 h-3.5" />
                      <span>Install eSIM</span>
                    </button>
                  </div>
                );
              })
            )}
          </div>

          {/* Footer */}
          <div className="mt-4 pt-4 border-t border-obsidian-border/70 shrink-0">
            <button
              onClick={onClose}
              className="w-full py-2.5 px-4 rounded-xl bg-obsidian-card hover:bg-slate-800 text-slate-300 font-bold text-xs transition-colors"
            >
              Close
            </button>
          </div>
        </div>
      </div>

      {/* Sub-modal: Install Dialog */}
      {selectedOrder && (
        <ESimInstallModal
          isOpen={Boolean(selectedOrder)}
          onClose={() => setSelectedOrder(null)}
          order={selectedOrder}
        />
      )}
    </>
  );
}
