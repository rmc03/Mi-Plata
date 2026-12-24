import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'util/app_icons.dart';

/// Azul de acento del tema "Grafito".
const brandColor = Color(0xFF7FB0EA);

extension AppColors on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get incomeColor =>
      isDark ? const Color(0xFF72C59B) : const Color(0xFF146C43);
  Color get expenseColor =>
      isDark ? const Color(0xFFEE938A) : const Color(0xFFA8322A);
  Color get warningColor =>
      isDark ? const Color(0xFFE0B45C) : const Color(0xFF8A5A00);
  Color get muted => colors.onSurfaceVariant;

  /// Color de los bordes y separadores.
  Color get line => colors.outlineVariant;
}

/// Colores de las barras del teléfono que se leen sobre el fondo del tema.
SystemUiOverlayStyle systemBars(ThemeData theme) {
  final dark = theme.brightness == Brightness.dark;
  final icons = dark ? Brightness.light : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: theme.brightness,
    statusBarIconBrightness: icons,
    systemNavigationBarColor: theme.colorScheme.surface,
    systemNavigationBarIconBrightness: icons,
  );
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  Color pick(int darkValue, int lightValue) =>
      Color(dark ? darkValue : lightValue);

  final background = pick(0xFF101317, 0xFFF4F6F8);
  final card = pick(0xFF171B20, 0xFFFFFFFF);
  final line = pick(0xFF2A3038, 0xFFDDE2E9);
  final ink = pick(0xFFE8EBEF, 0xFF121820);
  final muted = pick(0xFF9AA4B2, 0xFF556070);
  final accent = pick(0xFF7FB0EA, 0xFF1D5A96);
  final onAccent = pick(0xFF0B1622, 0xFFFFFFFF);

  final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: brightness)
      .copyWith(
        primary: accent,
        onPrimary: onAccent,
        secondaryContainer: pick(0xFF25303D, 0xFFE1EBF6),
        onSecondaryContainer: ink,
        surface: background,
        onSurface: ink,
        onSurfaceVariant: muted,
        outline: pick(0xFF4A535F, 0xFF9AA4B2),
        outlineVariant: line,
        surfaceContainerLowest: card,
        surfaceContainerLow: card,
        surfaceContainer: card,
        surfaceContainerHigh: card,
        surfaceContainerHighest: pick(0xFF222830, 0xFFE9EDF2),
        surfaceTint: Colors.transparent,
      );

  final radius = BorderRadius.circular(10);
  final shape = RoundedRectangleBorder(borderRadius: radius);
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: color, width: width),
      );
  const button = TextStyle(
    fontFamily: 'Figtree',
    fontSize: 15,
    fontWeight: FontWeight.w700,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    fontFamily: 'Figtree',
    dividerTheme: DividerThemeData(color: line, space: 1, thickness: 1),
    tooltipTheme: TooltipThemeData(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(color: ink, borderRadius: radius),
      textStyle: TextStyle(
        fontFamily: 'Figtree',
        fontSize: 13,
        color: background,
      ),
    ),
    iconTheme: IconThemeData(color: ink, size: 22),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => const Icon(AppIcons.chevronLeft),
      closeButtonIconBuilder: (_) => const Icon(AppIcons.x),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      shape: Border(bottom: BorderSide(color: line)),
      titleTextStyle: TextStyle(
        fontFamily: 'Figtree',
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      border: border(line),
      enabledBorder: border(line),
      focusedBorder: border(accent, 1.5),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 50),
        shape: shape,
        textStyle: button,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: accent,
      foregroundColor: onAccent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: WidgetStatePropertyAll(shape),
        side: WidgetStatePropertyAll(BorderSide(color: line)),
      ),
    ),
    // La marca al tocar una fila sigue las esquinas de las tarjetas.
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      side: BorderSide(color: line),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: line),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
