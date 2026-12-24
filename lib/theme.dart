import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'util/app_icons.dart';
import 'widgets/motion.dart';
import 'widgets/ledger.dart';

/// Los tonos de un tema en claro o en oscuro.
class Tones {
  const Tones({
    required this.background,
    required this.card,
    required this.line,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.tint,
    required this.outline,
    required this.well,
  });

  final Color background, card, line, ink, muted, accent, onAccent;

  /// Fondo de lo seleccionado, contorno fuerte y hueco.
  final Color tint, outline, well;
}

/// Un color para toda la app, con su versión clara y oscura.
class AppPalette {
  const AppPalette(
    this.id,
    this.name, {
    required this.icon,
    required this.iconAccent,
    required this.dark,
    required this.light,
  });

  final String id;
  final String name;
  final Tones dark;
  final Tones light;

  /// El fondo y el detalle del icono: los mismos del lanzador de Android.
  final Color icon, iconAccent;

  Tones of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

/// Los temas que se pueden elegir. El primero es el de partida.
const palettes = [
  // Verde de billete, sobre papel moneda.
  AppPalette(
    'billete',
    'Billete',
    icon: Color(0xFF175C3B),
    iconAccent: Color(0xFFA6DDB1),
    dark: Tones(
      background: Color(0xFF0D130F),
      card: Color(0xFF141D17),
      line: Color(0xFF26342B),
      ink: Color(0xFFE8EFE7),
      muted: Color(0xFF9BACA0),
      accent: Color(0xFF8FCB9B),
      onAccent: Color(0xFF07210F),
      tint: Color(0xFF213729),
      outline: Color(0xFF4C6153),
      well: Color(0xFF1E2A22),
    ),
    light: Tones(
      background: Color(0xFFEFF3EA),
      card: Color(0xFFFCFDF9),
      line: Color(0xFFD6DECF),
      ink: Color(0xFF14211A),
      muted: Color(0xFF4F6055),
      accent: Color(0xFF1D6B43),
      onAccent: Color(0xFFFFFFFF),
      tint: Color(0xFFDAEBDC),
      outline: Color(0xFF93A598),
      well: Color(0xFFE4EBDE),
    ),
  ),
  AppPalette(
    'azul',
    'Azul',
    icon: Color(0xFF1D4E80),
    iconAccent: Color(0xFFA9CCF5),
    dark: Tones(
      background: Color(0xFF101317),
      card: Color(0xFF171B20),
      line: Color(0xFF2A3038),
      ink: Color(0xFFE8EBEF),
      muted: Color(0xFF9AA4B2),
      accent: Color(0xFF7FB0EA),
      onAccent: Color(0xFF0B1622),
      tint: Color(0xFF25303D),
      outline: Color(0xFF4A535F),
      well: Color(0xFF222830),
    ),
    light: Tones(
      background: Color(0xFFF4F6F8),
      card: Color(0xFFFFFFFF),
      line: Color(0xFFDDE2E9),
      ink: Color(0xFF121820),
      muted: Color(0xFF556070),
      accent: Color(0xFF1D5A96),
      onAccent: Color(0xFFFFFFFF),
      tint: Color(0xFFE1EBF6),
      outline: Color(0xFF9AA4B2),
      well: Color(0xFFE9EDF2),
    ),
  ),
  AppPalette(
    'morado',
    'Morado',
    icon: Color(0xFF48327F),
    iconAccent: Color(0xFFCDBBF2),
    dark: Tones(
      background: Color(0xFF121016),
      card: Color(0xFF1A1721),
      line: Color(0xFF302B3B),
      ink: Color(0xFFEDEAF2),
      muted: Color(0xFFA69FB4),
      accent: Color(0xFFBBA5EC),
      onAccent: Color(0xFF1B1030),
      tint: Color(0xFF302843),
      outline: Color(0xFF584F6B),
      well: Color(0xFF26222F),
    ),
    light: Tones(
      background: Color(0xFFF5F3F9),
      card: Color(0xFFFFFFFF),
      line: Color(0xFFE1DCEB),
      ink: Color(0xFF1A1523),
      muted: Color(0xFF5D556C),
      accent: Color(0xFF5B3F9E),
      onAccent: Color(0xFFFFFFFF),
      tint: Color(0xFFEAE3F8),
      outline: Color(0xFFA29AB3),
      well: Color(0xFFEDE9F4),
    ),
  ),
  AppPalette(
    'grafito',
    'Grafito',
    icon: Color(0xFF2A2E33),
    iconAccent: Color(0xFFC9CFD6),
    dark: Tones(
      background: Color(0xFF111213),
      card: Color(0xFF191B1D),
      line: Color(0xFF2D3033),
      ink: Color(0xFFECEDEE),
      muted: Color(0xFFA2A6AB),
      accent: Color(0xFFD3D7DC),
      onAccent: Color(0xFF15181B),
      tint: Color(0xFF2C3035),
      outline: Color(0xFF53585E),
      well: Color(0xFF24272A),
    ),
    light: Tones(
      background: Color(0xFFF4F4F3),
      card: Color(0xFFFFFFFF),
      line: Color(0xFFDFDFDD),
      ink: Color(0xFF151617),
      muted: Color(0xFF5A5D60),
      accent: Color(0xFF2E3338),
      onAccent: Color(0xFFFFFFFF),
      tint: Color(0xFFE6E7E8),
      outline: Color(0xFF9DA0A3),
      well: Color(0xFFEAEAE8),
    ),
  ),
  // Los colores "Tradición" del tablón de MiPyUtil: pared curtida y óxido de
  // día, fondo casi negro y ámbar de noche.
  AppPalette(
    'tradicion',
    'Tradición',
    icon: Color(0xFFB4472A),
    iconAccent: Color(0xFFF3BA63),
    dark: Tones(
      background: Color(0xFF121210),
      card: Color(0xFF211D17),
      line: Color(0xFF363129),
      ink: Color(0xFFF1F1EF),
      muted: Color(0xFFADADAD),
      accent: Color(0xFFE8A33D),
      onAccent: Color(0xFF121210),
      tint: Color(0xFF3B301E),
      outline: Color(0xFF55504A),
      well: Color(0xFF1A1712),
    ),
    light: Tones(
      background: Color(0xFFF2EDE1),
      card: Color(0xFFF8F5EC),
      line: Color(0xFFD3CFC5),
      ink: Color(0xFF171717),
      muted: Color(0xFF4F4F4F),
      accent: Color(0xFFB4472A),
      onAccent: Color(0xFFFFFFFF),
      tint: Color(0xFFEDDCCD),
      outline: Color(0xFFAFACA4),
      well: Color(0xFFEBE5D6),
    ),
  ),
];

AppPalette paletteOf(String id) =>
    palettes.firstWhere((p) => p.id == id, orElse: () => palettes.first);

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

ThemeData buildTheme(Brightness brightness, [AppPalette? palette]) {
  final tones = (palette ?? palettes.first).of(brightness);
  final background = tones.background;
  final card = tones.card;
  final line = tones.line;
  final ink = tones.ink;
  final muted = tones.muted;
  final accent = tones.accent;
  final onAccent = tones.onAccent;

  final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: brightness)
      .copyWith(
        primary: accent,
        onPrimary: onAccent,
        secondaryContainer: tones.tint,
        onSecondaryContainer: ink,
        surface: background,
        onSurface: ink,
        onSurfaceVariant: muted,
        outline: tones.outline,
        outlineVariant: line,
        surfaceContainerLowest: card,
        surfaceContainerLow: card,
        surfaceContainer: card,
        surfaceContainerHigh: card,
        surfaceContainerHighest: tones.well,
        surfaceTint: Colors.transparent,
      );

