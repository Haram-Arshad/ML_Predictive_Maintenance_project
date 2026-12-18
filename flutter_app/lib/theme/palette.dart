import 'package:flutter/material.dart';

/// Page colours shared by the backdrop, the splash and the nav-bar fade.
class Palette {
  static Color pageTop(bool dark) =>
      dark ? const Color(0xFF141C34) : const Color(0xFFFBF9F4);

  static Color pageBottom(bool dark) =>
      dark ? const Color(0xFF0A0F1F) : const Color(0xFFEFEBE0);

  /// Colour of the page gradient at [t] (0 = top, 1 = bottom).
  static Color pageAt(bool dark, double t) =>
      Color.lerp(pageTop(dark), pageBottom(dark), t)!;

  static LinearGradient pageGradient(bool dark) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [pageTop(dark), pageBottom(dark)],
      );
}