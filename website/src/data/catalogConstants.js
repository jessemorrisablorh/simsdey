/**
 * Official Telecom & Device Registry for Simsdey
 * Aligned 1-to-1 with Flutter mobile app:
 * - lib/core/constants/countries.dart
 * - lib/core/services/telecom_service.dart
 * - lib/features/numbers/models/sms_activation_model.dart
 * - lib/features/esim/services/device_compatibility_service.dart
 */

export const POPULAR_COUNTRIES = [
  { code: 'US', name: 'United States', flag: '🇺🇸', popular: true, regions: 'North America', startingPrice: 0.60, prefix: '+1' },
  { code: 'GB', name: 'United Kingdom', flag: '🇬🇧', popular: true, regions: 'Europe', startingPrice: 0.60, prefix: '+44' },
  { code: 'DE', name: 'Germany', flag: '🇩🇪', popular: true, regions: 'Europe', startingPrice: 0.60, prefix: '+49' },
  { code: 'EU', name: 'Europe (34 Countries)', flag: '🇪🇺', popular: true, regions: 'Europe', startingPrice: 0.90, prefix: '+31' },
  { code: 'GLOBAL', name: 'Global (120+ Countries)', flag: '🌐', popular: true, regions: 'Global', startingPrice: 1.50, prefix: '+1' },
  { code: 'GH', name: 'Ghana', flag: '🇬🇭', popular: true, regions: 'Africa', startingPrice: 0.60, prefix: '+233' },
  { code: 'NG', name: 'Nigeria', flag: '🇳🇬', popular: true, regions: 'Africa', startingPrice: 0.60, prefix: '+234' },
  { code: 'CA', name: 'Canada', flag: '🇨🇦', popular: false, regions: 'North America', startingPrice: 0.60, prefix: '+1' },
  { code: 'FR', name: 'France', flag: '🇫🇷', popular: false, regions: 'Europe', startingPrice: 0.60, prefix: '+33' },
  { code: 'ES', name: 'Spain', flag: '🇪🇸', popular: false, regions: 'Europe', startingPrice: 0.60, prefix: '+34' },
  { code: 'IT', name: 'Italy', flag: '🇮🇹', popular: false, regions: 'Europe', startingPrice: 0.60, prefix: '+39' },
  { code: 'NL', name: 'Netherlands', flag: '🇳🇱', popular: false, regions: 'Europe', startingPrice: 0.60, prefix: '+31' },
  { code: 'JP', name: 'Japan', flag: '🇯🇵', popular: false, regions: 'Asia', startingPrice: 0.60, prefix: '+81' },
  { code: 'AE', name: 'United Arab Emirates', flag: '🇦🇪', popular: false, regions: 'Middle East', startingPrice: 0.60, prefix: '+971' },
  { code: 'TR', name: 'Turkey', flag: '🇹🇷', popular: false, regions: 'Middle East', startingPrice: 0.60, prefix: '+90' },
  { code: 'SG', name: 'Singapore', flag: '🇸🇬', popular: false, regions: 'Asia', startingPrice: 0.60, prefix: '+65' },
  { code: 'ZA', name: 'South Africa', flag: '🇿🇦', popular: false, regions: 'Africa', startingPrice: 0.60, prefix: '+27' },
  { code: 'KE', name: 'Kenya', flag: '🇰🇪', popular: false, regions: 'Africa', startingPrice: 0.60, prefix: '+254' },
];

export const ESIM_PLANS_BY_COUNTRY = {
  US: [
    { id: 'esim-us-1gb', name: 'USA Explorer - 1GB', dataAllowanceMb: 1024, validityDays: 7, price: 5.00, networkCoverage: '4G LTE / 5G Ultra', supportedNetworks: ['AT&T', 'T-Mobile'], bestValue: false },
    { id: 'esim-us-5gb', name: 'USA Unlimited Comfort - 5GB', dataAllowanceMb: 5120, validityDays: 30, price: 15.00, networkCoverage: '4G LTE / 5G Ultra', supportedNetworks: ['AT&T', 'T-Mobile', 'Verizon'], bestValue: true },
    { id: 'esim-us-10gb', name: 'USA High Roller - 10GB', dataAllowanceMb: 10240, validityDays: 30, price: 25.00, networkCoverage: '4G LTE / 5G Ultra', supportedNetworks: ['AT&T', 'T-Mobile', 'Verizon'], bestValue: false },
  ],
  GB: [
    { id: 'esim-uk-3gb', name: 'UK Traveler - 3GB', dataAllowanceMb: 3072, validityDays: 14, price: 9.50, networkCoverage: '5G Nationwide', supportedNetworks: ['EE', 'Vodafone', 'O2'], bestValue: false },
    { id: 'esim-uk-10gb', name: 'UK Unlimited Pro - 10GB', dataAllowanceMb: 10240, validityDays: 30, price: 22.00, networkCoverage: '5G Nationwide', supportedNetworks: ['EE', 'Vodafone', 'O2'], bestValue: true },
  ],
  DE: [
    { id: 'esim-de-5gb', name: 'Germany FastPass - 5GB', dataAllowanceMb: 5120, validityDays: 30, price: 14.00, networkCoverage: 'LTE / 5G High-Speed', supportedNetworks: ['Telekom', 'Vodafone DE'], bestValue: true },
  ],
  EU: [
    { id: 'esim-eu-10gb', name: 'EuroConnect 34 Countries - 10GB', dataAllowanceMb: 10240, validityDays: 30, price: 28.00, networkCoverage: '4G/5G Across 34 European Countries', supportedNetworks: ['Telekom', 'Orange', 'Vodafone'], bestValue: true },
  ],
  GLOBAL: [
    { id: 'esim-global-5gb', name: 'Global Nomad - 5GB (120+ Countries)', dataAllowanceMb: 5120, validityDays: 60, price: 38.00, networkCoverage: 'Tier 1 Global Multi-Carrier', supportedNetworks: ['AT&T', 'Vodafone', 'Docomo'], bestValue: true },
  ],
};

