import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Pulsing placeholder shown while content loads. Wrap a group of [SkeletonBox]
/// shapes in one [Skeleton] so they pulse together.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.child});

  final Widget child;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_c),
          child: widget.child,
        ),
      ),
    );
  }
}

/// A rounded grey block.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 8,
    this.circle = false,
  });

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    return Container(
      width: circle ? height : width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(radius),
      ),
    );
  }
}

/// Placeholder for a card with an avatar and a few lines.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({super.key, this.lines = 3, this.avatar = true});

  final int lines;
  final bool avatar;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(Gaps.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (avatar) ...[
              const SkeletonBox(height: 56, circle: true),
              const SizedBox(width: Gaps.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FractionallySizedBox(widthFactor: 0.6, child: SkeletonBox(height: 16)),
                  for (var i = 1; i < lines; i++) ...[
                    const SizedBox(height: Gaps.sm + 2),
                    FractionallySizedBox(
                      widthFactor: i.isOdd ? 0.85 : 0.45,
                      child: const SkeletonBox(height: 12),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A column of [SkeletonCard]s for list screens.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 5, this.lines = 3, this.avatar = true, this.padding});

  final int count;
  final int lines;
  final bool avatar;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding ?? const EdgeInsets.all(Gaps.md),
        itemCount: count,
        separatorBuilder: (_, _) => const SizedBox(height: Gaps.md - 4),
        itemBuilder: (_, _) => SkeletonCard(lines: lines, avatar: avatar),
      ),
    );
  }
}
