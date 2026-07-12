import 'package:flutter/material.dart';

/// Color tokens mirroring zcode web `theme-zai-dark` / `theme-zai-light`.
///
/// Access via [ZaiColors.of]. Registered on [ThemeData.extensions].
@immutable
class ZaiColors extends ThemeExtension<ZaiColors> {
  const ZaiColors({
    required this.background,
    required this.backgroundWinAlt,
    required this.header,
    required this.panel,
    required this.card,
    required this.menu,
    required this.menuHover,
    required this.input,
    required this.border,
    required this.borderHover,
    required this.surface,
    required this.hover,
    required this.surfaceHover,
    required this.foreground,
    required this.foregroundSubtle,
    required this.foregroundSubtlest,
    required this.primary,
    required this.primaryForeground,
    required this.success,
    required this.successForeground,
    required this.successBorder,
    required this.destructive,
    required this.destructiveForeground,
    required this.destructiveBorder,
    required this.warning,
    required this.warningForeground,
    required this.running,
    required this.runningForeground,
    required this.runningBorder,
  });

  final Color background;
  final Color backgroundWinAlt;
  final Color header;
  final Color panel;
  final Color card;
  final Color menu;
  final Color menuHover;
  final Color input;
  final Color border;
  final Color borderHover;
  final Color surface;
  final Color hover;
  final Color surfaceHover;
  final Color foreground;
  final Color foregroundSubtle;
  final Color foregroundSubtlest;
  final Color primary;
  final Color primaryForeground;
  final Color success;
  final Color successForeground;
  final Color successBorder;
  final Color destructive;
  final Color destructiveForeground;
  final Color destructiveBorder;
  final Color warning;
  final Color warningForeground;
  final Color running;
  final Color runningForeground;
  final Color runningBorder;

  static ZaiColors of(BuildContext context) {
    final ext = Theme.of(context).extension<ZaiColors>();
    assert(ext != null, 'ZaiColors is not registered on ThemeData');
    return ext!;
  }

  /// `.theme-zai-dark`
  static const dark = ZaiColors(
    background: Color(0xFF161616),
    backgroundWinAlt: Color(0xFF2B2B2B),
    header: Color(0xFF202020),
    panel: Color(0xFF202020),
    card: Color(0xFF2B2B2B),
    menu: Color(0xFF2B2B2B),
    menuHover: Color(0xFF363636),
    input: Color(0xFF2B2B2B),
    border: Color(0x1AFFFFFF),
    borderHover: Color(0x26FFFFFF),
    surface: Color(0x0DFFFFFF),
    hover: Color(0x0DFFFFFF),
    surfaceHover: Color(0x1AFFFFFF),
    foreground: Color(0xFFD4D4D4),
    foregroundSubtle: Color(0x99D4D4D4),
    foregroundSubtlest: Color(0x4DD4D4D4),
    primary: Color(0xFFFFFFFF),
    primaryForeground: Color(0xFF000000),
    success: Color(0xFF46BF72),
    successForeground: Color(0xFFFFFFFF),
    successBorder: Color(0x6646BF72),
    destructive: Color(0xFFFF5C5C),
    destructiveForeground: Color(0xFFFFFFFF),
    destructiveBorder: Color(0x66FF5C5C),
    warning: Color(0xFFFF8A30),
    warningForeground: Color(0xFFFFFFFF),
    running: Color(0xFF4099FF),
    runningForeground: Color(0xFFFFFFFF),
    runningBorder: Color(0x664099FF),
  );

