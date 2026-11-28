import React, { useState, useEffect } from 'react';
import { 
  Users, 
  Search, 
  ShieldCheck, 
  DollarSign, 
  Ban, 
  CheckCircle, 
  Edit, 
  X, 
  Plus, 
  Minus,
  Eye,
  ExternalLink,
  ChevronRight,
  UserCheck
} from 'lucide-react';
import { collection, onSnapshot, doc, updateDoc } from 'firebase/firestore';
import { db } from '../../firebase';
import AdminUserDetailsModal from '../../components/AdminUserDetailsModal';

export default function AdminUsersPage() {
  const [users, setUsers] = useState([]);
  const [search, setSearch] = useState('');
  const [selectedUser, setSelectedUser] = useState(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const unsub = onSnapshot(collection(db, 'users'), (snap) => {
      const list = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      list.sort((a, b) => {
        const timeA = a.createdAt?.seconds ? a.createdAt.seconds * 1000 : new Date(a.createdAt || 0).getTime();
        const timeB = b.createdAt?.seconds ? b.createdAt.seconds * 1000 : new Date(b.createdAt || 0).getTime();
        return timeB - timeA;
      });
      setUsers(list);
      setLoading(false);
    }, (err) => {
      console.warn('Users stream error:', err);
      setLoading(false);
    });

    return () => unsub();
  }, []);

  const filteredUsers = users.filter((u) => {
    const q = search.toLowerCase();
    return (
      (u.fullName && u.fullName.toLowerCase().includes(q)) ||
      (u.email && u.email.toLowerCase().includes(q)) ||
      (u.role && u.role.toLowerCase().includes(q)) ||
      (u.id && u.id.toLowerCase().includes(q))
    );
  });

  const toggleUserStatus = async (user, e) => {
    if (e) e.stopPropagation();
    try {
      const newStatus = user.status === 'suspended' ? 'active' : 'suspended';
      await updateDoc(doc(db, 'users', user.id), { status: newStatus });
    } catch (err) {
      alert(err.message);
    }
  };

  return (
    <div className="space-y-6">
      
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="font-display font-extrabold text-2xl sm:text-3xl text-white flex items-center gap-2.5">
            <Users className="w-7 h-7 text-brand-400" />
            <span>Customer Accounts & Audit</span>
          </h1>
          <p className="text-slate-400 text-xs sm:text-sm mt-0.5">
            Tap on any user to view their complete profile, live wallet balance, active telecom services, and audit log.
          </p>
        </div>

        {/* Search */}
        <div className="relative w-full sm:w-72">
          <Search className="w-4 h-4 text-slate-400 absolute left-3 top-3" />
          <input
            type="text"
            placeholder="Search by name, email, UID..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="w-full pl-9 pr-3 py-2 rounded-xl bg-obsidian-card border border-obsidian-border text-white text-xs placeholder:text-slate-500 focus:outline-none focus:border-brand-500"
          />
        </div>
      </div>

      {/* Users Table */}
      <div className="rounded-3xl bg-obsidian-card border border-obsidian-border overflow-hidden shadow-xl">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead className="bg-obsidian-bg/80 text-slate-400 font-bold uppercase tracking-wider text-[10px] border-b border-obsidian-border">
              <tr>
                <th className="p-4">Customer Details</th>
                <th className="p-4">Corridor & Role</th>
                <th className="p-4">KYC / Identity</th>
                <th className="p-4">Status</th>
                <th className="p-4">Referral Code</th>
                <th className="p-4 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-obsidian-border/60 text-slate-200">
              {loading ? (
                <tr>
                  <td colSpan="6" className="p-8 text-center text-slate-400">
                    Loading registered customer accounts...
                  </td>
                </tr>
              ) : filteredUsers.length === 0 ? (
                <tr>
                  <td colSpan="6" className="p-8 text-center text-slate-400">
                    No users matching search query.
                  </td>
                </tr>
              ) : (
                filteredUsers.map((u) => {
                  const isKyc = u.verificationStatus === 'verified' || u.isVerified;
                  const isSuspended = u.status === 'suspended';

                  return (
                    <tr
                      key={u.id}
                      onClick={() => setSelectedUser(u)}
                      className="hover:bg-obsidian-cardHover transition-colors cursor-pointer group"
                    >
                      <td className="p-4">
                        <div className="flex items-center gap-3">
                          <div className="w-9 h-9 rounded-xl bg-brand-500/10 border border-brand-500/30 flex items-center justify-center text-brand-400 font-bold text-xs shrink-0 group-hover:scale-105 transition-transform">
                            {(u.fullName || u.email || 'U').substring(0, 2).toUpperCase()}
                          </div>
                          <div>
                            <div className="font-bold text-white group-hover:text-brand-400 transition-colors flex items-center gap-1.5">
                              <span>{u.fullName || 'Anonymous Customer'}</span>
                            </div>
                            <div className="text-[11px] text-slate-400 font-mono mt-0.5">{u.email}</div>
                          </div>
                        </div>
                      </td>

                      <td className="p-4">
                        <div className="flex items-center gap-1.5">
                          <span className="font-semibold text-slate-300">{u.country || 'GH'}</span>
                          <span>•</span>
                          <span className={`px-2 py-0.5 rounded text-[10px] font-bold uppercase ${
                            u.role === 'admin' ? 'bg-orange-500/20 text-orange-400' : 'bg-brand-500/10 text-brand-400'
                          }`}>
                            {u.role || 'customer'}
                          </span>
                        </div>
                      </td>

                      <td className="p-4">
                        <span className={`px-2 py-0.5 rounded text-[10px] font-bold uppercase border ${
                          isKyc
                            ? 'bg-blue-500/10 text-blue-400 border-blue-500/30'
                            : 'bg-amber-500/10 text-amber-400 border-amber-500/30'
                        }`}>
                          {isKyc ? 'Verified' : 'Pending'}
                        </span>
                      </td>

                      <td className="p-4">
                        <span className={`px-2.5 py-1 rounded-full text-[10px] font-extrabold uppercase border ${
                          isSuspended
                            ? 'bg-red-500/10 text-red-400 border-red-500/30'
                            : 'bg-emerald-500/10 text-emerald-400 border-emerald-500/30'
                        }`}>
                          {isSuspended ? 'Suspended' : 'Active'}
                        </span>
                      </td>

                      <td className="p-4 font-mono font-bold text-brand-400">
                        {u.referralCode || '—'}
                      </td>

                      <td className="p-4 text-right">
                        <button
                          onClick={(e) => {
                            e.stopPropagation();
                            setSelectedUser(u);
                          }}
                          className="px-3 py-1.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all shadow-md shadow-brand-500/10 inline-flex items-center gap-1.5 active:scale-95"
                        >
                          <Eye className="w-3.5 h-3.5" />
                          <span>View Details</span>
                        </button>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </div>

      {/* Comprehensive Matching User Details Modal (Overview, Services & Full Audit) */}
      {selectedUser && (
        <AdminUserDetailsModal
          user={selectedUser}
          onClose={() => setSelectedUser(null)}
          onUserUpdated={(updated) => {
            setSelectedUser(updated);
            setUsers((prev) => prev.map((u) => (u.id === updated.id ? { ...u, ...updated } : u)));
          }}
        />
      )}

    </div>
  );
}
