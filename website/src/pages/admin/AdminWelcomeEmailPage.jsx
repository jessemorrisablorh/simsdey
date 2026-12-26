import React, { useEffect, useMemo, useState } from 'react';
import {
  Mail,
  Key,
  Save,
  Send,
  CheckCircle2,
  AlertCircle,
  Eye,
  EyeOff,
  RotateCcw,
  Sparkles,
  Zap,
} from 'lucide-react';
import { useAuth } from '../../context/AuthContext';
import {
  DEFAULT_WELCOME_EMAIL_TEMPLATE,
  saveWelcomeEmailTemplate,
  subscribeToProviderConfigs,
  subscribeToWelcomeEmailTemplate,
  testProviderCredentials,
  updateProviderConfigInFirestore,
} from '../../services/providerConfigService';

const VARIABLE_TOKENS = [
  { token: '{{fullName}}', label: 'Full Name' },
  { token: '{{firstName}}', label: 'First Name' },
  { token: '{{email}}', label: 'User Email' },
  { token: '{{referralCode}}', label: 'Referral Code' },
];

export default function AdminWelcomeEmailPage() {
  const { currentUser } = useAuth();

  const [template, setTemplate] = useState(DEFAULT_WELCOME_EMAIL_TEMPLATE);
  const [hasLoadedTemplate, setHasLoadedTemplate] = useState(false);

  const [brevoKey, setBrevoKey] = useState('');
  const [obscureKey, setObscureKey] = useState(true);
  const [isSavingKey, setIsSavingKey] = useState(false);
  const [isTestingKey, setIsTestingKey] = useState(false);
  const [keyFeedback, setKeyFeedback] = useState(null);

  const [isSavingTemplate, setIsSavingTemplate] = useState(false);
  const [saveSuccessMsg, setSaveSuccessMsg] = useState('');
  const [saveErrorMsg, setSaveErrorMsg] = useState('');

  const [testRecipient, setTestRecipient] = useState(currentUser?.email || '');
  const [isSendingTest, setIsSendingTest] = useState(false);
  const [testEmailResult, setTestEmailResult] = useState(null);

  useEffect(() => {
    if (!testRecipient && currentUser?.email) {
      setTestRecipient(currentUser.email);
    }
  }, [currentUser?.email]);

  useEffect(() => {
    const unsubTpl = subscribeToWelcomeEmailTemplate((data) => {
      if (!hasLoadedTemplate) {
        setTemplate(data);
        setHasLoadedTemplate(true);
      }
    });
    const unsubProv = subscribeToProviderConfigs((configs) => {
      const brevoCfg = configs.find((c) => c.providerName === 'brevo' || c.id === 'prov-brevo');
      if (brevoCfg?.apiKey) {
        setBrevoKey((prev) => prev || brevoCfg.apiKey);
      }
    });
    return () => {
      unsubTpl();
      unsubProv();
    };
  }, [hasLoadedTemplate]);

  const previewData = useMemo(() => {
    const sampleVars = {
      '{{fullName}}': currentUser?.displayName || 'Kwame Mensah',
      '{{firstName}}': (currentUser?.displayName || 'Kwame').split(/\s+/)[0],
      '{{email}}': testRecipient || currentUser?.email || 'kwame@example.com',
      '{{referralCode}}': 'SIMS-KWAME',
    };
    const applyVars = (str) => {
      let out = String(str || '');
      Object.entries(sampleVars).forEach(([k, v]) => {
        out = out.split(k).join(v);
      });
      return out;
    };
    return {
      subject: applyVars(template.subject),
      headline: applyVars(template.headline),
      paragraphs: applyVars(template.messageBody).split(/\r?\n/),
      ctaText: applyVars(template.ctaText),
      footerNote: applyVars(template.footerNote),
    };
  }, [template, currentUser?.displayName, currentUser?.email, testRecipient]);

  const handleInsertToken = (token) => {
    setTemplate((prev) => ({
      ...prev,
      messageBody: `${prev.messageBody}${prev.messageBody.endsWith(' ') || prev.messageBody.endsWith('\n') || !prev.messageBody ? '' : ' '}${token}`,
    }));
  };

  const handleSaveBrevoKey = async () => {
    const clean = brevoKey.trim();
    if (!clean) {
      setKeyFeedback({ ok: false, message: 'Paste your Brevo API v3 key (starts with xkeysib-).' });
      return;
    }
    setIsSavingKey(true);
    setKeyFeedback(null);
    try {
      await updateProviderConfigInFirestore('prov-brevo', {
        providerName: 'brevo',
        displayName: 'Brevo Transactional Email API',
        serviceType: 'email',
        status: 'active',
        apiKey: clean,
        isDefault: true,
      });
      setKeyFeedback({ ok: true, message: 'Brevo API key saved & synced to server proxy.' });
    } catch (err) {
      setKeyFeedback({ ok: false, message: err?.message || 'Failed to save Brevo API key.' });
    } finally {
      setIsSavingKey(false);
    }
  };

  const handleTestBrevoKey = async () => {
    setIsTestingKey(true);
    setKeyFeedback(null);
    try {
      const res = await testProviderCredentials(
        { providerName: 'brevo', displayName: 'Brevo Transactional Email API' },
        brevoKey.trim(),
        ''
      );
      setKeyFeedback({ ok: res.success, message: res.message });
    } finally {
      setIsTestingKey(false);
    }
  };

  const handleSaveTemplate = async (e) => {
    e.preventDefault();
    setIsSavingTemplate(true);
    setSaveSuccessMsg('');
    setSaveErrorMsg('');
    try {
      await saveWelcomeEmailTemplate(template);
      setSaveSuccessMsg('Welcome email draft saved! All new signups on Web & Mobile will receive this email.');
      setTimeout(() => setSaveSuccessMsg(''), 5000);
    } catch (err) {
      setSaveErrorMsg(err?.message || 'Failed to save welcome email template.');
    } finally {
      setIsSavingTemplate(false);
    }
  };

  const handleSendTestEmail = async () => {
    if (!currentUser) return;
    setIsSendingTest(true);
    setTestEmailResult(null);
    try {
      const token = await currentUser.getIdToken();
      const res = await fetch('/api/proxy.php?action=send_welcome_email', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          testMode: true,
          toEmail: testRecipient.trim(),
          apiKey: brevoKey.trim() || undefined,
          templateOverride: template,
        }),
      });
      const json = await res.json().catch(() => ({}));
      setTestEmailResult({
        ok: Boolean(res.ok && json.status),
        message: json.message || (res.ok ? 'Test email sent!' : `Failed (HTTP ${res.status})`),
      });
    } catch (err) {
      setTestEmailResult({ ok: false, message: err?.message || 'Network error sending test email.' });
    } finally {
      setIsSendingTest(false);
    }
  };

  return (
    <div className="space-y-6 max-w-6xl">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="font-display font-extrabold text-2xl sm:text-3xl text-white">
            Welcome Email Automation (Brevo)
          </h1>
          <p className="text-slate-400 text-xs sm:text-sm mt-1">
            Draft and customize the welcome email automatically sent to every new Web, iOS, and Android signup.
          </p>
        </div>

        <label className="inline-flex items-center gap-3 px-4 py-2.5 rounded-2xl bg-obsidian-card border border-obsidian-border cursor-pointer self-start sm:self-auto">
          <input
            type="checkbox"
            checked={Boolean(template.enabled)}
            onChange={(e) => setTemplate((prev) => ({ ...prev, enabled: e.target.checked }))}
            className="w-4 h-4 accent-brand-500 rounded cursor-pointer"
          />
          <span className="text-xs font-extrabold text-white">
            {template.enabled ? 'Auto-Send Enabled' : 'Auto-Send Paused'}
          </span>
        </label>
      </div>

      {/* Brevo API Connection Card */}
      <div className="p-5 sm:p-6 rounded-3xl bg-obsidian-card border border-obsidian-border space-y-4">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-xl bg-brand-500/10 border border-brand-500/30 flex items-center justify-center text-brand-400">
              <Key className="w-5 h-5" />
            </div>
            <div>
              <h2 className="text-sm font-extrabold text-white">Brevo Transactional API Key</h2>
              <p className="text-xs text-slate-400">
                Free tier: 300 emails/day • From Brevo Dashboard → SMTP &amp; API → API Keys (starts with <code className="text-brand-400">xkeysib-</code>)
              </p>
            </div>
          </div>
        </div>

        <div className="flex flex-col sm:flex-row gap-3">
          <div className="relative flex-1">
            <input
              type={obscureKey ? 'password' : 'text'}
              value={brevoKey}
              onChange={(e) => setBrevoKey(e.target.value)}
              placeholder="xkeysib-..."
              className="w-full pl-4 pr-11 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs font-mono placeholder:text-slate-500 focus:outline-none focus:border-brand-500"
            />
            <button
              type="button"
              onClick={() => setObscureKey((v) => !v)}
              aria-label={obscureKey ? 'Show Brevo key' : 'Hide Brevo key'}
              className="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-white cursor-pointer"
            >
              {obscureKey ? <Eye className="w-4 h-4" /> : <EyeOff className="w-4 h-4" />}
            </button>
          </div>
          <button
            type="button"
            onClick={handleSaveBrevoKey}
            disabled={isSavingKey}
            className="px-4 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-colors cursor-pointer disabled:opacity-60"
          >
            {isSavingKey ? 'Saving...' : 'Save Key'}
          </button>
          <button
            type="button"
            onClick={handleTestBrevoKey}
            disabled={isTestingKey}
            className="px-4 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white font-bold text-xs hover:border-brand-500/50 transition-colors flex items-center justify-center gap-1.5 cursor-pointer disabled:opacity-60"
          >
            <Zap className="w-3.5 h-3.5 text-brand-400" />
            <span>{isTestingKey ? 'Testing...' : 'Test Connection'}</span>
          </button>
        </div>

        {keyFeedback && (
          <div
            className={`p-3 rounded-xl text-xs font-semibold flex items-center gap-2 border ${
              keyFeedback.ok
                ? 'bg-emerald-500/10 border-emerald-500/30 text-emerald-300'
                : 'bg-red-500/10 border-red-500/30 text-red-300'
            }`}
          >
            {keyFeedback.ok ? <CheckCircle2 className="w-4 h-4 shrink-0" /> : <AlertCircle className="w-4 h-4 shrink-0" />}
            <span>{keyFeedback.message}</span>
          </div>
        )}
      </div>

      {saveSuccessMsg && (
        <div className="p-4 rounded-2xl bg-emerald-500/15 border border-emerald-500/30 text-emerald-300 text-xs font-bold flex items-center gap-2">
          <CheckCircle2 className="w-4 h-4 shrink-0" />
          <span>{saveSuccessMsg}</span>
        </div>
      )}
      {saveErrorMsg && (
        <div className="p-4 rounded-2xl bg-red-500/15 border border-red-500/30 text-red-300 text-xs font-bold flex items-center gap-2">
          <AlertCircle className="w-4 h-4 shrink-0" />
          <span>{saveErrorMsg}</span>
        </div>
      )}

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
        {/* Left: Template Editor */}
        <form
          onSubmit={handleSaveTemplate}
          className="lg:col-span-7 p-6 rounded-3xl bg-obsidian-card border border-obsidian-border space-y-4"
        >
          <div className="flex items-center justify-between">
            <h2 className="text-sm font-extrabold text-white flex items-center gap-2">
              <Mail className="w-4 h-4 text-brand-400" />
              <span>Welcome Email Draft</span>
            </h2>
            <button
              type="button"
              onClick={() => setTemplate(DEFAULT_WELCOME_EMAIL_TEMPLATE)}
              className="text-[11px] font-bold text-slate-400 hover:text-brand-400 flex items-center gap-1 cursor-pointer"
            >
              <RotateCcw className="w-3 h-3" />
              <span>Reset Default</span>
            </button>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <div>
              <label className="block text-[11px] font-bold text-slate-300 mb-1">Sender Name</label>
              <input
                type="text"
                required
                value={template.senderName}
                onChange={(e) => setTemplate((p) => ({ ...p, senderName: e.target.value }))}
                className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs focus:outline-none focus:border-brand-500"
              />
            </div>
            <div>
              <label className="block text-[11px] font-bold text-slate-300 mb-1">Sender Email (Brevo-verified)</label>
              <input
                type="email"
                required
                value={template.senderEmail}
                onChange={(e) => setTemplate((p) => ({ ...p, senderEmail: e.target.value }))}
                className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs focus:outline-none focus:border-brand-500"
              />
            </div>
            <div>
              <label className="block text-[11px] font-bold text-slate-300 mb-1">Reply-To Email</label>
              <input
                type="email"
                value={template.replyToEmail}
                onChange={(e) => setTemplate((p) => ({ ...p, replyToEmail: e.target.value }))}
                className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs focus:outline-none focus:border-brand-500"
              />
            </div>
          </div>

          <div>
            <label className="block text-[11px] font-bold text-slate-300 mb-1">Email Subject Line</label>
            <input
              type="text"
              required
              value={template.subject}
              onChange={(e) => setTemplate((p) => ({ ...p, subject: e.target.value }))}
              placeholder="Welcome to Simsdey, {{fullName}}!"
              className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs focus:outline-none focus:border-brand-500"
            />
          </div>

          <div>
            <label className="block text-[11px] font-bold text-slate-300 mb-1">Email Headline</label>
            <input
              type="text"
              value={template.headline}
              onChange={(e) => setTemplate((p) => ({ ...p, headline: e.target.value }))}
              placeholder="Your Global Connectivity Account Is Ready"
              className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs focus:outline-none focus:border-brand-500"
            />
          </div>

          <div>
            <div className="flex flex-wrap items-center justify-between gap-2 mb-1.5">
              <label className="text-[11px] font-bold text-slate-300">Message Body</label>
              <div className="flex flex-wrap gap-1.5">
                {VARIABLE_TOKENS.map((v) => (
                  <button
                    key={v.token}
                    type="button"
                    onClick={() => handleInsertToken(v.token)}
                    className="px-2 py-0.5 rounded-md bg-obsidian-surface border border-obsidian-border text-[10px] font-mono text-brand-400 hover:border-brand-500/60 cursor-pointer"
                    title={`Insert ${v.label}`}
                  >
                    + {v.token}
                  </button>
                ))}
              </div>
            </div>
            <textarea
              rows={9}
              required
              value={template.messageBody}
              onChange={(e) => setTemplate((p) => ({ ...p, messageBody: e.target.value }))}
              className="w-full px-3.5 py-3 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs leading-relaxed focus:outline-none focus:border-brand-500"
            />
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div>
              <label className="block text-[11px] font-bold text-slate-300 mb-1">Button Label (optional)</label>
              <input
                type="text"
                value={template.ctaText}
                onChange={(e) => setTemplate((p) => ({ ...p, ctaText: e.target.value }))}
                placeholder="Explore Simsdey Marketplace"
                className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs focus:outline-none focus:border-brand-500"
              />
            </div>
            <div>
              <label className="block text-[11px] font-bold text-slate-300 mb-1">Button URL</label>
              <input
                type="url"
                value={template.ctaUrl}
                onChange={(e) => setTemplate((p) => ({ ...p, ctaUrl: e.target.value }))}
                placeholder="https://simsdey.com/esim"
                className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs focus:outline-none focus:border-brand-500"
              />
            </div>
          </div>

          <div>
            <label className="block text-[11px] font-bold text-slate-300 mb-1">Footer Note</label>
            <input
              type="text"
              value={template.footerNote}
              onChange={(e) => setTemplate((p) => ({ ...p, footerNote: e.target.value }))}
              className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs focus:outline-none focus:border-brand-500"
            />
          </div>

          <button
            type="submit"
            disabled={isSavingTemplate}
            className="w-full py-3.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all flex items-center justify-center gap-2 shadow-lg shadow-brand-500/20 cursor-pointer disabled:opacity-60"
          >
            <Save className="w-4 h-4" />
            <span>{isSavingTemplate ? 'Saving Draft...' : 'Save Welcome Email Draft'}</span>
          </button>
        </form>

        {/* Right: Live Preview + Send Test */}
        <div className="lg:col-span-5 space-y-5">
          {/* Send Test Email Card */}
          <div className="p-5 rounded-3xl bg-obsidian-card border border-obsidian-border space-y-3">
            <div className="flex items-center gap-2 text-xs font-extrabold text-white">
              <Sparkles className="w-4 h-4 text-brand-400" />
              <span>Send a Live Test Email</span>
            </div>
            <div className="flex gap-2">
              <input
                type="email"
                value={testRecipient}
                onChange={(e) => setTestRecipient(e.target.value)}
                placeholder="you@example.com"
                className="flex-1 min-w-0 px-3.5 py-2.5 rounded-xl bg-obsidian-bg border border-obsidian-border text-white text-xs focus:outline-none focus:border-brand-500"
              />
              <button
                type="button"
                onClick={handleSendTestEmail}
                disabled={isSendingTest}
                className="px-4 py-2.5 rounded-xl bg-obsidian-surface border border-brand-500/50 text-brand-400 font-extrabold text-xs hover:bg-brand-500 hover:text-obsidian-bg transition-colors flex items-center gap-1.5 shrink-0 cursor-pointer disabled:opacity-60"
              >
                <Send className="w-3.5 h-3.5" />
                <span>{isSendingTest ? 'Sending...' : 'Send Test'}</span>
              </button>
            </div>
            {testEmailResult && (
              <div
                className={`p-3 rounded-xl text-xs font-semibold flex items-center gap-2 border ${
                  testEmailResult.ok
                    ? 'bg-emerald-500/10 border-emerald-500/30 text-emerald-300'
                    : 'bg-red-500/10 border-red-500/30 text-red-300'
                }`}
              >
                {testEmailResult.ok ? <CheckCircle2 className="w-4 h-4 shrink-0" /> : <AlertCircle className="w-4 h-4 shrink-0" />}
                <span>{testEmailResult.message}</span>
              </div>
            )}
          </div>

          {/* Live Branded Email Preview */}
          <div className="p-5 rounded-3xl bg-obsidian-card border border-obsidian-border space-y-3">
            <div className="flex items-center justify-between">
              <span className="text-xs font-extrabold text-white">Live Inbox Preview</span>
              <span className="text-[10px] font-mono text-slate-400">
                From: {template.senderName || 'Simsdey'} &lt;{template.senderEmail || 'jmorris547@gmail.com'}&gt;
              </span>
            </div>
            <div className="text-xs text-slate-300 bg-obsidian-bg px-3 py-2 rounded-xl border border-obsidian-border">
              <span className="text-slate-500 font-bold">Subject: </span>
              <span className="font-bold text-white">{previewData.subject}</span>
            </div>

            <div className="rounded-2xl bg-[#090D16] border border-obsidian-border overflow-hidden">
              <div className="px-5 py-4 bg-[#0F172A] border-b border-[#23354E] flex items-center gap-2">
                <span className="font-display font-extrabold text-base text-white">Simsdey</span>
                <span className="px-2 py-0.5 rounded-full bg-brand-500/15 text-brand-400 text-[9px] font-extrabold uppercase">
                  Global Connectivity
                </span>
              </div>
              <div className="p-5 bg-[#0F172A] space-y-3">
                {previewData.headline && (
                  <h3 className="text-base font-extrabold text-white leading-snug">
                    {previewData.headline}
                  </h3>
                )}
                <div className="space-y-1.5 text-xs text-slate-300 leading-relaxed">
                  {previewData.paragraphs.map((line, i) =>
                    line.trim() === '' ? (
                      <div key={i} className="h-2" />
                    ) : (
                      <p key={i}>{line}</p>
                    )
                  )}
                </div>
                {previewData.ctaText && (
                  <div className="pt-2">
                    <span className="inline-block px-4 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs">
                      {previewData.ctaText}
                    </span>
                  </div>
                )}
              </div>
              <div className="px-5 py-3 bg-[#090D16] border-t border-[#23354E] text-[10px] text-slate-500">
                {previewData.footerNote}
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
