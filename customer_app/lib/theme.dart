import 'package:flutter/material.dart';

/// Modern Saffron + White + Fresh Green + Charcoal Palette
/// Primary:      #F59E0B (Modern Saffron / Amber)
/// Dark Accent:  #B45309 (Deep Saffron / Burnt Amber)
/// Fresh Green:  #16A34A (Freshness, Savings, Free Delivery, Verified)
/// Background:   #FFFBEB (Warm Cream)
/// Text:         #1F2937 (Charcoal)
class AppTheme {
  static const Color primary = Color(0xFFF59E0B); // Modern Saffron
  static const Color primaryDark = Color(0xFFB45309); // Dark Accent
  static const Color secondary = Color(0xFF1F2937); // Charcoal
  static const Color accent = Color(0xFF16A34A); // Fresh Green
  static const Color accentDark = Color(0xFF15803D);
  static const Color background = Color(0xFFFFFBEB); // Warm Cream
  static const Color surface = Colors.white;
  static const Color textPrimary = Color(0xFF1F2937); // Charcoal
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color border = Color(0xFFFDE68A); // Soft Warm Border
  static const Color discountCoral = Color(0xFFDC2626);

  // Brand Specific Accents (unified across all screens)
  static const Color blinkitYellow = Color(0xFFF59E0B);
  static const Color blinkitBlue = Color(0xFFB45309);
  static const Color blinkitGreen = Color(0xFF16A34A);
  static const Color cardMint = Color(0xFFF0FDF4);
  static const Color cardBlue = Color(0xFFFFFBEB);
  static const Color cardYellow = Color(0xFFFEF3C7);
  static const Color cardPurple = Color(0xFFFFF7ED);

  // Hero Header Gradient (Modern Saffron -> Dark Accent)
  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFFF59E0B), Color(0xFFB45309)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Warm Saffron Button/Promo Gradient
  static const LinearGradient saffronGradient = LinearGradient(
    colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme.light(
        primary: primary,
        secondary: accent,
        surface: surface,
        error: discountCoral,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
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
          side: const BorderSide(color: Color(0xFFF3E8D2)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 22),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryDark,
          side: const BorderSide(color: primary, width: 1.5),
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
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primary, width: 2),
        ),
        hintStyle: TextStyle(color: textSecondary.withOpacity(0.65)),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: primaryDark,
        unselectedItemColor: textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 16,
        selectedLabelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
        unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
      ),
    );
  }
}
