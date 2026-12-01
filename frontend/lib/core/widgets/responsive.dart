import 'package:flutter/material.dart';

/// Layout breakpoints (Material 3 window size classes).
abstract final class Breakpoints {
  static const medium = 600.0;
  static const expanded = 840.0;

  static bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= expanded;

  /// Columns for card grids at the given width.
  static int columns(double width) => width >= 1200
      ? 3
      : width >= medium
      ? 2
      : 1;
}

/// Centers [child] and limits its width so text lines stay readable.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.maxWidth = 720});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