export function getPlansForCountry(code, name) {
  if (ESIM_PLANS_BY_COUNTRY[code]) return ESIM_PLANS_BY_COUNTRY[code];
  const cName = name || code;
  return [
    { id: `esim-${code.toLowerCase()}-1gb`, name: `${cName} Explorer - 1GB`, dataAllowanceMb: 1024, validityDays: 7, price: 4.50, networkCoverage: '4G LTE / 5G High Speed', supportedNetworks: ['Tier-1 Local Carrier'], bestValue: false },
    { id: `esim-${code.toLowerCase()}-3gb`, name: `${cName} Standard - 3GB`, dataAllowanceMb: 3072, validityDays: 15, price: 9.00, networkCoverage: '4G LTE / 5G High Speed', supportedNetworks: ['Tier-1 Local Carrier'], bestValue: true },
    { id: `esim-${code.toLowerCase()}-5gb`, name: `${cName} Comfort - 5GB`, dataAllowanceMb: 5120, validityDays: 30, price: 14.00, networkCoverage: '4G LTE / 5G High Speed', supportedNetworks: ['Tier-1 Local Carrier'], bestValue: false },
    { id: `esim-${code.toLowerCase()}-10gb`, name: `${cName} Pro Traveler - 10GB`, dataAllowanceMb: 10240, validityDays: 30, price: 24.00, networkCoverage: '4G LTE / 5G High Speed', supportedNetworks: ['Tier-1 Local Carrier'], bestValue: false },
  ];
}

/**
 * Dynamic SMS Retail Markup Calculation
 * Matches exact formula from Flutter mobile app:
 * lib/features/numbers/screens/sms_verification_marketplace_screen.dart (lines 535-538, 1217-1219)
 * (wholesale * 1.45 + 0.15) rounded to 2 decimal places.
 */
export function calculateSmsRetailPrice(wholesaleUsd) {
  const w = Number(wholesaleUsd) || 0.40;
  return Number((w * 1.45 + 0.15).toFixed(2));
}

