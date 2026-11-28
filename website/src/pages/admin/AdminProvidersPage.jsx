import React, { useState, useEffect } from 'react';
import { 
  Server, 
  Key, 
  CheckCircle2, 
  XCircle, 
  AlertTriangle, 
  RefreshCw, 
  Plus, 
  Trash2, 
  PhoneCall, 
  ShieldCheck, 
  Globe, 
  Settings2,
  ExternalLink,
  Lock,
  Eye,
  EyeOff,
  Zap,
  Percent,
  Share2,
  Mail
} from 'lucide-react';
import { 
  DEFAULT_PROVIDER_CONFIGS, 
  subscribeToProviderConfigs, 
  subscribeToPhoneWithdrawalCountries,
  updatePhoneWithdrawalCountriesInFirestore,
  updateProviderConfigInFirestore,
  activateAllConfiguredProvidersInFirestore,
  testProviderCredentials,
  subscribeToAppDownloadLinks,
  updateAppDownloadLinks,
  subscribeToWithdrawalFeePercentage,
  updateWithdrawalFeePercentage,
  subscribeToSupportEmail,
  updateSupportEmail
} from '../../services/providerConfigService';
import { ALL_COUNTRIES } from '../../data/countries';

export default function AdminProvidersPage() {
  const [providers, setProviders] = useState(DEFAULT_PROVIDER_CONFIGS);
  const [phoneCountries, setPhoneCountries] = useState(['GH']);
  const [appLinks, setAppLinks] = useState({
    appStoreUrl: 'https://apps.apple.com/app/simsdey',
    playStoreUrl: 'https://play.google.com/store/apps/details?id=com.simsdey.app',
    instagramUrl: 'https://instagram.com',
    facebookUrl: 'https://facebook.com',
    xUrl: 'https://x.com',
  });
  const [isSavingAppLinks, setIsSavingAppLinks] = useState(false);
  const [appLinksSavedMsg, setAppLinksSavedMsg] = useState('');

  const [withdrawalFee, setWithdrawalFee] = useState(1.5);
  const [isSavingFee, setIsSavingFee] = useState(false);
  const [feeSavedMsg, setFeeSavedMsg] = useState('');

  const [supportEmail, setSupportEmail] = useState('support@simsdey.com');
  const [isSavingSupportEmail, setIsSavingSupportEmail] = useState(false);
  const [supportEmailSavedMsg, setSupportEmailSavedMsg] = useState('');

  const [selectedProvider, setSelectedProvider] = useState(null);
  const [editModalOpen, setEditModalOpen] = useState(false);
  const [addCountryModalOpen, setAddCountryModalOpen] = useState(false);
  const [countryToAdd, setCountryToAdd] = useState('US');

  // Edit Provider Form State
  const [editApiKey, setEditApiKey] = useState('');
  const [editApiSecret, setEditApiSecret] = useState('');
  const [editWebhook, setEditWebhook] = useState('');
  const [editStatus, setEditStatus] = useState('active');
  const [editIsDefault, setEditIsDefault] = useState(false);
  const [obscureSecret, setObscureSecret] = useState(true);

  // Testing & Saving State
  const [isTesting, setIsTesting] = useState(false);
  const [testResult, setTestResult] = useState(null);
  const [isSaving, setIsSaving] = useState(false);
  const [isActivatingAll, setIsActivatingAll] = useState(false);
  const [activateAllSuccessMsg, setActivateAllSuccessMsg] = useState('');

  // Subscribe to real-time Firestore configs
  useEffect(() => {
    const unsub1 = subscribeToProviderConfigs((configs) => {
      setProviders(configs);
    });
    const unsub2 = subscribeToPhoneWithdrawalCountries((countries) => {
      setPhoneCountries(countries);
    });
    const unsub3 = subscribeToAppDownloadLinks((links) => {
      if (links) setAppLinks((prev) => ({ ...prev, ...links }));
    });
    const unsub4 = subscribeToWithdrawalFeePercentage((fee) => {
      if (fee !== undefined) setWithdrawalFee(fee);
    });
    const unsub5 = subscribeToSupportEmail((email) => {
      if (email) setSupportEmail(email);
    });

    return () => {
      unsub1();
      unsub2();
      unsub3();
      unsub4();
      unsub5();
    };
  }, []);

  const handleSaveSupportEmail = async (e) => {
    e.preventDefault();
    if (!supportEmail.trim()) return;
    setIsSavingSupportEmail(true);
    setSupportEmailSavedMsg('');
    try {
      await updateSupportEmail(supportEmail.trim());
      setSupportEmailSavedMsg('Support email updated across web & mobile!');
      setTimeout(() => setSupportEmailSavedMsg(''), 4000);
    } catch (err) {
      alert('Failed to save support email: ' + err.message);
    } finally {
      setIsSavingSupportEmail(false);
    }
  };

  const handleSaveAppLinks = async (e) => {
    e.preventDefault();
    setIsSavingAppLinks(true);
    setAppLinksSavedMsg('');
    try {
      await updateAppDownloadLinks(appLinks);
      setAppLinksSavedMsg('App links & social media URLs updated globally!');
      setTimeout(() => setAppLinksSavedMsg(''), 4000);
    } catch (err) {
      alert('Failed to save download links: ' + err.message);
    } finally {
      setIsSavingAppLinks(false);
    }
  };

  const handleSaveFee = async (e) => {
    e.preventDefault();
    setIsSavingFee(true);
    setFeeSavedMsg('');
    try {
      await updateWithdrawalFeePercentage(withdrawalFee);
      setFeeSavedMsg('Withdrawal fee percentage saved globally!');
      setTimeout(() => setFeeSavedMsg(''), 4000);
    } catch (err) {
      alert('Failed to save withdrawal fee: ' + err.message);
    } finally {
      setIsSavingFee(false);
    }
  };

  const handleOpenEdit = (provider) => {
    setSelectedProvider(provider);
    setEditApiKey(provider.apiKey || '');
    setEditApiSecret(provider.apiSecret || '');
    setEditWebhook(provider.webhookEndpoint || '');
    setEditStatus(provider.status || 'active');
    setEditIsDefault(provider.isDefault || false);
    setTestResult(null);
    setEditModalOpen(true);
  };

  const handleTestConnection = async () => {
    if (!selectedProvider) return;
    setIsTesting(true);
    setTestResult(null);
    try {
      const result = await testProviderCredentials(
        selectedProvider,
        editApiKey,
        editApiSecret
      );
      setTestResult(result);
      if (result.success) {
        setEditStatus('active'); // Automatically switch to Active when test credentials verify!
      }
    } catch (e) {
      setTestResult({ success: false, message: e.message || 'Connection test failed.' });
    } finally {
      setIsTesting(false);
    }
  };

  const handleQuickToggleStatus = async (provider, newStatus) => {
    try {
      await updateProviderConfigInFirestore(provider.id, {
        status: newStatus,
      });
    } catch (err) {
      alert(`Failed to update ${provider.displayName} status: ${err.message}`);
    }
  };

  const handleActivateAllConfigured = async () => {
    setIsActivatingAll(true);
    setActivateAllSuccessMsg('');
    try {
      await activateAllConfiguredProvidersInFirestore();
      setActivateAllSuccessMsg('All armed provider gateways switched to Active (Production)!');
      setTimeout(() => setActivateAllSuccessMsg(''), 4000);
    } catch (err) {
      alert(`Failed to activate providers: ${err.message}`);
    } finally {
      setIsActivatingAll(false);
    }
  };

  const handleSaveConfig = async () => {
    if (!selectedProvider) return;
    setIsSaving(true);
    try {
      await updateProviderConfigInFirestore(selectedProvider.id, {
        apiKey: editApiKey.trim(),
        apiSecret: editApiSecret.trim(),
        webhookEndpoint: editWebhook.trim(),
        status: editStatus,
        isDefault: editIsDefault,
      });
      setEditModalOpen(false);
    } catch (err) {
      alert(`Failed to save provider config: ${err.message}`);
    } finally {
      setIsSaving(false);
    }
  };

  const handleAddPhoneCountry = async () => {
    if (!phoneCountries.includes(countryToAdd)) {
      const updated = [...phoneCountries, countryToAdd];
      setPhoneCountries(updated);
      await updatePhoneWithdrawalCountriesInFirestore(updated);
    }
    setAddCountryModalOpen(false);
  };

  const handleRemovePhoneCountry = async (code) => {
    if (code === 'GH') {
      alert('Ghana (GH) is the default Mobile Money corridor and cannot be removed.');
      return;
    }
    const updated = phoneCountries.filter((c) => c !== code);
    setPhoneCountries(updated);
    await updatePhoneWithdrawalCountriesInFirestore(updated);
  };

  return (
    <div className="space-y-8">
      {/* Page Title */}
      <div>
        <h1 className="text-2xl sm:text-3xl font-display font-extrabold text-white">
          Providers & API Keys
        </h1>
        <p className="text-sm text-slate-400 mt-1">
          Manage live carrier integrations, telecommunication API keys, webhooks, and payout country rules. Changes sync globally to mobile and web apps.
        </p>
      </div>

      {/* 1. Phone Number (Mobile Money) Payout Countries Card */}
      <div className="p-6 rounded-3xl bg-obsidian-card border border-amber-500/40 shadow-xl">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 mb-4">
          <div className="flex items-start gap-3">
            <div className="p-2.5 rounded-xl bg-amber-500/10 text-amber-400 border border-amber-500/30">
              <PhoneCall className="w-5 h-5" />
            </div>
            <div>
              <h2 className="text-base font-bold text-white">
                Phone Number (Mobile Money) Payout Countries
              </h2>
              <p className="text-xs text-slate-400 mt-0.5 max-w-xl">
                Users physically located or registered in these countries withdraw directly to their phone numbers via Mobile Money. All other countries withdraw to bank accounts.
              </p>
            </div>
          </div>

          <button
            onClick={() => setAddCountryModalOpen(true)}
            className="px-4 py-2 rounded-xl bg-amber-500 text-obsidian-bg font-extrabold text-xs hover:bg-amber-400 transition-all flex items-center gap-1.5 self-start sm:self-auto shadow-md shadow-amber-500/20"
          >
            <Plus className="w-4 h-4" />
            <span>Add Country</span>
          </button>
        </div>

        {/* Countries Badges */}
        <div className="flex flex-wrap gap-2.5 pt-2">
          {phoneCountries.map((code) => {
            const country = ALL_COUNTRIES.find((c) => c.code.toUpperCase() === code.toUpperCase()) || {
              name: code,
              flag: '🌐',
            };
            const isGhana = code === 'GH';

            return (
              <div
                key={code}
                className={`px-3 py-1.5 rounded-xl border flex items-center gap-2 text-xs font-bold ${
                  isGhana
                    ? 'bg-amber-500/15 border-amber-500 text-amber-300'
                    : 'bg-obsidian-surface border-obsidian-border text-white'
                }`}
              >
                <span className="text-base">{country.flag}</span>
                <span>
                  {country.name} ({code}) {isGhana && '• Default'}
                </span>
                {!isGhana && (
                  <button
                    onClick={() => handleRemovePhoneCountry(code)}
                    className="text-slate-400 hover:text-red-400 transition-colors ml-1"
                  >
                    <Trash2 className="w-3.5 h-3.5" />
                  </button>
                )}
              </div>
            );
          })}
        </div>
      </div>

      {/* 2. Global Wallet Withdrawal Fee Settings */}
      <div className="p-6 rounded-3xl bg-obsidian-card border border-brand-500/30 shadow-lg">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 pb-4 border-b border-obsidian-border/80">
          <div className="flex items-center gap-3">
            <div className="p-2.5 rounded-xl bg-brand-500/10 text-brand-400 border border-brand-500/30">
              <Percent className="w-5 h-5" />
            </div>
            <div>
              <h2 className="text-base font-bold text-white">
                Global Wallet Withdrawal Fee
              </h2>
              <p className="text-xs text-slate-400 mt-0.5 max-w-xl">
                Configure the percentage fee deducted from user wallet cashouts and bank/MoMo settlements across both mobile app and website.
              </p>
            </div>
          </div>

          {feeSavedMsg && (
            <span className="text-xs font-bold text-brand-400 bg-brand-500/10 px-3 py-1.5 rounded-xl border border-brand-500/30 animate-fade-in flex items-center gap-1.5">
              <CheckCircle2 className="w-4 h-4 text-brand-500" />
              {feeSavedMsg}
            </span>
          )}
        </div>

        <form onSubmit={handleSaveFee} className="mt-5 space-y-4">
          <div className="max-w-md">
            <label className="block text-xs font-bold text-slate-300 uppercase tracking-wider mb-2">
              Withdrawal Fee Percentage (%)
            </label>
            <div className="relative">
              <input
                type="number"
                step="0.1"
                min="0"
                max="50"
                value={withdrawalFee}
                onChange={(e) => setWithdrawalFee(parseFloat(e.target.value) || 0)}
                placeholder="1.5"
                className="w-full px-4 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-sm font-bold focus:border-brand-500 focus:outline-none pr-12"
              />
              <span className="absolute right-4 top-1/2 -translate-y-1/2 text-brand-400 font-extrabold text-sm pointer-events-none">
                %
              </span>
            </div>
            <p className="text-[11px] text-slate-400 mt-2">
              Current Fee: <span className="text-white font-bold">{withdrawalFee}%</span>. (e.g. On a $100 payout, user pays ${(100 * (withdrawalFee / 100)).toFixed(2)} in settlement fee).
            </p>
          </div>

          <div className="pt-2">
            <button
              type="submit"
              disabled={isSavingFee}
              className="px-6 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all flex items-center justify-center gap-2 shadow-md shadow-brand-500/20 active:scale-95 disabled:opacity-50"
            >
              {isSavingFee ? (
                <RefreshCw className="w-4 h-4 animate-spin" />
              ) : (
                <CheckCircle2 className="w-4 h-4" />
              )}
              <span>Save Withdrawal Fee</span>
            </button>
          </div>
        </form>
      </div>

      {/* 3. Platform Customer Support Email */}
      <div className="p-6 rounded-3xl bg-obsidian-card border border-obsidian-border shadow-lg">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 pb-4 border-b border-obsidian-border/80">
          <div className="flex items-center gap-3">
            <div className="p-2.5 rounded-xl bg-brand-500/10 text-brand-400 border border-brand-500/30">
              <Mail className="w-5 h-5" />
            </div>
            <div>
              <h2 className="text-base font-extrabold text-white">Platform Customer Support Email</h2>
              <p className="text-xs text-slate-400">
                Official contact email displayed in the website footer, mobile app help pages, and system notices.
              </p>
            </div>
          </div>

          {supportEmailSavedMsg && (
            <span className="text-xs font-bold text-brand-400 bg-brand-500/10 px-3 py-1.5 rounded-xl border border-brand-500/30 animate-fade-in flex items-center gap-1.5">
              <CheckCircle2 className="w-4 h-4 text-brand-500" />
              {supportEmailSavedMsg}
            </span>
          )}
        </div>

        <form onSubmit={handleSaveSupportEmail} className="mt-5 flex flex-col sm:flex-row items-center gap-3">
          <div className="relative flex-1 w-full">
            <Mail className="w-4 h-4 text-slate-400 absolute left-3.5 top-3.5 pointer-events-none" />
            <input
              type="email"
              required
              value={supportEmail}
              onChange={(e) => setSupportEmail(e.target.value)}
              placeholder="support@simsdey.com"
              className="w-full pl-10 pr-4 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-medium focus:border-brand-500 focus:outline-none"
            />
          </div>
          <button
            type="submit"
            disabled={isSavingSupportEmail}
            className="w-full sm:w-auto px-6 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all flex items-center justify-center gap-2 shadow-md shadow-brand-500/20 active:scale-95 disabled:opacity-50"
          >
            {isSavingSupportEmail ? (
              <RefreshCw className="w-4 h-4 animate-spin" />
            ) : (
              <CheckCircle2 className="w-4 h-4" />
            )}
            <span>Save Support Email</span>
          </button>
        </form>
      </div>

      {/* 4. Official App Download & Social Media Links */}
      <div className="p-6 rounded-3xl bg-obsidian-card border border-obsidian-border shadow-lg">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4 pb-4 border-b border-obsidian-border/80">
          <div className="flex items-center gap-3">
            <div className="p-2.5 rounded-xl bg-brand-500/10 text-brand-400 border border-brand-500/30">
              <Globe className="w-5 h-5" />
            </div>
            <div>
              <h2 className="text-base font-bold text-white">
                Official App Download & Social Media Links
              </h2>
              <p className="text-xs text-slate-400 mt-0.5 max-w-xl">
                Configure destination URLs for app store downloads and social media channels (Instagram, Facebook, X) displayed on the website and app.
              </p>
            </div>
          </div>

          {appLinksSavedMsg && (
            <span className="text-xs font-bold text-brand-400 bg-brand-500/10 px-3 py-1.5 rounded-xl border border-brand-500/30 animate-fade-in flex items-center gap-1.5">
              <CheckCircle2 className="w-4 h-4 text-brand-500" />
              {appLinksSavedMsg}
            </span>
          )}
        </div>

        <form onSubmit={handleSaveAppLinks} className="mt-5 space-y-4">
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label className="block text-xs font-bold text-slate-300 uppercase tracking-wider mb-2 flex items-center gap-2">
                <span>Apple App Store URL</span>
              </label>
              <input
                type="url"
                value={appLinks.appStoreUrl || ''}
                onChange={(e) => setAppLinks({ ...appLinks, appStoreUrl: e.target.value })}
                placeholder="https://apps.apple.com/app/simsdey"
                className="w-full px-4 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-medium focus:border-brand-500 focus:outline-none"
              />
            </div>

            <div>
              <label className="block text-xs font-bold text-slate-300 uppercase tracking-wider mb-2 flex items-center gap-2">
                <span>Google Play Store URL</span>
              </label>
              <input
                type="url"
                value={appLinks.playStoreUrl || ''}
                onChange={(e) => setAppLinks({ ...appLinks, playStoreUrl: e.target.value })}
                placeholder="https://play.google.com/store/apps/details?id=com.simsdey.app"
                className="w-full px-4 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-medium focus:border-brand-500 focus:outline-none"
              />
            </div>

            <div>
              <label className="block text-xs font-bold text-slate-300 uppercase tracking-wider mb-2 flex items-center gap-2">
                <span>Instagram Profile URL</span>
              </label>
              <input
                type="url"
                value={appLinks.instagramUrl || ''}
                onChange={(e) => setAppLinks({ ...appLinks, instagramUrl: e.target.value })}
                placeholder="https://instagram.com/simsdey"
                className="w-full px-4 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-medium focus:border-brand-500 focus:outline-none"
              />
            </div>

            <div>
              <label className="block text-xs font-bold text-slate-300 uppercase tracking-wider mb-2 flex items-center gap-2">
                <span>Facebook Page URL</span>
              </label>
              <input
                type="url"
                value={appLinks.facebookUrl || ''}
                onChange={(e) => setAppLinks({ ...appLinks, facebookUrl: e.target.value })}
                placeholder="https://facebook.com/simsdey"
                className="w-full px-4 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-medium focus:border-brand-500 focus:outline-none"
              />
            </div>

            <div className="md:col-span-2">
              <label className="block text-xs font-bold text-slate-300 uppercase tracking-wider mb-2 flex items-center gap-2">
                <span>X (formerly Twitter) Profile URL</span>
              </label>
              <input
                type="url"
                value={appLinks.xUrl || ''}
                onChange={(e) => setAppLinks({ ...appLinks, xUrl: e.target.value })}
                placeholder="https://x.com/simsdey"
                className="w-full px-4 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-medium focus:border-brand-500 focus:outline-none"
              />
            </div>
          </div>

          <div className="pt-2 flex flex-col sm:flex-row items-center justify-between gap-4">
            {/* Live Badges Preview */}
            <div className="flex items-center gap-3">
              <span className="text-[11px] font-bold text-slate-400 uppercase tracking-wider">Footer Preview:</span>
              <div className="flex items-center gap-2 opacity-80 scale-90 origin-left">
                <div className="flex items-center gap-2 px-2.5 py-1.5 rounded-lg bg-black border border-white/20 text-white text-[10px]">
                  <span>🍏 App Store</span>
                </div>
                <div className="flex items-center gap-2 px-2.5 py-1.5 rounded-lg bg-black border border-white/20 text-white text-[10px]">
                  <span>▶ Google Play</span>
                </div>
                <div className="w-6 h-6 rounded-full bg-brand-500 text-obsidian-bg flex items-center justify-center text-[10px] font-bold">
                  IG
                </div>
                <div className="w-6 h-6 rounded-full bg-brand-500 text-obsidian-bg flex items-center justify-center text-[10px] font-bold">
                  FB
                </div>
                <div className="w-6 h-6 rounded-full bg-brand-500 text-obsidian-bg flex items-center justify-center text-[10px] font-bold">
                  X
                </div>
              </div>
            </div>

            <button
              type="submit"
              disabled={isSavingAppLinks}
              className="w-full sm:w-auto px-6 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all flex items-center justify-center gap-2 shadow-md shadow-brand-500/20 active:scale-95 disabled:opacity-50"
            >
              {isSavingAppLinks ? (
                <RefreshCw className="w-4 h-4 animate-spin" />
              ) : (
                <CheckCircle2 className="w-4 h-4" />
              )}
              <span>Save Links & Socials</span>
            </button>
          </div>
        </form>
      </div>

      {/* 5. Providers & Gateways Grid */}
      <div className="space-y-4">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
          <div>
            <h2 className="text-xl font-extrabold text-white flex items-center gap-2">
              <Server className="w-5 h-5 text-brand-400" />
              Wholesale Telecom Providers & Live Gateways
            </h2>
            <p className="text-xs text-slate-400 mt-0.5">
              Live routing configurations synced directly from Cloud Firestore <code className="text-brand-400 font-mono">provider_configs</code>.
            </p>
          </div>

          <div className="flex items-center gap-3">
            {activateAllSuccessMsg && (
              <span className="text-xs font-bold text-brand-400 bg-brand-500/10 px-3 py-1.5 rounded-xl border border-brand-500/30 animate-fade-in flex items-center gap-1.5">
                <CheckCircle2 className="w-4 h-4 text-brand-500" />
                {activateAllSuccessMsg}
              </span>
            )}
            <button
              type="button"
              disabled={isActivatingAll}
              onClick={handleActivateAllConfigured}
              className="px-4 py-2 rounded-xl bg-emerald-500/20 text-emerald-300 border border-emerald-500/40 hover:bg-emerald-500/30 font-extrabold text-xs flex items-center gap-2 transition-all shadow-md active:scale-95 disabled:opacity-50"
            >
              {isActivatingAll ? (
                <RefreshCw className="w-4 h-4 animate-spin text-emerald-400" />
              ) : (
                <Zap className="w-4 h-4 text-emerald-400" />
              )}
              <span>Activate All Armed APIs</span>
            </button>
          </div>
        </div>

        <div className="grid grid-cols-1 md:grid-cols-2 gap-5">
        {providers.map((p) => {
          const isActive = p.status === 'active';
          const isTesting = p.status === 'testing';

          return (
            <div
              key={p.id}
              className="p-6 rounded-3xl bg-obsidian-card border border-obsidian-border hover:border-brand-500/40 transition-all flex flex-col justify-between"
            >
              <div>
                <div className="flex items-start justify-between mb-3">
                  <div>
                    <div className="flex items-center gap-2">
                      <h3 className="text-base font-extrabold text-white">{p.displayName}</h3>
                      {p.isDefault && (
                        <span className="px-2 py-0.5 rounded-full text-[10px] font-extrabold bg-brand-500/20 text-brand-400 border border-brand-500/30">
                          PRIMARY
                        </span>
                      )}
                    </div>
                    <span className="text-xs font-mono text-slate-400 mt-0.5 block">
                      ID: {p.providerName} • {p.serviceType}
                    </span>
                  </div>

                  <span
                    className={`px-3 py-1 rounded-full text-[11px] font-extrabold uppercase border ${
                      isActive
                        ? 'bg-emerald-500/10 text-emerald-400 border-emerald-500/30'
                        : isTesting
                        ? 'bg-amber-500/10 text-amber-400 border-amber-500/30'
                        : 'bg-slate-800 text-slate-400 border-slate-700'
                    }`}
                  >
                    {isActive ? 'Active (Live)' : isTesting ? 'Testing (Sandbox)' : p.status}
                  </span>
                </div>

                {/* Masked Credentials Preview */}
                <div className="mt-4 p-3 rounded-xl bg-obsidian-surface border border-obsidian-border space-y-1.5 text-xs font-mono">
                  <div className="flex items-center justify-between">
                    <span className="text-slate-500">API Key:</span>
                    <span className="text-slate-300 font-bold">
                      {p.apiKey
                        ? `${p.apiKey.substring(0, 8)}••••••••${p.apiKey.slice(-4)}`
                        : 'Not configured'}
                    </span>
                  </div>
                  {p.apiSecret && (
                    <div className="flex items-center justify-between">
                      <span className="text-slate-500">Secret / Token:</span>
                      <span className="text-slate-300 font-bold">
                        {`${p.apiSecret.substring(0, 6)}••••••••${p.apiSecret.slice(-3)}`}
                      </span>
                    </div>
                  )}
                  {p.webhookEndpoint && (
                    <div className="flex items-center justify-between">
                      <span className="text-slate-500">Webhook:</span>
                      <span className="text-slate-400 truncate max-w-[200px]">
                        {p.webhookEndpoint}
                      </span>
                    </div>
                  )}
                </div>
              </div>

              <div className="mt-6 pt-4 border-t border-obsidian-border flex items-center justify-between">
                <span className="text-xs text-slate-400">
                  {p.supportedCountries?.length || 10}+ countries enabled
                </span>
                <div className="flex items-center gap-2">
                  {isTesting && p.apiKey && (
                    <button
                      type="button"
                      onClick={() => handleQuickToggleStatus(p, 'active')}
                      className="px-3 py-2 rounded-xl bg-emerald-500/20 text-emerald-300 border border-emerald-500/40 hover:bg-emerald-500/30 font-bold text-xs flex items-center gap-1.5 transition-all active:scale-95 shadow-sm"
                      title="Activate this gateway directly into Production"
                    >
                      <CheckCircle2 className="w-3.5 h-3.5 text-emerald-400" />
                      <span>Activate Live</span>
                    </button>
                  )}
                  <button
                    onClick={() => handleOpenEdit(p)}
                    className="px-4 py-2 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all flex items-center gap-1.5 shadow-md shadow-brand-500/10 active:scale-95"
                  >
                    <Settings2 className="w-3.5 h-3.5" />
                    <span>Configure API</span>
                  </button>
                </div>
              </div>
            </div>
          );
        })}
        </div>
      </div>

      {/* EDIT PROVIDER MODAL */}
      {editModalOpen && selectedProvider && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-sm animate-fade-in">
          <div className="w-full max-w-lg bg-obsidian-card border border-obsidian-border rounded-3xl p-6 sm:p-8 shadow-2xl relative max-h-[90vh] overflow-y-auto">
            <button
              onClick={() => setEditModalOpen(false)}
              className="absolute top-5 right-5 text-slate-400 hover:text-white"
            >
              <XCircle className="w-6 h-6" />
            </button>

            <h2 className="text-xl font-extrabold text-white flex items-center gap-2">
              <Key className="w-5 h-5 text-brand-400" />
              Configure {selectedProvider.displayName}
            </h2>
            <p className="text-xs text-slate-400 mt-1">
              Provider ID: <code className="text-brand-400 font-mono">{selectedProvider.providerName}</code>
            </p>

            <div className="mt-6 space-y-4">
              {/* API Key */}
              <div>
                <label className="text-xs font-bold text-slate-300 block mb-1.5">
                  {selectedProvider.providerName === 'paystack'
                    ? 'Paystack Public Key (pk_live_... / pk_test_...)'
                    : selectedProvider.providerName === 'esim_access'
                    ? 'eSIM Access Code (RT-AccessCode)'
                    : selectedProvider.providerName === 'telnyx'
                    ? 'Telnyx v2 API Key (KEY...)'
                    : selectedProvider.providerName === 'twilio'
                    ? 'Twilio Account SID (starts with AC)'
                    : selectedProvider.providerName === '5sim'
                    ? '5SIM Authorization Token (JWT)'
                    : 'API Key / Identifier'}
                </label>
                <input
                  type="text"
                  value={editApiKey}
                  onChange={(e) => setEditApiKey(e.target.value)}
                  placeholder="Enter API Key / Token"
                  className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-mono focus:outline-none focus:border-brand-500"
                />
              </div>

              {/* Secret Key */}
              <div>
                <label className="text-xs font-bold text-slate-300 block mb-1.5">
                  {selectedProvider.providerName === 'paystack'
                    ? 'Paystack Secret Key (sk_live_... / sk_test_...)'
                    : selectedProvider.providerName === 'twilio'
                    ? 'Twilio Auth Token'
                    : selectedProvider.providerName === 'telnyx'
                    ? 'Telnyx Messaging Profile ID (Optional)'
                    : 'Secondary Secret Key (Optional)'}
                </label>
                <div className="relative">
                  <input
                    type={obscureSecret ? 'password' : 'text'}
                    value={editApiSecret}
                    onChange={(e) => setEditApiSecret(e.target.value)}
                    placeholder="Enter Secret Key"
                    className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-mono focus:outline-none focus:border-brand-500 pr-10"
                  />
                  <button
                    type="button"
                    onClick={() => setObscureSecret(!obscureSecret)}
                    className="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-white"
                  >
                    {obscureSecret ? <Eye className="w-4 h-4" /> : <EyeOff className="w-4 h-4" />}
                  </button>
                </div>
              </div>

              {/* Webhook Endpoint */}
              <div>
                <label className="text-xs font-bold text-slate-300 block mb-1.5">
                  Webhook URL (Inbound delivery)
                </label>
                <input
                  type="text"
                  value={editWebhook}
                  onChange={(e) => setEditWebhook(e.target.value)}
                  placeholder="https://..."
                  className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-mono focus:outline-none focus:border-brand-500"
                />
              </div>

              {/* Environment Status & Default */}
              <div className="grid grid-cols-2 gap-4 pt-2">
                <div>
                  <label className="text-xs font-bold text-slate-300 block mb-1.5">
                    Environment Status
                  </label>
                  <select
                    value={editStatus}
                    onChange={(e) => setEditStatus(e.target.value)}
                    className="w-full px-3 py-2 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-bold focus:outline-none"
                  >
                    <option value="active">Active (Production)</option>
                    <option value="testing">Testing (Sandbox)</option>
                    <option value="inactive">Inactive</option>
                  </select>
                </div>

                <div className="flex items-center gap-2 pt-6">
                  <input
                    type="checkbox"
                    id="isDefault"
                    checked={editIsDefault}
                    onChange={(e) => setEditIsDefault(e.target.checked)}
                    className="w-4 h-4 rounded text-brand-500 bg-obsidian-surface border-obsidian-border"
                  />
                  <label htmlFor="isDefault" className="text-xs font-bold text-white cursor-pointer">
                    Primary Supplier
                  </label>
                </div>
              </div>

              {/* Test Result Banner */}
              {testResult && (
                <div
                  className={`p-3 rounded-xl border text-xs font-semibold flex items-center gap-2 ${
                    testResult.success
                      ? 'bg-emerald-500/10 border-emerald-500/30 text-emerald-300'
                      : 'bg-red-500/10 border-red-500/30 text-red-300'
                  }`}
                >
                  {testResult.success ? (
                    <CheckCircle2 className="w-4 h-4 shrink-0 text-emerald-400" />
                  ) : (
                    <XCircle className="w-4 h-4 shrink-0 text-red-400" />
                  )}
                  <span>{testResult.message}</span>
                </div>
              )}

              {/* Action Buttons */}
              <div className="pt-4 flex flex-col sm:flex-row gap-3">
                <button
                  type="button"
                  disabled={isTesting}
                  onClick={handleTestConnection}
                  className="flex-1 py-3 rounded-xl bg-obsidian-surface border border-obsidian-border hover:border-slate-500 text-white font-bold text-xs flex items-center justify-center gap-2 transition-all disabled:opacity-50"
                >
                  {isTesting ? (
                    <RefreshCw className="w-4 h-4 animate-spin text-brand-400" />
                  ) : (
                    <Zap className="w-4 h-4 text-brand-400" />
                  )}
                  <span>Test Connection</span>
                </button>

                <button
                  type="button"
                  disabled={isSaving}
                  onClick={handleSaveConfig}
                  className="flex-1 py-3 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all flex items-center justify-center gap-2 shadow-lg shadow-brand-500/20 disabled:opacity-50"
                >
                  {isSaving ? (
                    <RefreshCw className="w-4 h-4 animate-spin" />
                  ) : (
                    <CheckCircle2 className="w-4 h-4" />
                  )}
                  <span>Save Configuration</span>
                </button>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* ADD COUNTRY MODAL */}
      {addCountryModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-sm animate-fade-in">
          <div className="w-full max-w-sm bg-obsidian-card border border-obsidian-border rounded-3xl p-6 shadow-2xl relative">
            <button
              onClick={() => setAddCountryModalOpen(false)}
              className="absolute top-5 right-5 text-slate-400 hover:text-white"
            >
              <XCircle className="w-5 h-5" />
            </button>

            <h3 className="text-base font-extrabold text-white">Add Mobile Money Country</h3>
            <p className="text-xs text-slate-400 mt-1">
              Select a country to enable phone-based Mobile Money withdrawals:
            </p>

            <div className="mt-4">
              <select
                value={countryToAdd}
                onChange={(e) => setCountryToAdd(e.target.value)}
                className="w-full px-3.5 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-xs font-bold focus:outline-none max-h-48"
              >
                {ALL_COUNTRIES.filter((c) => !phoneCountries.some((curr) => curr.toUpperCase() === c.code.toUpperCase())).map((c) => (
                  <option key={c.code} value={c.code} className="bg-obsidian-card text-white py-1">
                    {c.flag} {c.name} ({c.code})
                  </option>
                ))}
              </select>
            </div>

            <div className="mt-6 flex gap-3">
              <button
                onClick={() => setAddCountryModalOpen(false)}
                className="flex-1 py-2.5 rounded-xl bg-obsidian-surface text-slate-300 font-bold text-xs"
              >
                Cancel
              </button>
              <button
                onClick={handleAddPhoneCountry}
                className="flex-1 py-2.5 rounded-xl bg-amber-500 text-obsidian-bg font-extrabold text-xs hover:bg-amber-400"
              >
                Add Country
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
