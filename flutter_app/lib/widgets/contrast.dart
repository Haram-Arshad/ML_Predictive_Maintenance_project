import 'dart:math' as math;

import 'package:flutter/material.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Colour to use for TEXT.
/// Light mode: darkened until it reaches 4.5:1 contrast on the page.
/// Dark mode: lightened until it reaches 4.5:1 contrast on the cards.
Color readableOn(BuildContext context, Color c) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final bg = dark ? const Color(0xFF1B2543) : const Color(0xFFEFE7D9);
  var hsl = HSLColor.fromColor(c);
  var out = c;
  for (var i = 0; i < 20 && _contrast(out, bg) < 4.5; i++) {
    final next = hsl.lightness + (dark ? 0.03 : -0.03);
    hsl = hsl.withLightness(next.clamp(0.0, 1.0));
    out = hsl.toColor();
  }
  return out;
}