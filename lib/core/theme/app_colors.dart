import 'package:flutter/material.dart';

/// Palet warna resmi SPPGIndonesia Mobile sesuai Design System
class AppColors {
  // Brand Colors
  static const Color primaryNavy = Color(0xFF202878);
  static const Color secondaryNavy = Color(0xFF2F378C);
  static const Color darkNavy = Color(0xFF171D60);
  static const Color accentAmber = Color(0xFFE9A126);
  static const Color successGreen = Color(0xFF27834A);

  // Backgrounds & Surfaces
  static const Color background = Color(0xFFF7F8FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color surfaceSecondary = Color(0xFFF1F3F6);
  static const Color surfaceMuted = Color(0xFFEFF1F5);

  // Text Colors
  static const Color textPrimary = Color(0xFF20232B);
  static const Color textSecondary = Color(0xFF585E6C);
  static const Color textMuted = Color(0xFF737987);
  static const Color textLight = Color(0xFFFFFFFF);

  // Status & Utility
  static const Color errorRed = Color(0xFFD83A3A);
  static const Color warningOrange = Color(0xFFE9A126);
  static const Color infoBlue = Color(0xFF2F378C);
  static const Color divider = Color(0xFFE5E7EB);
  static const Color border = Color(0xFFE5E7EB);
  static const Color borderStrong = Color(0xFFD1D5DB);

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFF2A3288), Color(0xFF202878), Color(0xFF171D60)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF2A3288), Color(0xFF171D60)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient softBackgroundGradient = LinearGradient(
    colors: [Color(0xFFF9FAFB), Color(0xFFF7F8FA), Color(0xFFF1F3F6)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
}
