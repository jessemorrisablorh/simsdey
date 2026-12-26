import '../../../core/constants/telecom_constants.dart';

class ProviderConfigModel {
  final String id;
  final String providerName; // 'telnyx', 'esim_access', 'esim_go'
  final String displayName;
  final String serviceType; // 'all', 'esim', 'numbers', 'sms', 'voice'
  final ProviderEnvStatus status;
  final String secretKeyRef; // GCP Secret Manager key name
  final String apiKey; // e.g. API Key or Access Code
  final String apiSecret; // e.g. API Secret Token
  final String webhookEndpoint;
  final bool isDefault;
  final List<String> supportedCountries;
  final Map<String, dynamic> metadata;
  final DateTime updatedAt;

  bool get hasCredentials => apiKey.trim().isNotEmpty && (apiSecret.trim().isNotEmpty || providerName == 'esim_access');

  const ProviderConfigModel({
    required this.id,
    required this.providerName,
    required this.displayName,
    required this.serviceType,
    required this.status,
    required this.secretKeyRef,
    this.apiKey = '',
    this.apiSecret = '',
    required this.webhookEndpoint,
    this.isDefault = false,
    required this.supportedCountries,
    this.metadata = const {},
    required this.updatedAt,
  });

  factory ProviderConfigModel.fromMap(Map<String, dynamic> map, String docId) {
    return ProviderConfigModel(
      id: docId,
      providerName: map['providerName'] as String? ?? '',
      displayName: map['displayName'] as String? ?? 'Telecom Provider',
      serviceType: map['serviceType'] as String? ?? 'all',
      status: ProviderEnvStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => ProviderEnvStatus.testing,
      ),
      secretKeyRef: map['secretKeyRef'] as String? ?? '',
      apiKey: map['apiKey'] as String? ?? '',
      apiSecret: map['apiSecret'] as String? ?? '',
      webhookEndpoint: map['webhookEndpoint'] as String? ?? '',
      isDefault: map['isDefault'] as bool? ?? false,
      supportedCountries: (map['supportedCountries'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          ['US', 'GB', 'CA', 'DE', 'FR'],
      metadata: (map['metadata'] as Map<String, dynamic>?) ?? {},
      updatedAt: map['updatedAt'] != null
          ? DateTime.tryParse(map['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'providerName': providerName,
      'displayName': displayName,
      'serviceType': serviceType,
      'status': status.name,
      'secretKeyRef': secretKeyRef,
      'apiKey': apiKey,
      'apiSecret': apiSecret,
      'webhookEndpoint': webhookEndpoint,
      'isDefault': isDefault,
      'supportedCountries': supportedCountries,
      'metadata': metadata,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  ProviderConfigModel copyWith({
    ProviderEnvStatus? status,
    bool? isDefault,
    String? apiKey,
    String? apiSecret,
    String? secretKeyRef,
    String? webhookEndpoint,
    List<String>? supportedCountries,
    Map<String, dynamic>? metadata,
    DateTime? updatedAt,
  }) {
    return ProviderConfigModel(
      id: id,
      providerName: providerName,
      displayName: displayName,
      serviceType: serviceType,
      status: status ?? this.status,
      secretKeyRef: secretKeyRef ?? this.secretKeyRef,
      apiKey: apiKey ?? this.apiKey,
      apiSecret: apiSecret ?? this.apiSecret,
      webhookEndpoint: webhookEndpoint ?? this.webhookEndpoint,
      isDefault: isDefault ?? this.isDefault,
      supportedCountries: supportedCountries ?? this.supportedCountries,
      metadata: metadata ?? this.metadata,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}

