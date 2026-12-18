import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

class AppTheme {
  // numbers keep a fixed width, so live values do not jump when digits change
  static const List<FontFeature> _tnum = [FontFeature.tabularFigures()];

  // type scale: headings 700, titles 600, labels 600, body 400
  static const TextTheme _typography = TextTheme(
    displayLarge: TextStyle(fontWeight: FontWeight.w700, fontFeatures: _tnum),
    displayMedium: TextStyle(fontWeight: FontWeight.w700, fontFeatures: _tnum),
    displaySmall: TextStyle(fontWeight: FontWeight.w700, fontFeatures: _tnum),
    headlineLarge: TextStyle(
        fontWeight: FontWeight.w700, letterSpacing: -0.5, fontFeatures: _tnum),
    headlineMedium: TextStyle(
        fontWeight: FontWeight.w700, letterSpacing: -0.5, fontFeatures: _tnum),
    headlineSmall: TextStyle(
        fontWeight: FontWeight.w700, letterSpacing: -0.3, fontFeatures: _tnum),
    titleLarge: TextStyle(fontWeight: FontWeight.w700, fontFeatures: _tnum),
    titleMedium: TextStyle(fontWeight: FontWeight.w600, fontFeatures: _tnum),
    titleSmall: TextStyle(fontWeight: FontWeight.w600, fontFeatures: _tnum),
    labelLarge: TextStyle(fontWeight: FontWeight.w600, fontFeatures: _tnum),
    labelMedium: TextStyle(fontWeight: FontWeight.w600, fontFeatures: _tnum),
    labelSmall: TextStyle(fontWeight: FontWeight.w600, fontFeatures: _tnum),
    bodyLarge: TextStyle(fontFeatures: _tnum),
    bodyMedium: TextStyle(fontFeatures: _tnum),
    bodySmall: TextStyle(fontFeatures: _tnum),
  );

  static ThemeData light() {
    const scheme = ColorScheme.light(
      // deeper gold: about 6:1 contrast on the page
      primary: Color(0xFF7A5410),
      onPrimary: Colors.white,
      secondary: Color(0xFF3B4A7A),
      secondaryContainer: Color(0xFFEFE6D2),
      onSecondaryContainer: Color(0xFF2A2110),
      surface: Colors.white,
      onSurface: Color(0xFF161B2E),
      onSurfaceVariant: Color(0xFF5F6882),
      outline: Color(0xFFDAD5C7),
      error: Color(0xFFEF4444),
    );
    return _build(
      scheme: scheme,
      // almost opaque cards: the watermark does not show through the text
      card: Colors.white.withValues(alpha: 0.94),
      cardBorder: Colors.black.withValues(alpha: 0.06),
      navBg: const Color(0xF2FFFFFF),
      muted: const Color(0xFF5F6882),
    );
  }

  static ThemeData dark() {
    // "midnight slate": lighter than before, so cards stand out from the page
    const scheme = ColorScheme.dark(
      primary: Color(0xFFE3B866),
      onPrimary: Color(0xFF2A1F08),
      secondary: Color(0xFF8FA2FF),
      secondaryContainer: Color(0xFF2C3868),
      onSecondaryContainer: Color(0xFFEDF1FA),
      surface: Color(0xFF1B2543),
      onSurface: Color(0xFFEDF1FA),
      onSurfaceVariant: Color(0xFFA9B4CD),
      outline: Color(0xFF3A4570),
      error: Color(0xFFEF4444),
    );
    return _build(
      scheme: scheme,
      card: const Color(0xFF1B2543).withValues(alpha: 0.94),
      cardBorder: Colors.white.withValues(alpha: 0.10),
      navBg: const Color(0xF21B2543),
      muted: const Color(0xFFA9B4CD),
    );
  }

  static ThemeData _build({
    required ColorScheme scheme,
    required Color card,
    required Color cardBorder,
    required Color navBg,
    required Color muted,
  }) {
    final accent = scheme.primary;
    return ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      colorScheme: scheme,
      textTheme: _typography,
      // transparent so the fixed AppBackdrop (gradient + logo) shows through
      scaffoldBackgroundColor: Colors.transparent,
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: cardBorder),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navBg,
        elevation: 0,
        height: 72,
        indicatorColor: accent.withValues(alpha: 0.16),
        // labels are always visible, so every tab is self-explanatory
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? accent : muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected) ? accent : muted,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1B2540),
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}