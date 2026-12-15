import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The app's mark: scales of justice in a blue roundel.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 64, this.onDark = false});

  final double size;

  /// Variant for blue or other brand-coloured backgrounds.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Legal Advisory',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: onDark
              ? null
              : const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.actionBlue, AppColors.deepBlue],
                ),
          color: onDark ? Colors.white.withValues(alpha: 0.12) : null,
          border: Border.all(color: Colors.white.withValues(alpha: 0.18), width: size / 32),
        ),
        child: Icon(Icons.balance_rounded, color: Colors.white, size: size * 0.5),
      ),
    );
  }
}