export const POPULAR_SMS_SERVICES = [
  { id: 'whatsapp', name: 'WhatsApp', category: 'Messaging', iconAsset: '/icons/services/whatsapp.png', wholesalePriceUsd: 0.45, basePriceUsd: 0.80, successRate: 0.99, rank: 1 },
  { id: 'telegram', name: 'Telegram', category: 'Messaging', iconAsset: '/icons/services/telegram.png', wholesalePriceUsd: 0.40, basePriceUsd: 0.73, successRate: 0.98, rank: 2 },
  { id: 'openai', name: 'OpenAI / ChatGPT', category: 'AI & Tools', iconAsset: '/icons/services/openai.png', wholesalePriceUsd: 0.50, basePriceUsd: 0.88, successRate: 0.98, rank: 3 },
  { id: 'google', name: 'Google / Gmail / YouTube', category: 'Tech & Services', iconAsset: '/icons/services/google.png', wholesalePriceUsd: 0.55, basePriceUsd: 0.95, successRate: 0.97, rank: 4 },
  { id: 'instagram', name: 'Instagram', category: 'Social', iconAsset: '/icons/services/instagram.png', wholesalePriceUsd: 0.35, basePriceUsd: 0.66, successRate: 0.98, rank: 5 },
  { id: 'twitter', name: 'X (Twitter)', category: 'Social', iconAsset: '/icons/services/twitter.png', wholesalePriceUsd: 0.40, basePriceUsd: 0.73, successRate: 0.96, rank: 6 },
  { id: 'tiktok', name: 'TikTok', category: 'Social', iconAsset: '/icons/services/tiktok.png', wholesalePriceUsd: 0.38, basePriceUsd: 0.70, successRate: 0.97, rank: 7 },
  { id: 'discord', name: 'Discord', category: 'Social & Gaming', iconAsset: '/icons/services/discord.png', wholesalePriceUsd: 0.35, basePriceUsd: 0.66, successRate: 0.99, rank: 8 },
  { id: 'apple', name: 'Apple ID / iCloud', category: 'Tech & Services', iconAsset: '/icons/services/apple.png', wholesalePriceUsd: 0.65, basePriceUsd: 1.09, successRate: 0.95, rank: 9 },
  { id: 'netflix', name: 'Netflix', category: 'Entertainment', iconAsset: '/icons/services/netflix.png', wholesalePriceUsd: 0.50, basePriceUsd: 0.88, successRate: 0.96, rank: 10 },
  { id: 'uber', name: 'Uber / Uber Eats', category: 'Tech & Services', iconAsset: '/icons/services/uber.png', wholesalePriceUsd: 0.45, basePriceUsd: 0.80, successRate: 0.98, rank: 11 },
  { id: 'tinder', name: 'Tinder', category: 'Social', iconAsset: '/icons/services/tinder.png', wholesalePriceUsd: 0.55, basePriceUsd: 0.95, successRate: 0.97, rank: 12 },
  { id: 'steam', name: 'Steam Gaming', category: 'Social & Gaming', iconAsset: '/icons/services/steam.png', wholesalePriceUsd: 0.35, basePriceUsd: 0.66, successRate: 0.99, rank: 13 },
  { id: 'microsoft', name: 'Microsoft / Outlook', category: 'Tech & Services', iconAsset: '/icons/services/microsoft.png', wholesalePriceUsd: 0.45, basePriceUsd: 0.80, successRate: 0.98, rank: 14 },
  { id: 'paypal', name: 'PayPal', category: 'Finance', iconAsset: '/icons/services/paypal.png', wholesalePriceUsd: 0.85, basePriceUsd: 1.38, successRate: 0.96, rank: 15 },
  { id: 'amazon', name: 'Amazon', category: 'Tech & Services', iconAsset: '/icons/services/amazon.png', wholesalePriceUsd: 0.45, basePriceUsd: 0.80, successRate: 0.96, rank: 16 },
  { id: 'facebook', name: 'Facebook / Meta', category: 'Social', iconAsset: '/icons/services/facebook.png', wholesalePriceUsd: 0.40, basePriceUsd: 0.73, successRate: 0.97, rank: 17 },
  { id: 'snapchat', name: 'Snapchat', category: 'Social', iconAsset: '/icons/services/snapchat.png', wholesalePriceUsd: 0.45, basePriceUsd: 0.80, successRate: 0.97, rank: 18 },
  { id: 'linkedin', name: 'LinkedIn', category: 'Tech & Services', iconAsset: '/icons/services/linkedin.png', wholesalePriceUsd: 0.50, basePriceUsd: 0.88, successRate: 0.96, rank: 19 },
  { id: 'spotify', name: 'Spotify', category: 'Entertainment', iconAsset: '/icons/services/spotify.png', wholesalePriceUsd: 0.40, basePriceUsd: 0.73, successRate: 0.98, rank: 20 },
  { id: 'reddit', name: 'Reddit', category: 'Social', iconAsset: '/icons/services/reddit.png', wholesalePriceUsd: 0.35, basePriceUsd: 0.66, successRate: 0.97, rank: 21 },
  { id: 'any_other', name: 'Others (Any Service)', category: 'Others', iconAsset: '/icons/services/any_other.png', wholesalePriceUsd: 0.40, basePriceUsd: 0.73, successRate: 0.97, rank: 22, description: 'Verification for any unlisted app, service, or website' },
];

export const COMPATIBLE_DEVICES = [
  { brand: 'Apple', models: ['iPhone 16 / 16 Pro / 16 Pro Max', 'iPhone 15 / 15 Plus / 15 Pro / 15 Pro Max', 'iPhone 14 / 14 Plus / 14 Pro', 'iPhone 13 / 13 mini / 13 Pro', 'iPhone 12 / 12 Pro', 'iPhone 11 / 11 Pro', 'iPhone XR / XS / XS Max', 'iPhone SE (2nd & 3rd Gen)'], compatible: true },
  { brand: 'Samsung', models: ['Galaxy S24 / S24+ / S24 Ultra', 'Galaxy S23 / S23+ / S23 Ultra', 'Galaxy S22 / S22+ / S22 Ultra', 'Galaxy S21 / S21+ / S21 Ultra', 'Galaxy Z Fold5 / Fold4 / Fold3', 'Galaxy Z Flip5 / Flip4 / Flip3'], compatible: true },
  { brand: 'Google', models: ['Pixel 9 / 9 Pro / 9 Pro Fold', 'Pixel 8 / 8 Pro / 8a', 'Pixel 7 / 7 Pro / 7a', 'Pixel 6 / 6 Pro / 6a', 'Pixel 5 / 5a', 'Pixel 4 / 4 XL / 4a'], compatible: true },
  { brand: 'Xiaomi / Redmi', models: ['Xiaomi 14 / 14 Pro', 'Xiaomi 13 / 13 Pro', 'Xiaomi 12T Pro', 'Redmi Note 13 Pro+ 5G'], compatible: true },
  { brand: 'OnePlus', models: ['OnePlus 12', 'OnePlus 11', 'OnePlus Open'], compatible: true },
  { brand: 'Other / Budget', models: ['iPhone 8 / 7 / 6s (Legacy)', 'Samsung Galaxy A series (A14, A15, A04 etc.)', 'Infinix & Tecno Budget models'], compatible: false },
];
