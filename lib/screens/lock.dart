import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/store.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/haptics.dart';
import '../widgets/ledger.dart';

/// Pide el PIN al abrir la app y al volver tras un minuto fuera.
class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  late bool _locked = context.read<Store>().settings.hasPin;
  DateTime? _leftAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // En Windows y web, minimizar u ocultar la pestaña solo llega a "hidden".
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _leftAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed && _leftAt != null) {
      final away = DateTime.now().difference(_leftAt!);
      _leftAt = null;
      if (away.inSeconds >= 60 && context.read<Store>().settings.hasPin) {
        FocusManager.instance.primaryFocus?.unfocus();
        setState(() => _locked = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      ExcludeSemantics(
        excluding: _locked,
        child: ExcludeFocus(excluding: _locked, child: widget.child),
      ),
      if (_locked)
        Positioned.fill(
          child: PinPad(
            title: 'Escribe tu PIN',
            check: context.read<Store>().checkPin,
            onDone: (_) => setState(() => _locked = false),
          ),
        ),
    ],
  );
}

/// Teclado de PIN de 4 dígitos. Si [check] rechaza varias veces seguidas,
/// obliga a esperar.
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    required this.title,
    required this.onDone,
    this.check,
  });

  final String title;
  final bool Function(String pin)? check;
  final ValueChanged<String> onDone;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  var _pin = '';
  String? _error;
  var _fails = 0;
  DateTime? _blockedUntil;

  void _press(String key) {
    if (_blockedUntil != null && DateTime.now().isBefore(_blockedUntil!)) {
      Haptics.play(Haptic.error);
      setState(() => _error = 'Demasiados intentos. Espera 30 segundos.');
      return;
    }
    Haptics.play(Haptic.tap);
    if (key == '⌫') {
      if (_pin.isNotEmpty) {
        setState(() => _pin = _pin.substring(0, _pin.length - 1));
      }
      return;
    }
    if (_pin.length >= 4) return;
    setState(() {
      _pin += key;
      _error = null;
    });
    if (_pin.length < 4) return;

    final pin = _pin;
    if (widget.check?.call(pin) ?? true) {
      setState(() => _pin = '');
      widget.onDone(pin);
    } else {
      Haptics.play(Haptic.error);
      _fails++;
      if (_fails % 5 == 0) {
        _blockedUntil = DateTime.now().add(const Duration(seconds: 30));
      }
      setState(() {
        _pin = '';
        _error = 'PIN incorrecto';
      });
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final char = event.character;
    if (char != null && RegExp(r'^\d$').hasMatch(char)) {
      _press(char);
    } else if (event.logicalKey == LogicalKeyboardKey.backspace) {
      _press('⌫');
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Paper(
    child: Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: _keyboard(
          Center(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(AppIcons.lock, size: 44, color: context.colors.primary),
                  const SizedBox(height: 16),
                  Text(widget.title, style: context.text.titleLarge),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < 4; i++)
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: CircleAvatar(
                            radius: 8,
                            backgroundColor: i < _pin.length
                                ? context.colors.primary
                                : context.colors.surfaceContainerHighest,
                          ),
                        ),
                    ],
                  ),
                  SizedBox(
                    height: 28,
                    child: Text(
                      _error ?? '',
                      style: TextStyle(color: context.expenseColor),
                    ),
                  ),
                  for (final row in const [
                    ['1', '2', '3'],
                    ['4', '5', '6'],
                    ['7', '8', '9'],
                    ['', '0', '⌫'],
                  ])
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final key in row)
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: SizedBox(
                              width: 72,
                              height: 64,
                              child: key.isEmpty
                                  ? null
                                  : TextButton(
                                      onPressed: () => _press(key),
                                      child: key == '⌫'
                                          ? const Icon(
                                              AppIcons.delete,
                                              semanticLabel: 'Borrar',
                                            )
                                          : Text(
                                              key,
                                              style: const TextStyle(
                                                fontSize: 26,
                                              ),
                                            ),
                                    ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _keyboard(Widget child) =>
      Focus(autofocus: true, onKeyEvent: _onKey, child: child);
}
