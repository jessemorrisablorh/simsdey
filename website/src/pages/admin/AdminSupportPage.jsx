import React, { useState, useEffect, useRef } from 'react';
import { 
  Headphones, 
  Search, 
  Send, 
  User, 
  CheckCircle2, 
  Clock, 
  MessageSquare, 
  RefreshCw,
  ShieldCheck,
  Check,
  Sparkles,
  ExternalLink,
  ChevronRight
} from 'lucide-react';
import { 
  collection, 
  doc, 
  onSnapshot, 
  addDoc, 
  setDoc, 
  updateDoc, 
  serverTimestamp, 
  query, 
  orderBy 
} from 'firebase/firestore';
import { db } from '../../firebase';
import { useAuth } from '../../context/AuthContext';

export default function AdminSupportPage() {
  const { currentUser, userProfile } = useAuth();
  const [sessions, setSessions] = useState([]);
  const [loadingSessions, setLoadingSessions] = useState(true);
  const [selectedUserId, setSelectedUserId] = useState(null);
  const [messages, setMessages] = useState([]);
  const [loadingMessages, setLoadingMessages] = useState(false);
  const [replyText, setReplyText] = useState('');
  const [isSending, setIsSending] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const [filterStatus, setFilterStatus] = useState('all'); // 'all', 'open', 'resolved'

  const messagesEndRef = useRef(null);

  // 1. Stream all support chat sessions (Matches Flutter firestore.watchAllSupportChats())
  useEffect(() => {
    const q = query(collection(db, 'support_chats'), orderBy('lastMessageAt', 'desc'));
    const unsub = onSnapshot(q, (snap) => {
      const list = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      setSessions(list);
      setLoadingSessions(false);

      // Auto-select first session if none selected
      if (!selectedUserId && list.length > 0) {
        setSelectedUserId(list[0].id);
      }
    }, (err) => {
      console.warn('Support sessions stream:', err);
      setLoadingSessions(false);
    });

    return () => unsub();
  }, []);

  // 2. Stream messages for the currently selected session
  useEffect(() => {
    if (!selectedUserId) {
      setMessages([]);
      return;
    }

    setLoadingMessages(true);
    const messagesRef = collection(db, 'support_chats', selectedUserId, 'messages');
    const q = query(messagesRef, orderBy('timestamp', 'asc'));

    const unsub = onSnapshot(q, (snap) => {
      const list = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
      setMessages(list);
      setLoadingMessages(false);
      setTimeout(() => {
        messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
      }, 100);
    }, (err) => {
      console.warn('Messages stream error:', err);
      setLoadingMessages(false);
    });

    return () => unsub();
  }, [selectedUserId]);

  const activeSession = sessions.find((s) => s.id === selectedUserId);

  // Handle sending admin reply
  const handleSendReply = async (e) => {
    e?.preventDefault();
    if (!replyText.trim() || !selectedUserId || isSending) return;

    const textToSend = replyText.trim();
    setReplyText('');
    setIsSending(true);

    try {
      const adminName = userProfile?.fullName || currentUser?.displayName || 'Support Admin';
      const adminId = currentUser?.uid || 'admin-saas';

      const messagesRef = collection(db, 'support_chats', selectedUserId, 'messages');
      await addDoc(messagesRef, {
        userId: selectedUserId,
        senderId: adminId,
        senderName: adminName,
        senderRole: 'admin',
        text: textToSend,
        timestamp: serverTimestamp(),
        isRead: false,
      });

      // Update parent session metadata
      const sessionRef = doc(db, 'support_chats', selectedUserId);
      await setDoc(sessionRef, {
        lastMessage: textToSend,
        lastMessageAt: serverTimestamp(),
        unreadCount: 0,
        status: 'open',
      }, { merge: true });

      setTimeout(() => {
        messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
      }, 100);
    } catch (err) {
      console.error('Failed to send admin reply:', err);
      alert('Failed to deliver reply: ' + err.message);
    } finally {
      setIsSending(false);
    }
  };

  const handleToggleStatus = async (status) => {
    if (!selectedUserId) return;
    try {
      const sessionRef = doc(db, 'support_chats', selectedUserId);
      await updateDoc(sessionRef, { status });
    } catch (err) {
      console.error(err);
    }
  };

  // Filter sessions by search query and status
  const filteredSessions = sessions.filter((s) => {
    const q = searchQuery.toLowerCase();
    const matchesSearch = 
      (s.userName && s.userName.toLowerCase().includes(q)) ||
      (s.userEmail && s.userEmail.toLowerCase().includes(q)) ||
      (s.lastMessage && s.lastMessage.toLowerCase().includes(q)) ||
      s.id.toLowerCase().includes(q);

    if (filterStatus === 'all') return matchesSearch;
    return matchesSearch && (s.status || 'open') === filterStatus;
  });

  const formatTime = (ts) => {
    if (!ts) return '';
    try {
      const date = ts.toDate ? ts.toDate() : new Date(ts);
      return date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
    } catch (_) {
      return '';
    }
  };

  const formatDate = (ts) => {
    if (!ts) return '';
    try {
      const date = ts.toDate ? ts.toDate() : new Date(ts);
      return date.toLocaleDateString([], { month: 'short', day: 'numeric' });
    } catch (_) {
      return '';
    }
  };

  return (
    <div className="space-y-6">
      {/* Top Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <div className="inline-flex items-center gap-2 px-3 py-1 rounded-full bg-brand-500/10 border border-brand-500/30 text-brand-400 text-xs font-bold uppercase tracking-wider mb-2">
            <Headphones className="w-3.5 h-3.5" />
            Live Customer Care Center
          </div>
          <h1 className="font-display font-extrabold text-2xl sm:text-3xl text-white">
            Customer Support & Live Inquiries
          </h1>
          <p className="text-slate-400 text-xs sm:text-sm mt-1">
            Real-time two-way messaging synchronized with the Simsdey mobile app customer care stream.
          </p>
        </div>

        <div className="flex items-center gap-2">
          <span className="px-3 py-1.5 rounded-full bg-emerald-500/10 border border-emerald-500/30 text-emerald-400 text-xs font-bold flex items-center gap-2">
            <span className="w-2 h-2 rounded-full bg-emerald-400 animate-pulse" />
            <span>Live Firestore Chat Stream</span>
          </span>
        </div>
      </div>

      {/* Main Chat Grid (Master-Detail matching Flutter AdminSupportScreen) */}
      <div className="bg-obsidian-card border border-obsidian-border rounded-3xl overflow-hidden shadow-2xl grid grid-cols-1 lg:grid-cols-12 min-h-[620px] max-h-[780px]">
        
        {/* Left Column: Sessions List (4 cols) */}
        <div className="lg:col-span-4 border-r border-obsidian-border flex flex-col h-full bg-[#080B14]">
          {/* Search & Filter Header */}
          <div className="p-4 border-b border-obsidian-border space-y-3">
            <div className="relative">
              <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-3" />
              <input
                type="text"
                placeholder="Search customer name or email..."
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                className="w-full pl-10 pr-4 py-2 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs placeholder:text-slate-500 focus:outline-none focus:border-brand-500 font-medium"
              />
            </div>

            <div className="flex gap-1.5 p-1 bg-obsidian-surface rounded-xl border border-obsidian-border/50 text-[11px] font-bold">
              {['all', 'open', 'resolved'].map((st) => (
                <button
                  key={st}
                  onClick={() => setFilterStatus(st)}
                  className={`flex-1 py-1.5 rounded-lg capitalize transition-colors ${
                    filterStatus === st
                      ? 'bg-brand-500 text-obsidian-bg font-extrabold shadow-sm'
                      : 'text-slate-400 hover:text-white'
                  }`}
                >
                  {st}
                </button>
              ))}
            </div>
          </div>

          {/* Session List */}
          <div className="flex-1 overflow-y-auto divide-y divide-obsidian-border/40">
            {loadingSessions ? (
              <div className="py-20 text-center text-slate-400 text-xs">
                <RefreshCw className="w-6 h-6 animate-spin mx-auto mb-2 text-brand-400" />
                <span>Loading customer conversations...</span>
              </div>
            ) : filteredSessions.length === 0 ? (
              <div className="py-20 text-center px-4 text-slate-400 text-xs">
                <MessageSquare className="w-8 h-8 text-slate-600 mx-auto mb-2" />
                <p className="font-bold text-slate-300">No support tickets found</p>
                <p className="text-[11px] text-slate-500 mt-1">Customer inquiries from the app will appear here instantly.</p>
              </div>
            ) : (
              filteredSessions.map((session) => {
                const isSelected = session.id === selectedUserId;
                const unread = Number(session.unreadCount || 0);

                return (
                  <button
                    key={session.id}
                    onClick={() => setSelectedUserId(session.id)}
                    className={`w-full p-4 text-left transition-all flex items-start gap-3 cursor-pointer ${
                      isSelected
                        ? 'bg-brand-500/10 border-l-4 border-l-brand-500'
                        : 'hover:bg-obsidian-surface/60'
                    }`}
                  >
                    <div className="w-10 h-10 rounded-2xl bg-obsidian-surface border border-obsidian-border flex items-center justify-center text-brand-400 font-extrabold text-sm shrink-0">
                      {session.userName ? session.userName.charAt(0).toUpperCase() : 'U'}
                    </div>

                    <div className="flex-1 min-w-0">
                      <div className="flex items-center justify-between gap-1">
                        <span className="font-extrabold text-xs text-white truncate">
                          {session.userName || 'Customer ' + session.id.substring(0, 6)}
                        </span>
                        <span className="text-[10px] text-slate-500 font-mono shrink-0">
                          {formatTime(session.lastMessageAt) || formatDate(session.lastMessageAt)}
                        </span>
                      </div>

                      {session.userEmail && (
                        <p className="text-[10px] text-slate-400 truncate">
                          {session.userEmail}
                        </p>
                      )}

                      <p className="text-[11px] text-slate-400 truncate mt-1">
                        {session.lastMessage || 'No messages yet'}
                      </p>

                      <div className="flex items-center gap-2 mt-2">
                        <span
                          className={`text-[9px] px-2 py-0.5 rounded-full font-extrabold uppercase ${
                            session.status === 'resolved'
                              ? 'bg-slate-800 text-slate-400'
                              : 'bg-emerald-500/20 text-emerald-400 border border-emerald-500/30'
                          }`}
                        >
                          {session.status || 'open'}
                        </span>

                        {unread > 0 && (
                          <span className="px-2 py-0.5 rounded-full bg-brand-500 text-obsidian-bg text-[10px] font-extrabold ml-auto animate-pulse">
                            {unread} new
                          </span>
                        )}
                      </div>
                    </div>
                  </button>
                );
              })
            )}
          </div>
        </div>

        {/* Right Column: Chat Thread & Reply Box (8 cols) */}
        <div className="lg:col-span-8 flex flex-col h-full bg-[#06080F]">
          {activeSession ? (
            <>
              {/* Active Conversation Header */}
              <div className="p-4 sm:p-5 border-b border-obsidian-border bg-obsidian-card/60 flex items-center justify-between">
                <div className="flex items-center gap-3">
                  <div className="w-10 h-10 rounded-2xl bg-brand-500/20 border border-brand-500/40 flex items-center justify-center text-brand-400 font-extrabold">
                    {activeSession.userName ? activeSession.userName.charAt(0).toUpperCase() : 'U'}
                  </div>
                  <div>
                    <div className="flex items-center gap-2">
                      <h2 className="text-sm font-extrabold text-white">
                        {activeSession.userName || 'Customer Inquirer'}
                      </h2>
                      <span className="text-[10px] font-mono px-2 py-0.5 rounded bg-obsidian-surface text-slate-400">
                        UID: {activeSession.id.substring(0, 8)}...
                      </span>
                    </div>
                    <span className="text-xs text-slate-400 mt-0.5 block">
                      {activeSession.userEmail || 'Active Mobile App User'}
                    </span>
                  </div>
                </div>

                <div className="flex items-center gap-2">
                  {activeSession.status === 'resolved' ? (
                    <button
                      onClick={() => handleToggleStatus('open')}
                      className="px-3 py-1.5 rounded-xl bg-obsidian-surface border border-obsidian-border hover:border-brand-500 text-xs font-bold text-white transition-all flex items-center gap-1.5"
                    >
                      <RefreshCw className="w-3.5 h-3.5 text-brand-400" />
                      <span>Reopen Ticket</span>
                    </button>
                  ) : (
                    <button
                      onClick={() => handleToggleStatus('resolved')}
                      className="px-3 py-1.5 rounded-xl bg-emerald-500/10 border border-emerald-500/30 hover:bg-emerald-500/20 text-xs font-bold text-emerald-400 transition-all flex items-center gap-1.5"
                    >
                      <CheckCircle2 className="w-3.5 h-3.5" />
                      <span>Mark Resolved</span>
                    </button>
                  )}
                </div>
              </div>

              {/* Messages Bubble Area */}
              <div className="flex-1 p-5 sm:p-6 overflow-y-auto space-y-4">
                {loadingMessages ? (
                  <div className="py-20 text-center text-slate-400 text-xs">
                    <RefreshCw className="w-6 h-6 animate-spin mx-auto mb-2 text-brand-400" />
                    <span>Loading message thread...</span>
                  </div>
                ) : messages.length === 0 ? (
                  <div className="py-20 text-center text-slate-400 text-xs">
                    <MessageSquare className="w-8 h-8 text-slate-600 mx-auto mb-2" />
                    <p className="font-bold text-slate-300">No message history yet</p>
                    <p className="text-[11px] text-slate-500 mt-1">Send a welcome message or direct assistance reply below.</p>
                  </div>
                ) : (
                  messages.map((msg) => {
                    const isFromAdmin = msg.senderRole === 'admin';

                    return (
                      <div
                        key={msg.id}
                        className={`flex flex-col ${isFromAdmin ? 'items-end' : 'items-start'}`}
                      >
                        <div className="flex items-center gap-1.5 mb-1 text-[10px] text-slate-500">
                          <span className="font-bold text-slate-400">
                            {isFromAdmin ? (msg.senderName || 'Support Admin') : (msg.senderName || 'Customer')}
                          </span>
                          <span>•</span>
                          <span>{formatTime(msg.timestamp)}</span>
                        </div>

                        <div
                          className={`max-w-md sm:max-w-lg p-3.5 rounded-2xl text-xs sm:text-sm leading-relaxed shadow-md ${
                            isFromAdmin
                              ? 'bg-brand-500 text-obsidian-bg font-semibold rounded-br-none'
                              : 'bg-obsidian-surface border border-obsidian-border text-white rounded-bl-none'
                          }`}
                        >
                          {msg.text}
                        </div>
                      </div>
                    );
                  })
                )}
                <div ref={messagesEndRef} />
              </div>

              {/* Reply Input Form */}
              <form onSubmit={handleSendReply} className="p-4 border-t border-obsidian-border bg-obsidian-card">
                <div className="flex items-center gap-3">
                  <input
                    type="text"
                    value={replyText}
                    onChange={(e) => setReplyText(e.target.value)}
                    placeholder="Type an official reply to the customer (press Enter to send)..."
                    disabled={isSending}
                    className="flex-1 px-4 py-3 rounded-2xl bg-obsidian-bg border border-obsidian-border text-white text-xs sm:text-sm placeholder:text-slate-500 focus:outline-none focus:border-brand-500"
                  />
                  <button
                    type="submit"
                    disabled={!replyText.trim() || isSending}
                    className="px-6 py-3.5 rounded-2xl bg-brand-500 text-obsidian-bg font-extrabold text-xs sm:text-sm hover:bg-brand-400 transition-all flex items-center gap-2 shadow-lg shadow-brand-500/20 active:scale-95 disabled:opacity-50 cursor-pointer shrink-0"
                  >
                    {isSending ? (
                      <RefreshCw className="w-4 h-4 animate-spin" />
                    ) : (
                      <Send className="w-4 h-4" />
                    )}
                    <span>Send Reply</span>
                  </button>
                </div>
              </form>
            </>
          ) : (
            <div className="flex-1 flex flex-col items-center justify-center p-8 text-center text-slate-400 text-xs">
              <Headphones className="w-12 h-12 text-slate-600 mb-3" />
              <h3 className="text-base font-extrabold text-white">No Conversation Selected</h3>
              <p className="max-w-sm text-slate-500 mt-1">
                Select a user ticket from the list on the left to review customer messages and send real-time replies.
              </p>
            </div>
          )}
        </div>

      </div>
    </div>
  );
}
