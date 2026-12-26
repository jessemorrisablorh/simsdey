import React, { useState } from 'react';
import { X, QrCode, Copy, Check, Info } from 'lucide-react';
import { QRCodeSVG } from 'qrcode.react';

/**
 * ESimInstallModal
 * 1-to-1 Web implementation of Flutter:
 * lib/features/esim/screens/esim_install_dialog.dart
 */
export default function ESimInstallModal({ isOpen, onClose, order }) {
  const [copiedField, setCopiedField] = useState(null);

  if (!isOpen || !order) return null;

  const handleCopy = (text, field) => {
    navigator.clipboard.writeText(text);
    setCopiedField(field);
    setTimeout(() => setCopiedField(null), 2000);
  };

  const smdpAddress = order.smdpAddress || 'smdp.plus';
  const activationCode = order.activationCode || order.qrCodeData || '';
  const planName = order.planName || 'eSIM Data Plan';

  return (
    <div
      className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80 backdrop-blur-md animate-fade-in"
      onClick={onClose}
    >
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="esim-install-heading"
        className="bg-obsidian-surface border border-obsidian-border rounded-[24px] max-w-md w-full p-6 relative shadow-2xl overflow-y-auto max-h-[90vh]"
        onClick={(e) => e.stopPropagation()}
      >
        {/* Header */}
        <div className="flex items-center justify-between pb-4 border-b border-obsidian-border/70">
          <div className="flex items-center gap-3">
            <div className="p-2.5 rounded-xl bg-brand-500/10 text-brand-400 border border-brand-500/20">
              <QrCode className="w-5 h-5" aria-hidden="true" />
            </div>
            <div>
              <h3 id="esim-install-heading" className="font-extrabold text-white text-base sm:text-lg leading-tight">
                Install Your eSIM
              </h3>
              <p className="text-xs text-slate-300 mt-0.5 line-clamp-1">
                {planName}
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close eSIM install instructions modal"
            className="p-2 rounded-xl text-slate-300 hover:text-white hover:bg-obsidian-card transition-colors"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        {/* QR Code Card (Matching Flutter lines 81-103) */}
        <div className="mt-5 flex flex-col items-center">
          <div className="p-5 rounded-2xl bg-white border-2 border-slate-200 shadow-xl flex items-center justify-center">
            <QRCodeSVG
              value={activationCode}
              size={190}
              level="M"
              includeMargin={true}
            />
          </div>
          <p className="text-xs text-slate-400 text-center mt-3 max-w-xs font-medium">
            Scan with device camera or go to Cellular Settings &gt; Add eSIM
          </p>
        </div>

        {/* Manual Activation Details Container (Matching Flutter lines 115-180) */}
        <div className="mt-5 p-4 rounded-2xl bg-obsidian-card border border-obsidian-border">
          <span className="text-[11px] font-bold tracking-wider uppercase text-brand-400 block mb-3">
            MANUAL ACTIVATION DETAILS
          </span>

          {/* SM-DP+ Address */}
          <div className="flex items-center justify-between pb-2.5 border-b border-obsidian-border/60">
            <div>
              <span className="text-[11px] text-slate-400 block">SM-DP+ Address</span>
              <span className="text-xs font-semibold text-white font-mono">{smdpAddress}</span>
            </div>
            <button
              type="button"
              onClick={() => handleCopy(smdpAddress, 'smdp')}
              aria-label="Copy SM-DP+ address"
              className="p-1.5 rounded-lg bg-obsidian-surface hover:bg-slate-700 text-slate-200 hover:text-white transition-colors"
              title="Copy SM-DP+"
            >
              {copiedField === 'smdp' ? <Check className="w-4 h-4 text-emerald-400" /> : <Copy className="w-4 h-4" />}
            </button>
          </div>

          {/* Activation Code / Matching ID */}
          <div className="flex items-center justify-between pt-2.5">
            <div className="max-w-[240px]">
              <span className="text-[11px] text-slate-400 block">Activation Code / Matching ID</span>
              <span className="text-xs font-semibold text-white font-mono truncate block">{activationCode}</span>
            </div>
            <button
              type="button"
              onClick={() => handleCopy(activationCode, 'code')}
              aria-label="Copy activation code"
              className="p-1.5 rounded-lg bg-obsidian-surface hover:bg-slate-700 text-slate-200 hover:text-white transition-colors"
              title="Copy Activation Code"
            >
              {copiedField === 'code' ? <Check className="w-4 h-4 text-emerald-400" /> : <Copy className="w-4 h-4" />}
            </button>
          </div>
        </div>

        {/* Done Button (Matching Flutter line 184: 'Done') */}
        <div className="mt-5">
          <button
            onClick={onClose}
            className="w-full py-3 px-6 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-sm hover:bg-brand-400 transition-colors"
          >
            Done
          </button>
        </div>

      </div>
    </div>
  );
}
