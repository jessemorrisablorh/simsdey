import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';

class DeviceCompatibilityResult {
  final bool isCompatible;
  final String deviceName;
  final String operatingSystem;
  final bool supports5G;
  final bool supportsDualSim;
  final List<String> supportedFeatures;
  final String summary;
  final String carrierUnlockNotice;

  const DeviceCompatibilityResult({
    required this.isCompatible,
    required this.deviceName,
    required this.operatingSystem,
    required this.supports5G,
    required this.supportsDualSim,
    required this.supportedFeatures,
    required this.summary,
    required this.carrierUnlockNotice,
  });
}

class DeviceCompatibilityService {
  static final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  /// Curated Knowledge Base of Verified eSIM Smartphone Models
  static const List<String> knownEsimModels = [
    // Apple iPhones (iPhone XS / XR and newer)
    'iPhone XS', 'iPhone XS Max', 'iPhone XR',
    'iPhone 11', 'iPhone 11 Pro', 'iPhone 11 Pro Max',
    'iPhone SE (2nd Gen)', 'iPhone SE (3rd Gen)',
    'iPhone 12', 'iPhone 12 Mini', 'iPhone 12 Pro', 'iPhone 12 Pro Max',
    'iPhone 13', 'iPhone 13 Mini', 'iPhone 13 Pro', 'iPhone 13 Pro Max',
    'iPhone 14', 'iPhone 14 Plus', 'iPhone 14 Pro', 'iPhone 14 Pro Max',
    'iPhone 15', 'iPhone 15 Plus', 'iPhone 15 Pro', 'iPhone 15 Pro Max',
    'iPhone 16', 'iPhone 16 Plus', 'iPhone 16 Pro', 'iPhone 16 Pro Max',

    // Google Pixel (Pixel 3a and newer)
    'Google Pixel 3a', 'Google Pixel 3a XL',
    'Google Pixel 4', 'Google Pixel 4 XL', 'Google Pixel 4a', 'Google Pixel 4a (5G)',
    'Google Pixel 5', 'Google Pixel 5a',
    'Google Pixel 6', 'Google Pixel 6 Pro', 'Google Pixel 6a',
    'Google Pixel 7', 'Google Pixel 7 Pro', 'Google Pixel 7a',
    'Google Pixel 8', 'Google Pixel 8 Pro', 'Google Pixel 8a',
    'Google Pixel 9', 'Google Pixel 9 Pro', 'Google Pixel 9 Pro XL', 'Google Pixel 9 Pro Fold',
    'Google Pixel Fold',

    // Samsung Galaxy (Flagship S, Note & Z series)
    'Samsung Galaxy S20', 'Samsung Galaxy S20+', 'Samsung Galaxy S20 Ultra',
    'Samsung Galaxy S21', 'Samsung Galaxy S21+', 'Samsung Galaxy S21 Ultra',
    'Samsung Galaxy S22', 'Samsung Galaxy S22+', 'Samsung Galaxy S22 Ultra',
    'Samsung Galaxy S23', 'Samsung Galaxy S23+', 'Samsung Galaxy S23 Ultra', 'Samsung Galaxy S23 FE',
    'Samsung Galaxy S24', 'Samsung Galaxy S24+', 'Samsung Galaxy S24 Ultra',
    'Samsung Galaxy S25', 'Samsung Galaxy S25+', 'Samsung Galaxy S25 Ultra',
    'Samsung Galaxy Note 20', 'Samsung Galaxy Note 20 Ultra',
    'Samsung Galaxy Z Flip', 'Samsung Galaxy Z Flip 3', 'Samsung Galaxy Z Flip 4', 'Samsung Galaxy Z Flip 5', 'Samsung Galaxy Z Flip 6',
    'Samsung Galaxy Z Fold', 'Samsung Galaxy Z Fold 2', 'Samsung Galaxy Z Fold 3', 'Samsung Galaxy Z Fold 4', 'Samsung Galaxy Z Fold 5', 'Samsung Galaxy Z Fold 6',
    'Samsung Galaxy A54 5G', 'Samsung Galaxy A55 5G',

    // Xiaomi & Others
    'Xiaomi 12T Pro', 'Xiaomi 13', 'Xiaomi 13 Pro', 'Xiaomi 13T', 'Xiaomi 13T Pro',
    'Xiaomi 14', 'Xiaomi 14 Pro', 'Xiaomi 14 Ultra', 'Xiaomi 14T', 'Xiaomi 14T Pro',
    'Motorola Razr', 'Motorola Razr 40', 'Motorola Razr 50 Ultra', 'Motorola Edge 40 Pro', 'Motorola Edge 50 Pro',
    'Oppo Find X3 Pro', 'Oppo Find X5', 'Oppo Find X5 Pro', 'Oppo Find N2 Flip', 'Oppo Find N3 Flip',
    'Sony Xperia 1 IV', 'Sony Xperia 1 V', 'Sony Xperia 5 IV', 'Sony Xperia 10 IV',
    'Honor Magic 4 Pro', 'Honor Magic 5 Pro', 'Honor Magic 6 Pro',
  ];

