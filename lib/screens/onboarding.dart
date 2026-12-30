import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/device.dart';
import '../data/models.dart';
import '../data/seed.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/icons.dart';
import '../widgets/common.dart';
import '../widgets/logo.dart';
import '../widgets/motion.dart';
import 'backup.dart';
import '../util/app_icons.dart';

class _Wallet {
  _Wallet(this.name, this.currency, this.kind, this.color, [this.on = false]);

  final String name;
  final String currency;
  final AccountKind kind;
  final int color;
  bool on;

  /// Una billetera, o una por cada tarjeta.
  final entries = [_Entry()];
}

class _Entry {
  final name = TextEditingController();
  final balance = TextEditingController();

  void dispose() {
    name.dispose();
    balance.dispose();
  }
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  var _step = 0;
  var _back = false;

  /// En Windows los avisos no piden permiso, y hay navegadores sin ellos.
  final _offersNotifications = Device.supported && !Device.windows;
  int get _last => _offersNotifications ? 3 : 2;
  final _removed = <_Entry>[];
  final _name = TextEditingController();
  final _rates = <String, TextEditingController>{};
  final _wallets = [
    _Wallet('Efectivo CUP', 'CUP', AccountKind.cash, palette[0], true),
    _Wallet('Tarjeta CUP', 'CUP', AccountKind.card, palette[1], true),
    _Wallet('Saldo móvil', 'Saldo', AccountKind.mobile, palette[7]),
    _Wallet('Tarjeta Clásica', 'Clásica', AccountKind.card, palette[2]),
    _Wallet('Efectivo USD', 'USD', AccountKind.cash, palette[6]),
    _Wallet('Efectivo EUR', 'EUR', AccountKind.cash, palette[5]),
    _Wallet('Zelle', 'Zelle', AccountKind.wallet, palette[3]),
    _Wallet('USDT', 'USDT', AccountKind.wallet, palette[4]),
    _Wallet('Bizum', 'Bizum', AccountKind.wallet, palette[5]),
    _Wallet('Tarjeta MLC', 'MLC', AccountKind.card, palette[6]),
  ];

  @override
  void dispose() {
    _name.dispose();
    for (final c in _rates.values) {
      c.dispose();
    }
    for (final e in [..._removed, for (final w in _wallets) ...w.entries]) {
      e.dispose();
    }
    super.dispose();
  }

  List<_Wallet> get _chosen => _wallets.where((w) => w.on).toList();

  List<String> get _foreign => {
    for (final w in _chosen)
      if (w.currency != 'CUP') w.currency,
    // El USD es la referencia habitual, así que se pregunta siempre.
    'USD',
  }.toList();

  Future<void> _finish() async {
    final store = context.read<Store>();
    for (final currency in _foreign) {
      final rate = parseNumber(_rates[currency]?.text ?? '');
      if (rate != null && rate > 0) await store.setRate(currency, rate);
    }
    for (final w in _chosen) {
      for (final (i, e) in w.entries.indexed) {
        final name = e.name.text.trim();
        await store.saveAccount(
          Account(
            id: newId(),
            name: name.isNotEmpty
                ? name
                : i == 0
                ? w.name
                : '${w.name} ${i + 1}',
            currency: w.currency,
            kind: w.kind,
            color: palette[(palette.indexOf(w.color) + i) % palette.length],
            initial: parseCents(e.balance.text) ?? 0,
          ),
        );
      }
    }
    await store.updateSettings((s) {
      s.name = _name.text.trim();
      s.askedNotifications = true;
      s.onboarded = true;
    });
  }

  Future<void> _activate() async {
    await Device.requestNotifications();
    if (mounted) await _finish();
  }

