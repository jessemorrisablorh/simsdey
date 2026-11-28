import { useEffect } from 'react';
import { useLocation } from 'react-router-dom';

const ROUTE_SEO_MAP = {
  '/': {
    title: 'Simsdey | Next-Gen Travel eSIMs, Virtual Numbers & Instant SMS OTP',
    description: 'Instant high-speed travel eSIM data in 190+ countries, dedicated private virtual phone numbers, and disposable SMS OTP verification codes with 100% money-back guarantee.',
  },
  '/esim': {
    title: 'Travel eSIMs in 190+ Countries | Instant 4G/5G Cellular Data - Simsdey',
    description: 'Browse affordable prepaid travel eSIM profiles for Europe, Asia, Americas, and Africa. Instant LPA QR code delivery in 10 seconds without roaming charges.',
  },
  '/verify': {
    title: 'Quick SMS OTP Verification Online | Temporary Numbers - Simsdey',
    description: 'Disposable virtual numbers for WhatsApp, Telegram, OpenAI, Google, Apple ID, and 100+ services. Auto-refunds if code does not arrive within 15 minutes.',
  },
  '/numbers': {
    title: 'Private Virtual Phone Numbers | Dedicated Global Calling & 2-Way SMS - Simsdey',
    description: 'Rent dedicated monthly virtual phone numbers in USA, UK, Canada, and Europe. Make WebRTC VoIP calls and send 2-way SMS with the Simsdey Mobile App.',
  },
  '/compatibility': {
    title: 'eSIM Device Compatibility Checker | iPhone, Samsung, Pixel - Simsdey',
    description: 'Check if your smartphone supports eSIM technology. Verify Apple iPhone, Samsung Galaxy, Google Pixel, Xiaomi, and OnePlus models instantly.',
  },
  '/referrals': {
    title: 'Give $3, Get $3 Referral Program | Invite Friends - Simsdey',
    description: 'Share your exclusive Simsdey referral link with friends. They receive a $3 welcome bonus credit, and you earn $3 reward on their first telecom purchase.',
  },
  '/wallet': {
    title: 'Wallet & Cashout Settlement | Instant Top-Ups - Simsdey',
    description: 'Manage your Simsdey telecom wallet balance, make instant deposits via Card and Mobile Money, and withdraw earnings securely to Bank Account or MoMo.',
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