  /// Brands that NEVER produce built-in eSIM hardware on their budget phones
  static const List<String> incompatibleBrands = [
    'tecno',
    'infinix',
    'itel',
    'transsion',
    'realme',
    'poco',
    'blu',
    'umidigi',
    'oukitel',
    'blackview',
  ];

  /// Scans and evaluates current device hardware profile using actual OS APIs
  static Future<DeviceCompatibilityResult> checkCurrentDevice() async {
    // Micro-delay for visual radar animation in UI
    await Future.delayed(const Duration(milliseconds: 600));

    if (kIsWeb) {
      return const DeviceCompatibilityResult(
        isCompatible: false,
        deviceName: 'Web Browser',
        operatingSystem: 'Web',
        supports5G: false,
        supportsDualSim: false,
        supportedFeatures: ['Browser Environment', 'Manual LPA Entry Supported'],
        summary:
            'Web browsers do not contain native telecom eSIM chips. Check your smartphone directly.',
        carrierUnlockNotice:
            'Install the Simsdey Android or iOS app to scan your phone hardware directly.',
      );
    }

    try {
      if (Platform.isAndroid) {
        return _checkAndroidDevice();
      } else if (Platform.isIOS) {
        return _checkIosDevice();
      } else {
        return DeviceCompatibilityResult(
          isCompatible: false,
          deviceName: '${Platform.operatingSystem} Machine',
          operatingSystem: Platform.operatingSystem,
          supports5G: false,
          supportsDualSim: false,
          supportedFeatures: ['Desktop / Emulator Platform'],
          summary: 'eSIM profiles require a physical mobile smartphone hardware chipset.',
          carrierUnlockNotice: 'Please test on a physical Android or iOS device.',
        );
      }
    } catch (e) {
      debugPrint('[DeviceCompatibility] Hardware probe error: $e');
      return const DeviceCompatibilityResult(
        isCompatible: false,
        deviceName: 'Mobile Device',
        operatingSystem: 'Unknown',
        supports5G: false,
        supportsDualSim: false,
        supportedFeatures: ['Standard Physical SIM Slot'],
        summary: 'Unable to verify built-in eSIM hardware on this device.',
        carrierUnlockNotice:
            'Universal Check: Dial *#06#. If a 32-digit EID barcode does NOT appear, your phone does not support eSIM.',
      );
    }
  }