  Widget _welcome() => Column(
    children: [
      const SizedBox(height: 32),
      const AppLogo(112),
      const SizedBox(height: 24),
      Text(
        'Mi Plata',
        style: context.text.displaySmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      Text(
        'El control de tu dinero, pensado para Cuba.',
        textAlign: TextAlign.center,
        style: TextStyle(color: context.muted, fontSize: 16),
      ),
      const SizedBox(height: 32),
      for (final (icon, text) in const [
        (AppIcons.wifiOff, 'Funciona sin internet'),
        (AppIcons.arrowLeftRight, 'CUP, USD, Clásica, EUR y más'),
        (AppIcons.lock, 'Tus datos se quedan en tu dispositivo'),
      ])
        ListTile(leading: IconBubble(icon), title: Text(text)),
      const SizedBox(height: 20),
      const ThemePicker(compact: true),
      const SizedBox(height: 12),
      TextButton(
        onPressed: () => importBackup(context),
        child: const Text('Restaurar un respaldo'),
      ),
    ],
  );

  Widget _walletStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('¿Dónde tienes tu dinero?', style: context.text.headlineSmall),
      const SizedBox(height: 4),
      Text(
        'Marca tus billeteras y pon cuánto hay hoy. Luego puedes cambiarlas.',
        style: TextStyle(color: context.muted),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _name,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Tu nombre (opcional)'),
      ),
      const SizedBox(height: 12),
      for (final w in _wallets)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            // Sin margen: la marca al tocar llena la tarjeta.
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                CheckboxListTile(
                  value: w.on,
                  onChanged: (v) => setState(() => w.on = v!),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
                  title: Text(w.name),
                  secondary: Icon(
                    accountIcon(w.kind, w.currency),
                    color: context.muted,
                  ),
                ),
                Reveal(
                  visible: w.on,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Resize(child: _fields(w)),
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _fields(_Wallet w) {
    final cards = w.kind == AccountKind.card;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        for (final (i, e) in w.entries.indexed) ...[
          if (cards)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 4 : 12),
              child: TextField(
                controller: e.name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Nombre o banco (opcional)',
                  hintText: 'BPA, BANDEC, Metropolitano…',
                  suffixIcon: w.entries.length == 1
                      ? null
                      : IconButton(
                          tooltip: 'Quitar tarjeta',
                          icon: const Icon(AppIcons.x, size: 18),
                          onPressed: () => setState(() {
                            w.entries.remove(e);
                            _removed.add(e);
                          }),
                        ),
                ),
              ),
            ),
          MoneyField(
            key: ObjectKey(e),
            controller: e.balance,
            currency: w.currency,
            label: 'Cuánto tienes',
          ),
        ],
        if (cards)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => w.entries.add(_Entry())),
              icon: const Icon(AppIcons.plus, size: 18),
              label: const Text('Añadir otra tarjeta'),
            ),
          ),
        if (w.entries.length > 1)
          ListenableBuilder(
            listenable: Listenable.merge([
              for (final e in w.entries) e.balance,
            ]),
            builder: (context, _) {
              final total = w.entries.fold(
                0,
                (sum, e) => sum + (parseCents(e.balance.text) ?? 0),
              );
              return Text(
                '${w.currency == 'CUP' ? 'Transferencia CUP' : 'Total'}: '
                '${money(total, w.currency)}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              );
            },
          ),
      ],
    );
  }

  Widget _rateStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Tasas de cambio', style: context.text.headlineSmall),
      const SizedBox(height: 4),
      Text(
        'Escribe a cuántos CUP tomas cada moneda hoy (la tasa que uses tú). '
        'Puedes dejarlas vacías y ponerlas después.',
        style: TextStyle(color: context.muted),
      ),
      const SizedBox(height: 16),
      for (final c in _foreign)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: MoneyField(
            controller: _rates.putIfAbsent(c, TextEditingController.new),
            currency: 'CUP',
            label: '1 $c equivale a',
          ),
        ),
    ],
  );

  Widget _notificationStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Activa las notificaciones', style: context.text.headlineSmall),
      const SizedBox(height: 4),
      Text(
        'Para que Mi Plata te avise a tiempo.',
        style: TextStyle(color: context.muted),
      ),
      const SizedBox(height: 16),
      for (final (icon, title, detail) in const [
        (
          AppIcons.calendarClock,
          'Pagos, deudas y metas',
          'El día antes y el mismo día',
        ),
        (
          AppIcons.faceSmile,
          'Frases motivadoras',
          'Una al día, según cómo vaya tu dinero',
        ),
        (
          AppIcons.bell,
          'Respaldo del mes',
          'Para no perder tus datos si le pasa algo al equipo',
        ),
      ])
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: IconBubble(icon),
          title: Text(title),
          subtitle: Text(detail),
        ),
      const SizedBox(height: 12),
      Text(
        kIsWeb
            ? 'En el navegador llegan solo mientras Mi Plata está abierta.'
            : 'Puedes cambiarlo cuando quieras en Más.',
        style: TextStyle(color: context.muted, fontSize: 12.5),
      ),
    ],
  );

  void _go(int step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _back = step < _step;
      _step = step;
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _go(_step - 1);
    },
    child: Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: AnimatedSwitcher(
                duration: motionOf(context, const Duration(milliseconds: 280)),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  final entering = child.key == ValueKey(_step);
                  final side = entering == _back ? -0.2 : 0.2;
                  return SlideTransition(
                    position: animation.drive(
                      Tween(begin: Offset(side, 0), end: Offset.zero),
                    ),
                    child: FadeTransition(opacity: animation, child: child),
                  );
                },
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [...previous, ?current],
                ),
                child: SingleChildScrollView(
                  key: ValueKey(_step),
                  padding: const EdgeInsets.all(20),
                  child: [
                    _welcome,
                    _walletStep,
                    _rateStep,
                    _notificationStep,
                  ][_step](),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Row(
                children: [
                  if (_step > 0)
                    TextButton(
                      onPressed: () => _go(_step - 1),
                      child: const Text('Atrás'),
                    ),
                  const Spacer(),
                  if (_step == 3) ...[
                    TextButton(
                      onPressed: _finish,
                      child: const Text('Ahora no'),
                    ),
                    const SizedBox(width: 8),
                  ],
                  FilledButton(
                    onPressed: _step == 1 && _chosen.isEmpty
                        ? null
                        : () => _step < _last
                              ? _go(_step + 1)
                              : _step == 3
                              ? _activate()
                              : _finish(),
                    child: Text(
                      _step == 3
                          ? 'Activar'
                          : _step == 0
                          ? 'Comenzar'
                          : _step < _last
                          ? 'Continuar'
                          : 'Listo',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
