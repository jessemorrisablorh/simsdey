import React, { useState, useEffect } from 'react';
import { X, Wallet, ShieldCheck, AlertCircle, RefreshCw, CreditCard } from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { formatDataAllowance, formatGhs } from '../utils/formatters';
import { 
  convertUsdToGhs, 
  initializePaystackCheckout, 
  LIVE_PAYSTACK_PUBLIC_KEY 
} from '../services/paystackService';
import { getActiveProviderConfig } from '../services/providerConfigService';
import { purchaseEsimOrder, purchaseEsimWithPaystackOrder } from '../services/telecomService';

/**
 * PaystackPaymentModal
 * 1-to-1 Web implementation of Flutter:
 * lib/features/esim/widgets/paystack_payment_sheet.dart
 */
export default function PaystackPaymentModal({ isOpen, onClose, plan, onSuccess }) {
  const { currentUser, walletBalance, formatPrice } = useAuth();
  const [isProcessing, setIsProcessing] = useState(false);
  const [errorMessage, setErrorMessage] = useState(null);

  // Dynamically load Paystack Inline JS script if not already present
  useEffect(() => {
    if (!window.PaystackPop) {
      const script = document.createElement('script');
      script.src = 'https://js.paystack.co/v1/inline.js';
      script.async = true;
      document.body.appendChild(script);
    }
  }, []);

  if (!isOpen || !plan) return null;

  const planPriceUsd = Number(plan.price || plan.priceUsd || 0);
  const planPriceGhs = convertUsdToGhs(planPriceUsd);
  const hasSufficientWallet = walletBalance >= planPriceUsd;

  const handlePayment = async () => {
    if (!currentUser) {
      setErrorMessage('Please sign in to proceed with this purchase.');
      return;
    }

    setIsProcessing(true);
    setErrorMessage(null);

    try {
      // 1. Universal Wallet-First Payment Check (lib/features/esim/widgets/paystack_payment_sheet.dart lines 55-64)
      if (hasSufficientWallet) {
        const order = await purchaseEsimOrder({
          userId: currentUser.uid,
          userEmail: currentUser.email,
          plan: {
            ...plan,
            price: planPriceUsd,
          },
          paymentMethod: 'wallet',
        });
        setIsProcessing(false);
        onSuccess(order);
        onClose();
        return;
      }

      // 2. Insufficient Wallet Balance -> Initialize Payment Gateway via Paystack API (lines 66-98)
      const paystackConfig = getActiveProviderConfig('paystack');
      const publicKey = paystackConfig?.apiKey || LIVE_PAYSTACK_PUBLIC_KEY;

      const initResult = await initializePaystackCheckout({
        email: currentUser.email || 'customer@simsdey.com',
        amountUsd: planPriceUsd,
        purpose: 'esim',
        planName: plan.name,
        countryCode: plan.countryCode,
        userId: currentUser.uid,
      });

      if (!initResult.success) {
        throw new Error('Unable to connect to payment gateway. Please try again.');
      }

      // 3. Launch Paystack Inline Checkout Popup
      if (window.PaystackPop) {
        const handler = window.PaystackPop.setup({
          key: publicKey,
          email: currentUser.email || 'customer@simsdey.com',
          amount: Math.round(initResult.amountGhs * 100),
          currency: 'GHS',
          ref: initResult.reference,
          metadata: {
            custom_fields: [
              { display_name: 'Product', variable_name: 'product', value: plan.name },
              { display_name: 'Destination', variable_name: 'destination', value: plan.countryName },
              { display_name: 'User ID', variable_name: 'user_id', value: currentUser.uid },
            ],
          },
          callback: function (response) {
            setIsProcessing(true);
            (async () => {
              try {
                const order = await purchaseEsimWithPaystackOrder({
                  userId: currentUser.uid,
                  userEmail: currentUser.email,
                  plan: {
                    ...plan,
                    price: planPriceUsd,
                  },
                  paystackReference: response.reference || initResult.reference,
                  amountInGhs: initResult.amountGhs,
                  channel: response.channel || 'paystack_inline',
                });
                setIsProcessing(false);
                onSuccess(order);
                onClose();
              } catch (err) {
                console.error('[Paystack Callback] Provision error:', err);
                setErrorMessage(`eSIM provisioning error: ${err.message}`);
                setIsProcessing(false);
              }
            })();
          },
          onClose: function () {
            setIsProcessing(false);
          },
        });
        handler.openIframe();
      } else if (initResult.authorizationUrl) {
        // Fallback: Redirect to Paystack Hosted Checkout
        window.location.href = initResult.authorizationUrl;
      } else {
        throw new Error('Paystack gateway could not be loaded.');
      }
    } catch (err) {
      console.error('[Payment Error]', err);
      setIsProcessing(false);
      setErrorMessage(`Payment error: ${err.message || 'Transaction failed.'}`);
    }
  };

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-md animate-fade-in">
      <div 
        className="bg-obsidian-surface border border-obsidian-border rounded-[28px] max-w-lg w-full p-6 sm:p-7 relative shadow-2xl overflow-hidden"
        onClick={(e) => e.stopPropagation()}
      >
        {/* Top Handle */}
        <div className="w-11 h-1.5 rounded-full bg-slate-700/60 mx-auto mb-4" />

        {/* Plan Header */}
        <div className="flex items-center justify-between pb-4 border-b border-obsidian-border/70">
          <div className="flex items-center gap-3">
            <span className="text-3xl sm:text-4xl">
              {plan.flag || '🌐'}
            </span>
            <div>
              <h3 className="font-extrabold text-white text-base sm:text-lg leading-tight line-clamp-1">
                {plan.name}
              </h3>
              <p className="text-xs text-slate-400 mt-0.5">
                {plan.countryName} • {formatDataAllowance(plan.dataAllowanceMb)} ({plan.validityDays} Days)
              </p>
            </div>
          </div>
          <button
            onClick={onClose}
            disabled={isProcessing}
            className="p-2 rounded-xl text-slate-400 hover:text-white hover:bg-obsidian-card transition-colors disabled:opacity-50"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        {/* Order Price Summary Card (Matching Flutter lines 201-265) */}
        <div className="mt-4 p-4 rounded-2xl bg-obsidian-card border border-obsidian-border">
          <div className="flex items-center justify-between">
            <span className="text-xs font-semibold text-slate-400">Total Payable</span>
            <span className="font-display font-extrabold text-2xl sm:text-3xl text-brand-400">
              {formatGhs(planPriceGhs)}
            </span>
          </div>
          <div className="flex items-center justify-between mt-2 pt-2 border-t border-obsidian-border/60">
            <span className="text-xs text-slate-400">Base USD Equivalent</span>
            <span className="text-xs font-semibold text-slate-200">
              ${planPriceUsd.toFixed(2)} USD
            </span>
          </div>
        </div>

        {/* Wallet Balance Status Card (Matching Flutter lines 268-348) */}
        <div 
          className={`mt-3 p-3.5 rounded-2xl border transition-all ${
            hasSufficientWallet 
              ? 'bg-emerald-500/10 border-emerald-500/40 text-emerald-400' 
              : 'bg-obsidian-card border-obsidian-border text-slate-300'
          }`}
        >
          <div className="flex items-center gap-3">
            <div className={`p-2 rounded-xl ${hasSufficientWallet ? 'bg-emerald-500/20 text-emerald-400' : 'bg-slate-800 text-slate-400'}`}>
              <Wallet className="w-5 h-5" />
            </div>
            <div className="flex-1">
              <div className="flex items-center justify-between">
                <span className="text-xs font-semibold text-white">Simsdey Wallet Balance</span>
                <span className={`text-xs font-extrabold ${hasSufficientWallet ? 'text-emerald-400' : 'text-slate-300'}`}>
                  {formatPrice(walletBalance)}
                </span>
              </div>
              <p className="text-[11px] mt-0.5 font-medium">
                {hasSufficientWallet 
                  ? 'Sufficient funds available • Instant deduction' 
                  : 'Insufficient funds • Will proceed with secure payment gateway'}
              </p>
            </div>
          </div>
        </div>

        {/* Error Message */}
        {errorMessage && (
          <div className="mt-3 p-3 rounded-xl bg-rose-500/10 border border-rose-500/30 flex items-center gap-2 text-rose-400 text-xs">
            <AlertCircle className="w-4 h-4 shrink-0" />
            <span className="flex-1">{errorMessage}</span>
          </div>
        )}

        {/* Make Payment Button (Matching Flutter line 413: 'Make Payment') */}
        <div className="mt-6">
          <button
            onClick={handlePayment}
            disabled={isProcessing}
            className="w-full h-13 py-3.5 px-6 rounded-2xl bg-brand-500 text-obsidian-bg font-extrabold text-base hover:bg-brand-400 active:scale-[0.99] transition-all flex items-center justify-center gap-2 shadow-lg shadow-brand-500/20 disabled:opacity-50"
          >
            {isProcessing ? (
              <>
                <RefreshCw className="w-5 h-5 animate-spin" />
                <span>Processing Payment...</span>
              </>
            ) : (
              <span>Make Payment</span>
            )}
          </button>
        </div>

      </div>
    </div>
  );
}
