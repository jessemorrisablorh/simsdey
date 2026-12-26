# Simsdey Web App (Customer & Admin Portal)

A companion React + Vite + Tailwind CSS web platform for **Simsdey**, sharing the same brand colors, design language, and live Firebase backend as the Flutter mobile app.

---

## 🎨 Brand Identity & Theme
- **Primary Brand Accent**: `#84CC16` (Electric Lime / Neon Lime)
- **Background Obsidian**: `#090D16` (Deep Obsidian / Pitch Dark)
- **Surface**: `#0F172A`
- **Cards**: `#162133`
- **Borders**: `#23354E`
- **Text**: `#FFFFFF` (Primary), `#94A3B8` (Secondary / Muted)

---

## 🚀 Quick Start

### 1. Development Mode
Run the local dev server with hot module replacement:
```bash
cd website
npm run dev
```
The application will launch at `http://localhost:5173`.

### 2. Production Build
Compile optimized static production assets into `dist/`:
```bash
cd website
npm run build
```

To preview the production build locally:
```bash
cd website
npm run preview
```

---

## 📱 Features & Portals

### 🛍️ Customer Portal
1. **Global eSIM Marketplace (`/esim`)**:
   - Browse 190+ countries with regional filters (Africa, Europe, Americas, Asia, Global).
   - Dynamic plan tier selection (1GB, 3GB, 5GB, 10GB, 20GB).
   - Real-time wallet deductions synced with Firestore (`wallets/{uid}`).
   - Instant LPA activation code & QR Code generation modal.
2. **Virtual Numbers & SMS OTP Verification (`/numbers`)**:
   - Temporary 15-minute SMS verification numbers for Telegram, WhatsApp, OpenAI, Google, etc.
   - Interactive live countdown timer with auto-polling for received SMS codes.
   - Dedicated monthly line rentals.
3. **Multi-Currency Wallet (`/wallet`)**:
   - Real-time wallet balance in USD, GHS, EUR, GBP, and NGN with live currency switcher in navbar.
   - 1-click preset deposit options ($10, $25, $50, $100).
   - Withdrawal modal supporting Ghana Mobile Money (MTN, Telecel, AT) and Bank Transfers.
   - Live transaction history stream from Firestore (`transactions` collection).
4. **Device Compatibility Diagnostic (`/compatibility`)**:
   - Searchable device database covering Apple iPhone, Samsung Galaxy, Google Pixel, and Xiaomi.
   - Instant eSIM capability check and step-by-step activation guide.
5. **Referral Program (`/referrals`)**:
   - "Give $3, Get $3" referral code generator and copy link.
   - Creator/Affiliate application modal.

### 🛡️ Admin Portal (`/admin`)
1. **Analytics & Performance Overview (`/admin`)**:
   - Real-time platform KPI metrics (Total Users, Active eSIMs, SMS Activations, Gross Revenue).
   - Live telecom & payment gateway operational statuses (Telnyx, Hero-SMS, 5SIM, Paystack).
2. **User & Wallet Management (`/admin/users`)**:
   - Live users directory streamed directly from Firestore (`users` collection).
   - Balance adjustment modal to credit or debit any user's wallet with instant ledger entry.
   - Account suspension / activation toggle.
3. **Push Notification Broadcast Hub (`/admin/broadcast`)**:
   - Campaign composer with pre-built 1-tap marketing templates (Discounts, Server Maintenance, New Country Launch).
   - Target audience segmentation (All Users, Active eSIM Owners, Inactive).
   - Real-time smartphone mockup preview (iOS Lockscreen / Android Notification shade).
4. **Order Monitoring (`/admin/orders`)**:
   - Live audit stream of all eSIM purchases and SMS activations.

---

## 🔗 Shared Firebase Schema
The web application reads and writes to the exact same Firestore collections as the Flutter mobile app:
- `users`: User profiles, roles (`role: "admin"` or `isAdmin: true`), referral codes, and metadata.
- `wallets`: User balance balances (`balance`, `currency: "USD"`).
- `transactions`: Ledger history of deposits, withdrawals, and purchases.
- `esim_orders`: eSIM profiles, QR codes, LPA strings, and data allowances.
- `sms_activations`: Active and historical virtual number OTP verification sessions.
- `broadcast_notifications`: Sent push broadcast messages.
