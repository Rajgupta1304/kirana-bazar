import 'package:flutter/material.dart';

/// Modern Saffron + White + Fresh Green + Charcoal Palette
/// Primary:        #F59E0B (Modern Saffron / Amber)
/// Strong Saffron: #F97316 (Buttons, Active Pills, Cart Badge)
/// Dark Accent:    #B45309 (Deep Saffron / Burnt Amber)
/// Fresh Green:    #16A34A (Freshness, Savings, Free Delivery, Verified)
/// Background:     #FFFDF7 (Clean Warm Off-White)
/// Cards:          #FFFFFF (Pure White)
/// Text:           #1F2937 (Charcoal)
/// Discount:       #DC2626 (Offer / Discount Red)
class AppTheme {
  static const Color primary = Color(0xFFF59E0B); // Modern Saffron / Amber
  static const Color strongSaffron = Color(0xFFF97316); // Strong Saffron CTAs
  static const Color primaryDark = Color(0xFFB45309); // Dark Accent
  static const Color secondary = Color(0xFF1F2937); // Charcoal
  static const Color accent = Color(0xFF16A34A); // Fresh Green
  static const Color accentDark = Color(0xFF15803D);
  static const Color background = Color(0xFFFFFDF7); // Clean Off-White
  static const Color surface = Colors.white;
  static const Color textPrimary = Color(0xFF1F2937); // Charcoal
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color border = Color(0xFFEFECE6); // Subtle Neutral Border
  static const Color saffronSoft = Color(0xFFFFF7ED); // Soft Saffron Tint
  static const Color saffronBorder = Color(0xFFFED7AA); // Soft Saffron Border
  static const Color discountCoral = Color(0xFFDC2626); // Discount Red

  // Brand Specific Accents (unified across all screens)
  static const Color blinkitYellow = Color(0xFFF59E0B);
  static const Color blinkitBlue = Color(0xFFF97316);
  static const Color blinkitGreen = Color(0xFF16A34A);
  static const Color cardMint = Color(0xFFF0FDF4);
  static const Color cardBlue = Color(0xFFFFF7ED);
  static const Color cardYellow = Color(0xFFFEF3C7);
  static const Color cardPurple = Color(0xFFFFF7ED);

  // Vibrant Saffron Accent Gradient (for promo cards, CTAs, profile banner)
  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFFF97316), Color(0xFFF59E0B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Warm Saffron Button Gradient
  static const LinearGradient saffronGradient = LinearGradient(
    colors: [Color(0xFFF97316), Color(0xFFEA580C)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Fresh Green Gradient (for Delivered / Wallet Savings accents)
  static const LinearGradient freshGreenGradient = LinearGradient(
    colors: [Color(0xFF16A34A), Color(0xFF15803D)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme.light(
        primary: strongSaffron,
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
          side: const BorderSide(color: border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: strongSaffron,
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
          side: const BorderSide(color: strongSaffron, width: 1.5),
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
          borderSide: const BorderSide(color: strongSaffron, width: 2),
        ),
        hintStyle: TextStyle(color: textSecondary.withOpacity(0.65)),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: strongSaffron,
        unselectedItemColor: textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 16,
        selectedLabelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
        unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
      ),
    );
  }
}
