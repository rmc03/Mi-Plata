import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/rates_feed.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/format.dart';
import '../widgets/common.dart';

class RatesScreen extends StatefulWidget {
  const RatesScreen({super.key, this.fetch = fetchRates});

  final Future<RateFeed> Function() fetch;

  @override
  State<RatesScreen> createState() => _RatesScreenState();
}

class _RatesScreenState extends State<RatesScreen> {
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final store = context.read<Store>();
    final feed = store.data.feed;
    // Al entrar se buscan si no las hay o ya tienen más de una hora.
    if (store.settings.autoRates &&
        (feed == null ||
            store.now().difference(feed.takenAt) > const Duration(hours: 1))) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
    }
  }

  Future<void> _refresh() async {
    if (_busy || !mounted) return;
    final store = context.read<Store>();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await store.applyFeed(await widget.fetch());
    } on RatesException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _edit(String currency) async {
    final store = context.read<Store>();
    if (store.isAutoRate(currency)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'La pone elTOQUE. Para escribir la tuya, apaga «Poner solas».',
          ),
        ),
      );
      return;
    }
    final current = store.rateOf(currency);
    final value = await askAmount(
      context,
      title: '1 $currency equivale a',
      currency: 'CUP',
      initial: current == null ? null : (current * 100).round(),
    );
    if (value != null) await store.setRate(currency, value / 100);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final feed = store.data.feed;
    final auto = store.settings.autoRates;
    final muted = TextStyle(color: context.muted, fontSize: 12.5);

    final fromToque = <Currency>[], own = <Currency>[];
    for (final c in Currency.all.skip(1)) {
      (feed?.rateOf(c.code) != null ? fromToque : own).add(c);
    }

    String value(String code) {
      final rate = store.rateOf(code);
      return rate == null ? '—' : '${rateText(rate)} CUP';
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Tasas de cambio')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      feed == null
                          ? 'Aún sin datos de elTOQUE'
                          : 'Actualizado '
                                '${dayLabel(feed.takenAt, store.now()).toLowerCase()} '
                                'a las ${TimeOfDay.fromDateTime(feed.takenAt).format(context)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text('Fuente: elTOQUE, mercado informal', style: muted),
                  ],
                ),
              ),
              OutlinedButton(
                onPressed: _busy ? null : _refresh,
                child: Text(_busy ? 'Buscando…' : 'Actualizar'),
              ),
            ],
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _error!,
                style: TextStyle(color: context.expenseColor),
              ),
            ),
          if (fromToque.isNotEmpty)
            _Block(
              title: auto ? 'Se actualizan solas' : 'Las tuyas',
              aside: auto ? 'Desde ayer' : 'elTOQUE',
              rows: [
                for (final c in fromToque)
                  _RateRow(
                    code: c.code,
                    value: value(c.code),
                    onTap: () => _edit(c.code),
                    trailing: auto
                        ? _Change(feed!.changeOf(c.code))
                        : Text(rateText(feed!.rateOf(c.code)!), style: muted),
                  ),
              ],
            ),
          if (own.isNotEmpty)
            _Block(
              title: 'Las pones tú',
              rows: [
                for (final c in own)
                  _RateRow(
                    code: c.code,
                    value: value(c.code),
                    onTap: () => _edit(c.code),
                    trailing: Text(
                      store.data.rates[c.code] == null
                          ? 'Sin definir'
                          : dayLabel(
                              store.data.rates[c.code]!.updated,
                              store.now(),
                            ),
                      style: muted,
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 12),
          AppCard(
            padding: EdgeInsets.zero,
            child: SwitchListTile(
              title: const Text('Poner solas las de elTOQUE'),
              subtitle: const Text('Apágalo si usas la tasa de tu calle'),
              value: auto,
              onChanged: (v) {
                store.setAutoRates(v);
                if (v) _refresh();
              },
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Cada movimiento guarda la tasa de su día, así tus informes viejos '
            'no cambian cuando suba.',
            style: muted,
          ),
        ],
      ),
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.title, required this.rows, this.aside});

  final String title;
  final String? aside;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Section(
    title: title,
    trailing: aside == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: 8, right: 4),
            child: Text(
              aside!,
              style: TextStyle(color: context.muted, fontSize: 12.5),
            ),
          ),
    child: Column(children: rows),
  );
}

class _RateRow extends StatelessWidget {
  const _RateRow({
    required this.code,
    required this.value,
    required this.trailing,
    required this.onTap,
  });

  final String code;
  final String value;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget fit(Widget child, Alignment alignment) =>
        FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              flex: 3,
              child: fit(
                Text(code, style: const TextStyle(fontWeight: FontWeight.w700)),
                Alignment.centerLeft,
              ),
            ),
            Expanded(
              flex: 5,
              child: fit(
                Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
                Alignment.centerLeft,
              ),
            ),
            Expanded(flex: 4, child: fit(trailing, Alignment.centerRight)),
          ],
        ),
      ),
    );
  }
}

/// Cuánto se movió: flecha y cifra, para no depender solo del color. La flecha
/// es un icono porque la letra de la app no trae las de texto.
class _Change extends StatelessWidget {
  const _Change(this.change);

  final double? change;

  @override
  Widget build(BuildContext context) {
    final c = change;
    final (text, label, color) = switch (c) {
      null => ('—', 'sin dato de ayer', context.muted),
      0 => ('= igual', 'igual que ayer', context.muted),
      > 0 => (rateText(c), 'subió ${rateText(c)}', context.warningColor),
      _ => (rateText(-c), 'bajó ${rateText(-c)}', context.downColor),
    };
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          if (c != null && c != 0)
            // Hacia arriba a la derecha; girada, hacia abajo.
            RotatedBox(
              quarterTurns: c > 0 ? 0 : 1,
              child: Icon(AppIcons.arrowUpRight, size: 16, color: color),
            ),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
