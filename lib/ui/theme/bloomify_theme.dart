import 'package:flutter/material.dart';

class BloomifyTheme {
  BloomifyTheme._();

  static const Color dustyRose = Color(0xFFB96B78);
  static const Color warmCream = Color(0xFFFAF6F0);
  static const Color sageGreen = Color(0xFF7C9473);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color darkCharcoal = Color(0xFF2D2A2E);
  static const Color mutedCharcoal = Color(0xFF6B656B);
  static const Color softBorder = Color(0xFFE8DFD5);
  static const Color warningAmber = Color(0xFFD9822B);

  static ThemeData get light {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: dustyRose,
      brightness: Brightness.light,
      primary: dustyRose,
      onPrimary: pureWhite,
      secondary: sageGreen,
      onSecondary: pureWhite,
      surface: pureWhite,
      onSurface: darkCharcoal,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: warmCream,
      appBarTheme: const AppBarTheme(
        backgroundColor: warmCream,
        foregroundColor: darkCharcoal,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: darkCharcoal,
          fontSize: 22,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: pureWhite,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: softBorder),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: pureWhite,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: softBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: softBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: dustyRose, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: pureWhite,
        indicatorColor: dustyRose.withValues(alpha: 0.14),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? dustyRose : mutedCharcoal,
          );
        }),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: dustyRose,
        foregroundColor: pureWhite,
      ),
    );
  }
}