  /// `.theme-zai-light`
  static const light = ZaiColors(
    background: Color(0xFFF8F8F8),
    backgroundWinAlt: Color(0xFFECECEE),
    header: Color(0xFFFFFFFF),
    panel: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    menu: Color(0xFFFFFFFF),
    menuHover: Color(0xFFF0F0F0),
    input: Color(0xFFFFFFFF),
    border: Color(0x1A0D0D0D),
    borderHover: Color(0x260D0D0D),
    surface: Color(0x080D0D0D),
    hover: Color(0x0D0D0D0D),
    surfaceHover: Color(0x0D0D0D0D),
    // neutral-800 ≈ #262626
    foreground: Color(0xFF262626),
    foregroundSubtle: Color(0x99262626),
    foregroundSubtlest: Color(0x66262626),
    primary: Color(0xFF000000),
    primaryForeground: Color(0xFFFFFFFF),
    success: Color(0xFF1E8A3E),
    successForeground: Color(0xFFFFFFFF),
    successBorder: Color(0x661E8A3E),
    destructive: Color(0xFFE03131),
    destructiveForeground: Color(0xFFFFFFFF),
    destructiveBorder: Color(0x66E03131),
    warning: Color(0xFFFF8A30),
    warningForeground: Color(0xFFFFFFFF),
    running: Color(0xFF1A70B8),
    runningForeground: Color(0xFFFFFFFF),
    runningBorder: Color(0x661A70B8),
  );

  static ThemeData darkTheme() => _build(dark, Brightness.dark);

  static ThemeData lightTheme() => _build(light, Brightness.light);

