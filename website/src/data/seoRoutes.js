export const SITE_URL = 'https://simsdey.com';
export const SITE_NAME = 'Simsdey';
export const DEFAULT_OG_IMAGE = `${SITE_URL}/hero-bg.jpg`;

export const PUBLIC_SEO_ROUTES = [
  {
    path: '/',
    slug: 'home',
    title: 'Simsdey — Buy Travel eSIMs, Virtual Phone Numbers & Quick SMS OTP Verification',
    description:
      'Buy prepaid travel eSIM data across 190+ countries, rent private virtual phone numbers, and buy quick SMS OTP verification codes online with instant delivery on Simsdey.',
    keywords:
      'simsdey, buy travel esim, travel esim online, buy virtual number, virtual phone number, buy quick verification otp, sms otp verification, receive sms online, international esim',
    h1: 'Simsdey — Buy Travel eSIMs, Virtual Phone Numbers & Quick Verification OTPs',
    summary:
      'Activate prepaid 5G/4G travel eSIM data in 190+ countries with instant QR delivery, buy private US & Canada virtual phone numbers, and buy quick SMS OTP verification codes with automatic wallet refunds.',
    highlights: [
      'Buy Travel eSIM Online for 190+ destinations with instant QR & SM-DP+ delivery',
      'Buy Virtual Phone Numbers in USA & Canada for two-way SMS and voice calls',
      'Buy Quick Verification OTP numbers for WhatsApp, Telegram, OpenAI, Google & 100+ services',
      'Automatic Simsdey wallet credit refund if an OTP SMS does not arrive within 15 minutes',
    ],
    jsonLd: [
      {
        '@context': 'https://schema.org',
        '@type': 'WebSite',
        '@id': `${SITE_URL}/#website`,
        name: 'Simsdey',
        alternateName: ['Simsdey Telecom', 'simsdey.com'],
        url: SITE_URL,
        potentialAction: {
          '@type': 'SearchAction',
          target: {
            '@type': 'EntryPoint',
            urlTemplate: `${SITE_URL}/esim?q={search_term_string}`,
          },
          'query-input': 'required name=search_term_string',
        },
      },
      {
        '@context': 'https://schema.org',
        '@type': 'Organization',
        '@id': `${SITE_URL}/#organization`,
        name: 'Simsdey',
        url: SITE_URL,
        logo: `${SITE_URL}/logo.png`,
        sameAs: [
          'https://twitter.com/simsdey',
          'https://instagram.com/simsdey',
          'https://facebook.com/simsdey',
        ],
        contactPoint: {
          '@type': 'ContactPoint',
          contactType: 'Customer Support',
          email: 'support@simsdey.com',
          availableLanguage: ['English', 'French', 'Spanish'],
        },
      },
      {
        '@context': 'https://schema.org',
        '@type': 'SoftwareApplication',
        '@id': `${SITE_URL}/#app`,
        name: 'Simsdey Telecom',
        operatingSystem: 'iOS, Android, Web',
        applicationCategory: 'TelecommunicationsApplication',
        offers: {
          '@type': 'AggregateOffer',
          priceCurrency: 'USD',
          lowPrice: '1.00',
          highPrice: '45.00',
        },
      },
      {
        '@context': 'https://schema.org',
        '@type': 'FAQPage',
        '@id': `${SITE_URL}/#faq`,
        mainEntity: [
          {
            '@type': 'Question',
            name: 'Where can I buy a travel eSIM online with instant QR delivery?',
            acceptedAnswer: {
              '@type': 'Answer',
              text: 'You can buy prepaid 4G/5G travel eSIM plans for 190+ countries directly on Simsdey (simsdey.com/esim) with instant LPA QR code and manual activation delivery.',
            },
          },
          {
            '@type': 'Question',
            name: 'How do I buy a virtual phone number on Simsdey?',
            acceptedAnswer: {
              '@type': 'Answer',
              text: 'Visit simsdey.com/numbers to browse live US and Canada virtual phone numbers, choose a daily, weekly, or monthly rental plan, and activate SMS and VoIP calling immediately.',
            },
          },
          {
            '@type': 'Question',
            name: 'Can I buy quick verification OTP numbers on Simsdey?',
            acceptedAnswer: {
              '@type': 'Answer',
              text: 'Yes. On simsdey.com/verify, you can buy single-use non-VoIP verification OTP numbers for WhatsApp, Telegram, OpenAI, Google, and 100+ supported services. If no SMS arrives within 15 minutes, Simsdey automatically credits your wallet.',
            },
          },
          {
            '@type': 'Question',
            name: 'Which smartphones support Simsdey travel eSIMs?',
            acceptedAnswer: {
              '@type': 'Answer',
              text: 'Most modern unlocked smartphones support eSIM, including iPhone XR and newer, Samsung Galaxy S20 and newer, Google Pixel 4 and newer, and select Xiaomi and OnePlus devices.',
            },
          },
        ],
      },
    ],
  },
  {
    path: '/esim',
    slug: 'esim',
    title: 'Buy Travel eSIM Online (190+ Countries) | Instant QR Delivery — Simsdey',
    description:
      'Buy affordable prepaid 4G/5G travel eSIM data plans online for USA, UK, Europe, Asia, and 190+ destinations. Instant QR code & SM-DP+ activation with zero roaming fees on Simsdey.',
    keywords:
      'buy travel esim, buy esim online, prepaid travel esim, international esim data, global esim qr code, simsdey esim',
    h1: 'Buy Travel eSIM Online — 190+ Countries',
    summary:
      'Browse and buy prepaid 4G/5G travel eSIM data packages on Simsdey with automated QR code delivery and zero international roaming fees.',
    highlights: [
      'Instant QR code and SM-DP+ activation immediately after checkout',
      'Local, regional, and global eSIM plans across 190+ countries',
      'Keep your primary SIM active for calls and WhatsApp while using travel data',
    ],
    jsonLd: [
      {
        '@context': 'https://schema.org',
        '@type': 'Service',
        name: 'Simsdey Global Travel eSIM Store',
        serviceType: 'Prepaid International Travel eSIM Data Plans',
        provider: { '@type': 'Organization', name: 'Simsdey', url: SITE_URL },
        areaServed: 'Worldwide',
        url: `${SITE_URL}/esim`,
      },
      {
        '@context': 'https://schema.org',
        '@type': 'BreadcrumbList',
        itemListElement: [
          { '@type': 'ListItem', position: 1, name: 'Simsdey', item: SITE_URL },
          { '@type': 'ListItem', position: 2, name: 'Buy Travel eSIM', item: `${SITE_URL}/esim` },
        ],
      },
    ],
  },
  {
    path: '/numbers',
    slug: 'numbers',
    title: 'Buy Virtual Phone Number Online | US & Canada SMS & Voice — Simsdey',
    description:
      'Buy and rent private virtual phone numbers in the USA and Canada for SMS messaging, voice calling, and account privacy on Simsdey. Daily, weekly, and monthly plans.',
    keywords:
      'buy virtual number, buy virtual phone number, rent us phone number, second phone number online, private virtual number sms, simsdey numbers',
    h1: 'Buy Virtual Phone Numbers — US & Canada',
    summary:
      'Search and buy private carrier-grade virtual phone numbers on Simsdey with flexible daily, weekly, and monthly subscriptions for SMS and voice calls.',
    highlights: [
      'Real US (+1) and Canada (+1) local and mobile virtual phone numbers',
      'Supports two-way SMS and in-app VoIP voice calling',
      'Flexible daily, weekly, and monthly rental terms with instant provisioning',
    ],
    jsonLd: [
      {
        '@context': 'https://schema.org',
        '@type': 'Service',
        name: 'Simsdey Virtual Phone Numbers',
        serviceType: 'Virtual Phone Number Rental & VoIP Calling',
        provider: { '@type': 'Organization', name: 'Simsdey', url: SITE_URL },
        areaServed: ['United States', 'Canada'],
        url: `${SITE_URL}/numbers`,
      },
      {
        '@context': 'https://schema.org',
        '@type': 'BreadcrumbList',
        itemListElement: [
          { '@type': 'ListItem', position: 1, name: 'Simsdey', item: SITE_URL },
          { '@type': 'ListItem', position: 2, name: 'Buy Virtual Phone Number', item: `${SITE_URL}/numbers` },
        ],
      },
    ],
  },
  {
    path: '/verify',
    slug: 'verify',
    title: 'Buy Quick Verification OTP Numbers Online | Instant SMS Codes — Simsdey',
    description:
      'Buy quick verification OTP numbers online for WhatsApp, Telegram, OpenAI, Google, and 100+ platforms. Instant SMS code delivery with auto wallet refund if no SMS arrives on Simsdey.',
    keywords:
      'buy quick verification otp, buy sms otp online, temporary verification number, buy otp number whatsapp, receive sms verification code, simsdey verify',
    h1: 'Buy Quick Verification OTP Numbers Online',
    summary:
      'Order single-use virtual verification numbers on Simsdey to receive instant SMS OTP codes for supported apps and websites, backed by automatic 15-minute wallet refunds.',
    highlights: [
      'Live stock for WhatsApp, Telegram, Google, OpenAI, Apple, and 100+ services',
      'Non-VoIP carrier routes for high OTP delivery reliability',
      'Automatic wallet credit refund if no verification SMS arrives within 15 minutes',
    ],
    jsonLd: [
      {
        '@context': 'https://schema.org',
        '@type': 'Service',
        name: 'Simsdey Quick Verification OTP',
        serviceType: 'Instant SMS OTP Verification Numbers',
        provider: { '@type': 'Organization', name: 'Simsdey', url: SITE_URL },
        areaServed: 'Worldwide',
        url: `${SITE_URL}/verify`,
      },
      {
        '@context': 'https://schema.org',
        '@type': 'BreadcrumbList',
        itemListElement: [
          { '@type': 'ListItem', position: 1, name: 'Simsdey', item: SITE_URL },
          { '@type': 'ListItem', position: 2, name: 'Buy Quick Verification OTP', item: `${SITE_URL}/verify` },
        ],
      },
    ],
  },
  {
    path: '/compatibility',
    slug: 'compatibility',
    title: 'eSIM Device Compatibility Checker | iPhone, Samsung, Pixel — Simsdey',
    description:
      'Check if your smartphone supports eSIM before buying a travel eSIM. Verify Apple iPhone, Samsung Galaxy, Google Pixel, Xiaomi, and OnePlus models on Simsdey.',
    keywords: 'esim compatibility checker, does my phone support esim, travel esim supported phones, simsdey',
    h1: 'eSIM Device Compatibility Checker',
    summary: 'Verify whether your iOS or Android smartphone supports Simsdey travel eSIM installation.',
    highlights: [
      'Covers Apple iPhone, Samsung Galaxy, Google Pixel, Xiaomi, and OnePlus models',
      'Step-by-step *#06# EID check guide',
    ],
  },
  {
    path: '/referrals',
    slug: 'referrals',
    title: 'Refer & Earn Instant Credit | Invite Friends — Simsdey',
    description:
      'Share your Simsdey referral link with friends. Earn an instant reward on their first OTP, virtual number, or travel eSIM order, plus give them $1.50 off $12+ eSIMs.',
    keywords: 'simsdey referrals, esim promo code, referral credit, simsdey rewards',
    h1: 'Refer Friends & Earn Instant Simsdey Credit',
    summary: 'Invite friends to Simsdey and earn instant wallet credit on their first order.',
    highlights: ['Give $1.50 off $12+ travel eSIMs', 'Earn instant rewards on first OTP, number, or eSIM purchase'],
  },
  {
    path: '/wallet',
    slug: 'wallet',
    title: 'Wallet & Instant Top-Ups | Card & Mobile Money — Simsdey',
    description:
      'Manage your Simsdey wallet balance, top up via Card or Mobile Money, and pay seamlessly for travel eSIMs, virtual numbers, and SMS OTP verifications.',
    keywords: 'simsdey wallet, paystack esim payment, mobile money esim, telecom wallet',
    h1: 'Simsdey Wallet & Instant Top-Ups',
    summary: 'Fund your Simsdey telecom wallet securely with Card or Mobile Money and track every order.',
    highlights: ['Multi-currency display', 'Instant Card & Mobile Money checkout via Paystack'],
  },
  {
    path: '/privacy',
    slug: 'privacy',
    title: 'Privacy Policy | Data Protection & Minimization — Simsdey',
    description:
      'How Simsdey collects, minimizes, and protects customer data under Ghana Data Protection Act 843, GDPR, and international privacy standards.',
    keywords: 'simsdey privacy policy, telecom data protection',
    h1: 'Simsdey Privacy Policy',
    summary: 'Learn how Simsdey handles and protects your account and telecom order data.',
    highlights: [],
  },
  {
    path: '/terms',
    slug: 'terms',
    title: 'Terms & Conditions | Service Rules & Acceptable Use — Simsdey',
    description:
      'Terms governing use of Simsdey travel eSIMs, virtual phone numbers, SMS OTP verifications, and wallet balances.',
    keywords: 'simsdey terms and conditions, acceptable use policy',
    h1: 'Simsdey Terms & Conditions',
    summary: 'Read the service terms for Simsdey travel eSIMs, virtual numbers, and OTP verifications.',
    highlights: [],
  },
  {
    path: '/cookies',
    slug: 'cookies',
    title: 'Cookie & Browser Storage Policy — Simsdey',
    description:
      'Details on essential authentication and payment storage used by Simsdey, plus controls to manage optional preference storage.',
    keywords: 'simsdey cookie policy',
    h1: 'Simsdey Cookie & Storage Policy',
    summary: 'Understand essential and optional browser storage used on simsdey.com.',
    highlights: [],
  },
  {
    path: '/refund-policy',
    slug: 'refund-policy',
    slugPath: '/refund-policy',
    title: 'Refund & Cancellation Policy — Simsdey',
    description:
      'Eligibility terms for automatic wallet credits on undelivered OTPs, eSIM provisioning issues, and virtual phone number rentals.',
    keywords: 'simsdey refund policy, otp auto refund',
    h1: 'Simsdey Refund & Cancellation Policy',
    summary: 'Automatic wallet credit rules for undelivered SMS OTPs and eSIM support.',
    highlights: [],
  },
];

export const ROUTE_ALIAS_CANONICAL = {
  '/home': '/',
  '/sms-verification': '/verify',
};

export function getSeoMetaForPath(pathname) {
  const normalized = pathname.length > 1 ? pathname.replace(/\/+$/, '') : '/';
  const canonicalPath = ROUTE_ALIAS_CANONICAL[normalized] || normalized;
  const matched = PUBLIC_SEO_ROUTES.find((r) => r.path === canonicalPath);

  if (matched) {
    return {
      ...matched,
      canonicalUrl: `${SITE_URL}${matched.path === '/' ? '/' : matched.path}`,
      noindex: false,
    };
  }

  const isPrivateRoute = canonicalPath.startsWith('/admin') || canonicalPath === '/profile';
  return {
    path: canonicalPath,
    title: 'Simsdey — Buy Travel eSIMs, Virtual Numbers & Quick SMS OTP',
    description:
      'Buy prepaid travel eSIM data across 190+ countries, rent private virtual phone numbers, and buy quick verification OTPs on Simsdey.',
    keywords: 'simsdey, buy travel esim, buy virtual number, buy quick verification otp',
    canonicalUrl: `${SITE_URL}${canonicalPath}`,
    noindex: isPrivateRoute,
    jsonLd: [],
  };
}
