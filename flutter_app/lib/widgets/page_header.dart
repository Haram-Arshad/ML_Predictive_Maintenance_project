import 'package:flutter/material.dart';

import 'theme_toggle.dart';

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.badge,
  });

  final String eyebrow;
  final String title;
  final String? subtitle;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 0, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      eyebrow,
                      style: t.labelMedium?.copyWith(
                        letterSpacing: 2,
                        color: s.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(width: 10),
                      badge!,
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                // weight and spacing come from the theme's type scale
                Text(title, style: t.headlineMedium),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      style: t.bodyMedium?.copyWith(color: s.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
          const ThemeToggleButton(),
        ],
      ),
    );
  }
}