import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/constants/countries.dart';
import '../../../core/services/current_country_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../admin/providers/admin_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../wallet/models/withdrawal_method_model.dart';
import '../../wallet/providers/withdrawal_methods_provider.dart';

class WithdrawalSettingsSheet extends ConsumerStatefulWidget {
  final bool openAddDirectly;
  final bool allowAllPhonePayouts;
  final Function(WithdrawalMethodModel)? onMethodAdded;

  const WithdrawalSettingsSheet({
    super.key,
    this.openAddDirectly = false,
    this.allowAllPhonePayouts = false,
    this.onMethodAdded,
  });

  static Future<WithdrawalMethodModel?> show(
    BuildContext context, {
    bool openAddDirectly = false,
    bool allowAllPhonePayouts = false,
  }) {
    return showModalBottomSheet<WithdrawalMethodModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => WithdrawalSettingsSheet(
        openAddDirectly: openAddDirectly,
        allowAllPhonePayouts: allowAllPhonePayouts,
        onMethodAdded: (method) => Navigator.of(ctx).pop(method),
      ),
    );
  }

  @override
  ConsumerState<WithdrawalSettingsSheet> createState() =>
      _WithdrawalSettingsSheetState();
}

class _WithdrawalSettingsSheetState
    extends ConsumerState<WithdrawalSettingsSheet> {
  bool _isAdding = false;
  WithdrawalMethodType _type = WithdrawalMethodType.mobileMoney;
  bool _hasUserManuallySelectedType = false;

  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _routingController = TextEditingController();
  final _accountNameController = TextEditingController();
  final _customBankController = TextEditingController();
  String _selectedNetwork = 'MTN Mobile Money';
  String _selectedBank = 'GCB Bank';
  bool _isDefault = true;

  static const List<String> _networks = [
    'MTN Mobile Money',
    'Telecel Cash',
    'AT Money',
    'M-Pesa',
  ];

  static const List<String> _ghanaBanks = [
    'GCB Bank',
    'Ecobank Ghana',
    'Stanbic Bank',
    'Absa Bank',
    'Fidelity Bank',
    'Zenith Bank',
    'Access Bank',
    'CalBank',
    'Standard Chartered Bank',
    'Other Bank',
  ];

  static const List<String> _globalBanks = [
    'JPMorgan Chase',
    'Bank of America',
    'Wells Fargo',
    'Citibank',
    'Capital One',
    'Barclays',
    'HSBC',
    'Revolut',
    'Wise',
    'Standard Chartered Bank',
    'Other Bank',
  ];

  @override
  void initState() {
    super.initState();
    _isAdding = widget.openAddDirectly;

    final currentCountry = ref.read(currentCountryProvider);
    final allowedCountries = ref.read(phoneWithdrawalCountriesProvider).value ?? const ['GH'];
    final isPhoneAllowed = widget.allowAllPhonePayouts || isPhoneWithdrawalAllowed(currentCountry, allowedCountries);

    _type = isPhoneAllowed ? WithdrawalMethodType.mobileMoney : WithdrawalMethodType.bankAccount;
    _selectedBank = isPhoneAllowed ? 'GCB Bank' : 'JPMorgan Chase';
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _accountNumberController.dispose();
    _routingController.dispose();
    _accountNameController.dispose();
    _customBankController.dispose();
    super.dispose();
  }

  Future<void> _handleSave(bool isPhoneAllowed) async {
    if (!_formKey.currentState!.validate()) return;

    // Safety guard: if phone withdrawal is not allowed in current country, enforce bank account
    if (!isPhoneAllowed && _type == WithdrawalMethodType.mobileMoney) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Mobile Money is not supported in your current region. Please provide bank account details.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final user = ref.read(currentUserProvider);
    final effectiveType = _type;
    final isMomo = effectiveType == WithdrawalMethodType.mobileMoney;
    final routing = _routingController.text.trim();
    final rawAccount = _accountNumberController.text.trim();
    final accountNumber = isMomo
        ? _phoneController.text.trim()
        : (routing.isNotEmpty ? '$rawAccount (Routing: $routing)' : rawAccount);
    final accountName = _accountNameController.text.trim();

    final bankName = !isMomo
        ? (_selectedBank == 'Other Bank' && _customBankController.text.trim().isNotEmpty
            ? _customBankController.text.trim()
            : _selectedBank)
        : null;

    final newMethod = WithdrawalMethodModel(
      id: 'wm_${DateTime.now().millisecondsSinceEpoch}',
      userId: user?.id ?? '',
      type: effectiveType,
      accountName: accountName,
      accountNumber: accountNumber,
      networkName: isMomo ? _selectedNetwork : null,
      bankName: bankName,
      isDefault: _isDefault,
      createdAt: DateTime.now(),
    );

    await ref.read(withdrawalMethodsProvider.notifier).addMethod(newMethod);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${newMethod.displayInstitution} added successfully as payout destination.',
          ),
          backgroundColor: AppColors.success,
        ),
      );

      if (widget.onMethodAdded != null) {
        widget.onMethodAdded!(newMethod);
      } else {
        setState(() {
          _isAdding = false;
          _phoneController.clear();
          _accountNumberController.clear();
          _accountNameController.clear();
          _customBankController.clear();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final methods = ref.watch(withdrawalMethodsProvider);
    final currentCountryCode = ref.watch(currentCountryProvider);
    final allowedCountries = ref.watch(phoneWithdrawalCountriesProvider).value ?? const ['GH'];
    final isPhoneAllowed = widget.allowAllPhonePayouts || isPhoneWithdrawalAllowed(currentCountryCode, allowedCountries);

    // If phone is allowed and user hasn't explicitly selected bank, default to Mobile Money
    if (isPhoneAllowed && !_hasUserManuallySelectedType) {
      if (_type != WithdrawalMethodType.mobileMoney) {
        _type = WithdrawalMethodType.mobileMoney;
        _selectedBank = 'GCB Bank';
      }
    } else if (!isPhoneAllowed && _type != WithdrawalMethodType.bankAccount) {
      _type = WithdrawalMethodType.bankAccount;
      _selectedBank = 'JPMorgan Chase';
    }

    final countryMatch = CountryData.allCountries.firstWhere(
      (c) => c.code.toUpperCase() == currentCountryCode.toUpperCase(),
      orElse: () => CountryData(
        code: currentCountryCode,
        name: currentCountryCode == 'US' ? 'United States' : currentCountryCode,
        flag: '🌐',
      ),
    );

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161F2E) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),

              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withAlpha(25),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              _isAdding
                                  ? (_type == WithdrawalMethodType.mobileMoney
                                      ? Icons.phone_android_rounded
                                      : Icons.account_balance_rounded)
                                  : (isPhoneAllowed
                                      ? Icons.payments_rounded
                                      : Icons.account_balance_rounded),
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _isAdding
                                  ? (_type == WithdrawalMethodType.mobileMoney
                                      ? 'Add Mobile Money'
                                      : 'Add Bank Account')
                                  : 'Payout Methods',
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        if (_isAdding && !widget.openAddDirectly) {
                          setState(() => _isAdding = false);
                        } else {
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Active Region Bar with Manual Override Option
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                child: InkWell(
                  onTap: () => _showCountryPicker(context, currentCountryCode, allowedCountries),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: (isPhoneAllowed ? const Color(0xFF10B981) : const Color(0xFF3B82F6)).withAlpha(15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: (isPhoneAllowed ? const Color(0xFF10B981) : const Color(0xFF3B82F6)).withAlpha(50),
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(countryMatch.flag, style: const TextStyle(fontSize: 16)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isPhoneAllowed
                                ? 'Region: ${countryMatch.name} (Mobile Money & Bank)'
                                : 'Region: ${countryMatch.name} (Bank Transfer Only)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isPhoneAllowed ? const Color(0xFF059669) : const Color(0xFF2563EB),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'Switch',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(Icons.arrow_drop_down, size: 16, color: AppColors.primary),
                      ],
                    ),
                  ),
                ),
              ),

              // Body
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: _isAdding
                      ? _buildAddMethodForm(isDark, isPhoneAllowed, countryMatch)
                      : _buildMethodsList(methods, isDark, isPhoneAllowed, countryMatch),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMethodsList(
    List<WithdrawalMethodModel> methods,
    bool isDark,
    bool isPhoneAllowed,
    CountryData country,
  ) {
    if (methods.isEmpty) {
      return Column(
        children: [
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.primary.withAlpha(15),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isPhoneAllowed
                  ? Icons.phone_android_rounded
                  : Icons.account_balance_rounded,
              size: 48,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isPhoneAllowed
                ? 'No Withdrawal Method Saved'
                : 'No Bank Account Saved',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            isPhoneAllowed
                ? 'Add your Mobile Money phone number (MTN, Telecel, AT Money) or Bank Account to withdraw wallet funds directly.'
                : 'Phone number withdrawals (Mobile Money) are not available in ${country.name}. Please add a Bank Account (ACH / Wire / IBAN) to withdraw your Simsdey wallet balance.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.lightTextSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => setState(() => _isAdding = true),
              icon: const Icon(Icons.add_rounded),
              label: Text(
                isPhoneAllowed ? 'Add Withdrawal Method' : 'Add Bank Account',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      );
    }

    final eligibleMethods = methods;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                isPhoneAllowed ? 'Saved Payout Destinations' : 'Saved Bank Accounts',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                  color: AppColors.lightTextSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: (isPhoneAllowed ? const Color(0xFF10B981) : const Color(0xFF3B82F6))
                    .withAlpha(20),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                isPhoneAllowed ? 'MoMo & Bank' : '${country.code} Bank (ACH / Wire)',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: isPhoneAllowed ? const Color(0xFF10B981) : const Color(0xFF3B82F6),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (eligibleMethods.isEmpty) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.warning.withAlpha(20),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.warning.withAlpha(60)),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: AppColors.warning, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.allowAllPhonePayouts
                        ? 'Please add a Mobile Money phone number or Bank Account for profit withdrawal.'
                        : (isPhoneAllowed
                            ? 'Please add a Mobile Money phone number to withdraw.'
                            : 'Phone number withdrawals are not supported for ${country.name}. Please add a Bank Account.'),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ] else ...[
          ...eligibleMethods.map((method) => _buildMethodCard(method, isDark, isPhoneAllowed)),
        ],
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => setState(() => _isAdding = true),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: Text(
              isPhoneAllowed
                  ? 'Add Another Payout Destination'
                  : 'Add Another Bank Account',
            ),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              side: const BorderSide(color: AppColors.primary),
              foregroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMethodCard(
    WithdrawalMethodModel method,
    bool isDark,
    bool isPhoneAllowed,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: method.isDefault
              ? AppColors.primary
              : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
          width: method.isDefault ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: method.isMobileMoney
                  ? const Color(0xFFF59E0B).withAlpha(25)
                  : const Color(0xFF3B82F6).withAlpha(25),
              shape: BoxShape.circle,
            ),
            child: Icon(
              method.isMobileMoney
                  ? Icons.phone_android_rounded
                  : Icons.account_balance_rounded,
              color: method.isMobileMoney
                  ? const Color(0xFFF59E0B)
                  : const Color(0xFF3B82F6),
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      method.displayInstitution,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    if (method.isDefault) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withAlpha(25),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'DEFAULT',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${method.accountNumber} • ${method.accountName}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 20),
            onSelected: (val) {
              if (val == 'default') {
                ref
                    .read(withdrawalMethodsProvider.notifier)
                    .setDefault(method.id);
              } else if (val == 'delete') {
                ref
                    .read(withdrawalMethodsProvider.notifier)
                    .removeMethod(method.id);
              }
            },
            itemBuilder: (ctx) => [
              if (!method.isDefault)
                const PopupMenuItem(
                  value: 'default',
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline, size: 18),
                      SizedBox(width: 8),
                      Text('Set as Default'),
                    ],
                  ),
                ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline, color: AppColors.error, size: 18),
                    SizedBox(width: 8),
                    Text('Delete', style: TextStyle(color: AppColors.error)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAddMethodForm(
    bool isDark,
    bool isPhoneAllowed,
    CountryData country,
  ) {
    final availableBanks = !isPhoneAllowed
        ? [
            ..._globalBanks,
            ..._ghanaBanks.where((b) => !_globalBanks.contains(b)),
          ]
        : [
            ..._ghanaBanks,
            ..._globalBanks.where((b) => !_ghanaBanks.contains(b)),
          ];

    if (!availableBanks.contains(_selectedBank)) {
      _selectedBank = availableBanks.first;
    }

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Informative Context Banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _type == WithdrawalMethodType.mobileMoney
                  ? const Color(0xFFF59E0B).withAlpha(15)
                  : const Color(0xFF3B82F6).withAlpha(15),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _type == WithdrawalMethodType.mobileMoney
                    ? const Color(0xFFF59E0B).withAlpha(50)
                    : const Color(0xFF3B82F6).withAlpha(50),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _type == WithdrawalMethodType.mobileMoney
                        ? const Color(0xFFF59E0B).withAlpha(25)
                        : const Color(0xFF3B82F6).withAlpha(25),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    _type == WithdrawalMethodType.mobileMoney
                        ? Icons.phone_android_rounded
                        : Icons.account_balance_rounded,
                    color: _type == WithdrawalMethodType.mobileMoney
                        ? const Color(0xFFF59E0B)
                        : const Color(0xFF3B82F6),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _type == WithdrawalMethodType.mobileMoney
                            ? 'Mobile Money Payout (MoMo)'
                            : 'Bank Account Payout (ACH / Wire)',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _type == WithdrawalMethodType.mobileMoney
                            ? 'Instant cash out to supported African Mobile Money networks (MTN, Telecel, AT Money, M-Pesa).'
                            : 'Direct wire or local ACH transfer to your checking/savings account in ${country.name}.',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Select Destination Type or Locked Bank Rail
          if (isPhoneAllowed) ...[
            const Text(
              'Select Destination Type',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildTypeOption(
                    WithdrawalMethodType.mobileMoney,
                    isDark,
                    recommended: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildTypeOption(
                    WithdrawalMethodType.bankAccount,
                    isDark,
                  ),
                ),
              ],
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF3B82F6).withAlpha(15),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF3B82F6).withAlpha(50)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.account_balance_rounded,
                    color: Color(0xFF3B82F6),
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Direct Bank Transfer Payout',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          'Current Location: ${country.flag} ${country.name}. Mobile Money is unavailable in your region; Bank Account is the only payout option.',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.lightTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B82F6),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'ONLY OPTION',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),

          // Fields for Mobile Money (ONLY if phone withdrawals are allowed)
          if (isPhoneAllowed && _type == WithdrawalMethodType.mobileMoney) ...[
            const Text(
              'Mobile Network Provider',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: _selectedNetwork,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.cell_tower, size: 20),
              ),
              items: _networks.map((net) {
                return DropdownMenuItem(value: net, child: Text(net));
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedNetwork = val);
              },
            ),
            const SizedBox(height: 16),
            const Text(
              'Mobile Money Phone Number',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                hintText: 'e.g. 024 123 4567 / 055 987 6543',
                prefixIcon: Icon(Icons.phone_iphone_rounded, size: 20),
              ),
              validator: (val) {
                if (val == null || val.trim().length < 9) {
                  return 'Please enter a valid phone number (at least 9 digits)';
                }
                final clean = val.replaceAll(RegExp(r'[\s\-\(\)]'), '');
                if (clean.startsWith('+1') || (clean.length == 10 && !clean.startsWith('0'))) {
                  return 'US numbers (+1) do not support Mobile Money. Please switch to Bank Account.';
                }
                return null;
              },
            ),
          ] else ...[
            // Fields for Bank Account
            if (!isPhoneAllowed) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primary.withAlpha(15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.primary.withAlpha(50)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.verified_outlined, size: 18, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'US & Global Payout: Enter your checking or savings account details. Payouts are routed directly via ACH or wire to ${country.name}.',
                        style: const TextStyle(fontSize: 11.5, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const Text(
              'Bank Name',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: _selectedBank,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.account_balance, size: 20),
              ),
              items: availableBanks.map((bank) {
                return DropdownMenuItem(value: bank, child: Text(bank));
              }).toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedBank = val);
              },
            ),
            if (_selectedBank == 'Other Bank') ...[
              const SizedBox(height: 12),
              const Text(
                'Specify Bank Name',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _customBankController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  hintText: 'Enter your bank name...',
                  prefixIcon: Icon(Icons.business_rounded, size: 20),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Please enter your bank name';
                  }
                  return null;
                },
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Bank Account Number / IBAN',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _accountNumberController,
              keyboardType: TextInputType.text,
              decoration: const InputDecoration(
                hintText: 'e.g. 1441001234567 or GB29X...',
                prefixIcon: Icon(Icons.numbers_rounded, size: 20),
              ),
              validator: (val) {
                if (val == null || val.trim().length < 6) {
                  return 'Please enter a valid bank account number';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            const Text(
              'Routing Number / Sort Code / SWIFT (Optional)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: _routingController,
              keyboardType: TextInputType.text,
              decoration: const InputDecoration(
                hintText: 'e.g. 9-digit ABA routing or SWIFT code',
                prefixIcon: Icon(Icons.account_tree_outlined, size: 20),
              ),
            ),
          ],

          const SizedBox(height: 16),
          const Text(
            'Account Holder Name',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          TextFormField(
            controller: _accountNameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'e.g. John Doe',
              prefixIcon: Icon(Icons.person_outline, size: 20),
            ),
            validator: (val) {
              if (val == null || val.trim().length < 2) {
                return 'Please enter the official account holder name';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),

          // Default Toggle
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Set as default payout method',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Preferred destination for all instant withdrawals',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.lightTextSecondary,
              ),
            ),
            value: _isDefault,
            activeThumbColor: AppColors.primary,
            onChanged: (val) => setState(() => _isDefault = val),
          ),
          const SizedBox(height: 24),

          // Save Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => _handleSave(isPhoneAllowed),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                _type == WithdrawalMethodType.mobileMoney
                    ? 'Save Mobile Money Number'
                    : 'Save Bank Account',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeOption(
    WithdrawalMethodType type,
    bool isDark, {
    bool recommended = false,
  }) {
    final isSelected = _type == type;
    final isMomo = type == WithdrawalMethodType.mobileMoney;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() {
        _type = type;
        _hasUserManuallySelectedType = true;
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withAlpha(25)
              : (isDark ? AppColors.darkCard : const Color(0xFFF1F5F9)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isMomo ? Icons.phone_android_rounded : Icons.account_balance_rounded,
              size: 18,
              color: isSelected ? AppColors.primary : AppColors.lightTextSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                isMomo
                    ? (recommended ? 'MoMo (Preferred)' : 'Mobile Money')
                    : (recommended ? 'Bank (Recommended)' : 'Bank Account'),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? AppColors.primary : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCountryPicker(
    BuildContext context,
    String currentCode,
    List<String> allowedCountries,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final filtered = CountryData.allCountries.where((c) {
              final query = searchQuery.toLowerCase().trim();
              return c.name.toLowerCase().contains(query) ||
                  c.code.toLowerCase().contains(query);
            }).toList();

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.80,
              ),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF161F2E) : Colors.white,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.of(context).viewInsets.bottom,
                  ),
                  child: Column(
                    children: [
                      const SizedBox(height: 12),
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : Colors.grey[300],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Row(
                          children: [
                            const Icon(Icons.public, color: AppColors.primary),
                            const SizedBox(width: 10),
                            Text(
                              'Select Payout Region',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () => Navigator.of(ctx).pop(),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: TextField(
                          onChanged: (val) =>
                              setModalState(() => searchQuery = val),
                          decoration: InputDecoration(
                            hintText: 'Search country or code...',
                            prefixIcon: const Icon(Icons.search, size: 20),
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final country = filtered[index];
                            final isCurrent = country.code.toUpperCase() ==
                                currentCode.toUpperCase();
                            final isMomo = isPhoneWithdrawalAllowed(
                              country.code,
                              allowedCountries,
                            );

                            return ListTile(
                              leading: Text(
                                country.flag,
                                style: const TextStyle(fontSize: 22),
                              ),
                              title: Text(
                                country.name,
                                style: TextStyle(
                                  fontWeight: isCurrent
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                              subtitle: Text(
                                isMomo
                                    ? 'Mobile Money & Bank'
                                    : 'Bank Transfer Only',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isMomo
                                      ? const Color(0xFF10B981)
                                      : AppColors.lightTextSecondary,
                                ),
                              ),
                              trailing: isCurrent
                                  ? const Icon(
                                      Icons.check_circle,
                                      color: AppColors.primary,
                                      size: 20,
                                    )
                                  : null,
                              onTap: () {
                                ref
                                    .read(currentCountryProvider.notifier)
                                    .setCountry(country.code);
                                setState(() {
                                  _hasUserManuallySelectedType = false;
                                  _type = isMomo
                                      ? WithdrawalMethodType.mobileMoney
                                      : WithdrawalMethodType.bankAccount;
                                  _selectedBank =
                                      isMomo ? 'GCB Bank' : 'JPMorgan Chase';
                                });
                                Navigator.of(ctx).pop();
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