  final radius = BorderRadius.circular(2);
  UnderlineInputBorder border(Color color, [double width = 1]) =>
      UnderlineInputBorder(
        borderRadius: BorderRadius.zero,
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
    // El fondo de cada página lo pinta [Paper], bajo la transición.
    scaffoldBackgroundColor: Colors.transparent,
    // Si no, las pastillas pintan un rectángulo que tapa el papel.
    canvasColor: Colors.transparent,
    fontFamily: 'Figtree',
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final platform in TargetPlatform.values)
          platform: const SlideFadeTransitions(),
      },
    ),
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
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Figtree',
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: false,
      contentPadding: const EdgeInsets.fromLTRB(2, 12, 2, 10),
      border: border(tones.outline),
      enabledBorder: border(tones.outline),
      focusedBorder: border(accent, 2),
    ),
    // Los botones llevan el marco doble de un billete.
    filledButtonTheme: FilledButtonThemeData(
      style: _banknoteStyle(
        FilledButton.styleFrom(
          minimumSize: const Size(64, 50),
          textStyle: button,
        ),
        edge: accent,
        inner: onAccent,
        disabled: tones.outline,
      ),
    ),
    // Los secundarios, igual pero sobre el fondo de tarjeta.
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: _banknoteStyle(
        OutlinedButton.styleFrom(
          minimumSize: const Size(64, 46),
          backgroundColor: card,
          foregroundColor: accent,
          textStyle: button,
        ),
        edge: accent,
        inner: accent,
        disabled: tones.outline,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: accent,
      foregroundColor: onAccent,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: Banknote(
        inner: onAccent,
        side: BorderSide(color: accent),
      ),
    ),
    tabBarTheme: TabBarThemeData(
      indicator: UnderlineTabIndicator(
        borderSide: BorderSide(color: accent, width: 3),
      ),
      indicatorSize: TabBarIndicatorSize.tab,
      dividerColor: line,
      labelColor: ink,
      unselectedLabelColor: muted,
    ),
    // La marca al tocar una fila sigue las esquinas de las tarjetas.
    listTileTheme: const ListTileThemeData(shape: RoundedRectangleBorder()),
    // Una palabra subrayada; la elegida, con doble raya.
    chipTheme: ChipThemeData(
      color: const WidgetStatePropertyAll(Colors.transparent),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      pressElevation: 0,
      showCheckmark: false,
      shape: const Underline(),
      side: WidgetStateBorderSide.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? BorderSide(color: accent, width: 3)
            : BorderSide(color: line),
      ),
      labelStyle: TextStyle(
        fontFamily: 'Figtree',
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: muted,
      ),
      // Con este se pinta la elegida.
      secondaryLabelStyle: TextStyle(
        fontFamily: 'Figtree',
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: BorderSide(color: tones.outline),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(6)),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

ButtonStyle _banknoteStyle(
  ButtonStyle base, {
  required Color edge,
  required Color inner,
  required Color disabled,
}) {
  bool off(Set<WidgetState> states) => states.contains(WidgetState.disabled);
  return base.copyWith(
    shape: WidgetStateProperty.resolveWith(
      (states) => Banknote(inner: off(states) ? disabled : inner),
    ),
    side: WidgetStateProperty.resolveWith(
      (states) => BorderSide(color: off(states) ? disabled : edge),
    ),
  );
}
