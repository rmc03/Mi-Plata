import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/seed.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/icons.dart';
import '../widgets/common.dart';
import 'backup.dart';
import '../util/app_icons.dart';

class _Wallet {
  _Wallet(this.name, this.currency, this.kind, this.color, [this.on = false]);

  final String name;
  final String currency;
  final AccountKind kind;
  final int color;
  bool on;
  final controller = TextEditingController();
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  var _step = 0;
  final _name = TextEditingController();
  final _rates = <String, TextEditingController>{};
  final _wallets = [
    _Wallet('Efectivo CUP', 'CUP', AccountKind.cash, palette[0], true),
    _Wallet('Tarjeta CUP', 'CUP', AccountKind.card, palette[1], true),
    _Wallet('Tarjeta MLC', 'MLC', AccountKind.card, palette[2]),
    _Wallet('Tarjeta Clásica', 'USD', AccountKind.card, palette[7]),
    _Wallet('Efectivo USD', 'USD', AccountKind.cash, palette[6]),
    _Wallet('Efectivo EUR', 'EUR', AccountKind.cash, palette[5]),
    _Wallet('Zelle', 'USD', AccountKind.wallet, palette[3]),
    _Wallet('USDT', 'USDT', AccountKind.wallet, palette[4]),
  ];

  @override
  void dispose() {
    _name.dispose();
    for (final c in _rates.values) {
      c.dispose();
    }
    for (final w in _wallets) {
      w.controller.dispose();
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
      await store.saveAccount(
        Account(
          id: newId(),
          name: w.name,
          currency: w.currency,
          kind: w.kind,
          color: w.color,
          initial: parseCents(w.controller.text) ?? 0,
        ),
      );
    }
    await store.updateSettings((s) {
      s.name = _name.text.trim();
      s.onboarded = true;
    });
  }

  Widget _welcome() => Column(
    children: [
      const SizedBox(height: 32),
      IconBubble(AppIcons.wallet, context.colors.primary, size: 96),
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
        (AppIcons.arrowLeftRight, 'CUP, MLC, USD, EUR y más'),
        (AppIcons.lock, 'Tus datos se quedan en tu dispositivo'),
      ])
        ListTile(
          leading: IconBubble(icon, context.colors.primary),
          title: Text(text),
        ),
      const SizedBox(height: 16),
      TextButton(
        onPressed: () => importBackup(context),
        child: const Text('Ya tengo un respaldo'),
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
            padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
            child: Column(
              children: [
                CheckboxListTile(
                  value: w.on,
                  onChanged: (v) => setState(() => w.on = v!),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  title: Text(w.name),
                  secondary: Icon(accountIcon(w.kind), color: Color(w.color)),
                ),
                if (w.on)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 0, 8),
                    child: MoneyField(
                      controller: w.controller,
                      currency: w.currency,
                      label: 'Saldo actual',
                    ),
                  ),
              ],
            ),
          ),
        ),
    ],
  );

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

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) setState(() => _step--);
    },
    child: Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                key: ValueKey(_step),
                padding: const EdgeInsets.all(20),
                child: [_welcome, _walletStep, _rateStep][_step](),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Row(
                children: [
                  if (_step > 0)
                    TextButton(
                      onPressed: () => setState(() => _step--),
                      child: const Text('Atrás'),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: _step == 1 && _chosen.isEmpty
                        ? null
                        : () => _step < 2 ? setState(() => _step++) : _finish(),
                    child: Text(['Comenzar', 'Continuar', 'Listo'][_step]),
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
