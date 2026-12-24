import 'package:flutter/material.dart';

/// Fresh Harvest Emerald & Saffron — Blinkit-inspired Quick-Commerce Theme
/// Primary Action: Deep Emerald (#0C831F) — fresh groceries, trust, instant CTAs
/// Hero Highlight: Warm Saffron Gold (#F8CB46) — energy, offers, speed badges
/// Canvas: Cool Alabaster (#F4F6F9) with crisp pure-white cards (#FFFFFF)
class AppTheme {
  static const Color primary = Color(0xFFF8CB46); // Warm Saffron Gold
  static const Color primaryDark = Color(0xFFEAB308);
  static const Color secondary = Color(0xFF0F172A); // Deep Slate Charcoal
  static const Color accent = Color(0xFF0C831F); // Fresh Harvest Emerald
  static const Color accentDark = Color(0xFF096818);
  static const Color background = Color(0xFFF4F6F9); // Cool Alabaster
  static const Color surface = Colors.white;
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color border = Color(0xFFE5E7EB);
  static const Color discountCoral = Color(0xFFDC2626);

  // Brand Specific Accents (unified across Home, Categories, Auth, Profile, Cart)
  static const Color blinkitYellow = Color(0xFFF8CB46);
  static const Color blinkitBlue = Color(0xFF0C831F); // Unified to Emerald for consistent brand identity
  static const Color blinkitGreen = Color(0xFF0C831F);
  static const Color cardMint = Color(0xFFECFDF5);
  static const Color cardBlue = Color(0xFFECFDF5);
  static const Color cardYellow = Color(0xFFFFFBEB);
  static const Color cardPurple = Color(0xFFF5F3FF);

  // Hero Header Gradient (Fresh Harvest Emerald)
  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFF0C831F), Color(0xFF096818)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Warm Saffron-to-Mint Promo Gradient
  static const LinearGradient saffronGradient = LinearGradient(
    colors: [Color(0xFFF8CB46), Color(0xFFF59E0B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme.light(
        primary: accent,
        secondary: primary,
        surface: surface,
        error: discountCoral,
        onPrimary: Colors.white,
        onSecondary: secondary,
        onSurface: textPrimary,
      ),
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: textPrimary),
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardTheme(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 22),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accent,
          side: const BorderSide(color: accent, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: accent, width: 1.8),
        ),
        hintStyle: TextStyle(color: textSecondary.withOpacity(0.6)),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: accent,
        unselectedItemColor: textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 16,
        selectedLabelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
        unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
      ),
    );
  }
}