  static Future<DeviceCompatibilityResult> _checkAndroidDevice() async {
    final android = await _deviceInfo.androidInfo;
    final brand = (android.brand).toLowerCase().trim();
    final manufacturer = (android.manufacturer).toLowerCase().trim();
    final model = android.model.trim();
    final product = (android.product).toLowerCase().trim();

    final displayName = _formatAndroidDeviceName(
      manufacturer: android.manufacturer,
      brand: android.brand,
      model: model,
    );

    // 1. Check known incompatible budget manufacturers (e.g. Tecno, Infinix, itel)
    for (final badBrand in incompatibleBrands) {
      if (brand.contains(badBrand) || manufacturer.contains(badBrand)) {
        return DeviceCompatibilityResult(
          isCompatible: false,
          deviceName: displayName,
          operatingSystem: 'Android ${android.version.release}',
          supports5G: false,
          supportsDualSim: true,
          supportedFeatures: const [
            'Physical Nano-SIM Slot',
            'No eUICC (eSIM) Chipset',
            'Virtual Numbers & SMS Ready',
          ],
          summary:
              '$displayName does not have built-in eSIM hardware. Transsion devices (Tecno, Infinix, itel) rely exclusively on physical SIM cards.',
          carrierUnlockNotice:
              'Universal Check: Dial *#06# in your Phone dialer. If no 32-digit "EID" appears, this confirms your phone has no eSIM hardware.',
        );
      }
    }

    // 2. Check Samsung budget lines (Galaxy A0x, A1x, A2x, A3x, M-series, F-series, older S-series)
    final isSamsung = brand.contains('samsung') || manufacturer.contains('samsung');
    if (isSamsung) {
      final isCompatibleSamsung = _isSamsungEsimModel(model: model, product: product);
      if (!isCompatibleSamsung) {
        return DeviceCompatibilityResult(
          isCompatible: false,
          deviceName: displayName,
          operatingSystem: 'Android ${android.version.release}',
          supports5G: false,
          supportsDualSim: true,
          supportedFeatures: const [
            'Physical Nano-SIM Slot',
            'No eUICC (eSIM) Chipset',
            'Virtual Numbers & SMS Ready',
          ],
          summary:
              '$displayName does not support eSIM. On Samsung phones, only flagship S-series (S20+), Note 20, Z Flip/Fold, and select A54/A55 models include an eSIM chip.',
          carrierUnlockNotice:
              'Universal Check: Open Settings > Connections > SIM manager. If "Add eSIM" is missing, this device physically lacks an eSIM chip.',
        );
      }
    }

    // 3. Check Google Pixel (Pixel 3a+ is compatible, except Japanese carrier locked 3/3a)
    final isGoogle = brand.contains('google') || manufacturer.contains('google');
    if (isGoogle) {
      final isPixelCompatible = _isPixelEsimModel(model: model);
      if (isPixelCompatible) {
        return DeviceCompatibilityResult(
          isCompatible: true,
          deviceName: displayName,
          operatingSystem: 'Android ${android.version.release}',
          supports5G: true,
          supportsDualSim: true,
          supportedFeatures: const [
            'Native eUICC Microchip Verified',
            'Dual SIM Dual Standby (DSDS)',
            'Instant LPA QR Profile Installation',
            'High-Speed Global 5G/4G Data',
          ],
          summary:
              '$displayName has verified native Google eSIM hardware. You can purchase and activate eSIM data profiles instantly.',
          carrierUnlockNotice:
              'Ensure your Pixel is carrier-unlocked before purchasing travel data.',
        );
      }
    }

    // 4. Check other known models against curated database
    final isKnownCompatible = isModelEsimCompatible(displayName) ||
        isModelEsimCompatible(model) ||
        isModelEsimCompatible('$manufacturer $model');

    if (isKnownCompatible) {
      return DeviceCompatibilityResult(
        isCompatible: true,
        deviceName: displayName,
        operatingSystem: 'Android ${android.version.release}',
        supports5G: true,
        supportsDualSim: true,
        supportedFeatures: const [
          'Native eUICC Hardware Verified',
          'Dual SIM Dual Standby (DSDS)',
          'Instant LPA QR Profile Installation',
          'High-Speed Global 5G/4G Data',
        ],
        summary:
            '$displayName has verified native eSIM hardware and supports instant digital profile installation across 190+ countries.',
        carrierUnlockNotice:
            'Ensure your device is carrier-unlocked before installing new travel profiles.',
      );
    }

    // 5. Default fallback for unknown Android models: NOT COMPATIBLE by default to prevent user money loss!
    return DeviceCompatibilityResult(
      isCompatible: false,
      deviceName: displayName,
      operatingSystem: 'Android ${android.version.release}',
      supports5G: false,
      supportsDualSim: true,
      supportedFeatures: const [
        'Physical Nano-SIM Slot',
        'No Verified eSIM Hardware',
        'Virtual Numbers & SMS Ready',
      ],
      summary:
          '$displayName is not verified as having an eSIM chip. Most Android phones only support physical SIM cards.',
      carrierUnlockNotice:
          'Universal Check: Dial *#06#. If an EID barcode does NOT appear, your phone does not support eSIM.',
    );
  }

