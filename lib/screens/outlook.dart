import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/planning.dart';
import '../data/store.dart';
import '../theme.dart';
import '../util/app_icons.dart';
import '../util/format.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';

/// Al centenar de pesos: es una estimación.
int _rough(int cents) => (cents / 10000).round() * 10000;

/// «El dinero se acaba el 28», o que ya no da.
String _runsOutTitle(Projection p) => p.runsOut! > p.today.day
    ? 'El dinero se acaba el ${p.runsOut}'
    : 'El dinero no alcanza';

/// Con cuánto se termina el mes, en una tarjeta del Resumen.
class OutlookCard extends StatelessWidget {
  const OutlookCard({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final p = store.projection;
    // Sin gastos anotados no hay nada que estimar.
    if (!store.settings.showOutlook || p.observed == 0 || p.rate == 0) {
      return const SizedBox.shrink();
    }
    final bad = p.runsOut != null;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: AppCard(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const ProjectionScreen()),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Cierre de ${bareMonth(p.today)}',
                    style: TextStyle(color: context.muted, fontSize: 12),
                  ),
                  Text(
                    shown(
                      context,
                      bad
                          ? _runsOutTitle(p)
                          : 'unos ${money(_rough(p.end), 'CUP')}',
                    ),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: bad ? context.expenseColor : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(width: 92, height: 36, child: _Curve(p, small: true)),
          ],
        ),
      ),
    );
  }
}

class ProjectionScreen extends StatelessWidget {
  const ProjectionScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Proyección')),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: const [ProjectionView()],
    ),
  );
}

