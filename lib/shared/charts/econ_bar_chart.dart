import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/engine/chart_series.dart';

/// Stacked bar chart: one bar per x value, each series is a coloured slice.
/// Used for "how did I split my hours each day". The legend names each slice.
class EconBarChart extends StatelessWidget {
  const EconBarChart({super.key, required this.series, this.height = 200, this.title});

  final List<ChartSeries> series;
  final double height;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final colors = [scheme.primary, scheme.tertiary, scheme.secondary, scheme.error];
    final xs = {
      for (final s in series)
        for (final p in s.points) p.x,
    }.toList()..sort();

    BarChartGroupData group(double x) {
      var bottom = 0.0;
      final stack = <BarChartRodStackItem>[];
      for (var i = 0; i < series.length; i++) {
        final y = series[i].points.where((p) => p.x == x).fold(0.0, (sum, p) => sum + p.y);
        if (y > 0) stack.add(BarChartRodStackItem(bottom, bottom + y, colors[i % colors.length]));
        bottom += y;
      }
      return BarChartGroupData(
        x: x.round(),
        barRods: [
          BarChartRodData(
            toY: bottom,
            rodStackItems: stack,
            width: 18,
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(title!, style: text.titleSmall),
          ),
        SizedBox(
          height: height,
          child: BarChart(
            BarChartData(
              barGroups: [for (final x in xs) group(x)],
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => FlLine(color: scheme.outlineVariant, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              titlesData: const FlTitlesData(
                topTitles: AxisTitles(),
                rightTitles: AxisTitles(),
                leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 32)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            for (var i = 0; i < series.length; i++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 12, height: 12, color: colors[i % colors.length]),
                  const SizedBox(width: 6),
                  Flexible(child: Text(series[i].label, style: text.labelSmall)),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
