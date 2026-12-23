import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../util/format.dart';

class Slice {
  const Slice(this.value, this.color);
  final int value;
  final Color color;
}

class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.slices,
    required this.label,
    required this.value,
  });

  final List<Slice> slices;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 200,
    height: 200,
    child: CustomPaint(
      painter: _DonutPainter(slices, context.colors.surfaceContainerHighest),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(34),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: TextStyle(color: context.muted, fontSize: 12)),
              FittedBox(
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.slices, this.track);
  final List<Slice> slices;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 24.0;
    final rect = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final total = slices.fold<int>(0, (sum, s) => sum + s.value);
    if (total <= 0) {
      canvas.drawOval(rect, paint..color = track);
      return;
    }
    final gap = slices.length > 1 ? 0.025 : 0.0;
    var start = -pi / 2;
    for (final s in slices) {
      final sweep = s.value / total * 2 * pi;
      canvas.drawArc(
        rect,
        start + gap / 2,
        max(sweep - gap, 0.005),
        false,
        paint..color = s.color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.slices != slices || old.track != track;
}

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
      child: Container(
        width: 12,
        height: top == 0 ? 2 : max(2.0, 110.0 * value / top),
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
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
            legend('Ingresos', g.income, context.incomeColor),
            legend('Gastos', g.expense, context.expenseColor),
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
                                bar(item.income, context.incomeColor),
                                bar(item.expense, context.expenseColor),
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
