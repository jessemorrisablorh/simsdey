import React, { useState, useEffect } from 'react';
import { 
  Percent, 
  DollarSign, 
  Tag, 
  CheckCircle2, 
  Edit3, 
  XCircle, 
  Sparkles,
  TrendingUp,
  ShieldCheck,
  Smartphone,
  MessageSquare,
  PhoneCall,
  Globe,
  Layers,
  ArrowRight
} from 'lucide-react';
import { collection, onSnapshot, doc, setDoc, serverTimestamp } from 'firebase/firestore';
import { db } from '../../firebase';
import { useAuth } from '../../context/AuthContext';
import { updateUsdToGhsRate } from '../../services/providerConfigService';

/**
 * 1-to-1 In-code Default Pricing Rules matching:
 * lib/core/services/firestore_service.dart lines 62-107 &
 * lib/features/admin/models/pricing_rule_model.dart
 */
const DEFAULT_PRICING_RULES = [
  {
    id: 'rule-esim-us',
    serviceType: 'esim',
    countryCode: 'US',
    description: 'USA eSIM Tier 1 markup',
    providerCost: 2.20,
    markupPercentage: 50.0,
    fixedMarkup: 1.50,
    finalPrice: 5.00,
  },
  {
    id: 'rule-num-gb',
    serviceType: 'number',
    countryCode: 'GB',
    description: 'UK Mobile Monthly numbers',
    providerCost: 2.20,
    markupPercentage: 60.0,
    fixedMarkup: 1.50,
    finalPrice: 5.00,
  },
  {
    id: 'rule-sms-global',
    serviceType: 'sms',
    countryCode: 'GLOBAL',
    description: 'Outbound standard SMS per message',
    providerCost: 0.0075,
    markupPercentage: 100.0,
    fixedMarkup: 0.005,
    finalPrice: 0.02,
  },
  {
    id: 'rule-call-us',
    serviceType: 'call',
    countryCode: 'US',
    description: 'Voice per minute termination (US)',
    providerCost: 0.008,
    markupPercentage: 80.0,
    fixedMarkup: 0.01,
    finalPrice: 0.03,
  },
];

