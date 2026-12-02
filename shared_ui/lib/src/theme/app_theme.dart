import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Single source of truth for the DiDa dark theme.
class DidaTheme {
  const DidaTheme._();

  static const String fontFamily = 'PlusJakartaSans';

  static ThemeData get dark {
    final base = ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: DidaColors.background,
      canvasColor: DidaColors.background,
    );

    final textTheme = base.textTheme
        .apply(
          bodyColor: DidaColors.textPrimary,
          displayColor: DidaColors.textPrimary,
        )
        .copyWith(
          displayLarge: const TextStyle(
            fontSize: 44,
            height: 1.05,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.4,
            color: DidaColors.textPrimary,
          ),
          displayMedium: const TextStyle(
            fontSize: 38,
            height: 1.08,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.1,
            color: DidaColors.textPrimary,
          ),
          displaySmall: const TextStyle(
            fontSize: 32,
            height: 1.1,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.8,
            color: DidaColors.textPrimary,
          ),
          headlineMedium: const TextStyle(
            fontSize: 28,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
            color: DidaColors.textPrimary,
          ),
          headlineSmall: const TextStyle(
            fontSize: 22,
            height: 1.2,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
            color: DidaColors.textPrimary,
          ),
          titleLarge: const TextStyle(
            fontSize: 20,
            height: 1.25,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
            color: DidaColors.textPrimary,
          ),
          titleMedium: const TextStyle(
            fontSize: 16,
            height: 1.3,
            fontWeight: FontWeight.w600,
            color: DidaColors.textPrimary,
          ),
          titleSmall: const TextStyle(
            fontSize: 14,
            height: 1.3,
            fontWeight: FontWeight.w600,
            color: DidaColors.textPrimary,
          ),
          bodyLarge: const TextStyle(
            fontSize: 15,
            height: 1.45,
            fontWeight: FontWeight.w400,
            color: DidaColors.textPrimary,
          ),
          bodyMedium: const TextStyle(
            fontSize: 14,
            height: 1.45,
            fontWeight: FontWeight.w400,
            color: DidaColors.textPrimary,
          ),
          bodySmall: const TextStyle(
            fontSize: 12,
            height: 1.4,
            fontWeight: FontWeight.w400,
            color: DidaColors.textSecondary,
          ),
          labelLarge: const TextStyle(
            fontSize: 14,
            height: 1.2,
            fontWeight: FontWeight.w600,
            color: DidaColors.textPrimary,
          ),
          labelMedium: const TextStyle(
            fontSize: 12,
            height: 1.2,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.2,
            color: DidaColors.textSecondary,
          ),
          labelSmall: const TextStyle(
            fontSize: 11,
            height: 1.2,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.3,
            color: DidaColors.textSecondary,
          ),
        )
        .apply(fontFamily: fontFamily);

    final scheme =
        const ColorScheme.dark(
          primary: DidaColors.accent,
          onPrimary: DidaColors.onAccent,
          secondary: DidaColors.accent,
          onSecondary: DidaColors.onAccent,
          surface: DidaColors.surface,
          onSurface: DidaColors.textPrimary,
          error: DidaColors.error,
          onError: DidaColors.textPrimary,
          outline: DidaColors.border,
        ).copyWith(
          surfaceContainerHighest: DidaColors.surface2,
          surfaceContainerHigh: DidaColors.surface2,
          surfaceContainer: DidaColors.surface,
          surfaceContainerLow: DidaColors.surface,
          onSurfaceVariant: DidaColors.textSecondary,
          outlineVariant: DidaColors.border,
        );

    return base.copyWith(
      colorScheme: scheme,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      iconTheme: const IconThemeData(color: DidaColors.textPrimary, size: 22),
      appBarTheme: AppBarTheme(
        backgroundColor: DidaColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: DidaColors.textPrimary,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: DidaColors.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: DidaColors.accent,
          foregroundColor: DidaColors.onAccent,
          disabledBackgroundColor: DidaColors.surface2,
          disabledForegroundColor: DidaColors.textSecondary,
          minimumSize: const Size(48, 54),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          elevation: 0,
          shape: const StadiumBorder(),
          textStyle: textTheme.labelLarge?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: DidaColors.textPrimary,
          minimumSize: const Size(48, 50),
          side: const BorderSide(color: DidaColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: DidaColors.accent,
          minimumSize: const Size(48, 48),
          textStyle: textTheme.labelLarge?.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: DidaColors.surface2,
        hintStyle: textTheme.bodyMedium?.copyWith(
          color: DidaColors.textSecondary,
          fontSize: 14,
        ),
        labelStyle: textTheme.bodySmall?.copyWith(
          color: DidaColors.textSecondary,
          fontSize: 13,
        ),
        floatingLabelStyle: textTheme.bodySmall?.copyWith(
          color: DidaColors.accent,
          fontSize: 13,
        ),
        prefixIconColor: DidaColors.textSecondary,
        suffixIconColor: DidaColors.textSecondary,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: DidaColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: DidaColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: DidaColors.accent, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: DidaColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: DidaColors.error, width: 1.4),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: DidaColors.border,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: DidaColors.surface2,
        contentTextStyle: textTheme.bodyMedium,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: DidaColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: DidaColors.textSecondary,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: DidaColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalBackgroundColor: DidaColors.surface,
        modalBarrierColor: DidaColors.scrim,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: DidaColors.accent,
        linearTrackColor: DidaColors.surface2,
        circularTrackColor: DidaColors.surface2,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? DidaColors.accent
              : DidaColors.textSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? DidaColors.accent.withValues(alpha: 0.22)
              : DidaColors.surface2,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? DidaColors.accent.withValues(alpha: 0.45)
              : DidaColors.border,
        ),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: DidaColors.textSecondary,
        textColor: DidaColors.textPrimary,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      ),
      splashColor: DidaColors.accent.withValues(alpha: 0.08),
      highlightColor: DidaColors.accent.withValues(alpha: 0.04),
    );
  }
}
