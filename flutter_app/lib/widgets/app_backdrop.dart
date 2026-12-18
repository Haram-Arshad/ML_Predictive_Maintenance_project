import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/palette.dart';
import 'backdrop_controller.dart';
import 'brand_logo.dart';

/// Sits behind every route: gradient + soft glow + fixed faint logo mark
/// (the mark appears only after the splash).
class AppBackdrop extends StatelessWidget {
  const AppBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        // same colour as the bottom of the page: no seam under the app
        systemNavigationBarColor: Palette.pageBottom(dark),
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            dark ? Brightness.light : Brightness.dark,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: Palette.pageGradient(dark)),
            ),
          ),
          Positioned(
            top: -120,
            right: -100,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    scheme.primary.withValues(alpha: dark ? 0.10 : 0.14),
                    scheme.primary.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          // fixed logo mark: very faint, no text, hidden on the splash
          ValueListenableBuilder<bool>(
            valueListenable: backdropLogoVisible,
            builder: (context, visible, _) => AnimatedOpacity(
              opacity: visible ? 1 : 0,
              duration: const Duration(milliseconds: 600),
              child: Align(
                alignment: const Alignment(0, 0.05),
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: Opacity(
                      opacity: dark ? 0.045 : 0.03,
                      child: BrandMark(size: 260, color: scheme.primary),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}