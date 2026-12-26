import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/countries.dart';
import '../../../core/constants/telecom_constants.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/status_badge.dart';
import '../providers/admin_provider.dart';

class AdminProvidersScreen extends ConsumerWidget {
  const AdminProvidersScreen({super.key});

  void _showAddCountryDialog(BuildContext context, WidgetRef ref, List<String> currentCountries) {
    final available = CountryData.allCountries
        .where((c) => !currentCountries.any((curr) => curr.toUpperCase() == c.code.toUpperCase()))
        .toList();

    if (available.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All registered countries are already enabled.')),
      );
      return;
    }

    CountryData selectedCountry = available.first;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              actionsOverflowButtonSpacing: 8,
              actionsAlignment: MainAxisAlignment.end,
              actionsOverflowDirection: VerticalDirection.down,
              title: const Row(
                children: [
                  Icon(Icons.add_location_alt_rounded, color: Color(0xFFF59E0B)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Add Phone Payout Country',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select a country where registered users will withdraw to their phone number via Mobile Money:',
                    style: TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<CountryData>(
                    isExpanded: true,
                    initialValue: selectedCountry,
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    items: available.map((c) {
                      return DropdownMenuItem<CountryData>(
                        value: c,
                        child: Text('${c.flag}  ${c.name} (${c.code})', overflow: TextOverflow.ellipsis),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setDialogState(() => selectedCountry = val);
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    final updated = List<String>.from(currentCountries)..add(selectedCountry.code);
                    ref.read(adminControllerProvider.notifier).updatePhoneWithdrawalCountries(updated);
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.success,
                        content: Text('Added ${selectedCountry.name} (${selectedCountry.code}) to phone payout countries!'),
                      ),
                    );
                  },
                  child: const Text('Add Country'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildPhoneWithdrawalCountriesCard(BuildContext context, WidgetRef ref, bool isDark) {
    final phoneCountriesAsync = ref.watch(phoneWithdrawalCountriesProvider);
    final phoneCountries = phoneCountriesAsync.value ?? const ['GH'];

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: const Color(0xFFF59E0B).withAlpha(120),
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 450;
                final titleWidget = Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withAlpha(25),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.phone_android_rounded,
                        color: Color(0xFFF59E0B),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Phone Number (Mobile Money) Payout Countries',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Users in these countries withdraw directly to phone numbers. All other countries withdraw to bank accounts.',
                            style: TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final buttonWidget = ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF59E0B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Add Country', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  onPressed: () => _showAddCountryDialog(context, ref, phoneCountries),
                );

                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      titleWidget,
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: buttonWidget,
                      ),
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: titleWidget),
                    const SizedBox(width: 12),
                    buttonWidget,
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: phoneCountries.map((code) {
                final country = CountryData.allCountries.firstWhere(
                  (c) => c.code.toUpperCase() == code.toUpperCase(),
                  orElse: () => CountryData(code: code, name: code, flag: '🌐'),
                );
                final isGhana = code.toUpperCase() == 'GH';

                return Chip(
                  avatar: Text(country.flag, style: const TextStyle(fontSize: 16)),
                  label: Text(
                    '${country.name} (${country.code}) ${isGhana ? "• Default" : ""}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  backgroundColor: isGhana
                      ? const Color(0xFFF59E0B).withAlpha(30)
                      : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9)),
                  side: BorderSide(
                    color: isGhana
                        ? const Color(0xFFF59E0B)
                        : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                  ),
                  deleteIcon: isGhana ? null : const Icon(Icons.close, size: 16),
                  onDeleted: isGhana
                      ? null
                      : () {
                          final updated = List<String>.from(phoneCountries)
                            ..removeWhere((c) => c.toUpperCase() == code.toUpperCase());
                          ref.read(adminControllerProvider.notifier).updatePhoneWithdrawalCountries(updated);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Removed ${country.name} from phone number withdrawal countries.'),
                              backgroundColor: AppColors.error,
                            ),
                          );
                        },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditWithdrawalFeeDialog(BuildContext context, WidgetRef ref, double currentFee) {
    final controller = TextEditingController(text: currentFee.toStringAsFixed(1));
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.percent_rounded, color: AppColors.primary),
              SizedBox(width: 8),
              Text('Withdrawal Fee Percentage', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Percentage fee automatically deducted from user wallet cashouts on mobile app and website:',
                style: TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Fee Rate (%)',
                  hintText: '1.5',
                  suffixText: '%',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.black,
              ),
              onPressed: () async {
                final newFee = double.tryParse(controller.text.trim());
                if (newFee != null && newFee >= 0) {
                  await ref.read(firestoreServiceProvider).saveWithdrawalFeePercentage(newFee);
                  if (ctx.mounted) Navigator.of(ctx).pop();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.success,
                        content: Text('Withdrawal fee set to ${newFee.toStringAsFixed(1)}% across all platforms!'),
                      ),
                    );
                  }
                }
              },
              child: const Text('Save Fee', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  void _showEditSocialLinksDialog(BuildContext context, WidgetRef ref, Map<String, String> currentLinks) {
    final igCtrl = TextEditingController(text: currentLinks['instagram'] ?? '');
    final fbCtrl = TextEditingController(text: currentLinks['facebook'] ?? '');
    final xCtrl = TextEditingController(text: currentLinks['x'] ?? '');
    final ttCtrl = TextEditingController(text: currentLinks['tiktok'] ?? '');
    final tgCtrl = TextEditingController(text: currentLinks['telegram'] ?? '');

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.share_rounded, color: AppColors.primary),
              SizedBox(width: 8),
              Text('Edit Social Media Links', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Configure URLs that users are navigated to when tapping social media icons:',
                  style: TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: igCtrl,
                  decoration: InputDecoration(
                    labelText: 'Instagram URL',
                    hintText: 'https://instagram.com/simsdey',
                    prefixIcon: const Icon(Icons.camera_alt_outlined, size: 20),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: fbCtrl,
                  decoration: InputDecoration(
                    labelText: 'Facebook URL',
                    hintText: 'https://facebook.com/simsdey',
                    prefixIcon: const Icon(Icons.facebook_rounded, size: 20),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: xCtrl,
                  decoration: InputDecoration(
                    labelText: 'X (Twitter) URL',
                    hintText: 'https://x.com/simsdey',
                    prefixIcon: const Icon(Icons.tag_rounded, size: 20),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ttCtrl,
                  decoration: InputDecoration(
                    labelText: 'TikTok URL',
                    hintText: 'https://tiktok.com/@simsdey',
                    prefixIcon: const Icon(Icons.music_note_rounded, size: 20),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: tgCtrl,
                  decoration: InputDecoration(
                    labelText: 'Telegram URL',
                    hintText: 'https://t.me/simsdey',
                    prefixIcon: const Icon(Icons.send_rounded, size: 20),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.black,
              ),
              onPressed: () async {
                await ref.read(firestoreServiceProvider).saveSocialLinks(
                  instagram: igCtrl.text.trim(),
                  facebook: fbCtrl.text.trim(),
                  x: xCtrl.text.trim(),
                  tiktok: ttCtrl.text.trim(),
                  telegram: tgCtrl.text.trim(),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: AppColors.success,
                      content: Text('Social media links updated successfully!'),
                    ),
                  );
                }
              },
              child: const Text('Save Links', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildWithdrawalFeeCard(BuildContext context, WidgetRef ref, bool isDark) {
    final feeAsync = ref.watch(withdrawalFeeRateProvider);
    final feePct = feeAsync.value ?? ref.watch(firestoreServiceProvider).withdrawalFeePercentage;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: AppColors.primary.withAlpha(120),
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primary.withAlpha(25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.percent_rounded,
                color: AppColors.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Global Wallet Withdrawal Fee',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Active Fee: ${feePct.toStringAsFixed(1)}% across mobile & web',
                    style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                  ),
                ],
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.edit, size: 16),
              label: const Text('Edit Fee', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              onPressed: () => _showEditWithdrawalFeeDialog(context, ref, feePct),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSocialLinksCard(BuildContext context, WidgetRef ref, bool isDark) {
    final socialAsync = ref.watch(socialLinksProvider);
    final social = socialAsync.value ?? ref.watch(firestoreServiceProvider).socialLinks;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: AppColors.info.withAlpha(120),
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.info.withAlpha(25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.share_rounded,
                color: AppColors.info,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Social Media & Community Links',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Configure Instagram, Facebook, X, TikTok, and Telegram URLs',
                    style: TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                  ),
                ],
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.info,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.link, size: 16),
              label: const Text('Edit Links', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              onPressed: () => _showEditSocialLinksDialog(context, ref, social),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSupportEmailCard(BuildContext context, WidgetRef ref, bool isDark) {
    final emailAsync = ref.watch(supportEmailProvider);
    final email = emailAsync.value ?? ref.watch(firestoreServiceProvider).supportEmail;

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: const Color(0xFF38BDF8).withAlpha(120),
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF38BDF8).withAlpha(25),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.mark_email_read_outlined,
                color: Color(0xFF38BDF8),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Platform Support Email',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    email,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF38BDF8),
                    ),
                  ),
                ],
              ),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF38BDF8),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.edit, size: 16),
              label: const Text('Edit Email', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
              onPressed: () => _showEditSupportEmailDialog(context, ref, email),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditSupportEmailDialog(BuildContext context, WidgetRef ref, String currentEmail) {
    final controller = TextEditingController(text: currentEmail);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Platform Support Email'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter the official support email address shown across the entire mobile app and website:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Support Email',
                  hintText: 'support@simsdey.com',
                  prefixIcon: Icon(Icons.email_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newEmail = controller.text.trim();
              if (newEmail.isNotEmpty && newEmail.contains('@')) {
                await ref.read(firestoreServiceProvider).saveSupportEmail(newEmail);
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Support email updated to $newEmail globally!')),
                  );
                }
              }
            },
            child: const Text('Save Email'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final providersAsync = ref.watch(adminProviderConfigsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  'Wholesale Telecom Providers & APIs',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              const StatusBadge(label: 'Production Ready', color: AppColors.success, showDot: true),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Configure carrier gateways directly. Add your Telnyx API Key to launch live virtual phone numbers, SMS, and calls.',
            style: TextStyle(fontSize: 13, color: AppColors.lightTextSecondary),
          ),
          const SizedBox(height: 24),

          // Dedicated Phone Number Withdrawal Countries Management Card
          _buildPhoneWithdrawalCountriesCard(context, ref, isDark),

          // Global Withdrawal Fee Settings Card
          _buildWithdrawalFeeCard(context, ref, isDark),

          // Platform Support Email Settings Card
          _buildSupportEmailCard(context, ref, isDark),

          // Social Media Links Settings Card
          _buildSocialLinksCard(context, ref, isDark),

          providersAsync.when(
            data: (providers) {
              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: providers.length,
                separatorBuilder: (_, index) => const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  final prov = providers[index];
                  final isTelnyx = prov.providerName == 'telnyx';
                  final hasKeys = prov.apiKey.isNotEmpty;

                  return Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: prov.isDefault
                            ? AppColors.primary
                            : isDark
                                ? AppColors.darkBorder
                                : AppColors.lightBorder,
                        width: prov.isDefault ? 1.5 : 1.0,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => context.push('/admin/edit-provider', extra: prov),
                      child: Padding(
                        padding: const EdgeInsets.all(18.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: isTelnyx
                                        ? AppColors.primary.withAlpha(25)
                                        : AppColors.secondary.withAlpha(25),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    isTelnyx ? Icons.phone_in_talk : Icons.hub_outlined,
                                    color: isTelnyx ? AppColors.primary : AppColors.secondary,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              prov.displayName,
                                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          if (prov.isDefault) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: AppColors.primary,
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: const Text(
                                                'PRIMARY',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Service: ${prov.serviceType.toUpperCase()}',
                                        style: const TextStyle(fontSize: 11, color: AppColors.lightTextSecondary),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusBadge.fromStatus(prov.status.displayName),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // API Key & Credentials Status
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: isDark ? AppColors.darkCard : AppColors.lightBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: hasKeys ? AppColors.success.withAlpha(60) : Colors.orange.withAlpha(60),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    hasKeys ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                                    size: 16,
                                    color: hasKeys ? AppColors.success : Colors.orange,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      hasKeys
                                          ? 'API Key: ${prov.apiKey.substring(0, prov.apiKey.length > 8 ? 8 : prov.apiKey.length)}••••••••'
                                          : 'API Credentials Not Configured',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontFamily: 'monospace',
                                        color: hasKeys ? AppColors.success : Colors.orange,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    hasKeys ? 'Ready' : 'Setup Required',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: hasKeys ? AppColors.success : Colors.orange,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),

                            Text(
                              'Supported Countries: ${prov.supportedCountries.take(8).join(", ")}${prov.supportedCountries.length > 8 ? " +${prov.supportedCountries.length - 8} more" : ""}',
                              style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 14),

                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (hasKeys && prov.status == ProviderEnvStatus.testing) ...[
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.success,
                                      side: const BorderSide(color: AppColors.success),
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    icon: const Icon(Icons.check_circle_outline, size: 16),
                                    label: const Text(
                                      'Activate Live',
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                    onPressed: () async {
                                      await ref.read(adminControllerProvider.notifier).updateProvider(
                                        prov.copyWith(status: ProviderEnvStatus.active),
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            backgroundColor: AppColors.success,
                                            content: Text('${prov.displayName} switched to Active (Live) globally!'),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isTelnyx && prov.isDefault ? AppColors.primary : null,
                                    foregroundColor: isTelnyx && prov.isDefault ? AppColors.onPrimary : null,
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  icon: const Icon(Icons.settings_outlined, size: 16),
                                  onPressed: () => context.push('/admin/edit-provider', extra: prov),
                                  label: Text(
                                    hasKeys ? 'Edit API Keys & Config' : 'Add API Keys & Connect',
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error: $e')),
          ),
        ],
      ),
    );
  }
}
