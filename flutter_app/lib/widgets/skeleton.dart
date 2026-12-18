import 'package:flutter/material.dart';

/// A softly pulsing placeholder block.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, this.height = 100, this.radius = 24});

  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.onSurface;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        height: widget.height,
        decoration: BoxDecoration(
          color: base.withValues(alpha: 0.05 + 0.07 * _c.value),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// Shown instead of a spinner while data loads.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      liveRegion: true,
      child: ExcludeSemantics(
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: const [
            SkeletonBox(height: 56, radius: 16),
            SizedBox(height: 14),
            SkeletonBox(height: 220, radius: 28),
            SizedBox(height: 14),
            SkeletonBox(height: 110),
            SizedBox(height: 14),
            SkeletonBox(height: 150),
          ],
        ),
      ),
    );
  }
}