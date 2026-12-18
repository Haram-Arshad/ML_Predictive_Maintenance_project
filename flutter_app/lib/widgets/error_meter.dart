import 'package:flutter/material.dart';

import 'contrast.dart';
import 'format.dart';

/// Minimal bar: current error vs limit (red marker).
class ErrorMeter extends StatelessWidget {
  const ErrorMeter({
    super.key,
    required this.score,
    required this.threshold,
    required this.color,
  });

  final double? score;
  final double? threshold;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final track = Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.10);
    final textColor = readableOn(context, color);
    final s = score;
    final t = threshold;
    final ratio = (s != null && t != null && t > 0) ? s / t : null;
    final fill = ((ratio ?? 0) / 1.5).clamp(0.0, 1.0);
    const markerAt = 1 / 1.5;

    final spoken = 'Current error ${formatNumber(s)}, limit ${formatNumber(t, digits: 5)}'
        '${ratio == null ? '' : ', ${(ratio * 100).round()} percent of the limit'}';

    return Semantics(
      label: spoken,
      excludeSemantics: true,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatNumber(s),
                    style: text.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800, color: textColor),
                  ),
                  Text('current error',
                      style: text.bodySmall?.copyWith(color: muted)),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatNumber(t, digits: 5),
                    style: text.titleMedium,
                  ),
                  Text('limit', style: text.bodySmall?.copyWith(color: muted)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth;
              return SizedBox(
                height: 22,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 6,
                      child: Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: track,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      top: 6,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 600),
                        curve: Curves.easeOutCubic,
                        width: w * fill,
                        height: 10,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    Positioned(
                      left: w * markerAt - 1,
                      top: 0,
                      child: Container(
                        width: 2,
                        height: 22,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          Text(
            ratio == null ? '' : '${(ratio * 100).round()}% of the limit',
            style: text.bodySmall?.copyWith(color: muted),
          ),
        ],
      ),
    );
  }
}