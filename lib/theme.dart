import 'package:material_ui/material_ui.dart';

const brandColor = Color(0xFF0F8F6E);

extension AppColors on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get incomeColor =>
      isDark ? const Color(0xFF4FD6A6) : const Color(0xFF0E8A61);
  Color get expenseColor =>
      isDark ? const Color(0xFFFF9478) : const Color(0xFFCC4B2C);
  Color get warningColor =>
      isDark ? const Color(0xFFF5C264) : const Color(0xFFA86A00);
  Color get muted => colors.onSurfaceVariant;
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final background = dark ? const Color(0xFF0C1210) : const Color(0xFFF3F6F5);
  final card = dark ? const Color(0xFF161F1C) : Colors.white;

  final scheme =
      ColorScheme.fromSeed(
        seedColor: brandColor,
        brightness: brightness,
      ).copyWith(
        primary: dark ? const Color(0xFF52D3AC) : brandColor,
        onPrimary: dark ? const Color(0xFF00382A) : Colors.white,
        surface: background,
        surfaceContainerLowest: card,
        surfaceContainerLow: card,
        surfaceContainer: card,
        surfaceContainerHigh: dark ? const Color(0xFF1D2925) : Colors.white,
        surfaceContainerHighest: dark
            ? const Color(0xFF24312D)
            : const Color(0xFFE7EDEB),
      );

  OutlineInputBorder border([Color? color]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: color == null
        ? BorderSide.none
        : BorderSide(color: color, width: 1.6),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    fontFamily: 'Jakarta',
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Jakarta',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: scheme.onSurface,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      border: border(),
      enabledBorder: border(
        dark ? const Color(0xFF2A3834) : const Color(0xFFDDE5E2),
      ),
      focusedBorder: border(scheme.primary),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(
          fontFamily: 'Jakarta',
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      side: BorderSide(
        color: dark ? const Color(0xFF2A3834) : const Color(0xFFDDE5E2),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: card,
      indicatorColor: scheme.primary.withValues(alpha: 0.16),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: background,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
