import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

class StatusBadge extends StatelessWidget {
  final String label;
  final Color? color;
  final bool showDot;
  final double fontSize;

  const StatusBadge({
    super.key,
    required this.label,
    this.color,
    this.showDot = true,
    this.fontSize = 11,
  });

  factory StatusBadge.fromStatus(String status) {
    Color color;
    switch (status.toLowerCase()) {
      case 'active':
      case 'approved':
      case 'ready to install':
      case 'delivered':
      case 'completed':
        color = AppColors.success;
        break;
      case 'pending':
      case 'pending review':
      case 'under review':
      case 'expiring soon':
      case 'sending':
      case 'testing':
        color = AppColors.warning;
        break;
      case 'expired':
      case 'suspended':
      case 'rejected':
      case 'failed':
      case 'banned':
      case 'cancelled':
        color = AppColors.error;
        break;
      default:
        color = AppColors.info;
        break;
    }
    return StatusBadge(label: status, color: color);
  }

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? AppColors.info;
    final bg = effectiveColor.withAlpha(35);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: effectiveColor.withAlpha(70), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: effectiveColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              color: effectiveColor,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

