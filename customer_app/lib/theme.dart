import 'package:flutter/material.dart';

/// AllBlink Grocery UI System
/// Saffron Orange: #F97316 (Primary CTAs, Active Tabs, Badges, Highlights)
/// Fresh Green:    #16A34A (Freshness, Savings, Discounts, Success, Wallet)
/// Cream:          #FFF7ED (Soft Tints, Circular Category Badges)
/// Dark Text:      #1F2937 (Charcoal Typography)
/// Pure White:     #FFFFFF (Clean App Surfaces & Cards)
class AppTheme {
  static const Color primary = Color(0xFFF97316); // AllBlink Saffron Orange
  static const Color strongSaffron = Color(0xFFF97316);
  static const Color primaryDark = Color(0xFFEA580C);
  static const Color amber = Color(0xFFF59E0B);
  static const Color secondary = Color(0xFF1F2937); // Dark Text / Charcoal
  static const Color accent = Color(0xFF16A34A); // Fresh Green
  static const Color accentDark = Color(0xFF15803D);
  static const Color background = Color(0xFFFFF7ED); // Warm Cream (AllBlink)
  static const Color surface = Colors.white;
  static const Color surfaceSubtle = Color(0xFFFAFAFA);
  static const Color textPrimary = Color(0xFF1F2937); // Dark Text
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color border = Color(0xFFF1F5F9); // Subtle Neutral Divider
  static const Color borderLight = Color(0xFFE5E7EB);
  static const Color saffronSoft = Color(0xFFFFF7ED); // AllBlink Cream
  static const Color saffronBorder = Color(0xFFFED7AA);
  static const Color discountCoral = Color(0xFFDC2626);

  // Semantic Surface Tints
  static const Color blinkitYellow = Color(0xFFF59E0B);
  static const Color blinkitBlue = Color(0xFFF97316);
  static const Color blinkitGreen = Color(0xFF16A34A);
  static const Color cardMint = Color(0xFFDCFCE7);
  static const Color cardMintSoft = Color(0xFFF0FDF4);
  static const Color cardBlue = Color(0xFFFFF7ED);
  static const Color cardYellow = Color(0xFFFFF7ED);
  static const Color cardPurple = Color(0xFFFFF7ED);

  // Saffron CTA Gradient
  static const LinearGradient heroGradient = LinearGradient(
    colors: [Color(0xFFF97316), Color(0xFFFB923C)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient saffronGradient = LinearGradient(
    colors: [Color(0xFFF97316), Color(0xFFEA580C)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Fresh Green Promo / Wallet Gradient
  static const LinearGradient freshGreenGradient = LinearGradient(
    colors: [Color(0xFF22C55E), Color(0xFF16A34A)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient walletMintGradient = LinearGradient(
    colors: [Color(0xFFD1FAE5), Color(0xFFA7F3D0)],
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
        backgroundColor: background,
        foregroundColor: textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: textPrimary),
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w900,
          letterSpacing: -0.4,
        ),
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: textPrimary, letterSpacing: -0.4),
        titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: textPrimary, letterSpacing: -0.3),
        titleMedium: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: textPrimary),
        bodyLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: textPrimary),
        bodyMedium: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500, color: textPrimary),
        labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: textPrimary),
      ),
      cardTheme: CardTheme(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: borderLight),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: strongSaffron,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textPrimary,
          side: const BorderSide(color: borderLight, width: 1.2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: strongSaffron, width: 1.6),
        ),
        hintStyle: const TextStyle(color: textSecondary, fontSize: 13.5),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surface,
        selectedItemColor: strongSaffron,
        unselectedItemColor: textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 12,
        selectedLabelStyle: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
        unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 11.5),
      ),
    );
  }
}
