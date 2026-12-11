import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

/// A straight market line "quantity = start + slope × price", never below 0.
///
/// Demand Qd = a − b·P is `StraightLine(a, -b)`; supply Qs = c + d·P is
/// `StraightLine(c, d)`.
class StraightLine {
  const StraightLine(this.start, this.slope);

  /// Quantity when the price is 0.
  final double start;

  /// Change in quantity for every ₹1 of price (negative for demand).
  final double slope;

  /// The quantity at [price], before clamping at 0.
  double rawAt(double price) => start + slope * price;
}

/// The classic supply-and-demand picture (DESIGN.md §7.2).
///
/// Economists draw **price going up** and **quantity going across**, so:
/// * the demand line slopes down (dearer fruit → fewer buyers),
/// * the supply line slopes up (dearer fruit → more sellers),
/// * a flat line marks the player's price, and a thick bar on it shows the
///   gap between buyers and sellers (the shortage or surplus),
/// * a dot marks the equilibrium, where the lines cross.
///
/// Lines differ by pattern as well as colour (demand solid, supply dashed,
/// old lines dotted), and the legend names each one.
class SupplyDemandChart extends StatelessWidget {
  const SupplyDemandChart({
    super.key,
    required this.demand,
    required this.supply,
    required this.minPrice,
    required this.maxPrice,
    this.playerPrice,
    this.equilibriumPrice,
    this.equilibriumQuantity,
    this.showEquilibrium = true,
    this.equilibriumLabel = 'Equilibrium',
    this.showGap = true,
    this.oldDemand,
    this.oldSupply,
    this.height = 240,
  });

  final StraightLine demand;
  final StraightLine supply;
  final double minPrice;
  final double maxPrice;

  /// The price the player is thinking about (null = don't draw the line).
  final double? playerPrice;

  /// Where the lines cross. Only drawn when [showEquilibrium] is true.
  final double? equilibriumPrice;
  final double? equilibriumQuantity;
  final bool showEquilibrium;

  /// Legend name for the dot, e.g. "Last round's equilibrium" on Hard.
  final String equilibriumLabel;

  /// Draw the shortage/surplus bar on the player's price line?
  final bool showGap;

  /// The lines before today's news, drawn dotted so the shift is visible.
  final StraightLine? oldDemand;
  final StraightLine? oldSupply;

  final double height;

