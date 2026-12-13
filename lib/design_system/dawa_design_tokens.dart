import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// A complete set of DawaMom colour values for one brightness.
class DawaPalette {
  const DawaPalette({
    required this.canvas,
    required this.surface,
    required this.primary,
    required this.primaryDark,
    required this.green,
    required this.greenDark,
    required this.orange,
    required this.teal,
    required this.ink,
    required this.muted,
    required this.line,
    required this.softBlue,
    required this.softGreen,
    required this.softPink,
    required this.softPurple,
    required this.softOrange,
    required this.softTeal,
    required this.warmSurface,
    required this.purple,
    required this.pink,
    required this.gold,
    required this.danger,
    required this.surfaceStrong,
    required this.textSecondary,
    required this.textOnPrimary,
    required this.borderStrong,
    required this.healthGreen,
    required this.warning,
    required this.warningSurface,
    required this.disabledSurface,
    required this.disabledText,
  });

  final Color canvas;
  final Color surface;
  final Color primary;
  final Color primaryDark;
  final Color green;
  final Color greenDark;
  final Color orange;
  final Color teal;
  final Color ink;
  final Color muted;
  final Color line;
  final Color softBlue;
  final Color softGreen;
  final Color softPink;
  final Color softPurple;
  final Color softOrange;
  final Color softTeal;
  final Color warmSurface;
  final Color purple;
  final Color pink;
  final Color gold;
  final Color danger;
  final Color surfaceStrong;
  final Color textSecondary;
  final Color textOnPrimary;
  final Color borderStrong;
  final Color healthGreen;
  final Color warning;
  final Color warningSurface;
  final Color disabledSurface;
  final Color disabledText;

  static const light = DawaPalette(
    canvas: Color(0xFFFFFAF4),
    surface: Color(0xFFFFFFFF),
    primary: Color(0xFF1539C7),
    primaryDark: Color(0xFF0C2A9B),
    green: Color(0xFF42BE53),
    greenDark: Color(0xFF247A38),
    orange: Color(0xFFF27A3F),
    teal: Color(0xFF168B88),
    ink: Color(0xFF13255B),
    muted: Color(0xFF5C668C), // 5.4:1 on canvas, readable outdoors
    line: Color(0xFFDFE4F0),
    softBlue: Color(0xFFF0F3FF),
    softGreen: Color(0xFFF0F9ED),
    softPink: Color(0xFFFFEEF3),
    softPurple: Color(0xFFF5EEFB),
    softOrange: Color(0xFFFFF1E8),
    softTeal: Color(0xFFEAF8F5),
    warmSurface: Color(0xFFFFFDF9),
    purple: Color(0xFF8751B8),
    pink: Color(0xFFE95D82),
    gold: Color(0xFFF6B81B),
    danger: Color(0xFFD64553),
    surfaceStrong: Color(0xFFF7F8FC),
    textSecondary: Color(0xFF485678),
    textOnPrimary: Color(0xFFFFFFFF),
    borderStrong: Color(0xFFB8C0D5),
    healthGreen: Color(0xFF237A37),
    warning: Color(0xFF8A5900),
    warningSurface: Color(0xFFFFF5DE),
    disabledSurface: Color(0xFFE8EBF2),
    disabledText: Color(0xFF5F6880),
  );

  static const dark = DawaPalette(
    canvas: Color(0xFF0F1320),
    surface: Color(0xFF181D2C),
    primary: Color(0xFF6A86FF),
    primaryDark: Color(0xFFC9D4FF),
    green: Color(0xFF4CC65C),
    greenDark: Color(0xFF8FE09A),
    orange: Color(0xFFFF9A66),
    teal: Color(0xFF3CC2BD),
    ink: Color(0xFFE8ECF8),
    muted: Color(0xFF9AA3C0),
    line: Color(0xFF2C3348),
    softBlue: Color(0xFF1C2440),
    softGreen: Color(0xFF172A1F),
    softPink: Color(0xFF33202A),
    softPurple: Color(0xFF2A2140),
    softOrange: Color(0xFF33241A),
    softTeal: Color(0xFF15302E),
    warmSurface: Color(0xFF1B2030),
    purple: Color(0xFFB48AE0),
    pink: Color(0xFFF28AA6),
    gold: Color(0xFFF8C84A),
    danger: Color(0xFFFF6B78),
    surfaceStrong: Color(0xFF20263A),
    textSecondary: Color(0xFFB8C0DA),
    textOnPrimary: Color(0xFFFFFFFF),
    borderStrong: Color(0xFF4A5470),
    healthGreen: Color(0xFF7FD68C),
    warning: Color(0xFFF2B84B),
    warningSurface: Color(0xFF33291A),
    disabledSurface: Color(0xFF2A3044),
    disabledText: Color(0xFF8790A8),
  );
}

/// Visual tokens derived from the supplied DawaMom 9:16 screen references.
///
/// Values follow the device's light/dark setting. [DawaColors.brightness] is
/// kept in sync with the platform by the app root, which rebuilds the widget
/// tree whenever the system appearance changes.
abstract final class DawaColors {
  static Brightness brightness = Brightness.light;
  static bool get isDark => brightness == Brightness.dark;
  static DawaPalette get palette =>
      isDark ? DawaPalette.dark : DawaPalette.light;

