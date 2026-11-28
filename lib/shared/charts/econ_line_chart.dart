import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/engine/chart_series.dart';

/// Draws one or more [ChartSeries] as lines on the same chart, with a legend.
///
/// Style by role: the player's line is thick, targets are dashed. The legend
/// shows each line's name next to a sample of its style, so colour is never
/// the only way to tell lines apart.
class EconLineChart extends StatelessWidget {
  const EconLineChart({super.key, required this.series, this.height = 200, this.title});

  final List<ChartSeries> series;
  final double height;
  final String? title;

  static List<Color> _palette(ColorScheme s) => [s.primary, s.tertiary, s.secondary, s.error];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = _palette(scheme);
    final text = Theme.of(context).textTheme;

    LineChartBarData bar(int i, ChartSeries s) => LineChartBarData(
      spots: [for (final p in s.points) FlSpot(p.x, p.y)],
      color: s.role == SeriesRole.target ? scheme.outline : colors[i % colors.length],
      barWidth: s.role == SeriesRole.player ? 4 : 2.5,
      dashArray: s.role == SeriesRole.target || s.role == SeriesRole.reference ? [6, 4] : null,
      dotData: FlDotData(show: s.points.length <= 12),
      isCurved: false,
    );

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
          child: LineChart(
            LineChartData(
              lineBarsData: [for (var i = 0; i < series.length; i++) bar(i, series[i])],
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => FlLine(color: scheme.outlineVariant, strokeWidth: 1),
              ),
              borderData: FlBorderData(show: false),
              titlesData: const FlTitlesData(
                topTitles: AxisTitles(),
                rightTitles: AxisTitles(),
                leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 36)),
                bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: true, interval: 1)),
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
                  Container(
                    width: 16,
                    height: series[i].role == SeriesRole.player ? 4 : 2.5,
                    color: series[i].role == SeriesRole.target ? scheme.outline : colors[i % colors.length],
                  ),
                  const SizedBox(width: 6),
                  // Flexible lets long labels wrap instead of overflowing with large system fonts.
                  Flexible(
                    child: Text(
                      series[i].role == SeriesRole.target ? '${series[i].label} (target)' : series[i].label,
                      style: text.labelSmall,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
