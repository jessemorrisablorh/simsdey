import { useEffect } from 'react';
import { useLocation } from 'react-router-dom';

const ROUTE_SEO_MAP = {
  '/': {
    title: 'Simsdey | Travel eSIMs, Virtual Numbers & SMS OTP Verification',
    description: 'Prepaid travel eSIM data in 190+ countries, private virtual phone numbers, and SMS OTP verification codes with automatic wallet credit if no SMS arrives.',
  },
  '/esim': {
    title: 'Travel eSIMs in 190+ Countries | 4G/5G Cellular Data - Simsdey',
    description: 'Browse affordable prepaid travel eSIM profiles for Europe, Asia, Americas, and Africa with automated LPA QR code delivery after payment confirmation.',
  },
  '/verify': {
    title: 'Quick SMS OTP Verification Online | Temporary Numbers - Simsdey',
    description: 'Disposable virtual numbers for WhatsApp, Telegram, OpenAI, Google, Apple ID, and 100+ services. Auto-refunds if code does not arrive within 15 minutes.',
  },
  '/numbers': {
    title: 'Private Virtual Phone Numbers | US & Canada SMS Lines - Simsdey',
    description: 'Rent dedicated virtual phone numbers in USA and Canada for SMS messaging and privacy on Simsdey.',
  },
  '/compatibility': {
    title: 'eSIM Device Compatibility Checker | iPhone, Samsung, Pixel - Simsdey',
    description: 'Check if your smartphone supports eSIM technology. Verify Apple iPhone, Samsung Galaxy, Google Pixel, Xiaomi, and OnePlus models instantly.',
  },
  '/referrals': {
    title: 'Refer & Earn Instant Credit | Invite Friends - Simsdey',
    description: 'Share your Simsdey referral link with friends. Earn an instant one-time reward on their very first OTP, number, or eSIM order, plus give them $1.50 off $12+ eSIMs.',
  },
  '/wallet': {
    title: 'Wallet & Cashout Settlement | Instant Top-Ups - Simsdey',
    description: 'Manage your Simsdey telecom wallet balance, make instant deposits via Card and Mobile Money, and withdraw earnings securely to Bank Account or MoMo.',
  },
  '/privacy': {
    title: 'Privacy Policy | Data Protection & Minimization - Simsdey',
    description: 'How Simsdey collects, minimizes, and protects customer data under Ghana Data Protection Act 843, GDPR, and international privacy standards.',
  },
  '/terms': {
    title: 'Terms & Conditions | Service Rules & Acceptable Use - Simsdey',
    description: 'Terms governing use of Simsdey travel eSIMs, virtual phone numbers, SMS OTP verifications, and wallet balances.',
  },
  '/cookies': {
    title: 'Cookie & Browser Storage Policy | Simsdey',
    description: 'Details on essential authentication and payment storage used by Simsdey, plus controls to manage optional preference storage.',
  },
  '/refund-policy': {
    title: 'Refund & Cancellation Policy | Simsdey',
    description: 'Eligibility terms for automatic wallet credits on undelivered OTPs, eSIM provisioning issues, and virtual phone number rentals.',
  },
};

export default function PageSEO() {
  const location = useLocation();

  useEffect(() => {
    // Scroll window smoothly to top on route change
    window.scrollTo({ top: 0, behavior: 'smooth' });

    const currentPath = location.pathname;
    const meta = ROUTE_SEO_MAP[currentPath] || {
      title: 'Simsdey | Next-Gen Travel eSIMs & Private Numbers',
      description: 'Global travel eSIM data and virtual phone numbers across 190+ countries.',
    };

    // Update document title
    document.title = meta.title;

    // Update meta description
    let descTag = document.querySelector('meta[name="description"]');
    if (descTag) {
      descTag.setAttribute('content', meta.description);
    }

    // Update Open Graph tags
    let ogTitleTag = document.querySelector('meta[property="og:title"]');
    if (ogTitleTag) {
      ogTitleTag.setAttribute('content', meta.title);
    }
    let ogDescTag = document.querySelector('meta[property="og:description"]');
    if (ogDescTag) {
      ogDescTag.setAttribute('content', meta.description);
    }

    // Update canonical link
    let canonicalTag = document.querySelector('link[rel="canonical"]');
    if (canonicalTag) {
      canonicalTag.setAttribute('href', `https://simsdey.com${currentPath}`);
    }
  }, [location.pathname]);

  return null;
}
