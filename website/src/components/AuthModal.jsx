import React, { useState, useEffect } from 'react';
import { useNavigate, Link } from 'react-router-dom';
import { 
  X, 
  Mail, 
  Lock, 
  User, 
  Gift, 
  AlertCircle, 
  ArrowRight, 
  Eye, 
  EyeOff, 
  Globe, 
  ChevronDown,
  CheckCircle2,
  ArrowLeft,
  KeyRound
} from 'lucide-react';
import { doc, getDoc } from 'firebase/firestore';
import { db } from '../firebase';
import { useAuth } from '../context/AuthContext';
import { ALL_COUNTRIES } from '../data/countries';

export default function AuthModal({ isOpen, onClose, initialMode = 'login' }) {
  const [isRegister, setIsRegister] = useState(initialMode === 'register');
  const [isForgotPassword, setIsForgotPassword] = useState(false);
  const [resetSuccess, setResetSuccess] = useState(false);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [fullName, setFullName] = useState('');
  const [primaryCountry, setPrimaryCountry] = useState('US');
  const [referralCode, setReferralCode] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [acceptedTerms, setAcceptedTerms] = useState(false);
  const [error, setError] = useState('');
  const [loading, setLoading] = useState(false);

  const { login, register, resetPassword } = useAuth();
  const navigate = useNavigate();

  useEffect(() => {
    setIsRegister(initialMode === 'register');
    setIsForgotPassword(false);
    setResetSuccess(false);
    setAcceptedTerms(false);
    setError('');
    if (isOpen) {
      try {
        const pendingRef =
          sessionStorage.getItem('simsdey_pending_ref') ||
          localStorage.getItem('simsdey_pending_ref');
        if (pendingRef && !pendingRef.toLowerCase().startsWith('pstk_')) {
          setReferralCode(pendingRef.toUpperCase());
        }
      } catch (_) {}
    }
  }, [isOpen, initialMode]);

  useEffect(() => {
    if (!isOpen) return undefined;
    const onKeyDown = (e) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, [isOpen, onClose]);

  if (!isOpen) return null;

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError('');
    setLoading(true);

    try {
      if (isForgotPassword) {
        if (!email.trim()) throw new Error('Please enter your email address');
        await resetPassword(email.trim());
        setResetSuccess(true);
      } else if (isRegister) {
        if (!fullName.trim()) throw new Error('Please enter your full name');
        if (!password || password.length < 8) {
          throw new Error('Password must be at least 8 characters long.');
        }
        if (!acceptedTerms) {
          throw new Error('Please accept the Terms & Conditions and Privacy Policy to continue.');
        }
        await register(email, password, fullName, referralCode, primaryCountry);
        onClose();
      } else {
        const cred = await login(email, password);
        // Redirect verified admins/superAdmins strictly based on Firestore role or custom claim
        let isAdminUser = false;
        try {
          const tokenRes = await cred.user.getIdTokenResult();
          const claimRole = String(tokenRes?.claims?.role || '').toLowerCase().trim();
          if (claimRole === 'admin' || claimRole === 'superadmin') {
            isAdminUser = true;
          } else {
            const userSnap = await getDoc(doc(db, 'users', cred.user.uid));
            const data = userSnap.exists() ? userSnap.data() : {};
            const docRole = String(data?.role || '').toLowerCase().trim();
            isAdminUser =
              docRole === 'admin' ||
              docRole === 'superadmin' ||
              data?.isAdmin === true;
          }
        } catch (_) {}

        onClose();
        if (isAdminUser) {
          navigate('/admin');
        }
      }
    } catch (err) {
      console.error(err);
      setError(err.message.replace('Firebase: ', ''));
    } finally {
      setLoading(false);
    }
  };

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-sm animate-fade-in"
      onClick={onClose}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="auth-modal-heading"
        onClick={(e) => e.stopPropagation()}
        className="bg-obsidian-card border border-obsidian-border rounded-3xl max-w-md w-full p-6 sm:p-8 relative shadow-2xl max-h-[90vh] overflow-y-auto"
      >
        
        {/* Close Button */}
        <button
          type="button"
          onClick={onClose}
          aria-label="Close sign in modal"
          className="absolute top-5 right-5 p-2 rounded-xl text-slate-300 hover:text-white hover:bg-obsidian-border transition-colors"
        >
          <X className="w-5 h-5" />
        </button>

        {/* Header */}
        <div className="text-center mb-6">
          <div className="w-12 h-12 rounded-2xl bg-brand-500/10 border border-brand-500/30 flex items-center justify-center mx-auto mb-3 shadow-lg shadow-brand-500/10">
            {isForgotPassword ? (
              <KeyRound className="w-6 h-6 text-brand-400" aria-hidden="true" />
            ) : (
              <img src="/logo.png" alt="Simsdey logo" className="w-8 h-8 rounded-lg" />
            )}
          </div>
          <h3 id="auth-modal-heading" className="font-display font-extrabold text-2xl text-white">
            {isForgotPassword
              ? 'Reset Password'
              : isRegister
              ? 'Join Simsdey'
              : 'Welcome Back'}
          </h3>
          <p className="text-xs text-slate-400 mt-1">
            {isForgotPassword
              ? "Enter your account email and we'll send you an instant reset link"
              : isRegister
              ? 'Get instant eSIM data & virtual numbers worldwide'
              : 'Sign in to access your wallet, eSIMs & phone numbers'}
          </p>
        </div>

        {/* Success Alert for Password Reset */}
        {isForgotPassword && resetSuccess && (
          <div className="mb-6 p-4 rounded-2xl bg-brand-500/10 border border-brand-500/30 text-center space-y-3">
            <div className="w-10 h-10 rounded-full bg-brand-500/20 text-brand-400 flex items-center justify-center mx-auto">
              <CheckCircle2 className="w-6 h-6" />
            </div>
            <h4 className="font-bold text-white text-sm">Check Your Inbox</h4>
            <p className="text-xs text-slate-300">
              We have sent a secure password reset link to <strong className="text-white font-mono">{email}</strong>. Please follow the instructions in the email to regain access.
            </p>
            <button
              type="button"
              onClick={() => {
                setIsForgotPassword(false);
                setResetSuccess(false);
                setError('');
              }}
              className="mt-2 w-full py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-bold text-xs hover:bg-brand-400 transition-colors"
            >
              Back to Sign In
            </button>
          </div>
        )}

        {/* Error Alert */}
        {error && (
          <div className="mb-4 p-3 rounded-xl bg-red-500/10 border border-red-500/30 flex items-center gap-2.5 text-xs text-red-400">
            <AlertCircle className="w-4 h-4 shrink-0" />
            <span>{error}</span>
          </div>
        )}

        {/* Form */}
        {(!isForgotPassword || !resetSuccess) && (
          <form onSubmit={handleSubmit} className="space-y-4">
            {isRegister && !isForgotPassword && (
              <div>
                <label htmlFor="auth-full-name" className="block text-xs font-semibold text-slate-200 mb-1.5">Full Name</label>
                <div className="relative">
                  <User className="w-4 h-4 text-slate-400 absolute left-3.5 top-3.5" aria-hidden="true" />
                  <input
                    id="auth-full-name"
                    type="text"
                    required
                    placeholder="e.g. Alex Traveler"
                    value={fullName}
                    onChange={(e) => setFullName(e.target.value)}
                    className="w-full pl-10 pr-4 py-3 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs placeholder:text-slate-400 focus:border-brand-500 focus:outline-none transition-colors"
                  />
                </div>
              </div>
            )}

            <div>
              <label htmlFor="auth-email" className="block text-xs font-semibold text-slate-200 mb-1.5">Email Address</label>
              <div className="relative">
                <Mail className="w-4 h-4 text-slate-400 absolute left-3.5 top-3.5" aria-hidden="true" />
                <input
                  id="auth-email"
                  type="email"
                  required
                  placeholder="you@domain.com"
                  value={email}
                  onChange={(e) => setEmail(e.target.value)}
                  className="w-full pl-10 pr-4 py-3 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs placeholder:text-slate-400 focus:border-brand-500 focus:outline-none transition-colors"
                />
              </div>
            </div>

            {!isForgotPassword && (
              <div>
                <div className="flex items-center justify-between mb-1.5">
                  <label htmlFor="auth-password" className="text-xs font-semibold text-slate-200">Password</label>
                  {!isRegister && (
                    <button
                      type="button"
                      onClick={() => {
                        setIsForgotPassword(true);
                        setError('');
                        setResetSuccess(false);
                      }}
                      className="text-[11px] text-brand-400 hover:text-brand-300 font-semibold transition-colors"
                    >
                      Forgot Password?
                    </button>
                  )}
                </div>
                <div className="relative">
                  <Lock className="w-4 h-4 text-slate-400 absolute left-3.5 top-3.5" aria-hidden="true" />
                  <input
                    id="auth-password"
                    type={showPassword ? 'text' : 'password'}
                    required
                    placeholder="••••••••"
                    value={password}
                    onChange={(e) => setPassword(e.target.value)}
                    className="w-full pl-10 pr-11 py-3 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs placeholder:text-slate-400 focus:border-brand-500 focus:outline-none transition-colors"
                  />
                  <button
                    type="button"
                    onClick={() => setShowPassword(!showPassword)}
                    className="absolute right-3.5 top-3.5 text-slate-400 hover:text-white transition-colors cursor-pointer"
                    aria-label={showPassword ? 'Hide password' : 'Show password'}
                  >
                    {showPassword ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                  </button>
                </div>
              </div>
            )}

            {isRegister && !isForgotPassword && (
              <div>
                <label htmlFor="auth-country" className="block text-xs font-semibold text-slate-200 mb-1.5">
                  Primary Country of Residence
                </label>
                <div className="relative">
                  <Globe className="w-4 h-4 text-slate-400 absolute left-3.5 top-3.5 pointer-events-none" aria-hidden="true" />
                  <select
                    id="auth-country"
                    value={primaryCountry}
                    onChange={(e) => setPrimaryCountry(e.target.value)}
                    className="w-full pl-10 pr-10 py-3 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs focus:border-brand-500 focus:outline-none transition-colors appearance-none cursor-pointer"
                  >
                    {ALL_COUNTRIES.map((c) => (
                      <option key={c.code} value={c.code} className="bg-obsidian-card text-white py-1">
                        {c.flag} {c.name} ({c.code})
                      </option>
                    ))}
                  </select>
                  <ChevronDown className="w-4 h-4 text-slate-400 absolute right-3.5 top-3.5 pointer-events-none" />
                </div>
              </div>
            )}

            {isRegister && !isForgotPassword && (
              <div>
                <label htmlFor="auth-referral-code" className="block text-xs font-semibold text-slate-200 mb-1.5">
                  Referral Code (Optional - $1.50 off $12+ eSIMs)
                </label>
                <div className="relative">
                  <Gift className="w-4 h-4 text-brand-500 absolute left-3.5 top-3.5" aria-hidden="true" />
                  <input
                    id="auth-referral-code"
                    type="text"
                    placeholder="e.g. SIMS9821"
                    value={referralCode}
                    onChange={(e) => setReferralCode(e.target.value.toUpperCase())}
                    className="w-full pl-10 pr-4 py-3 rounded-xl bg-obsidian-bg border border-brand-500/30 text-brand-400 text-xs placeholder:text-slate-400 focus:border-brand-500 focus:outline-none uppercase font-mono tracking-wider transition-colors"
                  />
                </div>
              </div>
            )}

            {isRegister && !isForgotPassword && (
              <div className="flex items-start gap-2.5 pt-1">
                <input
                  id="auth-accept-terms"
                  type="checkbox"
                  checked={acceptedTerms}
                  onChange={(e) => setAcceptedTerms(e.target.checked)}
                  className="mt-0.5 h-4 w-4 rounded border-obsidian-border bg-obsidian-bg text-brand-500 focus:ring-brand-500 cursor-pointer shrink-0"
                />
                <label htmlFor="auth-accept-terms" className="text-[11px] text-slate-300 leading-relaxed cursor-pointer">
                  I confirm I am at least 18 years old and agree to Simsdey&apos;s{' '}
                  <Link to="/terms" onClick={onClose} className="text-brand-400 underline hover:text-brand-300">
                    Terms &amp; Conditions
                  </Link>
                  ,{' '}
                  <Link to="/privacy" onClick={onClose} className="text-brand-400 underline hover:text-brand-300">
                    Privacy Policy
                  </Link>
                  , and{' '}
                  <Link to="/refund-policy" onClick={onClose} className="text-brand-400 underline hover:text-brand-300">
                    Refund Policy
                  </Link>
                  .
                </label>
              </div>
            )}

            <button
              type="submit"
              disabled={loading}
              className="w-full py-3.5 px-4 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-sm hover:bg-brand-400 transition-all flex items-center justify-center gap-2 shadow-lg shadow-brand-500/20 active:scale-95 disabled:opacity-50 mt-2"
            >
              {loading ? (
                <span className="w-5 h-5 border-2 border-black border-t-transparent rounded-full animate-spin"></span>
              ) : isForgotPassword ? (
                <>
                  <span>Send Reset Link</span>
                  <ArrowRight className="w-4 h-4" />
                </>
              ) : (
                <>
                  <span>{isRegister ? 'Create Free Account' : 'Sign In Now'}</span>
                  <ArrowRight className="w-4 h-4" />
                </>
              )}
            </button>

            {isForgotPassword && (
              <button
                type="button"
                onClick={() => {
                  setIsForgotPassword(false);
                  setError('');
                }}
                className="w-full py-2.5 text-xs font-bold text-slate-400 hover:text-white flex items-center justify-center gap-1.5 transition-colors"
              >
                <ArrowLeft className="w-3.5 h-3.5" />
                <span>Back to Sign In</span>
              </button>
            )}
          </form>
        )}

        {/* Switch Register/Login */}
        {!isForgotPassword && (
          <div className="text-center mt-6 pt-4 border-t border-obsidian-border/60">
            <p className="text-xs text-slate-400">
              {isRegister ? 'Already have an account?' : "Don't have an account yet?"}{' '}
              <button
                onClick={() => {
                  setIsRegister(!isRegister);
                  setError('');
                }}
                className="text-brand-400 font-bold hover:underline ml-1"
              >
                {isRegister ? 'Sign In' : 'Register for Free'}
              </button>
            </p>
          </div>
        )}

      </div>
    </div>
  );
}