  /// Adapts a hard-coded pale background colour (e.g. a tinted card) so it
  /// becomes a muted, same-hue dark surface in dark mode.
  static Color bg(Color light) {
    if (!isDark) return light;
    final hsl = HSLColor.fromColor(light);
    return hsl
        .withSaturation((hsl.saturation * 0.45).clamp(0.0, 0.4))
        .withLightness(0.15)
        .toColor()
        .withValues(alpha: light.a);
  }

  /// Adapts a hard-coded dark foreground colour (text/icon) so it stays
  /// readable on dark surfaces.
  static Color fg(Color light) {
    if (!isDark) return light;
    final hsl = HSLColor.fromColor(light);
    if (hsl.lightness >= 0.7) return light;
    return hsl
        .withLightness(0.74)
        .withSaturation(hsl.saturation.clamp(0.0, 0.75))
        .toColor()
        .withValues(alpha: light.a);
  }

  static Color get canvas => palette.canvas;
  static Color get surface => palette.surface;
  static Color get primary => palette.primary;
  static Color get primaryDark => palette.primaryDark;
  static Color get green => palette.green;
  static Color get greenDark => palette.greenDark;
  static Color get orange => palette.orange;
  static Color get teal => palette.teal;
  static Color get ink => palette.ink;
  static Color get muted => palette.muted;
  static Color get line => palette.line;
  static Color get softBlue => palette.softBlue;
  static Color get softGreen => palette.softGreen;
  static Color get softPink => palette.softPink;
  static Color get softPurple => palette.softPurple;
  static Color get softOrange => palette.softOrange;
  static Color get softTeal => palette.softTeal;
  static Color get warmSurface => palette.warmSurface;
  static Color get purple => palette.purple;
  static Color get pink => palette.pink;
  static Color get gold => palette.gold;
  static Color get danger => palette.danger;
  static Color get backgroundPrimary => palette.canvas;
  static Color get backgroundSecondary => palette.softBlue;
  static Color get surfaceStrong => palette.surfaceStrong;
  static Color get textPrimary => palette.ink;
  static Color get textSecondary => palette.textSecondary;
  static Color get textMuted => palette.muted;
  static Color get textOnPrimary => palette.textOnPrimary;
  static Color get border => palette.line;
  static Color get borderStrong => palette.borderStrong;
  static Color get primaryBlue => palette.primary;
  static Color get primaryBluePressed => palette.primaryDark;
  static Color get healthGreen => palette.healthGreen;
  static Color get warning => palette.warning;
  static Color get successSurface => palette.softGreen;
  static Color get warningSurface => palette.warningSurface;
  static Color get dangerSurface => palette.softPink;
  static Color get disabledSurface => palette.disabledSurface;
  static Color get disabledText => palette.disabledText;
}

abstract final class DawaSpacing {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class DawaLayout {
  /// Height reserved for the five-destination mobile navigation surface.
  static const mobileNavigationHeight = 64.0;

  /// Space above mobile navigation reserved for the small Rudo launcher.
  ///
  /// The responsive shell owns this area. Individual pages must not reserve or
  /// repaint it, otherwise a second footer appears when content is scrolled.
  static const mobileNavigationWaveClearance = 42.0;

  /// Outer gap between the floating navigation surface and the safe area.
  static const mobileNavigationBottomMargin = 12.0;

  /// Breathing room between the final interactive element and navigation.
  static const bottomContentGap = 32.0;

  /// Maximum height for decorative artwork that sits behind page content.
  static const bottomWaveHeight = 56.0;

  /// Consistent bounds keep transparent character artwork from dominating
  /// compact cards or becoming visually lost on tablets.
  static const mobileIllustrationMaxHeight = 196.0;
  static const tabletIllustrationMaxHeight = 236.0;
}

abstract final class DawaRadii {
  static const small = 12.0;
  static const medium = 18.0;
  static const large = 26.0;
  static const feature = 30.0;
  static const pill = 999.0;
}

abstract final class DawaBreakpoints {
  static const mobile = 700.0;
  static const desktop = 1100.0;

  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < mobile;

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktop;

  static double pagePadding(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= desktop) return 32;
    if (width >= mobile) return 24;
    return 16;
  }
}

abstract final class DawaShadows {
  static const card = <BoxShadow>[
    BoxShadow(
      color: Color(0x0D0C2878),
      blurRadius: 12,
      offset: Offset(0, 4),
    ),
  ];

  static const floating = <BoxShadow>[
    BoxShadow(
      color: Color(0x180C2878),
      blurRadius: 24,
      offset: Offset(0, 10),
    ),
  ];
}