  static ThemeData _build(ZaiColors c, Brightness brightness) {
    final scheme = brightness == Brightness.dark
        ? ColorScheme.dark(
            surface: c.background,
            onSurface: c.foreground,
            primary: c.primary,
            onPrimary: c.primaryForeground,
            secondary: c.menuHover,
            onSecondary: c.foreground,
            outline: c.foregroundSubtle,
            outlineVariant: c.border,
            error: c.destructive,
            onError: c.destructiveForeground,
            surfaceContainerHighest: c.header,
            surfaceContainerHigh: c.panel,
            surfaceContainer: c.card,
          )
        : ColorScheme.light(
            surface: c.background,
            onSurface: c.foreground,
            primary: c.primary,
            onPrimary: c.primaryForeground,
            secondary: c.menuHover,
            onSecondary: c.foreground,
            outline: c.foregroundSubtle,
            outlineVariant: c.border,
            error: c.destructive,
            onError: c.destructiveForeground,
            surfaceContainerHighest: c.header,
            surfaceContainerHigh: c.panel,
            surfaceContainer: c.card,
          );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      extensions: [c],
      scaffoldBackgroundColor: c.background,
      canvasColor: c.background,
      cardColor: c.card,
      dividerColor: c.border,
      appBarTheme: AppBarTheme(
        backgroundColor: c.header,
        foregroundColor: c.foreground,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: c.card,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(8)),
          side: BorderSide(color: c.border),
        ),
      ),
      iconTheme: IconThemeData(color: c.foregroundSubtle, size: 16),
      textTheme: TextTheme(
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: c.foreground,
          height: 1.3,
        ),
        titleSmall: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: c.foreground,
          height: 1.35,
        ),
        bodyMedium: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          color: c.foreground,
          height: 1.45,
        ),
        bodySmall: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w400,
          color: c.foregroundSubtle,
          height: 1.45,
        ),
        labelSmall: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w400,
          color: c.foregroundSubtle,
          height: 1.0,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: c.menu,
        textStyle: TextStyle(fontSize: 13, color: c.foreground),
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          side: BorderSide(color: c.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          side: BorderSide(color: c.border),
        ),
        titleTextStyle: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: c.foreground,
        ),
        contentTextStyle: TextStyle(
          fontSize: 13,
          color: c.foregroundSubtle,
          height: 1.45,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.primary,
        foregroundColor: c.primaryForeground,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.menu,
        contentTextStyle: TextStyle(fontSize: 13, color: c.foreground),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(8)),
          side: BorderSide(color: c.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.primary,
          foregroundColor: c.primaryForeground,
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.foreground,
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.input,
        hintStyle: TextStyle(color: c.foregroundSubtlest, fontSize: 13),
        labelStyle: TextStyle(color: c.foregroundSubtle, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: c.borderHover),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
      dividerTheme: DividerThemeData(
        color: c.border,
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: c.foregroundSubtle,
        textColor: c.foreground,
        titleTextStyle: TextStyle(fontSize: 13, color: c.foreground),
      ),
    );
  }

  @override
  ZaiColors copyWith({
    Color? background,
    Color? backgroundWinAlt,
    Color? header,
    Color? panel,
    Color? card,
    Color? menu,
    Color? menuHover,
    Color? input,
    Color? border,
    Color? borderHover,
    Color? surface,
    Color? hover,
    Color? surfaceHover,
    Color? foreground,
    Color? foregroundSubtle,
    Color? foregroundSubtlest,
    Color? primary,
    Color? primaryForeground,
    Color? success,
    Color? successForeground,
    Color? successBorder,
    Color? destructive,
    Color? destructiveForeground,
    Color? destructiveBorder,
    Color? warning,
    Color? warningForeground,
    Color? running,
    Color? runningForeground,
    Color? runningBorder,
  }) {
    return ZaiColors(
      background: background ?? this.background,
      backgroundWinAlt: backgroundWinAlt ?? this.backgroundWinAlt,
      header: header ?? this.header,
      panel: panel ?? this.panel,
      card: card ?? this.card,
      menu: menu ?? this.menu,
      menuHover: menuHover ?? this.menuHover,
      input: input ?? this.input,
      border: border ?? this.border,
      borderHover: borderHover ?? this.borderHover,
      surface: surface ?? this.surface,
      hover: hover ?? this.hover,
      surfaceHover: surfaceHover ?? this.surfaceHover,
      foreground: foreground ?? this.foreground,
      foregroundSubtle: foregroundSubtle ?? this.foregroundSubtle,
      foregroundSubtlest: foregroundSubtlest ?? this.foregroundSubtlest,
      primary: primary ?? this.primary,
      primaryForeground: primaryForeground ?? this.primaryForeground,
      success: success ?? this.success,
      successForeground: successForeground ?? this.successForeground,
      successBorder: successBorder ?? this.successBorder,
      destructive: destructive ?? this.destructive,
      destructiveForeground:
          destructiveForeground ?? this.destructiveForeground,
      destructiveBorder: destructiveBorder ?? this.destructiveBorder,
      warning: warning ?? this.warning,
      warningForeground: warningForeground ?? this.warningForeground,
      running: running ?? this.running,
      runningForeground: runningForeground ?? this.runningForeground,
      runningBorder: runningBorder ?? this.runningBorder,
    );
  }

  @override
  ZaiColors lerp(ThemeExtension<ZaiColors>? other, double t) {
    if (other is! ZaiColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return ZaiColors(
      background: l(background, other.background),
      backgroundWinAlt: l(backgroundWinAlt, other.backgroundWinAlt),
      header: l(header, other.header),
      panel: l(panel, other.panel),
      card: l(card, other.card),
      menu: l(menu, other.menu),
      menuHover: l(menuHover, other.menuHover),
      input: l(input, other.input),
      border: l(border, other.border),
      borderHover: l(borderHover, other.borderHover),
      surface: l(surface, other.surface),
      hover: l(hover, other.hover),
      surfaceHover: l(surfaceHover, other.surfaceHover),
      foreground: l(foreground, other.foreground),
      foregroundSubtle: l(foregroundSubtle, other.foregroundSubtle),
      foregroundSubtlest: l(foregroundSubtlest, other.foregroundSubtlest),
      primary: l(primary, other.primary),
      primaryForeground: l(primaryForeground, other.primaryForeground),
      success: l(success, other.success),
      successForeground: l(successForeground, other.successForeground),
      successBorder: l(successBorder, other.successBorder),
      destructive: l(destructive, other.destructive),
      destructiveForeground:
          l(destructiveForeground, other.destructiveForeground),
      destructiveBorder: l(destructiveBorder, other.destructiveBorder),
      warning: l(warning, other.warning),
      warningForeground: l(warningForeground, other.warningForeground),
      running: l(running, other.running),
      runningForeground: l(runningForeground, other.runningForeground),
      runningBorder: l(runningBorder, other.runningBorder),
    );
  }
}