  /// The two end points of [line] between minPrice and maxPrice, skipping the
  /// part where the quantity would be below 0. Spots are (quantity, price).
  List<FlSpot> _spots(StraightLine line) {
    var lo = minPrice;
    var hi = maxPrice;
    if (line.slope != 0) {
      // The price where the line hits quantity 0.
      final zero = -line.start / line.slope;
      if (line.slope < 0) hi = math.min(hi, zero);
      if (line.slope > 0) lo = math.max(lo, zero);
    } else if (line.start < 0) {
      return const [];
    }
    if (hi < lo) return const [];
    final spots = [FlSpot(line.rawAt(lo), lo), FlSpot(line.rawAt(hi), hi)];
    spots.sort((p, q) => p.x.compareTo(q.x));
    return spots;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final demandColor = scheme.primary;
    final supplyColor = scheme.tertiary;
    final priceColor = scheme.secondary;
    final gapColor = scheme.error;
    final dotColor = scheme.onSurface;

    // How wide the quantity axis must be: the biggest quantity on any line,
    // rounded up to the next 10.
    double widest(StraightLine? l) =>
        l == null ? 0 : math.max(math.max(0, l.rawAt(minPrice)), math.max(0, l.rawAt(maxPrice))).toDouble();
    final maxQ = [widest(demand), widest(supply), widest(oldDemand), widest(oldSupply), 10.0].reduce(math.max);
    final maxX = (maxQ / 10).ceil() * 10.0;

    LineChartBarData line(List<FlSpot> spots, Color color, {List<int>? dash, double width = 3}) => LineChartBarData(
      spots: spots,
      color: color,
      barWidth: width,
      dashArray: dash,
      dotData: const FlDotData(show: false),
    );

    final bars = <LineChartBarData>[
      if (oldDemand != null) line(_spots(oldDemand!), scheme.outline, dash: [2, 4], width: 2),
      if (oldSupply != null) line(_spots(oldSupply!), scheme.outline, dash: [2, 4], width: 2),
      line(_spots(demand), demandColor),
      line(_spots(supply), supplyColor, dash: [8, 5]),
    ];

    // The gap at the player's price: from the smaller quantity to the bigger one.
    final p = playerPrice;
    if (p != null && showGap) {
      final qd = math.max(0, demand.rawAt(p)).toDouble();
      final qs = math.max(0, supply.rawAt(p)).toDouble();
      if ((qd - qs).abs() > 0.01) {
        bars.add(line([FlSpot(math.min(qd, qs), p), FlSpot(math.max(qd, qs), p)], gapColor, width: 8));
      }
    }

    final eqP = equilibriumPrice;
    final eqQ = equilibriumQuantity;
    final showDot = showEquilibrium && eqP != null && eqQ != null && eqP >= minPrice && eqP <= maxPrice;
    if (showDot) {
      bars.add(
        LineChartBarData(
          spots: [FlSpot(eqQ, eqP)],
          barWidth: 0,
          color: dotColor,
          dotData: FlDotData(
            getDotPainter: (spot, percent, bar, index) =>
                FlDotCirclePainter(radius: 7, color: dotColor, strokeColor: scheme.surface, strokeWidth: 2),
          ),
        ),
      );
    }

    final description = StringBuffer('Supply and demand chart.');
    if (p != null) description.write(' Your price is ₹${p.round()}.');
    if (showDot) description.write(' The lines cross at ₹${eqP.round()} and ${eqQ.round()} kilos.');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: description.toString(),
          child: SizedBox(
            height: height,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: maxX,
                minY: 0,
                maxY: maxPrice,
                lineBarsData: bars,
                lineTouchData: const LineTouchData(enabled: false),
                clipData: const FlClipData.all(),
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    if (p != null)
                      HorizontalLine(
                        y: p,
                        color: priceColor,
                        strokeWidth: 2,
                        label: HorizontalLineLabel(
                          show: true,
                          alignment: Alignment.topRight,
                          style: text.labelMedium?.copyWith(color: priceColor, fontWeight: FontWeight.bold),
                          labelResolver: (l) => 'Your price ₹${l.y.round()}',
                        ),
                      ),
                  ],
                ),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(color: scheme.outlineVariant, strokeWidth: 1),
                ),
                borderData: FlBorderData(
                  show: true,
                  border: Border(
                    left: BorderSide(color: scheme.outline),
                    bottom: BorderSide(color: scheme.outline),
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    axisNameWidget: Text('Price (₹)', style: text.labelSmall),
                    axisNameSize: 20,
                    sideTitles: const SideTitles(showTitles: true, reservedSize: 32, interval: 10),
                  ),
                  bottomTitles: AxisTitles(
                    axisNameWidget: Text('Kilos of fruit', style: text.labelSmall),
                    axisNameSize: 20,
                    sideTitles: SideTitles(showTitles: true, reservedSize: 24, interval: maxX > 100 ? 20 : 10),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            _LegendItem(label: 'Demand (buyers)', color: demandColor, sample: _Sample.solid),
            _LegendItem(label: 'Supply (sellers)', color: supplyColor, sample: _Sample.dashed),
            if (p != null) _LegendItem(label: 'Your price', color: priceColor, sample: _Sample.solid),
            if (p != null && showGap)
              _LegendItem(label: 'Gap (shortage or surplus)', color: gapColor, sample: _Sample.thick),
            if (showDot) _LegendItem(label: equilibriumLabel, color: dotColor, sample: _Sample.dot),
            if (oldDemand != null || oldSupply != null)
              _LegendItem(label: 'Before the news', color: scheme.outline, sample: _Sample.dotted),
          ],
        ),
      ],
    );
  }
}

enum _Sample { solid, dashed, dotted, thick, dot }

/// One legend entry: a little drawing of the line style plus its name.
class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.label, required this.color, required this.sample});

  final String label;
  final Color color;
  final _Sample sample;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(size: const Size(24, 12), painter: _SamplePainter(color, sample)),
        const SizedBox(width: 6),
        Flexible(child: Text(label, style: Theme.of(context).textTheme.labelSmall)),
      ],
    );
  }
}

class _SamplePainter extends CustomPainter {
  _SamplePainter(this.color, this.sample);

  final Color color;
  final _Sample sample;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final paint = Paint()
      ..color = color
      ..strokeWidth = sample == _Sample.thick ? 6 : 3;
    switch (sample) {
      case _Sample.dot:
        canvas.drawCircle(Offset(size.width / 2, y), 5, paint);
      case _Sample.solid || _Sample.thick:
        canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      case _Sample.dashed || _Sample.dotted:
        final (on, off) = sample == _Sample.dashed ? (7.0, 4.0) : (2.0, 3.0);
        for (var x = 0.0; x < size.width; x += on + off) {
          canvas.drawLine(Offset(x, y), Offset(math.min(x + on, size.width), y), paint);
        }
    }
  }

  @override
  bool shouldRepaint(_SamplePainter old) => old.color != color || old.sample != sample;
}
