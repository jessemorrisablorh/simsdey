import 'package:flutter/material.dart';

/// Premium Design System Color Palette for Simsdey Global Connectivity
class AppColors {
  // Brand Colors - Vibrant Fintech Lime Green Palette
  static const Color primary = Color(0xFF84CC16); // Vibrant Lime Green (Lime 500)
  static const Color primaryDark = Color(0xFF4D7C0F); // Deep Forest Lime
  static const Color primaryLight = Color(0xFFA3E635); // Electric Lime (Lime 400)
  static const Color primaryContainer = Color(0xFFECFCCB); // Subtle Lime Tint (Lime 100)
  static const Color onPrimary = Color(0xFF090D16); // Ultra-crisp dark text on lime

  static const Color secondary = Color(0xFF10B981); // Emerald Secondary
  static const Color secondaryLight = Color(0xFF34D399);
  static const Color accent = Color(0xFF84CC16); // Lime Accent

  // Status & Telecommunication Indicators
  static const Color success = Color(0xFF10B981); // Emerald Active
  static const Color successContainer = Color(0xFFD1FAE5);
  static const Color warning = Color(0xFFF59E0B); // Amber Warning / Expiring
  static const Color warningContainer = Color(0xFFFEF3C7);
  static const Color error = Color(0xFFEF4444); // Crimson Error / Suspended
  static const Color errorContainer = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF0EA5E9); // Sky Info
  static const Color infoContainer = Color(0xFFE0F2FE);

  // Light Theme Surfaces & Text
  static const Color lightBg = Color(0xFFF8FAFC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightDivider = Color(0xFFEDF2F7);
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF64748B);
  static const Color lightTextTertiary = Color(0xFF94A3B8);

  // Dark Theme Surfaces & Text
  static const Color darkBg = Color(0xFF090D16);
  static const Color darkSurface = Color(0xFF0F172A);
  static const Color darkCard = Color(0xFF131D31);
  static const Color darkBorder = Color(0xFF1E293B);
  static const Color darkDivider = Color(0xFF1E293B);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
  static const Color darkTextTertiary = Color(0xFF64748B);

  // Card Gradients
  static const LinearGradient limeGradient = LinearGradient(
    colors: [Color(0xFF84CC16), Color(0xFFA3E635)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient simGradient = LinearGradient(
    colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient walletGradient = LinearGradient(
    colors: [Color(0xFF090D16), Color(0xFF1E293B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient numberGradient = LinearGradient(
    colors: [Color(0xFF14532D), Color(0xFF15803D)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient callGradient = LinearGradient(
    colors: [Color(0xFF1E293B), Color(0xFF334155)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

