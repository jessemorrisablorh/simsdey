import React from 'react';
import { Link } from 'react-router-dom';
import {
  ShieldCheck,
  FileText,
  Cookie,
  RefreshCcw,
  Building2,
  Mail,
  Globe,
  SlidersHorizontal,
} from 'lucide-react';
import useIsMobileViewport from '../hooks/useIsMobileViewport';
import MobileAppBar from '../components/mobile/MobileAppBar';

const POLICY_TABS = [
  { key: 'privacy', label: 'Privacy Policy', to: '/privacy', icon: ShieldCheck },
  { key: 'terms', label: 'Terms & Conditions', to: '/terms', icon: FileText },
  { key: 'cookies', label: 'Cookie Policy', to: '/cookies', icon: Cookie },
  { key: 'refund', label: 'Refund Policy', to: '/refund-policy', icon: RefreshCcw },
];

const LAST_UPDATED = 'December 23, 2026';

export default function LegalPage({ type = 'privacy' }) {
  const isMobile = useIsMobileViewport();
  const activeTab = POLICY_TABS.find((t) => t.key === type) || POLICY_TABS[0];
  const ActiveIcon = activeTab.icon;

  const openCookiePreferences = () => {
    window.dispatchEvent(new Event('simsdey:open-cookie-settings'));
  };

  return (
    <div className={isMobile ? 'min-h-screen bg-[#090D16]' : ''}>
      {isMobile && <MobileAppBar title={activeTab.label} fallbackTo="/" />}
    <div className={isMobile ? 'max-w-lg mx-auto px-4 py-5' : 'max-w-4xl mx-auto px-4 sm:px-6 lg:px-8 py-12'}>
      {/* Header */}
      <div className="mb-8">
        <div className="inline-flex items-center gap-2 px-3.5 py-1 rounded-full bg-brand-500/10 border border-brand-500/30 text-brand-400 text-xs font-bold mb-4">
          <ActiveIcon className="w-3.5 h-3.5" aria-hidden="true" />
          <span>Legal &amp; Compliance</span>
        </div>
        <h1 className="font-display font-extrabold text-3xl sm:text-4xl text-white tracking-tight">
          {activeTab.label}
        </h1>
        <p className="text-sm text-slate-300 mt-2">
          Last updated: <time dateTime="2026-12-23">{LAST_UPDATED}</time>
        </p>

        {/* Cross-Policy Navigation */}
        <nav aria-label="Legal documents navigation" className="mt-6 flex flex-wrap gap-2">
          {POLICY_TABS.map((tab) => {
            const Icon = tab.icon;
            const isActive = tab.key === activeTab.key;
            return (
              <Link
                key={tab.key}
                to={tab.to}
                aria-current={isActive ? 'page' : undefined}
                className={`px-3.5 py-2 rounded-xl text-xs font-bold flex items-center gap-2 transition-all border ${
                  isActive
                    ? 'bg-brand-500 text-obsidian-bg border-brand-500'
                    : 'bg-obsidian-card text-slate-200 border-obsidian-border hover:border-brand-500/50 hover:text-white'
                }`}
              >
                <Icon className="w-3.5 h-3.5" aria-hidden="true" />
                <span>{tab.label}</span>
              </Link>
            );
          })}
        </nav>
      </div>

      {/* Business & Operator Identity Card */}
      <section
        aria-labelledby="business-details-heading"
        className="mb-8 p-5 rounded-2xl bg-obsidian-card border border-obsidian-border text-xs text-slate-200 space-y-2"
      >
        <h2 id="business-details-heading" className="font-bold text-white text-sm flex items-center gap-2">
          <Building2 className="w-4 h-4 text-brand-400" aria-hidden="true" />
          <span>Business &amp; Operator Details</span>
        </h2>
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 pt-1">
          <div className="flex items-start gap-2">
            <Globe className="w-4 h-4 text-brand-400 shrink-0 mt-0.5" aria-hidden="true" />
            <div>
              <span className="text-slate-400 block">Service Operator</span>
              <span className="font-semibold text-white">Simsdey Digital Telecom</span>
            </div>
          </div>
          <div className="flex items-start gap-2">
            <Mail className="w-4 h-4 text-brand-400 shrink-0 mt-0.5" aria-hidden="true" />
            <div>
              <span className="text-slate-400 block">Support &amp; Privacy Desk</span>
              <a href="mailto:support@simsdey.com" className="font-semibold text-brand-400 hover:underline">
                support@simsdey.com
              </a>
            </div>
          </div>
          <div className="flex items-start gap-2">
            <ShieldCheck className="w-4 h-4 text-brand-400 shrink-0 mt-0.5" aria-hidden="true" />
            <div>
              <span className="text-slate-400 block">Platform Domain</span>
              <span className="font-semibold text-white">https://simsdey.com</span>
            </div>
          </div>
        </div>
      </section>

      {/* Policy Document Body */}
      <article className="p-6 sm:p-8 rounded-3xl bg-obsidian-card border border-obsidian-border space-y-7 text-sm text-slate-200 leading-relaxed">
        {type === 'privacy' && (
          <>
            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">1. Scope &amp; Applicable Privacy Laws</h2>
              <p>
                Simsdey (&ldquo;we&rdquo;, &ldquo;our&rdquo;, &ldquo;us&rdquo;) respects your privacy and processes personal information only as necessary to deliver travel eSIM profiles, virtual phone numbers, SMS OTP verifications, and wallet payments. We structure our practices around the Ghana Data Protection Act, 2012 (Act 843), the EU/UK General Data Protection Regulation (GDPR) where applicable, and comparable international privacy standards.
              </p>
            </section>

            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">2. Only Necessary Data We Collect</h2>
              <p>We follow strict data minimization and collect only information needed to operate your account and fulfill telecom orders:</p>
              <ul className="list-disc pl-5 space-y-1.5 text-slate-300">
                <li><strong className="text-white">Account Information:</strong> Email address, display name, country of residence (for currency/regional pricing), and securely hashed authentication credentials managed by Google Firebase Authentication.</li>
                <li><strong className="text-white">Order &amp; Wallet Records:</strong> Purchased eSIM plan metadata, assigned virtual numbers, SMS activation statuses, referral redemptions, and payment references (handled directly by Paystack; we do not store raw card numbers or PINs).</li>
                <li><strong className="text-white">Support &amp; Security Logs:</strong> Messages you send via Live Support chat and standard server security logs (such as IP address and request timestamps) processed to prevent abuse, fraud, and unauthorized access.</li>
                <li><strong className="text-white">No Ad Tracking Pixels:</strong> Simsdey does not embed third-party behavioral advertising trackers (such as Meta Pixel or Google Ads remarketing).</li>
              </ul>
            </section>

            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">3. Legal Bases &amp; How We Use Data</h2>
              <ul className="list-disc pl-5 space-y-1.5 text-slate-300">
                <li><strong className="text-white">Contract Performance:</strong> Creating your account, processing wallet top-ups, provisioning eSIM QR codes, and managing active phone rentals.</li>
                <li><strong className="text-white">Consent:</strong> Optional browser preference storage and promotional creator/affiliate submissions.</li>
                <li><strong className="text-white">Legitimate Interests &amp; Legal Compliance:</strong> Fraud prevention, abuse mitigation on telecom networks, financial record-keeping, and responding to lawful regulatory requests.</li>
              </ul>
            </section>

            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">4. Third-Party Infrastructure &amp; Sub-Processors</h2>
              <p>To fulfill telecom and payment services globally, necessary request data is shared strictly with:</p>
              <ul className="list-disc pl-5 space-y-1.5 text-slate-300">
                <li><strong className="text-white">Google Firebase (Auth &amp; Firestore):</strong> Account authentication, wallet ledger, and order storage.</li>
                <li><strong className="text-white">Paystack:</strong> Card and Mobile Money payment checkout and transaction verification.</li>
                <li><strong className="text-white">Upstream Telecom &amp; Carrier Partners:</strong> eSIM profile providers, virtual number carriers (such as Telnyx), and SMS verification aggregators solely to issue your requested line or profile.</li>
                <li><strong className="text-white">Cloudflare Workers &amp; Web Hosting Proxy:</strong> Encrypted API routing and inbound telecom webhook handling.</li>
              </ul>
            </section>

            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">5. Data Retention &amp; Your Rights</h2>
              <p>
                We retain account and transaction records while your account remains active and as required by tax, anti-fraud, and telecom accounting obligations. Subject to local law, you may request access to, correction of, export of, or deletion of your personal data by emailing{' '}
                <a href="mailto:support@simsdey.com" className="text-brand-400 font-semibold hover:underline">
                  support@simsdey.com
                </a>.
              </p>
            </section>
          </>
        )}

        {type === 'terms' && (
          <>
            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">1. Acceptance &amp; Eligibility</h2>
              <p>
                By creating an account or purchasing any eSIM profile, virtual phone number, or SMS OTP verification on Simsdey, you agree to these Terms &amp; Conditions. You must be at least 18 years old (or the age of legal majority in your jurisdiction) and legally permitted to use digital telecommunications services.
              </p>
            </section>

            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">2. Acceptable Use &amp; Telecom Compliance</h2>
              <p>You agree to use Simsdey services strictly for lawful personal or business communications. The following activities are strictly prohibited and will result in immediate account suspension without refund:</p>
              <ul className="list-disc pl-5 space-y-1.5 text-slate-300">
                <li>Sending unsolicited bulk SMS/spam, phishing messages, robocalls, or deceptive impersonation traffic.</li>
                <li>Using temporary OTP or virtual numbers for financial fraud, identity theft, harassment, unlawful surveillance, or evading sanctions.</li>
                <li>Automated scraping, credential stuffing, exploiting referral incentives with fake accounts, or attempting unauthorized access to APIs or carrier infrastructure.</li>
              </ul>
            </section>

            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">3. Independent Service &amp; Third-Party Trademarks</h2>
              <p>
                Simsdey operates as an independent telecommunications service provider and is not affiliated with, endorsed by, or sponsored by WhatsApp, Telegram, OpenAI, Google, Apple, or any third-party messaging or social platform. Listed brand names and icons belong exclusively to their respective trademark owners and appear solely to indicate verification compatibility. Users remain responsible for complying with the terms of service of any third-party app they choose to register or verify.
              </p>
            </section>

            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">4. eSIM Compatibility, Network Speeds &amp; Virtual Numbers</h2>
              <ul className="list-disc pl-5 space-y-1.5 text-slate-300">
                <li><strong className="text-white">Device Compatibility:</strong> Before purchasing an eSIM, please verify on our{' '}
                  <Link to="/compatibility" className="text-brand-400 hover:underline font-semibold">Device Checker</Link>{' '}
                  or dial <code className="px-1.5 py-0.5 rounded bg-obsidian-bg text-brand-400 font-mono">*#06#</code> to confirm your phone supports eSIM (EID present) and is carrier-unlocked.
                </li>
                <li><strong className="text-white">Network Performance:</strong> Data speeds (4G LTE / 5G) depend on destination carrier coverage, local congestion, and hardware support.</li>
                <li><strong className="text-white">Virtual Number App Requirement:</strong> Rented US/Canada virtual phone numbers use the official Simsdey Mobile App for voice calling and SMS messaging features.</li>
              </ul>
            </section>

            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">5. Wallet Balances, Pricing &amp; Limitation of Liability</h2>
              <p>
                Prices are calculated in USD and may be displayed in Ghana Cedis (GHS) or other local currencies using platform exchange rates at checkout. To the fullest extent permitted by law, Simsdey is not liable for indirect, incidental, or consequential damages arising from third-party carrier outages, and our aggregate liability for any order shall not exceed the amount paid for that specific order.
              </p>
            </section>

            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">6. Governing Law &amp; Disputes</h2>
              <p>
                These Terms are governed by the laws of the Republic of Ghana, without limiting any mandatory consumer protection rights applicable in your country of residence. For support or dispute resolution before initiating formal claims, please contact{' '}
                <a href="mailto:support@simsdey.com" className="text-brand-400 font-semibold hover:underline">
                  support@simsdey.com
                </a>.
              </p>
            </section>
          </>
        )}

        {type === 'cookies' && (
          <>
            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">1. How Simsdey Uses Cookies &amp; Browser Storage</h2>
              <p>
                Simsdey uses minimal browser storage (<code className="px-1.5 py-0.5 rounded bg-obsidian-bg text-brand-400 font-mono">localStorage</code>, <code className="px-1.5 py-0.5 rounded bg-obsidian-bg text-brand-400 font-mono">IndexedDB</code>, and strictly necessary session cookies set by authentication and payment providers) to keep the site functional and secure. <strong className="text-white">We do not use third-party advertising, behavioral profiling, or cross-site tracking cookies.</strong>
              </p>
              <div className="pt-2">
                <button
                  type="button"
                  onClick={openCookiePreferences}
                  className="inline-flex items-center gap-2 px-4 py-2.5 rounded-xl bg-brand-500 text-obsidian-bg font-extrabold text-xs hover:bg-brand-400 transition-colors cursor-pointer"
                >
                  <SlidersHorizontal className="w-4 h-4" aria-hidden="true" />
                  <span>Manage Cookie Preferences</span>
                </button>
              </div>
            </section>

            <section className="space-y-3">
              <h2 className="text-lg font-display font-bold text-white">2. Storage &amp; Third-Party Script Inventory</h2>
              <div className="overflow-x-auto rounded-2xl border border-obsidian-border">
                <table className="w-full text-left text-xs">
                  <thead className="bg-obsidian-surface text-white border-b border-obsidian-border">
                    <tr>
                      <th scope="col" className="px-4 py-3 font-bold">Key / Service</th>
                      <th scope="col" className="px-4 py-3 font-bold">Category</th>
                      <th scope="col" className="px-4 py-3 font-bold">Purpose</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-obsidian-border text-slate-300">
                    <tr>
                      <td className="px-4 py-3 font-mono text-white">Firebase Auth (IndexedDB)</td>
                      <td className="px-4 py-3 font-semibold text-emerald-400">Strictly Necessary</td>
                      <td className="px-4 py-3">Keeps signed-in sessions secure and authenticated.</td>
                    </tr>
                    <tr>
                      <td className="px-4 py-3 font-mono text-white">Paystack Checkout</td>
                      <td className="px-4 py-3 font-semibold text-emerald-400">Strictly Necessary</td>
                      <td className="px-4 py-3">Fraud checks and payment completion when paying by card or Mobile Money.</td>
                    </tr>
                    <tr>
                      <td className="px-4 py-3 font-mono text-white">simsdey_pending_order_* / simsdey_support_guest_id</td>
                      <td className="px-4 py-3 font-semibold text-emerald-400">Strictly Necessary</td>
                      <td className="px-4 py-3">Recovers redirected payments and preserves open support conversations.</td>
                    </tr>
                    <tr>
                      <td className="px-4 py-3 font-mono text-white">simsdey_cookie_consent</td>
                      <td className="px-4 py-3 font-semibold text-emerald-400">Strictly Necessary</td>
                      <td className="px-4 py-3">Remembers your consent preference (&ldquo;Accept All&rdquo; or &ldquo;Essential Only&rdquo;).</td>
                    </tr>
                    <tr>
                      <td className="px-4 py-3 font-mono text-white">simsdey_currency</td>
                      <td className="px-4 py-3 font-semibold text-brand-400">Optional Preference</td>
                      <td className="px-4 py-3">Remembers your selected display currency (USD, GHS, EUR, GBP) between visits.</td>
                    </tr>
                    <tr>
                      <td className="px-4 py-3 font-mono text-white">simsdey_pending_ref</td>
                      <td className="px-4 py-3 font-semibold text-brand-400">Optional Preference</td>
                      <td className="px-4 py-3">Stores an invite code from a <code className="font-mono">?ref=</code> link until account signup.</td>
                    </tr>
                    <tr>
                      <td className="px-4 py-3 font-mono text-white">Firebase / Google Analytics (GA4)</td>
                      <td className="px-4 py-3 font-semibold text-brand-400">Optional Analytics</td>
                      <td className="px-4 py-3">Measures page views and feature usage only when you click &ldquo;Accept All&rdquo;.</td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </section>

            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">3. Third-Party Embeds</h2>
              <p>
                We load Google Fonts stylesheets for typography, the official Paystack checkout library when completing direct card or Mobile Money payments, and Google/Firebase Analytics (GA4) only after you click &ldquo;Accept All&rdquo;. If you choose &ldquo;Essential Only&rdquo; in our Cookie Banner, analytics collection and optional localStorage preference persistence remain disabled while keeping core login and checkout functional.
              </p>
            </section>
          </>
        )}

        {type === 'refund' && (
          <>
            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">1. Quick OTP SMS Verification Orders</h2>
              <ul className="list-disc pl-5 space-y-1.5 text-slate-300">
                <li><strong className="text-white">Automatic Wallet Credit:</strong> If no SMS verification code arrives within the 15-minute validity window—or if you cancel an active waiting request before a code is received—the order amount is automatically credited back to your Simsdey Wallet.</li>
                <li><strong className="text-white">Completed Delivery:</strong> Once an SMS code has been delivered to your activation session, the single-use number has been consumed and the order is non-refundable.</li>
              </ul>
            </section>

            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">2. Travel eSIM Data Packages</h2>
              <ul className="list-disc pl-5 space-y-1.5 text-slate-300">
                <li><strong className="text-white">Provisioning Failures:</strong> If carrier provisioning fails after payment and no usable eSIM QR/LPA profile is delivered, you are entitled to a full credit to your Simsdey Wallet or assistance reversing the transaction.</li>
                <li><strong className="text-white">Activated / Incompatible Devices:</strong> Once an eSIM profile is scanned, installed, or connects to a cellular network—or if failure stems from a carrier-locked or non-eSIM-compatible phone—profiles cannot be reused and are generally non-refundable unless required by mandatory consumer law.</li>
              </ul>
            </section>

            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">3. Virtual Phone Number Rentals</h2>
              <p>
                Dedicated virtual phone numbers incur immediate wholesale carrier allocation fees. Orders that fail carrier provisioning before activation are refunded to your Simsdey Wallet; successfully assigned active lines are non-refundable for unused portions of daily, weekly, or monthly terms unless a verified carrier outage renders the line unusable.
              </p>
            </section>

            <section className="space-y-2.5">
              <h2 className="text-lg font-display font-bold text-white">4. Wallet Top-Ups &amp; Support Review</h2>
              <p>
                If a Paystack card or Mobile Money payment succeeded while fulfillment failed, or if you encounter a duplicate charge, please email{' '}
                <a href="mailto:support@simsdey.com" className="text-brand-400 font-semibold hover:underline">
                  support@simsdey.com
                </a>{' '}
                with your Paystack payment reference or Order ID within 14 days so our team can resolve or credit your account promptly.
              </p>
            </section>
          </>
        )}
      </article>
    </div>
    </div>
  );
}
