import '../models/currency_model.dart';
import 'paystack_service.dart';

class CurrencyService {
  static const CurrencyModel usd = CurrencyModel(
    code: 'USD',
    name: 'US Dollar',
    symbol: '\$',
    usdRate: 1.0,
    flag: '🇺🇸',
  );

  static CurrencyModel get ghs => CurrencyModel(
        code: 'GHS',
        name: 'Ghanaian Cedi',
        symbol: 'GH₵',
        usdRate: PaystackService.currentUsdToGhsRate,
        flag: '🇬🇭',
      );

  static const CurrencyModel ngn = CurrencyModel(
    code: 'NGN',
    name: 'Nigerian Naira',
    symbol: '₦',
    usdRate: 1680.0,
    flag: '🇳🇬',
  );

  static const CurrencyModel gbp = CurrencyModel(
    code: 'GBP',
    name: 'British Pound',
    symbol: '£',
    usdRate: 0.79,
    flag: '🇬🇧',
  );

  static const CurrencyModel eur = CurrencyModel(
    code: 'EUR',
    name: 'Euro',
    symbol: '€',
    usdRate: 0.92,
    flag: '🇪🇺',
  );

  static const CurrencyModel kes = CurrencyModel(
    code: 'KES',
    name: 'Kenyan Shilling',
    symbol: 'KSh',
    usdRate: 130.0,
    flag: '🇰🇪',
  );

  static const CurrencyModel zar = CurrencyModel(
    code: 'ZAR',
    name: 'South African Rand',
    symbol: 'R',
    usdRate: 18.50,
    flag: '🇿🇦',
  );

  static const CurrencyModel cad = CurrencyModel(
    code: 'CAD',
    name: 'Canadian Dollar',
    symbol: 'CA\$',
    usdRate: 1.36,
    flag: '🇨🇦',
  );

  static const CurrencyModel aud = CurrencyModel(
    code: 'AUD',
    name: 'Australian Dollar',
    symbol: 'A\$',
    usdRate: 1.52,
    flag: '🇦🇺',
  );

  static const CurrencyModel inr = CurrencyModel(
    code: 'INR',
    name: 'Indian Rupee',
    symbol: '₹',
    usdRate: 83.50,
    flag: '🇮🇳',
  );

  static const CurrencyModel aed = CurrencyModel(
    code: 'AED',
    name: 'UAE Dirham',
    symbol: 'AED',
    usdRate: 3.67,
    flag: '🇦🇪',
  );

  static const CurrencyModel php = CurrencyModel(
    code: 'PHP',
    name: 'Philippine Peso',
    symbol: '₱',
    usdRate: 57.50,
    flag: '🇵🇭',
  );

  static const CurrencyModel brl = CurrencyModel(
    code: 'BRL',
    name: 'Brazilian Real',
    symbol: 'R\$',
    usdRate: 5.65,
    flag: '🇧🇷',
  );

  static const CurrencyModel cny = CurrencyModel(
    code: 'CNY',
    name: 'Chinese Yuan',
    symbol: '¥',
    usdRate: 7.24,
    flag: '🇨🇳',
  );

  static const CurrencyModel jpy = CurrencyModel(
    code: 'JPY',
    name: 'Japanese Yen',
    symbol: '¥',
    usdRate: 155.0,
    flag: '🇯🇵',
    decimalPlaces: 0,
  );

  static const CurrencyModel xof = CurrencyModel(
    code: 'XOF',
    name: 'West African CFA',
    symbol: 'CFA',
    usdRate: 605.0,
    flag: '🌍',
    decimalPlaces: 0,
  );

  static const CurrencyModel tzs = CurrencyModel(
    code: 'TZS',
    name: 'Tanzanian Shilling',
    symbol: 'TSh',
    usdRate: 2600.0,
    flag: '🇹🇿',
    decimalPlaces: 0,
  );

  static const CurrencyModel ugx = CurrencyModel(
    code: 'UGX',
    name: 'Ugandan Shilling',
    symbol: 'USh',
    usdRate: 3750.0,
    flag: '🇺🇬',
    decimalPlaces: 0,
  );

