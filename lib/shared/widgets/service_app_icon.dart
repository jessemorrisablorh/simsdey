import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

class ServiceAppIcon extends StatelessWidget {
  final String serviceId;
  final double size;
  final double borderRadius;
  final IconData? fallbackIcon;
  final bool showContainer;

  const ServiceAppIcon({
    super.key,
    required this.serviceId,
    this.size = 44,
    this.borderRadius = 12,
    this.fallbackIcon,
    this.showContainer = true,
  });

  /// Resolves the official app icon asset path for a given service ID or name.
  static String getAssetPath(String id) {
    final cleanId = id.trim().toLowerCase();
    if (cleanId.contains('whatsapp')) return 'assets/icons/services/whatsapp.png';
    if (cleanId.contains('telegram')) return 'assets/icons/services/telegram.png';
    if (cleanId.contains('openai') || cleanId.contains('chatgpt')) return 'assets/icons/services/openai.png';
    if (cleanId.contains('google') || cleanId.contains('gmail') || cleanId.contains('youtube')) return 'assets/icons/services/google.png';
    if (cleanId.contains('instagram')) return 'assets/icons/services/instagram.png';
    if (cleanId.contains('twitter') || cleanId == 'x' || cleanId.contains('x (')) return 'assets/icons/services/twitter.png';
    if (cleanId.contains('tiktok')) return 'assets/icons/services/tiktok.png';
    if (cleanId.contains('discord')) return 'assets/icons/services/discord.png';
    if (cleanId.contains('apple') || cleanId.contains('icloud')) return 'assets/icons/services/apple.png';
    if (cleanId.contains('netflix')) return 'assets/icons/services/netflix.png';
    if (cleanId.contains('uber')) return 'assets/icons/services/uber.png';
    if (cleanId.contains('tinder')) return 'assets/icons/services/tinder.png';
    if (cleanId.contains('steam')) return 'assets/icons/services/steam.png';
    if (cleanId.contains('microsoft') || cleanId.contains('outlook') || cleanId.contains('hotmail')) return 'assets/icons/services/microsoft.png';
    if (cleanId.contains('paypal')) return 'assets/icons/services/paypal.png';
    if (cleanId.contains('amazon')) return 'assets/icons/services/amazon.png';
    if (cleanId.contains('facebook') || cleanId.contains('meta')) return 'assets/icons/services/facebook.png';
    if (cleanId.contains('snapchat')) return 'assets/icons/services/snapchat.png';
    if (cleanId.contains('linkedin')) return 'assets/icons/services/linkedin.png';
    if (cleanId.contains('spotify')) return 'assets/icons/services/spotify.png';
    if (cleanId.contains('reddit')) return 'assets/icons/services/reddit.png';
    return 'assets/icons/services/any_other.png';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final asset = getAssetPath(serviceId);
    final iconSize = size * 0.72;

    final imageWidget = Image.asset(
      asset,
      width: iconSize,
      height: iconSize,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return Icon(
          fallbackIcon ?? Icons.sms_outlined,
          color: AppColors.primary,
          size: iconSize * 0.75,
        );
      },
    );

    if (!showContainer) {
      return SizedBox(
        width: size,
        height: size,
        child: Center(child: imageWidget),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: isDark ? Colors.white.withAlpha(20) : Colors.black.withAlpha(12),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(isDark ? 30 : 10),
            blurRadius: 4,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: imageWidget,
    );
  }
}