export default function AdminPricingPage() {
  const [rules, setRules] = useState(DEFAULT_PRICING_RULES);
  const [selectedRule, setSelectedRule] = useState(null);
  const [editModalOpen, setEditModalOpen] = useState(false);
  const [isSaving, setIsSaving] = useState(false);
  const { formatPrice, usdToGhsRate } = useAuth();
  const [fxRateInput, setFxRateInput] = useState('');
  const [savingFx, setSavingFx] = useState(false);
  const [fxStatus, setFxStatus] = useState('');

  useEffect(() => {
    if (usdToGhsRate) setFxRateInput(Number(usdToGhsRate).toFixed(2));
  }, [usdToGhsRate]);

  const handleSaveFxRate = async (e) => {
    e?.preventDefault();
    const parsed = parseFloat(fxRateInput);
    if (!parsed || parsed <= 0 || parsed >= 1000) {
      setFxStatus('Enter a valid rate (e.g. 15.50).');
      return;
    }
    setSavingFx(true);
    setFxStatus('');
    try {
      await updateUsdToGhsRate(parsed);
      setFxStatus(`Saved: 1 USD = GH₵ ${parsed.toFixed(2)}`);
    } catch (err) {
      setFxStatus(`Failed: ${err.message}`);
    } finally {
      setSavingFx(false);
    }
  };

  // Form inputs for editing
  const [cost, setCost] = useState(0);
  const [markupPct, setMarkupPct] = useState(0);
  const [fixedFee, setFixedFee] = useState(0);

  // Subscribe to real-time Firestore pricing_rules collection
  useEffect(() => {
    const unsub = onSnapshot(collection(db, 'pricing_rules'), (snapshot) => {
      if (snapshot.empty) {
        DEFAULT_PRICING_RULES.forEach(async (r) => {
          try {
            await setDoc(doc(db, 'pricing_rules', r.id), {
              ...r,
              updatedAt: serverTimestamp(),
            }, { merge: true });
          } catch (_) {}
        });
        setRules(DEFAULT_PRICING_RULES);
        return;
      }
      const data = snapshot.docs.map((d) => ({ id: d.id, ...d.data() }));
      setRules(data);
    }, () => setRules(DEFAULT_PRICING_RULES));

    return () => unsub();
  }, []);

  const handleOpenEdit = (rule) => {
    setSelectedRule(rule);
    setCost(rule.providerCost);
    setMarkupPct(rule.markupPercentage);
    setFixedFee(rule.fixedMarkup);
    setEditModalOpen(true);
  };

  // Replicate PricingRule.computePrice from Flutter
  const computePrice = (c, p, f) => {
    const markedUp = c * (1.0 + p / 100.0) + f;
    return Math.round(markedUp * 100) / 100.0;
  };

  const calculatedSellingPrice = computePrice(
    parseFloat(cost) || 0,
    parseFloat(markupPct) || 0,
    parseFloat(fixedFee) || 0
  );

  const handleSaveRule = async (e) => {
    e?.preventDefault();
    if (!selectedRule) return;
    setIsSaving(true);
    try {
      const c = parseFloat(cost) || selectedRule.providerCost;
      const p = parseFloat(markupPct) || selectedRule.markupPercentage;
      const f = parseFloat(fixedFee) || selectedRule.fixedMarkup;

      const updated = {
        ...selectedRule,
        providerCost: c,
        markupPercentage: p,
        fixedMarkup: f,
        finalPrice: computePrice(c, p, f),
        updatedAt: serverTimestamp(),
      };

      await setDoc(doc(db, 'pricing_rules', selectedRule.id), updated, { merge: true });
      setEditModalOpen(false);
    } catch (e) {
      alert(`Failed to save pricing rule: ${e.message}`);
    } finally {
      setIsSaving(false);
    }
  };

  const getServiceIcon = (type) => {
    switch (type) {
      case 'esim':
        return <Globe className="w-5 h-5 text-brand-400" />;
      case 'number':
        return <Smartphone className="w-5 h-5 text-brand-400" />;
      case 'sms':
      case 'sms_activation':
        return <MessageSquare className="w-5 h-5 text-brand-400" />;
      case 'call':
        return <PhoneCall className="w-5 h-5 text-brand-400" />;
      default:
        return <Layers className="w-5 h-5 text-brand-400" />;
    }
  };

  return (
    <div className="space-y-8">
      {/* Page Header (Matches Flutter AdminPricingScreen header lines 140-162) */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-xl sm:text-2xl font-bold text-white tracking-tight">
            Dynamic Telecom Pricing Engine
          </h1>
          <p className="text-xs sm:text-sm text-slate-400 mt-1 max-w-3xl leading-relaxed">
            Telecom prices are never hardcoded. Selling prices are automatically calculated from wholesale provider costs + percentage markup + platform fixed surcharge.
          </p>
        </div>

        <div className="flex items-center gap-2 self-start sm:self-auto">
          <span className="px-3.5 py-1.5 rounded-full bg-brand-500/10 border border-brand-500/30 text-brand-400 text-xs font-bold uppercase tracking-wider">
            Dynamic Markup Engine
          </span>
        </div>
      </div>

      {/* Live USD -> GHS Exchange Rate Configuration */}
      <form
        onSubmit={handleSaveFxRate}
        className="p-5 sm:p-6 rounded-2xl bg-obsidian-card border border-brand-500/30 flex flex-col md:flex-row md:items-center justify-between gap-4 shadow-lg"
      >
        <div className="flex items-start gap-4">
          <div className="p-3 rounded-2xl bg-brand-500/10 border border-brand-500/20 shrink-0">
            <DollarSign className="w-5 h-5 text-brand-400" />
          </div>
          <div>
            <h3 className="font-bold text-white text-base">
              Live USD → GHS Exchange Rate
            </h3>
            <p className="text-xs text-slate-400 mt-0.5 max-w-xl">
              Syncs immediately to all Paystack GHS checkouts and Ghana Cedi price conversions on web and mobile. Current rate: <span className="text-brand-400 font-bold">1 USD = GH₵ {Number(usdToGhsRate || 15.50).toFixed(2)}</span>
            </p>
            {fxStatus && (
              <p className="text-xs font-semibold text-emerald-400 mt-1">{fxStatus}</p>
            )}
          </div>
        </div>

        <div className="flex items-center gap-2.5 shrink-0">
          <div className="flex items-center rounded-xl bg-obsidian-surface border border-obsidian-border px-3 py-2">
            <span className="text-xs font-bold text-slate-400 mr-1.5">GH₵</span>
            <input
              type="number"
              step="0.01"
              min="1"
              max="999"
              value={fxRateInput}
              onChange={(e) => setFxRateInput(e.target.value)}
              className="w-24 bg-transparent text-white text-sm font-bold font-mono focus:outline-none"
            />
          </div>
          <button
            type="submit"
            disabled={savingFx}
            className="px-4 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-colors disabled:opacity-50 cursor-pointer"
          >
            {savingFx ? 'Saving...' : 'Update FX Rate'}
          </button>
        </div>
      </form>

      {/* Pricing Rules Cards List (Matches Flutter lines 166-240) */}
      <div className="space-y-4">
        {rules.map((rule) => {
          const margin = rule.finalPrice - rule.providerCost;

          return (
            <div
              key={rule.id}
              className="p-5 sm:p-6 rounded-2xl bg-obsidian-card border border-obsidian-border hover:border-brand-500/40 transition-all flex flex-col sm:flex-row sm:items-center justify-between gap-4 shadow-lg group"
            >
              <div className="flex items-start gap-4 flex-1">
                <div className="p-3 rounded-2xl bg-brand-500/10 border border-brand-500/20 shrink-0 mt-0.5">
                  {getServiceIcon(rule.serviceType)}
                </div>

                <div className="space-y-1">
                  <div className="flex items-center gap-2">
                    <h3 className="font-bold text-white text-base">
                      {rule.description}
                    </h3>
                    <span className="text-[10px] uppercase font-mono px-2 py-0.5 rounded bg-obsidian-surface text-slate-400">
                      {rule.serviceType}
                    </span>
                  </div>

                  <p className="text-xs text-slate-400">
                    Cost: <span className="font-mono text-slate-200">${Number(rule.providerCost).toFixed(4 > rule.providerCost ? 4 : 2)}</span> • 
                    Markup: <span className="font-mono text-amber-400">+{Math.round(rule.markupPercentage)}%</span> + <span className="font-mono text-slate-200">${Number(rule.fixedMarkup).toFixed(3 > rule.fixedMarkup ? 3 : 2)}</span>
                  </p>

                  <p className="text-xs font-semibold text-emerald-400">
                    Gross Margin / Unit: +${margin.toFixed(margin < 0.1 ? 4 : 2)} USD
                  </p>
                </div>
              </div>

              {/* Price & Action */}
              <div className="flex sm:flex-col items-center sm:items-end justify-between sm:justify-center gap-2 pt-3 sm:pt-0 border-t sm:border-t-0 border-obsidian-border/60 shrink-0">
                <div className="font-display font-extrabold text-2xl text-white tracking-tight">
                  ${Number(rule.finalPrice).toFixed(rule.finalPrice < 0.1 ? 3 : 2)}
                </div>

                <button
                  onClick={() => handleOpenEdit(rule)}
                  className="px-4 py-1.5 rounded-xl bg-obsidian-surface border border-obsidian-border hover:border-brand-500 text-xs font-bold text-white hover:text-brand-400 transition-all active:scale-95 cursor-pointer"
                >
                  Edit Rule
                </button>
              </div>
            </div>
          );
        })}
      </div>

      {/* EDIT RULE MODAL (Matches Flutter _editPricingRule lines 17-128) */}
      {editModalOpen && selectedRule && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-sm animate-fade-in">
          <div className="w-full max-w-md bg-obsidian-card border border-obsidian-border rounded-3xl p-6 sm:p-8 shadow-2xl relative">
            <button
              onClick={() => setEditModalOpen(false)}
              className="absolute top-5 right-5 text-slate-400 hover:text-white p-1 rounded-xl"
            >
              <XCircle className="w-6 h-6" />
            </button>

            <h2 className="text-lg font-bold text-white">
              Edit Rule: {selectedRule.description}
            </h2>

            <form onSubmit={handleSaveRule} className="mt-6 space-y-4">
              <div>
                <label className="text-xs font-semibold text-slate-300 block mb-1.5">
                  Wholesale Provider Cost ($)
                </label>
                <input
                  type="number"
                  step="0.0001"
                  value={cost}
                  onChange={(e) => setCost(e.target.value)}
                  className="w-full px-4 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-sm font-bold focus:outline-none focus:border-brand-500 font-mono"
                />
              </div>

              <div>
                <label className="text-xs font-semibold text-slate-300 block mb-1.5">
                  Markup Percentage (%)
                </label>
                <input
                  type="number"
                  step="1"
                  value={markupPct}
                  onChange={(e) => setMarkupPct(e.target.value)}
                  className="w-full px-4 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-sm font-bold focus:outline-none focus:border-brand-500 font-mono"
                />
              </div>

              <div>
                <label className="text-xs font-semibold text-slate-300 block mb-1.5">
                  Fixed Markup Surcharge ($)
                </label>
                <input
                  type="number"
                  step="0.001"
                  value={fixedFee}
                  onChange={(e) => setFixedFee(e.target.value)}
                  className="w-full px-4 py-2.5 rounded-xl bg-obsidian-surface border border-obsidian-border text-white text-sm font-bold focus:outline-none focus:border-brand-500 font-mono"
                />
              </div>

              {/* Calculated Selling Price Preview (Matches Flutter lines 67-93) */}
              <div className="p-4 rounded-xl bg-brand-500/10 border border-brand-500/30 flex items-center justify-between">
                <span className="text-xs font-semibold text-slate-200">
                  Calculated Selling Price:
                </span>
                <span className="font-display font-extrabold text-lg text-brand-400">
                  ${calculatedSellingPrice.toFixed(calculatedSellingPrice < 0.1 ? 3 : 2)}
                </span>
              </div>

              <div className="pt-2 flex gap-3">
                <button
                  type="button"
                  onClick={() => setEditModalOpen(false)}
                  className="flex-1 py-3 rounded-xl bg-obsidian-surface text-slate-300 font-bold text-xs hover:text-white"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  disabled={isSaving}
                  className="flex-1 py-3 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-all flex items-center justify-center gap-1.5 shadow-md shadow-brand-500/20 active:scale-95 disabled:opacity-50 cursor-pointer"
                >
                  {isSaving ? 'Saving...' : 'Save Pricing Rule'}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