  static Future<DeviceCompatibilityResult> _checkIosDevice() async {
    final ios = await _deviceInfo.iosInfo;
    final machine = ios.utsname.machine; // e.g. "iPhone10,1", "iPhone14,2"
    final modelName = _mapAppleMachineToName(machine) ?? ios.model;

    final isCompatibleIphone = _isIosMachineEsimCompatible(machine);

    if (isCompatibleIphone) {
      return DeviceCompatibilityResult(
        isCompatible: true,
        deviceName: modelName,
        operatingSystem: '${ios.systemName} ${ios.systemVersion}',
        supports5G: _isIphone5G(machine),
        supportsDualSim: true,
        supportedFeatures: const [
          'Native Apple eSIM Hardware Verified',
          'Instant LPA QR Profile Download',
          'Dual SIM Dual Standby (DSDS)',
          'Zero-Roaming Profile Installation',
        ],
        summary:
            'Your $modelName is fully eSIM certified! You can install travel data profiles with a single QR scan.',
        carrierUnlockNotice:
            'Check Carrier Lock: Go to Settings > General > About. Look for "Carrier Lock". It should say "No SIM restrictions".',
      );
    } else {
      return DeviceCompatibilityResult(
        isCompatible: false,
        deviceName: modelName,
        operatingSystem: '${ios.systemName} ${ios.systemVersion}',
        supports5G: false,
        supportsDualSim: false,
        supportedFeatures: const [
          'Physical Nano-SIM Slot Only',
          'Legacy iPhone Hardware (No eSIM)',
          'Virtual Numbers & SMS Ready',
        ],
        summary:
            'Your $modelName does not support eSIM. Apple introduced eSIM beginning with the iPhone XS and XR in late 2018. Older iPhones only take physical SIM cards.',
        carrierUnlockNotice:
            'Universal Check: Go to Settings > Cellular. If you do not see "Add eSIM", your iPhone lacks eSIM hardware.',
      );
    }
  }

  static String _formatAndroidDeviceName({
    required String manufacturer,
    required String brand,
    required String model,
  }) {
    final cleanMfr = manufacturer.trim();
    final cleanBrand = brand.trim();
    final cleanModel = model.trim();

    if (cleanModel.toLowerCase().contains(cleanMfr.toLowerCase())) {
      return cleanModel;
    }
    if (cleanMfr.equalsIgnoreCase(cleanBrand)) {
      return '$cleanMfr $cleanModel';
    }
    return '$cleanMfr $cleanModel';
  }

  static bool _isSamsungEsimModel({required String model, required String product}) {
    final m = model.toUpperCase();
    final p = product.toUpperCase();

    // S20, S21, S22, S23, S24, S25 series
    if (m.contains('SM-G98') || m.contains('SM-G99') || m.contains('SM-S90') ||
        m.contains('SM-S91') || m.contains('SM-S92') || m.contains('SM-S93')) {
      return true;
    }
    // Note 20 series
    if (m.contains('SM-N98')) return true;
    // Z Flip / Z Fold (SM-F7xx, SM-F9xx)
    if (m.contains('SM-F7') || m.contains('SM-F9')) return true;
    // A54 5G & A55 5G
    if (m.contains('SM-A546') || m.contains('SM-A556')) return true;

    // Check friendly product name
    if (p.contains('S20') || p.contains('S21') || p.contains('S22') ||
        p.contains('S23') || p.contains('S24') || p.contains('S25') ||
        p.contains('Z FLIP') || p.contains('Z FOLD')) {
      return true;
    }

    return false;
  }

  static bool _isPixelEsimModel({required String model}) {
    final m = model.toLowerCase();
    // Pixel 1, 2, 3 non-a are generally not supported or carrier limited
    if (m.contains('pixel 3a') ||
        m.contains('pixel 4') ||
        m.contains('pixel 5') ||
        m.contains('pixel 6') ||
        m.contains('pixel 7') ||
        m.contains('pixel 8') ||
        m.contains('pixel 9') ||
        m.contains('pixel fold')) {
      return true;
    }
    return false;
  }

