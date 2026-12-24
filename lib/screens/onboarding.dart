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
  final _name = TextEditingController();
  final _rates = <String, TextEditingController>{};
  final _wallets = [
    _Wallet('Efectivo CUP', 'CUP', AccountKind.cash, palette[0], true),
    _Wallet('Tarjeta CUP', 'CUP', AccountKind.card, palette[1], true),
    _Wallet('Saldo móvil', 'CUP', AccountKind.mobile, palette[7]),
    _Wallet('Tarjeta Clásica', 'Clásica', AccountKind.card, palette[2]),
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
      for (final e in w.entries) {
        e.dispose();
      }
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
      s.onboarded = true;
    });
  }

  Widget _welcome() => Column(
    children: [
      const SizedBox(height: 32),
      Image.asset('assets/icono.png', width: 112, height: 112),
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
        ListTile(
          leading: IconBubble(icon, context.colors.primary),
          title: Text(text),
        ),
      const SizedBox(height: 20),
      const ThemePicker(),
      const SizedBox(height: 12),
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
                  secondary: Icon(accountIcon(w.kind), color: Color(w.color)),
                ),
                if (w.on)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: _fields(w),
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
                          onPressed: () {
                            setState(() => w.entries.remove(e));
                            // Cuando el campo ya no está en pantalla.
                            WidgetsBinding.instance.addPostFrameCallback(
                              (_) => e.dispose(),
                            );
                          },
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