  static const CurrencyModel rwf = CurrencyModel(
    code: 'RWF',
    name: 'Rwandan Franc',
    symbol: 'FRw',
    usdRate: 1320.0,
    flag: '🇷🇼',
    decimalPlaces: 0,
  );

  static const CurrencyModel egp = CurrencyModel(
    code: 'EGP',
    name: 'Egyptian Pound',
    symbol: 'E£',
    usdRate: 48.0,
    flag: '🇪🇬',
  );

  /// All supported currencies (with live admin-configured GHS rate)
  static List<CurrencyModel> get supportedCurrencies => [
    usd,
    ghs,
    ngn,
    gbp,
    eur,
    kes,
    zar,
    cad,
    aud,
    inr,
    aed,
    php,
    brl,
    jpy,
    cny,
    xof,
    tzs,
    ugx,
    rwf,
    egp,
  ];

  /// Find currency by code (case-insensitive, default to USD)
  static CurrencyModel getCurrency(String? code) {
    if (code == null || code.trim().isEmpty) return usd;
    final upper = code.trim().toUpperCase();
    return supportedCurrencies.firstWhere(
      (c) => c.code == upper,
      orElse: () => usd,
    );
  }

  /// Map Country ISO code to default native currency
  static CurrencyModel getCurrencyForCountry(String? countryCode) {
    if (countryCode == null || countryCode.trim().isEmpty) return usd;
    final upper = countryCode.trim().toUpperCase();

    switch (upper) {
      case 'GH':
        return ghs;
      case 'NG':
        return ngn;
      case 'GB':
      case 'UK':
        return gbp;
      case 'KE':
        return kes;
      case 'ZA':
        return zar;
      case 'CA':
        return cad;
      case 'AU':
        return aud;
      case 'IN':
        return inr;
      case 'AE':
        return aed;
      case 'PH':
        return php;
      case 'BR':
        return brl;
      case 'JP':
        return jpy;
      case 'EG':
        return egp;
      case 'TZ':
        return tzs;
      case 'UG':
        return ugx;
      case 'RW':
        return rwf;
      // Eurozone countries
      case 'AT': // Austria
      case 'BE': // Belgium
      case 'CY': // Cyprus
      case 'EE': // Estonia
      case 'FI': // Finland
      case 'FR': // France
      case 'DE': // Germany
      case 'GR': // Greece
      case 'IE': // Ireland
      case 'IT': // Italy
      case 'LV': // Latvia
      case 'LT': // Lithuania
      case 'LU': // Luxembourg
      case 'MT': // Malta
      case 'NL': // Netherlands
      case 'PT': // Portugal
      case 'SK': // Slovakia
      case 'SI': // Slovenia
      case 'ES': // Spain
        return eur;
      // West & Central African CFA
      case 'BJ': // Benin
      case 'BF': // Burkina Faso
      case 'CI': // Côte d'Ivoire
      case 'ML': // Mali
      case 'NE': // Niger
      case 'SN': // Senegal
      case 'TG': // Togo
      case 'CM': // Cameroon
      case 'GA': // Gabon
      case 'CG': // Congo
        return xof;
      case 'US':
      default:
        return usd;
    }
  }

  /// Convert USD amount to specified target currency
  static double convertFromUsd(num amountUsd, String targetCurrencyCode) {
    final currency = getCurrency(targetCurrencyCode);
    return currency.fromUsd(amountUsd);
  }

  /// Convert local amount to USD
  static double convertToUsd(num localAmount, String sourceCurrencyCode) {
    final currency = getCurrency(sourceCurrencyCode);
    return currency.toUsd(localAmount);
  }

  /// Formats a USD amount in the active/target currency
  static String formatUsd(num amountUsd, String targetCurrencyCode) {
    final currency = getCurrency(targetCurrencyCode);
    return currency.format(amountUsd, isUsd: true);
  }
}