  static bool _isIosMachineEsimCompatible(String machine) {
    final clean = machine.trim();
    // Match iPhone identifier: iPhone[major],[minor]
    final reg = RegExp(r'^iPhone(\d+),');
    final match = reg.firstMatch(clean);
    if (match != null) {
      final major = int.tryParse(match.group(1) ?? '0') ?? 0;
      // iPhone11,2 is iPhone XS; iPhone11,* is the starting generation for eSIM
      return major >= 11;
    }
    return false;
  }

  static bool _isIphone5G(String machine) {
    final reg = RegExp(r'^iPhone(\d+),');
    final match = reg.firstMatch(machine.trim());
    if (match != null) {
      final major = int.tryParse(match.group(1) ?? '0') ?? 0;
      // iPhone 12 series is iPhone13,1+
      return major >= 13;
    }
    return false;
  }

  static String? _mapAppleMachineToName(String machine) {
    const map = {
      // Pre-eSIM models
      'iPhone8,1': 'iPhone 6s',
      'iPhone8,2': 'iPhone 6s Plus',
      'iPhone8,4': 'iPhone SE (1st Gen)',
      'iPhone9,1': 'iPhone 7',
      'iPhone9,2': 'iPhone 7 Plus',
      'iPhone9,3': 'iPhone 7',
      'iPhone9,4': 'iPhone 7 Plus',
      'iPhone10,1': 'iPhone 8',
      'iPhone10,2': 'iPhone 8 Plus',
      'iPhone10,3': 'iPhone X',
      'iPhone10,4': 'iPhone 8',
      'iPhone10,5': 'iPhone 8 Plus',
      'iPhone10,6': 'iPhone X',

      // eSIM supported models
      'iPhone11,2': 'iPhone XS',
      'iPhone11,4': 'iPhone XS Max',
      'iPhone11,6': 'iPhone XS Max',
      'iPhone11,8': 'iPhone XR',
      'iPhone12,1': 'iPhone 11',
      'iPhone12,3': 'iPhone 11 Pro',
      'iPhone12,5': 'iPhone 11 Pro Max',
      'iPhone12,8': 'iPhone SE (2nd Gen)',
      'iPhone13,1': 'iPhone 12 mini',
      'iPhone13,2': 'iPhone 12',
      'iPhone13,3': 'iPhone 12 Pro',
      'iPhone13,4': 'iPhone 12 Pro Max',
      'iPhone14,2': 'iPhone 13 Pro',
      'iPhone14,3': 'iPhone 13 Pro Max',
      'iPhone14,4': 'iPhone 13 mini',
      'iPhone14,5': 'iPhone 13',
      'iPhone14,6': 'iPhone SE (3rd Gen)',
      'iPhone14,7': 'iPhone 14',
      'iPhone14,8': 'iPhone 14 Plus',
      'iPhone15,2': 'iPhone 14 Pro',
      'iPhone15,3': 'iPhone 14 Pro Max',
      'iPhone15,4': 'iPhone 15',
      'iPhone15,5': 'iPhone 15 Plus',
      'iPhone16,1': 'iPhone 15 Pro',
      'iPhone16,2': 'iPhone 15 Pro Max',
      'iPhone17,1': 'iPhone 16 Pro',
      'iPhone17,2': 'iPhone 16 Pro Max',
      'iPhone17,3': 'iPhone 16',
      'iPhone17,4': 'iPhone 16 Plus',
    };
    return map[machine.trim()];
  }

  /// Searches the global compatibility catalog for any phone model
  static List<String> searchCatalog(String query) {
    if (query.trim().isEmpty) return knownEsimModels.take(15).toList();
    final q = query.trim().toLowerCase();
    return knownEsimModels.where((m) => m.toLowerCase().contains(q)).toList();
  }

  /// Evaluates whether a given phone model supports eSIM hardware
  static bool isModelEsimCompatible(String modelName) {
    final clean = modelName.trim().toLowerCase();
    return knownEsimModels.any((m) => m.toLowerCase().contains(clean));
  }
}

extension on String {
  bool equalsIgnoreCase(String other) => toLowerCase() == other.toLowerCase();
}
