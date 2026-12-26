import React, { useState, useEffect, useRef } from 'react';
import { 
  MessageSquare, 
  X, 
  Send, 
  Headphones, 
  Sparkles, 
  Check, 
  ShieldCheck, 
  ChevronDown,
  Minimize2
} from 'lucide-react';
import { 
  collection, 
  doc, 
  onSnapshot, 
  addDoc, 
  setDoc, 
  serverTimestamp, 
  query, 
  orderBy,
  increment 
} from 'firebase/firestore';
import { db } from '../firebase';
import { useAuth } from '../context/AuthContext';

export default function FloatingSupportChat({ isOpen, setIsOpen }) {
  const { currentUser, userProfile } = useAuth();
  const [messages, setMessages] = useState([]);
  const [newMessage, setNewMessage] = useState('');
  const [isSending, setIsSending] = useState(false);
  const [unreadCount, setUnreadCount] = useState(0);
  const messagesEndRef = useRef(null);

  // Compute or retrieve persistent session ID (authenticated UID or stored guest ID)
  const getSessionId = () => {
    if (currentUser?.uid) return currentUser.uid;
    let guestId = localStorage.getItem('simsdey_support_guest_id');
    if (!guestId) {
      guestId = 'guest_' + Math.random().toString(36).substring(2, 10);
      localStorage.setItem('simsdey_support_guest_id', guestId);
    }
    return guestId;
  };

  const sessionId = getSessionId();

  // Listen to messages in real time
  useEffect(() => {
    if (!sessionId) return;

    const messagesRef = collection(db, 'support_chats', sessionId, 'messages');
    const q = query(messagesRef, orderBy('timestamp', 'asc'));

    const unsubscribe = onSnapshot(q, (snapshot) => {
      const list = snapshot.docs.map((d) => ({ id: d.id, ...d.data() }));
      setMessages(list);

      // Track unread if chat is closed and an admin message arrives
      if (!isOpen && list.length > 0) {
        const last = list[list.length - 1];
        if (last.senderRole === 'admin') {
          setUnreadCount((prev) => prev + 1);
        }
      }

      setTimeout(() => {
        messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
      }, 100);
    }, (err) => {
      console.warn('[SupportChat] Messages listener notice:', err);
    });

    return () => unsubscribe();
  }, [sessionId, isOpen]);

  // Reset unread count when chat opens
  useEffect(() => {
    if (isOpen) {
      setUnreadCount(0);
      setTimeout(() => {
        messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
      }, 150);
    }
  }, [isOpen]);

  const handleSendMessage = async (e) => {
    e?.preventDefault();
    if (!newMessage.trim() || isSending) return;

    const text = newMessage.trim();
    setNewMessage('');
    setIsSending(true);

    try {
      const userName = userProfile?.fullName || currentUser?.displayName || 'Customer';
      const userEmail = currentUser?.email || 'guest@simsdey.com';

      const messagesRef = collection(db, 'support_chats', sessionId, 'messages');
      await addDoc(messagesRef, {
        userId: sessionId,
        senderId: sessionId,
        senderName: userName,
        senderRole: 'user',
        text: text,
        timestamp: serverTimestamp(),
        isRead: false,
      });

      // Update parent session for admin dashboard visibility
      const sessionRef = doc(db, 'support_chats', sessionId);
      await setDoc(sessionRef, {
        userId: sessionId,
        userName: userName,
        userEmail: userEmail,
        lastMessage: text,
        lastMessageAt: serverTimestamp(),
        unreadCountAdmin: increment(1),
        status: 'open',
        source: 'website',
      }, { merge: true });

      setTimeout(() => {
        messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
      }, 100);
    } catch (err) {
      console.error('[SupportChat] Send error:', err);
    } finally {
      setIsSending(false);
    }
  };

  if (!isOpen) return null;

  return (
    <div className="fixed bottom-24 right-4 sm:right-6 z-50 w-[calc(100vw-2rem)] sm:w-[380px] h-[520px] max-h-[80vh] rounded-3xl bg-[#090D16] border border-obsidian-border shadow-2xl flex flex-col overflow-hidden animate-slide-up backdrop-blur-xl">
      {/* Chat Window Header */}
      <div className="px-5 py-4 bg-gradient-to-r from-[#0F172A] to-[#1E293B] border-b border-obsidian-border flex items-center justify-between">
        <div className="flex items-center gap-3">
          <div className="relative">
            <div className="w-10 h-10 rounded-2xl bg-brand-500/20 border border-brand-500/40 text-brand-400 flex items-center justify-center font-bold shadow-inner">
              <Headphones className="w-5 h-5 text-brand-400" />
            </div>
            <span className="absolute -bottom-0.5 -right-0.5 w-3 h-3 rounded-full bg-brand-500 border-2 border-[#090D16] animate-pulse" />
          </div>
          <div>
            <div className="flex items-center gap-1.5">
              <h3 className="font-extrabold text-white text-sm">Simsdey Live Support</h3>
              <span className="px-1.5 py-0.2 rounded text-[10px] font-bold bg-brand-500/20 text-brand-400">Live</span>
            </div>
            <p className="text-[11px] text-slate-300">Support chat for orders &amp; billing</p>
          </div>
        </div>

        <button
          type="button"
          onClick={() => setIsOpen(false)}
          className="p-1.5 rounded-xl text-slate-400 hover:text-white hover:bg-white/10 transition-colors"
          aria-label="Close live chat"
        >
          <X className="w-5 h-5" />
        </button>
      </div>

      {/* Messages Thread */}
      <div className="flex-1 p-4 overflow-y-auto space-y-3 scrollbar-thin scrollbar-thumb-obsidian-border">
        {/* Welcome message */}
        <div className="flex items-start gap-2.5">
          <div className="w-7 h-7 rounded-full bg-brand-500/20 border border-brand-500/30 flex items-center justify-center shrink-0 text-brand-400 text-xs font-bold">
            S
          </div>
          <div className="p-3.5 rounded-2xl rounded-tl-sm bg-[#131B2E] border border-obsidian-border text-xs text-slate-200 max-w-[85%] leading-relaxed">
            <p className="font-semibold text-white mb-1">Hello! How can we help? 👋</p>
            <p className="text-slate-300">
              Need assistance with your travel eSIM, virtual phone number, SMS verification, or account balance? Message us anytime!
            </p>
          </div>
        </div>

        {messages.map((msg) => {
          const isUser = msg.senderRole === 'user' || msg.senderId === sessionId;
          const time = msg.timestamp?.toDate
            ? msg.timestamp.toDate().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })
            : 'Just now';

          return (
            <div
              key={msg.id}
              className={`flex flex-col ${isUser ? 'items-end' : 'items-start'}`}
            >
              <div
                className={`p-3.5 rounded-2xl text-xs max-w-[82%] leading-relaxed ${
                  isUser
                    ? 'rounded-tr-sm bg-brand-500 text-obsidian-bg font-semibold shadow-md shadow-brand-500/10'
                    : 'rounded-tl-sm bg-[#131B2E] border border-obsidian-border text-slate-200'
                }`}
              >
                {!isUser && (
                  <span className="block text-[10px] font-bold text-brand-400 uppercase tracking-wider mb-0.5">
                    {msg.senderName || 'Support Agent'}
                  </span>
                )}
                <p className="whitespace-pre-wrap">{msg.text}</p>
              </div>
              <span className="text-[10px] text-slate-400 mt-1 px-1">{time}</span>
            </div>
          );
        })}

        <div ref={messagesEndRef} />
      </div>

      {/* Message Input Footer */}
      <form onSubmit={handleSendMessage} className="p-3 bg-[#0F172A] border-t border-obsidian-border flex items-center gap-2">
        <label htmlFor="support-chat-input" className="sr-only">
          Write a support message
        </label>
        <input
          id="support-chat-input"
          type="text"
          value={newMessage}
          onChange={(e) => setNewMessage(e.target.value)}
          placeholder="Type your message here..."
          className="flex-1 px-3.5 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs placeholder:text-slate-400 focus:border-brand-500 focus:outline-none transition-colors"
        />
        <button
          type="submit"
          disabled={!newMessage.trim() || isSending}
          className="px-3.5 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold hover:bg-brand-400 transition-all disabled:opacity-50 flex items-center justify-center shrink-0 shadow-md shadow-brand-500/20 active:scale-95"
          aria-label="Send message"
        >
          <Send className="w-4 h-4" />
        </button>
      </form>
    </div>
  );
}
