import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/format.dart';
import '../util/app_icons.dart';
import '../widgets/common.dart';

class RatesScreen extends StatelessWidget {
  const RatesScreen({super.key});

  Future<void> _edit(BuildContext context, String currency) async {
    final store = context.read<Store>();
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
    return Scaffold(
      appBar: AppBar(title: const Text('Tasas de cambio')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Text(
            'Pon la tasa que uses tú (la de la calle o la del banco). Cada '
            'movimiento guarda la tasa de su día, así tus informes viejos no '
            'cambian cuando suba.',
            style: TextStyle(color: context.muted),
          ),
          const SizedBox(height: 16),
          for (final c in Currency.all.skip(1))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                onTap: () => _edit(context, c.code),
                child: Row(
                  children: [
                    IconBubble(AppIcons.banknote, context.colors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${c.code} · ${c.name}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            store.data.rates[c.code] == null
                                ? 'Sin definir'
                                : 'Actualizada: ${dayLabel(store.data.rates[c.code]!.updated, store.now())}',
                            style: TextStyle(
                              color: context.muted,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      store.rateOf(c.code) == null
                          ? '—'
                          : '${rateText(store.rateOf(c.code)!)} CUP',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
