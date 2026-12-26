import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/app_providers.dart';
import '../../../core/services/paystack_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/status_badge.dart';
import '../models/pricing_rule_model.dart';
import '../providers/admin_provider.dart';

class AdminPricingScreen extends ConsumerStatefulWidget {
  const AdminPricingScreen({super.key});

  @override
  ConsumerState<AdminPricingScreen> createState() => _AdminPricingScreenState();
}

class _AdminPricingScreenState extends ConsumerState<AdminPricingScreen> {
  void _editPricingRule(PricingRule rule) {
    final costController = TextEditingController(text: rule.providerCost.toString());
    final markupPctController = TextEditingController(text: rule.markupPercentage.toString());
    final fixedMarkupController = TextEditingController(text: rule.fixedMarkup.toString());

    double calculated = rule.finalPrice;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            void recalc() {
              final c = double.tryParse(costController.text) ?? rule.providerCost;
              final p = double.tryParse(markupPctController.text) ?? rule.markupPercentage;
              final f = double.tryParse(fixedMarkupController.text) ?? rule.fixedMarkup;
              setDialogState(() {
                calculated = PricingRule.computePrice(c, p, f);
              });
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Text('Edit Rule: ${rule.description}'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: costController,
                      decoration: const InputDecoration(labelText: 'Wholesale Provider Cost (\$)'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => recalc(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: markupPctController,
                      decoration: const InputDecoration(labelText: 'Markup Percentage (%)'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => recalc(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: fixedMarkupController,
                      decoration: const InputDecoration(labelText: 'Fixed Markup Surcharge (\$)'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (_) => recalc(),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withAlpha(20),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Flexible(
                            child: Text(
                              'Calculated Selling Price:',
                              style: TextStyle(fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              Formatters.formatCurrency(calculated),
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.primary),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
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
                  onPressed: () {
                    final c = double.tryParse(costController.text) ?? rule.providerCost;
                    final p = double.tryParse(markupPctController.text) ?? rule.markupPercentage;
                    final f = double.tryParse(fixedMarkupController.text) ?? rule.fixedMarkup;

                    final updated = rule.copyWith(
                      providerCost: c,
                      markupPercentage: p,
                      fixedMarkup: f,
                    );

                    ref.read(adminControllerProvider.notifier).updatePricing(updated);
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Pricing rule updated successfully.')),
                    );
                  },
                  child: const Text('Save Pricing Rule'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _editUsdToGhsRate(double currentRate) {
    final rateController = TextEditingController(text: currentRate.toStringAsFixed(2));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Edit USD → GHS Exchange Rate'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This rate controls all Paystack GHS checkouts and Ghana Cedi displays across the mobile app and website.',
                style: TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: rateController,
                decoration: const InputDecoration(
                  labelText: '1 USD equals (GH₵)',
                  prefixText: 'GH₵ ',
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
            onPressed: () async {
              final parsed = double.tryParse(rateController.text.trim());
              if (parsed == null || parsed <= 0 || parsed >= 1000) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please enter a valid rate between 0.01 and 999.')),
                );
                return;
              }
              await ref.read(adminControllerProvider.notifier).updateUsdToGhsRate(parsed);
              if (ctx.mounted) Navigator.of(ctx).pop();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Updated USD → GHS rate to GH₵ ${parsed.toStringAsFixed(2)}.')),
                );
              }
            },
            child: const Text('Save FX Rate'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rulesAsync = ref.watch(adminPricingRulesProvider);
    final fxRateAsync = ref.watch(usdToGhsRateProvider);
    final currentFxRate = fxRateAsync.value ?? PaystackService.currentUsdToGhsRate;
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Dynamic Telecom Pricing Engine',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                  maxLines: 2,
                ),
              ),
              const SizedBox(width: 8),
              const StatusBadge(label: 'Dynamic Markup Engine', color: AppColors.secondary, showDot: false),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Telecom prices are never hardcoded. Selling prices are automatically calculated from wholesale provider costs + percentage markup + platform fixed surcharge.',
            style: TextStyle(fontSize: 13, color: AppColors.lightTextSecondary),
          ),
          const SizedBox(height: 16),

          // Live Exchange Rate Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withAlpha(25),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.currency_exchange, color: AppColors.secondary, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Live USD → GHS Exchange Rate',
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '\$1.00 USD = GH₵ ${currentFxRate.toStringAsFixed(2)} (synced to mobile & web)',
                          style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => _editUsdToGhsRate(currentFxRate),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      minimumSize: const Size(64, 30),
                    ),
                    child: const Text('Edit Rate', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          rulesAsync.when(
            data: (rules) {
              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: rules.length,
                separatorBuilder: (_, index) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final rule = rules[index];
                  final margin = rule.finalPrice - rule.providerCost;

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withAlpha(25),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(_getIconForService(rule.serviceType), color: AppColors.primary, size: 22),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  rule.description,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Cost: ${Formatters.formatCurrency(rule.providerCost)} • Markup: ${rule.markupPercentage.toInt()}% + ${Formatters.formatCurrency(rule.fixedMarkup)}',
                                  style: const TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Gross Margin / Unit: ${Formatters.formatCurrency(margin)}',
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.success),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                Formatters.formatCurrency(rule.finalPrice),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              OutlinedButton(
                                onPressed: () => _editPricingRule(rule),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  minimumSize: const Size(60, 28),
                                ),
                                child: const Text('Edit Rule', style: TextStyle(fontSize: 11)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Error loading pricing rules: $e')),
          ),
        ],
      ),
    );
  }

  IconData _getIconForService(String serviceType) {
    switch (serviceType) {
      case 'esim':
        return Icons.sim_card_outlined;
      case 'number':
        return Icons.phone_iphone_outlined;
      case 'sms':
        return Icons.message_outlined;
      case 'call':
        return Icons.call_outlined;
      default:
        return Icons.price_change_outlined;
    }
  }
}
