import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

class CountryFlagAvatar extends StatelessWidget {
  final String countryCode;
  final String? countryName;
  final double size;

  const CountryFlagAvatar({
    super.key,
    required this.countryCode,
    this.countryName,
    this.size = 36,
  });

  /// Converts ISO 2-letter country code to Unicode flag emoji
  static String countryCodeToEmoji(String countryCode) {
    final code = countryCode.toUpperCase().trim();
    if (code.length != 2) return '🌐';
    try {
      final firstChar = code.codeUnitAt(0) - 0x41 + 0x1F1E6;
      final secondChar = code.codeUnitAt(1) - 0x41 + 0x1F1E6;
      return String.fromCharCode(firstChar) + String.fromCharCode(secondChar);
    } catch (_) {
      return '🌐';
    }
  }

  @override
  Widget build(BuildContext context) {
    final emoji = countryCodeToEmoji(countryCode);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightBorder.withAlpha(80),
        shape: BoxShape.circle,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
          width: 1,
        ),
      ),
      child: Center(
        child: Text(
          emoji,
          style: TextStyle(
            fontSize: size * 0.52,
            fontFamilyFallback: const ['Apple Color Emoji', 'Noto Color Emoji'],
          ),
        ),
      ),
    );
  }
}

