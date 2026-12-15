import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Brand colours: black surfaces with one vivid blue accent.
abstract final class AppColors {
  /// The accent: buttons, selection and highlights. White text on it meets
  /// WCAG AA.
  static const actionBlue = Color(0xFF2563EB);

  /// Lighter accent for small text and links on black (6.5:1).
  static const linkBlue = Color(0xFF4F8EF7);

  /// Darker end of the accent, for gradients.
  static const deepBlue = Color(0xFF1238A8);

  /// Muted gold, for ratings.
  static const gold = Color(0xFFC9A227);

  /// Raised surfaces on black, from lowest to highest.
  static const surface1 = Color(0xFF0D0D0D);
  static const surface2 = Color(0xFF1B1B1B);
  static const surface3 = Color(0xFF262626);

  /// Secondary text on black (6.6:1).
  static const muted = Color(0xFF9A9A9F);
}

/// Spacing scale used across screens.
abstract final class Gaps {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;
}

/// Material 3 theme for the app: always dark.
abstract final class AppTheme {
  static const radius = 14.0;

  /// Status and navigation bars: light icons on black.
  static const systemBars = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.black,
    systemNavigationBarIconBrightness: Brightness.light,
  );

  static ThemeData dark() {
    final scheme =
        ColorScheme.fromSeed(seedColor: AppColors.actionBlue, brightness: Brightness.dark).copyWith(
          primary: AppColors.actionBlue,
          onPrimary: Colors.white,
          primaryContainer: const Color(0xFF1D3B8F),
          onPrimaryContainer: const Color(0xFFDCE6FF),
          secondary: const Color(0xFF9DB8F5),
          onSecondary: const Color(0xFF0B1A3D),
          secondaryContainer: const Color(0xFF1A2C55),
          onSecondaryContainer: const Color(0xFFDCE6FF),
          tertiary: const Color(0xFF4ADE80),
          onTertiary: const Color(0xFF052E16),
          tertiaryContainer: const Color(0xFF14532D),
          onTertiaryContainer: const Color(0xFFBBF7D0),
          surface: Colors.black,
          onSurface: Colors.white,
          onSurfaceVariant: AppColors.muted,
          surfaceDim: Colors.black,
          surfaceBright: const Color(0xFF2E2E2E),
          surfaceContainerLowest: Colors.black,
          surfaceContainerLow: const Color(0xFF121212),
          surfaceContainer: AppColors.surface2,
          surfaceContainerHigh: const Color(0xFF212121),
          surfaceContainerHighest: AppColors.surface3,
          outline: const Color(0xFF5C5C5C),
          outlineVariant: const Color(0xFF2C2C2C),
          inverseSurface: const Color(0xFFEDEDED),
          onInverseSurface: const Color(0xFF141414),
          inversePrimary: AppColors.actionBlue,
          surfaceTint: Colors.transparent,
          shadow: Colors.black,
          scrim: Colors.black,
        );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: Brightness.dark);
    final text = base.textTheme;
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius - 2));
    final buttonText = text.titleMedium?.copyWith(fontSize: 17, fontWeight: FontWeight.w600);

    return base.copyWith(
      scaffoldBackgroundColor: Colors.black,
      // Dropdown menus open on the canvas colour; keep them off pure black.
      canvasColor: AppColors.surface2,
      textTheme: text.copyWith(
        headlineLarge: text.headlineLarge?.copyWith(
          fontWeight: FontWeight.w700,
          height: 1.15,
          letterSpacing: -0.5,
        ),
        headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700, height: 1.2),
        headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        bodyLarge: text.bodyLarge?.copyWith(height: 1.45),
        bodyMedium: text.bodyMedium?.copyWith(height: 1.45),
      ),
      appBarTheme: AppBarTheme(
        // Black, lifting to a dark grey when content scrolls under it.
        backgroundColor: WidgetStateColor.resolveWith(
          (states) =>
              states.contains(WidgetState.scrolledUnder) ? AppColors.surface1 : Colors.black,
        ),
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: systemBars,
        titleTextStyle: text.titleLarge?.copyWith(fontWeight: FontWeight.w600, color: Colors.white),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface2,
        hintStyle: const TextStyle(color: AppColors.muted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius - 2),
          borderSide: BorderSide.none,
        ),
        // A hairline keeps fields visible on cards, sheets and dialogs too.
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius - 2),
          borderSide: const BorderSide(color: Color(0xFF2E2E2E)),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius - 2),
          borderSide: const BorderSide(color: Color(0xFF222222)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius - 2),
          borderSide: const BorderSide(color: AppColors.actionBlue, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius - 2),
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius - 2),
          borderSide: BorderSide(color: scheme.error, width: 1.6),
        ),
        errorMaxLines: 3,
        helperMaxLines: 3,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.actionBlue,
        selectionColor: AppColors.actionBlue.withValues(alpha: 0.35),
        selectionHandleColor: AppColors.actionBlue,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape: shape,
          textStyle: buttonText,
          disabledBackgroundColor: const Color(0xFF1F1F1F),
          disabledForegroundColor: const Color(0xFF7A7A7A),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          shape: shape,
          foregroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFF3A3A3A)),
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.linkBlue,
          textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          minimumSize: const Size.fromHeight(44),
          shape: shape,
          side: const BorderSide(color: Color(0xFF3A3A3A)),
          selectedBackgroundColor: scheme.secondaryContainer,
          selectedForegroundColor: Colors.white,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.actionBlue,
        foregroundColor: Colors.white,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
        checkColor: const WidgetStatePropertyAll(Colors.white),
        side: WidgetStateBorderSide.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? null
              : BorderSide(
                  color: states.contains(WidgetState.error)
                      ? scheme.error
                      : states.contains(WidgetState.disabled)
                      ? const Color(0xFF555555)
                      : const Color(0xFFB3B3B3),
                  width: 2,
                ),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: AppColors.surface2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius + 4)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface2,
        selectedColor: scheme.secondaryContainer,
        side: const BorderSide(color: Color(0xFF2C2C2C)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
        labelStyle: text.labelLarge?.copyWith(color: Colors.white),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: Colors.white,
        unselectedLabelColor: AppColors.muted,
        indicatorColor: AppColors.actionBlue,
        dividerColor: scheme.outlineVariant,
        labelStyle: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface1,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: AppColors.actionBlue,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? Colors.white : AppColors.muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => text.labelMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: states.contains(WidgetState.selected) ? Colors.white : AppColors.muted,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: AppColors.surface1,
        indicatorColor: AppColors.actionBlue,
        selectedIconTheme: const IconThemeData(color: Colors.white),
        unselectedIconTheme: const IconThemeData(color: AppColors.muted),
        selectedLabelTextStyle: text.labelMedium?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelTextStyle: text.labelMedium?.copyWith(color: AppColors.muted),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF141414),
        modalBackgroundColor: Color(0xFF141414),
        surfaceTintColor: Colors.transparent,
        dragHandleColor: Color(0xFF4A4A4A),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surface2,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
      ),
      dividerTheme: const DividerThemeData(color: Color(0xFF242424)),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface2,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius + 6)),
      ),
    );
  }

  /// White, rounded inputs for the sign-in screens, as in the design. Only
  /// the inputs change; helper and error text below them stay legible on
  /// black.
  static ThemeData lightInputs(ThemeData base) {
    const ink = Color(0xFF141414);
    const icon = Color(0xFF5F6062);
    const hint = Color(0xFF7C7D80);
    const errorOnWhite = Color(0xFFC62828);
    final scheme = base.colorScheme;
    // Underline borders keep the floating label inside the white field;
    // with an outline it would straddle the field's edge.
    InputBorder edge([BorderSide side = BorderSide.none]) =>
        UnderlineInputBorder(borderRadius: BorderRadius.circular(radius - 2), borderSide: side);
    return base.copyWith(
      // The text field takes its text colour from bodyLarge.
      textTheme: base.textTheme.copyWith(bodyLarge: base.textTheme.bodyLarge?.copyWith(color: ink)),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: WidgetStateColor.resolveWith(
          (states) =>
              states.contains(WidgetState.disabled) ? const Color(0xFFE4E4E6) : Colors.white,
        ),
        hoverColor: Colors.transparent,
        contentPadding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
        hintStyle: const TextStyle(color: hint),
        labelStyle: const TextStyle(color: icon),
        floatingLabelStyle: WidgetStateTextStyle.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.error)
                ? errorOnWhite
                : states.contains(WidgetState.focused)
                ? AppColors.actionBlue
                : icon,
          ),
        ),
        prefixIconColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.error) ? errorOnWhite : icon,
        ),
        suffixIconColor: icon,
        helperStyle: TextStyle(color: scheme.onSurfaceVariant),
        errorStyle: TextStyle(color: scheme.error),
        errorMaxLines: 3,
        helperMaxLines: 3,
        border: edge(),
        enabledBorder: edge(),
        disabledBorder: edge(),
        focusedBorder: edge(const BorderSide(color: AppColors.actionBlue, width: 2.5)),
        errorBorder: edge(const BorderSide(color: errorOnWhite, width: 1.5)),
        focusedErrorBorder: edge(const BorderSide(color: errorOnWhite, width: 2.5)),
      ),
    );
  }
}