abstract final class DawaTheme {
  static ThemeData light() => _build(Brightness.light);

  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final previous = DawaColors.brightness;
    DawaColors.brightness = brightness;
    try {
      return _compose(brightness);
    } finally {
      DawaColors.brightness = previous;
    }
  }

  static ThemeData _compose(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: DawaColors.primary,
      brightness: brightness,
      primary: DawaColors.primary,
      secondary: DawaColors.green,
      surface: DawaColors.surface,
      error: DawaColors.danger,
    );
    final base = ThemeData(
      colorScheme: scheme,
      brightness: brightness,
      useMaterial3: false,
      scaffoldBackgroundColor: DawaColors.canvas,
      fontFamily: 'Poppins',
      focusColor: DawaColors.primary.withValues(alpha: 0.12),
      hoverColor: DawaColors.primary.withValues(alpha: 0.06),
      splashColor: DawaColors.primary.withValues(alpha: 0.08),
      // Calm fade-forward on Android and web, native slide on iOS. Pushed
      // pages use the theme; disableAnimations still shortens them.
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
      }),
    );

    return base.copyWith(
      textTheme: base.textTheme.apply(
        fontFamily: 'Poppins',
        bodyColor: DawaColors.ink,
        displayColor: DawaColors.ink,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: DawaColors.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        hintStyle: TextStyle(color: DawaColors.muted, fontSize: 14),
        prefixIconColor: DawaColors.primary,
        suffixIconColor: DawaColors.primary,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DawaRadii.medium),
          borderSide: BorderSide(color: DawaColors.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DawaRadii.medium),
          borderSide: BorderSide(color: DawaColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DawaRadii.medium),
          borderSide: BorderSide(color: DawaColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DawaRadii.medium),
          borderSide: BorderSide(color: DawaColors.danger, width: 2),
        ),
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: DawaColors.canvas,
        foregroundColor: DawaColors.ink,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: 'Poppins',
          color: DawaColors.ink,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      cardTheme: CardThemeData(
        color: DawaColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DawaRadii.medium),
          side: BorderSide(color: DawaColors.line),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: DawaColors.canvas,
        modalBackgroundColor: DawaColors.canvas,
        showDragHandle: false,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: DawaColors.warmSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(
          horizontal: DawaSpacing.md,
          vertical: DawaSpacing.xl,
        ),
        titleTextStyle: TextStyle(
          fontFamily: 'Poppins',
          color: DawaColors.primaryDark,
          fontSize: 20,
          height: 1.25,
          fontWeight: FontWeight.w600,
        ),
        contentTextStyle: TextStyle(
          fontFamily: 'Poppins',
          color: DawaColors.ink,
          fontSize: 14,
          height: 1.45,
          fontWeight: FontWeight.w400,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DawaRadii.large),
          side: BorderSide(color: DawaColors.line),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(
          DawaSpacing.lg,
          0,
          DawaSpacing.lg,
          DawaSpacing.lg,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: brightness == Brightness.dark
            ? const Color(0xFF2A3250)
            : DawaColors.ink,
        contentTextStyle: const TextStyle(
          fontFamily: 'Poppins',
          color: Colors.white,
          fontSize: 13,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DawaRadii.medium),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          backgroundColor: DawaColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: DawaColors.disabledSurface,
          disabledForegroundColor: DawaColors.disabledText,
          textStyle: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DawaRadii.medium),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 50),
          foregroundColor: DawaColors.primary,
          disabledForegroundColor: DawaColors.disabledText,
          side: BorderSide(color: DawaColors.primary),
          textStyle: const TextStyle(
            fontFamily: 'Poppins',
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DawaRadii.medium),
          ),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: DawaColors.surface,
        selectedColor: DawaColors.primary,
        side: BorderSide(color: DawaColors.line),
        labelStyle: TextStyle(
          fontFamily: 'Poppins',
          color: DawaColors.ink,
          fontSize: 12,
        ),
        secondaryLabelStyle: const TextStyle(
          fontFamily: 'Poppins',
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DawaRadii.pill),
        ),
      ),
    );
  }
}

extension DawaTextStyles on BuildContext {
  TextStyle get dawaDisplay => TextStyle(
        fontFamily: 'Poppins',
        color: DawaColors.primaryDark,
        fontSize: 30,
        height: 1.15,
        fontWeight: FontWeight.w600,
      );

  TextStyle get dawaTitle => TextStyle(
        fontFamily: 'Poppins',
        color: DawaColors.primaryDark,
        fontSize: 20,
        height: 1.25,
        fontWeight: FontWeight.w600,
      );

  TextStyle get dawaSectionTitle => TextStyle(
        fontFamily: 'Poppins',
        color: DawaColors.primaryDark,
        fontSize: 15,
        height: 1.3,
        fontWeight: FontWeight.w600,
      );

  TextStyle get dawaBody => TextStyle(
        fontFamily: 'Poppins',
        color: DawaColors.ink,
        fontSize: 14,
        height: 1.45,
        fontWeight: FontWeight.w400,
      );

  TextStyle get dawaCaption => TextStyle(
        fontFamily: 'Poppins',
        color: DawaColors.muted,
        fontSize: 12,
        height: 1.35,
        fontWeight: FontWeight.w400,
      );
}

/// [normal] unless the phone asks for reduced motion, then no animation.
/// Use for every UI transition so "Remove animations" is always honoured.
Duration dawaMotion(BuildContext context, Duration normal) =>
    MediaQuery.maybeDisableAnimationsOf(context) == true ? Duration.zero : normal;
