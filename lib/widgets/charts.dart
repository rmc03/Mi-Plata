import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../util/format.dart';
import 'motion.dart';

class BarGroup {
  const BarGroup(this.label, this.income, this.expense);
  final String label;
  final int income;
  final int expense;
}

/// Barras de ingresos y gastos por mes. Al tocar un mes se ven los montos.
class BarsChart extends StatefulWidget {
  const BarsChart({super.key, required this.groups, required this.currency});

  final List<BarGroup> groups;
  final String currency;

  @override
  State<BarsChart> createState() => _BarsChartState();
}

class _BarsChartState extends State<BarsChart> {
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final groups = widget.groups;
    final top = groups.fold<int>(0, (m, g) => max(m, max(g.income, g.expense)));
    final selected = (_selected ?? groups.length - 1).clamp(
      0,
      groups.length - 1,
    );
    final g = groups[selected];

    Widget bar(int value, Color color) => Flexible(
      // Las barras crecen desde la base.
      child: TweenAnimationBuilder<double>(
        key: ValueKey(ScreenEntry.of(context)),
        tween: Tween(
          begin: 2,
          end: top == 0 ? 2 : max(2.0, 110.0 * value / top),
        ),
        duration: motionOf(context, motionSlow),
        curve: Curves.easeOutCubic,
        builder: (context, height, _) => Container(
          width: 12,
          height: height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ),
      ),
    );

    Widget legend(String name, int value, Color color) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(radius: 5, backgroundColor: color),
        const SizedBox(width: 6),
        Text('$name ${compact(value)}', style: const TextStyle(fontSize: 12.5)),
      ],
    );

    return Column(
      children: [
        Wrap(
          spacing: 16,
          alignment: WrapAlignment.center,
          children: [
            Text(
              '${g.label} (${widget.currency})',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
            legend('Ingresos', g.income, context.colors.primary),
            legend('Gastos', g.expense, context.colors.outline),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 134,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, item) in groups.indexed)
                Expanded(
                  child: Semantics(
                    button: true,
                    label: item.label,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setState(() => _selected = i),
                      child: Container(
                        decoration: BoxDecoration(
                          color: i == selected
                              ? context.colors.surfaceContainerHighest
                                    .withValues(alpha: 0.6)
                              : null,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              spacing: 3,
                              children: [
                                bar(item.income, context.colors.primary),
                                bar(item.expense, context.colors.outline),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.label.split(' ').first,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 11,
                                color: context.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