/// Lo que ha pasado este mes, lo que viene y de dónde sale.
class ProjectionView extends StatelessWidget {
  const ProjectionView({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    final p = store.projection;
    if (p.observed == 0) {
      return const EmptyState(
        icon: AppIcons.trendingUp,
        title: 'Todavía no hay con qué estimar',
        message: 'Anota los gastos de unos días y aquí verás cómo termina.',
      );
    }
    final bad = p.runsOut != null;
    final usd = store.rateOf('USD');
    final needed = usd == null ? 0 : (p.short / usd / 100).ceil();
    final dollars = store.balanceByCurrency['USD'] ?? 0;
    final soon = store.pendingPayments(
      DateTime(p.today.year, p.today.month + 1),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        if (bad)
          Verdict(
            icon: AppIcons.triangleAlert,
            color: context.expenseColor,
            title: _runsOutTitle(p),
            text: shown(
              context,
              'Al ritmo de ahora faltarían ${money(_rough(p.short), 'CUP')} '
              'para llegar al día ${p.lastDay}.',
            ),
          )
        else
          Column(
            children: [
              Text(
                'Cierre de ${bareMonth(p.today)}',
                style: TextStyle(color: context.muted, fontSize: 13),
              ),
              DoubleRule(
                child: Text(
                  shown(context, 'unos ${money(_rough(p.end), 'CUP')}'),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        const SizedBox(height: 14),
        _Chart(p),
        if (p.observed < 7)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Con pocos días anotados, la cuenta es muy aproximada.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.muted, fontSize: 12.5),
            ),
          ),
        if (bad)
          Section(
            title: 'Para llegar',
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Column(
              children: [
                if (p.days > 0)
                  LedgerLine(
                    'Gasto máximo',
                    '${number(_rough(p.maxDaily))} al día',
                    detail: p.maxDaily == 0
                        ? 'Ni sin gastar alcanza para los pagos'
                        : 'El ritmo de ahora es ${number(_rough(p.rate))}',
                    color: p.maxDaily == 0
                        ? context.expenseColor
                        : context.incomeColor,
                  ),
                if (needed > 0 && dollars >= needed * 100)
                  LedgerLine(
                    'O cambiar parte de los USD',
                    '$needed USD',
                    detail: 'A la tasa anotada, cubren lo que falta',
                  ),
              ],
            ),
          ),
        Section(
          title: 'De dónde sale',
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Column(
            children: [
              LedgerLine('Dinero hoy', number(p.cash)),
              if (p.incomes > 0)
                LedgerLine('Cobros por venir', '+${number(p.incomes)}'),
              if (p.fixed > 0)
                LedgerLine(
                  'Pagos por venir',
                  '−${number(p.fixed)}',
                  detail: {for (final s in soon) '${s.date.day} ${s.item.name}'}
                      .take(4)
                      .join(' · '),
                ),
              if (p.days > 0)
                LedgerLine(
                  'Gasto del día a día',
                  '−${number(_rough(p.daily))}',
                  detail:
                      '${number(_rough(p.rate))} al día, como en '
                      '${p.observed == 1 ? 'el último día' : 'los últimos ${min(p.observed, 30)} días'}',
                ),
              LedgerLine(
                p.end < 0 ? 'Faltan' : 'Al cierre',
                number(_rough(p.end.abs())),
                color: p.end < 0 ? context.expenseColor : context.incomeColor,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// La curva del mes; al tocarla dice cuánto habría cada día.
class _Chart extends StatefulWidget {
  const _Chart(this.p);
  final Projection p;

  @override
  State<_Chart> createState() => _ChartState();
}

class _ChartState extends State<_Chart> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final days = p.history.length + p.future.length;
    final index = (_picked ?? p.history.length - 1).clamp(0, days - 1);
    final ahead = index >= p.history.length;
    final value = ahead ? p.future[index - p.history.length] : p.history[index];
    final date = DateTime(p.today.year, p.today.month, index + 1);

    Widget key(Widget mark, String name) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        mark,
        Text(name, style: TextStyle(color: context.muted, fontSize: 11.5)),
      ],
    );
    Widget stroke({bool dashed = false}) => Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 3,
      children: [
        for (var i = 0; i < (dashed ? 3 : 1); i++)
          Container(
            width: dashed ? 4 : 18,
            height: 2,
            color: context.colors.primary,
          ),
      ],
    );

    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            shown(
              context,
              '${shortDate(date)} · ${money(ahead ? _rough(value) : value, 'CUP')}'
              '${ahead ? ' previsto' : ''}',
            ),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: value < 0 ? context.expenseColor : null,
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, box) {
              void pick(Offset at) => setState(
                () => _picked = (at.dx / box.maxWidth * (days - 1)).round(),
              );
              return Semantics(
                label: 'Dinero día a día en ${bareMonth(p.today)}',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => pick(d.localPosition),
                  onHorizontalDragUpdate: (d) => pick(d.localPosition),
                  child: SizedBox(
                    height: 150,
                    width: box.maxWidth,
                    child: _Curve(p, picked: index),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final label in [
                '1 ${shortMonth(p.today).toLowerCase()}',
                'Hoy ${p.today.day}',
                if (p.days > 0) '${p.lastDay}',
              ])
                Text(
                  label,
                  style: TextStyle(color: context.muted, fontSize: 11),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              key(stroke(), 'Lo que ha pasado'),
              key(stroke(dashed: true), 'Lo que viene'),
              if (p.payments.isNotEmpty)
                key(
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: context.colors.onSurface),
                    ),
                  ),
                  'Pago fijo',
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Curve extends StatelessWidget {
  const _Curve(this.p, {this.small = false, this.picked});

  final Projection p;

  /// Solo la línea, sin rejilla ni marcas.
  final bool small;
  final int? picked;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Lines(
      p,
      small: small,
      picked: picked,
      line: context.colors.primary,
      bad: context.expenseColor,
      grid: context.line,
      axis: context.colors.outline,
      ink: context.colors.onSurface,
      surface: context.colors.surfaceContainerLow,
    ),
  );
}

class _Lines extends CustomPainter {
  _Lines(
    this.p, {
    required this.small,
    required this.picked,
    required this.line,
    required this.bad,
    required this.grid,
    required this.axis,
    required this.ink,
    required this.surface,
  });

  final Projection p;
  final bool small;
  final int? picked;
  final Color line, bad, grid, axis, ink, surface;

  @override
  void paint(Canvas canvas, Size size) {
    final values = [...p.history, ...p.future];
    final top = values.fold<int>(1, max);
    // En la miniatura la forma importa más que el cero.
    final bottom = values.fold<int>(small ? top : 0, min);
    final span = max(1, top - bottom);
    final area = Rect.fromLTWH(4, 4, size.width - 8, size.height - 8);
    Offset at(int i) => Offset(
      values.length < 2
          ? area.center.dx
          : area.left + area.width * i / (values.length - 1),
      area.bottom - area.height * (values[i] - bottom) / span,
    );

    Paint stroke(Color color, [double width = 2]) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round;

    if (!small) {
      for (final v in [top, top ~/ 2, 0]) {
        final y = area.bottom - area.height * (v - bottom) / span;
        canvas.drawLine(
          Offset(area.left, y),
          Offset(area.right, y),
          stroke(v == 0 && bottom < 0 ? axis : grid, 1),
        );
      }
      final x = at(picked ?? p.history.length - 1).dx;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), stroke(axis, 1));
    }

    final today = p.history.length - 1;
    final past = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i <= today; i++) {
      past.lineTo(at(i).dx, at(i).dy);
    }
    canvas.drawPath(past, stroke(line));

    final ahead = p.runsOut == null ? line : bad;
    if (p.future.isNotEmpty) {
      final next = Path()..moveTo(at(today).dx, at(today).dy);
      for (var i = today + 1; i < values.length; i++) {
        next.lineTo(at(i).dx, at(i).dy);
      }
      // A trazos, porque todavía no ha pasado.
      for (final part in next.computeMetrics()) {
        for (var d = 0.0; d < part.length; d += 9) {
          canvas.drawPath(part.extractPath(d, d + 5), stroke(ahead));
        }
      }
    }

    void dot(Offset center, Color color) {
      canvas.drawCircle(center, 6, Paint()..color = surface);
      canvas.drawCircle(center, 4, Paint()..color = color);
    }

    if (!small) {
      for (final day in p.payments) {
        final c = at(day - 1);
        canvas.drawCircle(c, 4, Paint()..color = surface);
        canvas.drawCircle(c, 4, stroke(ink, 1.5));
      }
      dot(at(today), line);
      if (picked != null && picked != today) {
        dot(at(picked!), picked! > today ? ahead : line);
      }
    }
    if (p.future.isNotEmpty) dot(at(values.length - 1), ahead);
  }

  @override
  bool shouldRepaint(_Lines old) =>
      old.p != p || old.picked != picked || old.line != line;
}
