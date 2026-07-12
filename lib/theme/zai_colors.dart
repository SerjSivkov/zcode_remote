import 'package:flutter/material.dart';

/// Color tokens mirroring zcode web `theme-zai-dark`.
///
/// Source: `/remote/v3` CSS (`.theme-zai-dark`).
class ZaiColors {
  const ZaiColors._();

  static const background = Color(0xFF161616);
  static const backgroundWinAlt = Color(0xFF2B2B2B);
  static const header = Color(0xFF202020);
  static const panel = Color(0xFF202020);
  static const card = Color(0xFF2B2B2B);
  static const menu = Color(0xFF2B2B2B);
  static const menuHover = Color(0xFF363636);
  static const input = Color(0xFF2B2B2B);

  /// `#ffffff1a` — 10% white
  static const border = Color(0x1AFFFFFF);

  /// `#ffffff26`
  static const borderHover = Color(0x26FFFFFF);

  /// `#ffffff0d` — 5% white
  static const surface = Color(0x0DFFFFFF);
  static const hover = Color(0x0DFFFFFF);
  static const surfaceHover = Color(0x1AFFFFFF);

  /// `oklch(87% 0 0)` ≈ `#DEDEDE` / Tailwind neutral-300 `#D4D4D4`
  static const foreground = Color(0xFFD4D4D4);

  /// `#d4d4d499` — 60% of neutral-300
  static const foregroundSubtle = Color(0x99D4D4D4);

  /// 30% of neutral-300
  static const foregroundSubtlest = Color(0x4DD4D4D4);

  static const primary = Color(0xFFFFFFFF);
  static const primaryForeground = Color(0xFF000000);

  static const success = Color(0xFF46BF72);
  /// Badge label/icon on solid success — light for contrast (web screenshot).
  static const successForeground = Color(0xFFFFFFFF);
  /// `border-success/40`
  static const successBorder = Color(0x6646BF72);

  static const destructive = Color(0xFFFF5C5C);
  static const destructiveForeground = Color(0xFFFFFFFF);
  /// `border-destructive/40`
  static const destructiveBorder = Color(0x66FF5C5C);

  static const warning = Color(0xFFFF8A30);
  static const warningForeground = Color(0xFFFFFFFF);

  static const running = Color(0xFF4099FF);
  static const runningForeground = Color(0xFFFFFFFF);
  static const runningBorder = Color(0x664099FF);

  static ThemeData darkTheme() {
    final scheme = const ColorScheme.dark(
      surface: background,
      onSurface: foreground,
      primary: primary,
      onPrimary: primaryForeground,
      secondary: Color(0xFF363636),
      onSecondary: foreground,
      outline: foregroundSubtle,
      outlineVariant: border,
      error: Color(0xFFFF5C5C),
      onError: Color(0xFF000000),
      surfaceContainerHighest: header,
      surfaceContainerHigh: panel,
      surfaceContainer: card,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      cardColor: card,
      dividerColor: border,
      appBarTheme: const AppBarTheme(
        backgroundColor: header,
        foregroundColor: foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: const CardThemeData(
        color: card,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
          side: BorderSide(color: border),
        ),
      ),
      iconTheme: const IconThemeData(color: foregroundSubtle, size: 16),
      textTheme: const TextTheme(
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: foreground,
          height: 1.3,
        ),
        titleSmall: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: foreground,
          height: 1.35,
        ),
        bodyMedium: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          color: foreground,
          height: 1.45,
        ),
        bodySmall: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          color: foregroundSubtle,
          height: 1.45,
        ),
        labelSmall: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w400,
          color: foregroundSubtle,
          height: 1.0,
        ),
      ),
      popupMenuTheme: const PopupMenuThemeData(
        color: menu,
        textStyle: TextStyle(fontSize: 13, color: foreground),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          side: BorderSide(color: border),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          side: BorderSide(color: border),
        ),
        titleTextStyle: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: foreground,
        ),
        contentTextStyle: TextStyle(
          fontSize: 13,
          color: foregroundSubtle,
          height: 1.45,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: primaryForeground,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: menu,
        contentTextStyle: TextStyle(fontSize: 13, color: foreground),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
          side: BorderSide(color: border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: primaryForeground,
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: foreground,
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: input,
        hintStyle: const TextStyle(color: foregroundSubtlest, fontSize: 13),
        labelStyle: const TextStyle(color: foregroundSubtle, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: borderHover),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
      dividerTheme: const DividerThemeData(
        color: border,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: foregroundSubtle,
        textColor: foreground,
        titleTextStyle: TextStyle(fontSize: 13, color: foreground),
      ),
    );
  }
}
