# Simsdey — Global Connectivity Platform

**Simsdey** is a complete, production-ready telecommunications platform providing international eSIM data packages, leased virtual phone numbers, real-time SMS messaging, in-app VoIP/WebRTC voice calling, a secure wallet payment system, and a dedicated responsive Web Admin SaaS dashboard.

---

## 🌟 Key Features

### 1. Customer Mobile Application
- **eSIM Marketplace**: Browse local, regional, and global high-speed data plans (120+ destinations). View network operators (AT&T, T-Mobile, Vodafone, etc.), validity days, and clear pricing.
- **Instant eSIM Provisioning**: Real QR code generation (`qr_flutter`), SM-DP+ addresses, and activation codes for device settings (Settings > Cellular > Add eSIM).
- **My eSIMs Management**: Real-time data allowance tracker, usage progress bars, expiry countdowns, and top-up options.
- **Virtual Second Numbers**: Search and lease numbers across USA, UK, Canada, Germany, etc. Filter by type (Mobile, Local, Toll-Free) and capabilities (SMS, Voice, SMS + Voice).
- **Flexible Number Subscriptions**: Daily passes, weekly rentals, and auto-renewing monthly subscriptions.
- **Real-Time SMS Messaging**: Modern conversation view with delivery receipts (`Sending`, `Sent`, `Delivered`, `Received`), sender number picker, and instant Firestore stream listeners.
- **In-App VoIP Voice Calling**: Numeric dialpad, destination call rate indicator (`$0.02 - $0.04/min`), active call screen with live duration timer, microphone mute, speaker toggle, DTMF keypad, and incoming call dialogs.
- **Call History**: Directional indicators (Incoming ↙, Outgoing ↗, Missed), duration in minutes/seconds, and itemized call charges.
- **Secure Fintech Wallet**: Multi-currency balance, instant deposits (Credit Cards/Stripe, Paystack, Flutterwave, Mobile Money/M-Pesa/MTN), and itemized transaction ledger.
- **Identity & Compliance (KYC)**: Regulatory compliance workflow for countries requiring identity certification prior to number leasing (Passport ID, selfie liveness check, and proof of address).

### 2. Web Admin Dashboard (SaaS)
- **Executive Analytics**: Gross revenue, today's volume, monthly trends, active users, active eSIMs, active rented numbers, SMS volume, call minutes, provider wholesale costs, and estimated gross margin.
- **Customer Management**: User directory, search, account status controls (Active, Suspended, Banned), and balance adjustments with audit logging.
- **KYC Compliance Queue**: Review submitted government ID scans and selfies with one-click Approve / Reject and compliance audit notes.
- **Dynamic Pricing Engine**: Configure provider wholesale costs, percentage markup, and fixed platform surcharges per service (eSIM, numbers, SMS, calls). Real-time price calculator.
- **Carrier Gateway & API Management**: Support for **Telnyx**, **Twilio**, and **Simsdey Mock Telecom Engine**. Secrets are isolated in Google Cloud Secret Manager.
- **Fraud & Anti-Abuse Monitoring**: Velocity limit triggers, SMS pumping alarms, payment failure tracking, account freeze, and number revocation.

---

## 🏗️ Architecture & Technology Stack

```
lib/
  core/
    constants/       # AppConstants & TelecomConstants (Enums, Statuses)
    theme/           # Material 3 Design System, AppColors, AppTypography, AppTheme
    services/        # AuthService, FirestoreService, TelecomService, PaymentService, FraudService
    utils/           # Currency, Data Allowance, Phone, and Date Formatters & Validators
  features/
    auth/            # User authentication, KYC verification submissions, and providers
    home/            # Home dashboard, active service widgets, quick actions
    esim/            # eSIM store, purchase flow, my eSIMs, and QR code installation modal
    numbers/         # Phone number marketplace, rental billing, and my numbers
    sms/             # Conversations list and real-time interactive chat view
    calls/           # Phone dialpad, full-screen active call UI, and call history
    wallet/          # Balance card, deposit modal (Stripe/Cards/MoMo), and transaction history
    profile/         # User profile, environment mode toggle, and role switcher
    admin/           # Web Admin SaaS dashboard (Analytics, Users, KYC, Pricing, Providers, Fraud)
    navigation/      # GoRouter configuration and MainScaffold
  shared/
    widgets/         # CustomButton, CustomTextField, StatusBadge, MetricCard, CountryFlagAvatar
  main.dart          # App entrypoint with ProviderScope and theme routing
```

### Backend & Cloud Infrastructure (`functions/`)
- **Language**: TypeScript / Node.js
- **Telecom Provider Abstraction Layer**: `ITelecomProvider` interface implemented by `TelnyxProvider`, `TwilioProvider`, and `MockTelecomProvider`.
- **Firebase Cloud Functions**:
  - `purchaseEsim`: Deducts wallet atomically and provisions carrier profile.
  - `rentPhoneNumber`: Deducts subscription price and reserves carrier number.
  - `sendSms`: Validates velocity limits, micro-deducts SMS rate, and transmits message.
  - `telecomSmsWebhook`: Validates cryptographic signatures, routes inbound SMS, and sends FCM push notification.
  - `telecomCallWebhook`: Handles SIP / WebRTC call events.
  - `stripePaymentWebhook`: Verifies payment intents and atomically credits wallet balance.
  - `scheduledServiceMaintenance`: Runs every 24 hours to expire past eSIMs and auto-renew eligible number rentals.
- **Security Rules (`firestore.rules`)**: Strict claims-based access control protecting user privacy, wallets, and administrative endpoints.

---

## 🚀 Running the Project

### Prerequisites
- Flutter SDK 3.44+
- Dart SDK 3.12+
- Node.js 18+ (for Cloud Functions)

### 1. Run Flutter Mobile / Web App
```bash
# Get dependencies
flutter pub get

# Run on Chrome (Web Admin & Mobile responsive layout)
flutter run -d chrome

# Run on iOS Simulator or Android Emulator
flutter run -d ios
flutter run -d android
```

### 2. Run Test Suite
```bash
flutter test test/unit_test.dart
```

### 3. Build & Deploy Backend Functions
```bash
cd functions
npm install
npm run build
firebase deploy --only functions,firestore:rules,firestore:indexes
```

---

## 🔒 Environment Modes

Simsdey includes a built-in environment mode toggle accessible in **Profile > Platform Controls**:

1. **Development / Mock Telecom Mode (Default)**
   - Allows instant testing without needing real third-party carrier API credentials.
   - Generates realistic GSMA-compliant SM-DP+ LPA activation strings and QR codes.
   - Simulates carrier delivery receipts and auto-replies to test SMS messages after 2 seconds.
   - Simulates voice call connection with live call timers and rate deductions.
2. **Production Mode**
   - Routes all calls, messages, eSIMs, and number rentals through the secure Firebase Cloud Functions gateway.
   - Provider API keys (Telnyx API key, Twilio tokens, Stripe secrets) are never exposed to the Flutter client.
