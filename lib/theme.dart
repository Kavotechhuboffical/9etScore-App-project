import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// One full set of colours (light or dark).
class _Palette {
  const _Palette({
    required this.bg,
    required this.surface,
    required this.nav,
    required this.ink,
    required this.muted,
    required this.primary,
    required this.onPrimary,
    required this.primarySoft,
    required this.primaryTint,
    required this.primaryDeep,
    required this.primaryDisabled,
    required this.border,
    required this.gold,
    required this.thumb,
    required this.adBg,
    required this.adBorder,
    required this.switchOff,
    required this.danger,
  });

  final Color bg;
  final Color surface;
  final Color nav;
  final Color ink;
  final Color muted;
  final Color primary;
  final Color onPrimary;
  final Color primarySoft;
  final Color primaryTint;
  final Color primaryDeep;
  final Color primaryDisabled;
  final Color border;
  final Color gold;
  final Color thumb;
  final Color adBg;
  final Color adBorder;
  final Color switchOff;
  final Color danger;
}

/// Kavo Tech Hub brand colours (teal / navy / gold), same as Grabit.
const _light = _Palette(
  bg: Color(0xFFF7F6FF),
  surface: Color(0xFFFFFFFF),
  nav: Color(0xFFFFFFFF),
  ink: Color(0xFF152238),
  muted: Color(0xFF6E7684),
  primary: Color(0xFF0E8F86),
  onPrimary: Color(0xFFFFFFFF),
  primarySoft: Color(0xFFE7F4F3),
  primaryTint: Color(0xFFD5ECE9),
  primaryDeep: Color(0xFF0A6B64),
  primaryDisabled: Color(0xFF9FD2CF),
  border: Color(0xFFE3E7EE),
  gold: Color(0xFFC89A3A),
  thumb: Color(0xFF152238),
  adBg: Color(0xFFECF1F4),
  adBorder: Color(0xFFD3DCE3),
  switchOff: Color(0xFFCBD5DC),
  danger: Color(0xFFDC2626),
);

const _dark = _Palette(
  bg: Color(0xFF071427),
  surface: Color(0xFF0B2440),
  nav: Color(0xFF071A33),
  ink: Color(0xFFEAF2FF),
  muted: Color(0xFFA7B4C6),
  primary: Color(0xFF1AABA0),
  onPrimary: Color(0xFF04202A),
  primarySoft: Color(0xFF0D3A4F),
  primaryTint: Color(0xFF0F4759),
  primaryDeep: Color(0xFF7FE3DA),
  primaryDisabled: Color(0xFF0F5057),
  border: Color(0xFF1D3552),
  gold: Color(0xFFC89A3A),
  thumb: Color(0xFF0A1F37),
  adBg: Color(0xFF0A1F37),
  adBorder: Color(0xFF1D3552),
  switchOff: Color(0xFF2A4260),
  danger: Color(0xFFFF6B6B),
);

/// App colours. The values follow the current theme: [buildTheme] switches
/// them, and main.dart rebuilds the tree when the theme changes.
class C {
  C._();

  static bool dark = false;
  static bool black = false;
  static bool get _oled => dark && black;
  static _Palette get _p => dark ? _dark : _light;

  static Color get bg => _oled ? const Color(0xFF000000) : _p.bg;
  static Color get surface => _oled ? const Color(0xFF101215) : _p.surface;
  static Color get nav => _oled ? const Color(0xFF000000) : _p.nav;
  static Color get ink => _p.ink;
  static Color get muted => _p.muted;
  static Color get primary => _p.primary;
  static Color get onPrimary => _p.onPrimary;
  static Color get primarySoft => _oled ? const Color(0xFF0C2422) : _p.primarySoft;
  static Color get primaryTint => _p.primaryTint;
  static Color get primaryDeep => _p.primaryDeep;
  static Color get primaryDisabled => _p.primaryDisabled;
  static Color get border => _oled ? const Color(0xFF24272C) : _p.border;

  /// Brand gold (favorite stars, highlights badge).
  static Color get gold => _p.gold;
  static Color get thumb => _oled ? const Color(0xFF000000) : _p.thumb;
  static Color get adBg => _oled ? const Color(0xFF0B0C0E) : _p.adBg;
  static Color get adBorder => _p.adBorder;
  static Color get switchOff => _p.switchOff;

  /// Live indicator and errors.
  static Color get danger => _p.danger;
}

/// Status bar and navigation bar styling. It is fixed (it does not depend on
/// scrolling), so the status bar never changes colour while you scroll.
SystemUiOverlayStyle overlayStyle({required bool dark}) {
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    // Transparent so the tab bar colour runs under the gesture area.
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
    systemNavigationBarIconBrightness:
        dark ? Brightness.light : Brightness.dark,
    systemNavigationBarDividerColor: Colors.transparent,
  );
}

ThemeData buildTheme({required bool dark}) {
  C.dark = dark;
  final brightness = dark ? Brightness.dark : Brightness.light;

  final scheme = ColorScheme.fromSeed(
    seedColor: C.primary,
    brightness: brightness,
  ).copyWith(
    primary: C.primary,
    onPrimary: C.onPrimary,
    primaryContainer: C.primaryTint,
    onPrimaryContainer: C.primaryDeep,
    secondary: C.primary,
    onSecondary: C.onPrimary,
    surface: C.surface,
    onSurface: C.ink,
    onSurfaceVariant: C.muted,
    outline: C.border,
    outlineVariant: C.border,
    error: C.danger,
    surfaceTint: Colors.transparent,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'Inter',
    colorScheme: scheme,
    scaffoldBackgroundColor: C.bg,
    canvasColor: C.bg,
    dividerColor: C.border,
  );

  return base.copyWith(
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
    }),
    textTheme: base.textTheme.apply(bodyColor: C.ink, displayColor: C.ink),
    appBarTheme: AppBarTheme(
      backgroundColor: C.bg,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      systemOverlayStyle: overlayStyle(dark: dark),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: C.nav,
      surfaceTintColor: Colors.transparent,
      indicatorColor: C.primarySoft,
      elevation: 0,
      height: 64,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final on = states.contains(WidgetState.selected);
        return TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: on ? FontWeight.w700 : FontWeight.w500,
          color: on ? C.primary : C.muted,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final on = states.contains(WidgetState.selected);
        return IconThemeData(color: on ? C.primary : C.muted, size: 24);
      }),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? C.onPrimary : Colors.white,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? C.primary : C.switchOff,
      ),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: C.primary,
      selectionHandleColor: C.primary,
      selectionColor: C.primary.withValues(alpha: 0.25),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? C.primaryTint : C.ink,
      contentTextStyle: TextStyle(
        fontFamily: 'Inter',
        color: dark ? C.ink : Colors.white,
        fontSize: 14,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: C.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: C.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: C.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: C.border),
      ),
      textStyle: TextStyle(
        fontFamily: 'Inter',
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: C.ink,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: C.primary,
      linearTrackColor: C.primaryTint,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: C.primary),
    ),
  );
}
