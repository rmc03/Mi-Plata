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
    required this.fill,
    required this.onFill,
    required this.tint,
    required this.outline,
    required this.well,
    required this.cash,
    required this.wire,
  });

  /// [accent] es la tinta de lo que se toca o está elegido.
  final Color background, card, line, ink, muted, accent, onAccent;

  /// El relleno de los botones: profundo también en oscuro.
  final Color fill, onFill;

  /// Fondo de lo seleccionado, contorno fuerte y hueco.
  final Color tint, outline, well;

  /// El efectivo y la transferencia, para distinguirlos de un vistazo.
  final Color cash, wire;
}

/// Esos dos colores, dentro del tema.
class KindColors extends ThemeExtension<KindColors> {
  const KindColors(this.cash, this.wire);

  final Color cash, wire;

  @override
  KindColors copyWith({Color? cash, Color? wire}) =>
      KindColors(cash ?? this.cash, wire ?? this.wire);

  @override
  KindColors lerp(KindColors? other, double t) => other == null
      ? this
      : KindColors(
          Color.lerp(cash, other.cash, t)!,
          Color.lerp(wire, other.wire, t)!,
        );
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
  // La tinta verde de grabado, sobre papel sin teñir.
  AppPalette(
    'billete',
    'Billete',
    icon: Color(0xFF1F4D38),
    iconAccent: Color(0xFFAFCBB9),
    dark: Tones(
      background: Color(0xFF111210),
      card: Color(0xFF191A17),
      line: Color(0xFF2C2D29),
      ink: Color(0xFFE9E7DF),
      muted: Color(0xFFB5B6AD),
      accent: Color(0xFF86B59A),
      onAccent: Color(0xFF0B1A11),
      fill: Color(0xFF2F6A4C),
      onFill: Color(0xFFF4F1E7),
      tint: Color(0xFF262723),
      outline: Color(0xFF55574F),
      well: Color(0xFF222320),
      cash: Color(0xFFBDB886),
      wire: Color(0xFF93B4BA),
    ),
    light: Tones(
      background: Color(0xFFF5F3EC),
      card: Color(0xFFFCFBF7),
      line: Color(0xFFDCD9CF),
      ink: Color(0xFF1B1C19),
      muted: Color(0xFF43453E),
      accent: Color(0xFF1F4D38),
      onAccent: Color(0xFFFBF9F2),
      fill: Color(0xFF1F4D38),
      onFill: Color(0xFFFBF9F2),
      tint: Color(0xFFEAE7DD),
      outline: Color(0xFFA9A69B),
      well: Color(0xFFECE9E0),
      cash: Color(0xFF58531F),
      wire: Color(0xFF294E56),
    ),
  ),
  // La azul negra de la pluma.
  AppPalette(
    'azul',
    'Tinta',
    icon: Color(0xFF22406F),
    iconAccent: Color(0xFFB4C4E0),
    dark: Tones(
      background: Color(0xFF101113),
      card: Color(0xFF18191C),
      line: Color(0xFF2A2C30),
      ink: Color(0xFFE8E8E5),
      muted: Color(0xFFB2B5BC),
      accent: Color(0xFF93ACD4),
      onAccent: Color(0xFF0C1424),
      fill: Color(0xFF34548A),
      onFill: Color(0xFFF3F4F6),
      tint: Color(0xFF25272B),
      outline: Color(0xFF52555C),
      well: Color(0xFF212327),
      cash: Color(0xFF95BCBB),
      wire: Color(0xFFB6AACF),
    ),
    light: Tones(
      background: Color(0xFFF4F4F1),
      card: Color(0xFFFEFEFC),
      line: Color(0xFFDBDBD6),
      ink: Color(0xFF16181D),
      muted: Color(0xFF3F434B),
      accent: Color(0xFF22406F),
      onAccent: Color(0xFFFAFAF7),
      fill: Color(0xFF22406F),
      onFill: Color(0xFFFAFAF7),
      tint: Color(0xFFE8E8E4),
      outline: Color(0xFFA5A7AB),
      well: Color(0xFFEAEAE6),
      cash: Color(0xFF265153),
      wire: Color(0xFF4C3B6A),
    ),
  ),
  // El carmelita de la hoja curada.
  AppPalette(
    'morado',
    'Tabaco',
    icon: Color(0xFF6E4322),
    iconAccent: Color(0xFFDCC2A6),
    dark: Tones(
      background: Color(0xFF121110),
      card: Color(0xFF1B1917),
      line: Color(0xFF2E2B27),
      ink: Color(0xFFEAE5DD),
      muted: Color(0xFFB9B2A7),
      accent: Color(0xFFC9A07A),
      onAccent: Color(0xFF23150A),
      fill: Color(0xFF7C5231),
      onFill: Color(0xFFF8F1E8),
      tint: Color(0xFF2A2723),
      outline: Color(0xFF59534B),
      well: Color(0xFF24211E),
      cash: Color(0xFFB7B28C),
      wire: Color(0xFFCA9C8D),
    ),
    light: Tones(
      background: Color(0xFFF4F0E9),
      card: Color(0xFFFCFAF6),
      line: Color(0xFFDDD5CA),
      ink: Color(0xFF1E1A16),
      muted: Color(0xFF483F37),
      accent: Color(0xFF6E4322),
      onAccent: Color(0xFFFBF7F0),
      fill: Color(0xFF6E4322),
      onFill: Color(0xFFFBF7F0),
      tint: Color(0xFFEAE4D9),
      outline: Color(0xFFACA296),
      well: Color(0xFFEBE5DB),
      cash: Color(0xFF504C1F),
      wire: Color(0xFF723829),
    ),
  ),
  // Negro sobre blanco: el color queda para el dinero.
  AppPalette(
    'grafito',
    'Carbón',
    icon: Color(0xFF1C1C1C),
    iconAccent: Color(0xFFBDBDBA),
    dark: Tones(
      background: Color(0xFF101010),
      card: Color(0xFF181818),
      line: Color(0xFF2C2C2B),
      ink: Color(0xFFEDEDEB),
      muted: Color(0xFFB4B4B2),
      accent: Color(0xFFEDEDEB),
      onAccent: Color(0xFF121212),
      fill: Color(0xFFEDEDEB),
      onFill: Color(0xFF121212),
      tint: Color(0xFF282827),
      outline: Color(0xFF575756),
      well: Color(0xFF222221),
      cash: Color(0xFFADBEA6),
      wire: Color(0xFFAAB7CB),
    ),
    light: Tones(
      background: Color(0xFFF5F5F3),
      card: Color(0xFFFFFFFF),
      line: Color(0xFFDDDDDA),
      ink: Color(0xFF141414),
      muted: Color(0xFF404040),
      accent: Color(0xFF141414),
      onAccent: Color(0xFFFAFAF8),
      fill: Color(0xFF1C1C1C),
      onFill: Color(0xFFFAFAF8),
      tint: Color(0xFFE9E9E6),
      outline: Color(0xFFA3A3A0),
      well: Color(0xFFEBEBE8),
      cash: Color(0xFF364931),
      wire: Color(0xFF2F415F),
    ),
  ),
  // El óxido y el ámbar del tablón de MiPyUtil.
  AppPalette(
    'tradicion',
    'Tradición',
    icon: Color(0xFFB4472A),
    iconAccent: Color(0xFFF3BA63),
    dark: Tones(
      background: Color(0xFF121210),
      card: Color(0xFF1C1A16),
      line: Color(0xFF363129),
      ink: Color(0xFFF1F1EF),
      muted: Color(0xFFC2C2C0),
      accent: Color(0xFFE8A33D),
      onAccent: Color(0xFF121210),
      fill: Color(0xFFE8A33D),
      onFill: Color(0xFF121210),
      tint: Color(0xFF2C2822),
      outline: Color(0xFF55504A),
      well: Color(0xFF24211B),
      cash: Color(0xFFB4BE92),
      wire: Color(0xFF93BAB5),
    ),
    light: Tones(
      background: Color(0xFFF2EDE1),
      card: Color(0xFFF8F5EC),
      line: Color(0xFFD3CFC5),
      ink: Color(0xFF171717),
      muted: Color(0xFF393939),
      accent: Color(0xFFB4472A),
      onAccent: Color(0xFFFFFFFF),
      fill: Color(0xFFB4472A),
      onFill: Color(0xFFFFFFFF),
      tint: Color(0xFFE9E2D3),
      outline: Color(0xFFAFACA4),
      well: Color(0xFFEBE5D6),
      cash: Color(0xFF444D22),
      wire: Color(0xFF234D4B),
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
      isDark ? const Color(0xFF84B596) : const Color(0xFF2E6B48);
  Color get expenseColor =>
      isDark ? const Color(0xFFD9897C) : const Color(0xFF9B3B2F);
  Color get warningColor =>
      isDark ? const Color(0xFFCBA45E) : const Color(0xFF82570F);

  /// Una tasa que baja. La que sube va con [warningColor].
  Color get downColor =>
      isDark ? const Color(0xFF93ACD4) : const Color(0xFF22406F);
  Color get muted => colors.onSurfaceVariant;

  Color get cashColor =>
      Theme.of(this).extension<KindColors>()?.cash ?? colors.primary;
  Color get wireColor =>
      Theme.of(this).extension<KindColors>()?.wire ?? colors.primary;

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
  final fill = tones.fill;
  final onFill = tones.onFill;
  final outline = tones.outline;

  final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: brightness)
      .copyWith(
        primary: accent,
        onPrimary: onAccent,
        primaryContainer: fill,
        onPrimaryContainer: onFill,
        secondary: muted,
        onSecondary: background,
        tertiary: accent,
        onTertiary: onAccent,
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
    extensions: [KindColors(tones.cash, tones.wire)],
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
          backgroundColor: fill,
          foregroundColor: onFill,
          textStyle: button,
        ),
        edge: fill,
        inner: onFill,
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
        edge: outline,
        inner: outline,
        disabled: tones.outline,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: fill,
      foregroundColor: onFill,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      shape: Banknote(
        inner: onFill,
        side: BorderSide(color: fill),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? fill : null,
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? onFill : null,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? fill : null,
      ),
      checkColor: WidgetStatePropertyAll(onFill),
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
