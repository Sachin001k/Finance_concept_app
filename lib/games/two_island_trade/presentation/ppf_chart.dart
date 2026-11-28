import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../domain/bundle.dart';
import '../domain/island.dart';

/// The shape of a dot on the frontier chart. Each dot has its own shape AND
/// colour, so you can tell them apart without relying on colour.
enum PpfDotShape { circle, square, cross }

/// One labelled basket drawn as a dot, e.g. "Alone" at (24 fish, 12 coconuts).
class PpfDot {
  const PpfDot({required this.label, required this.bundle, required this.shape});

  final String label;
  final Bundle bundle;
  final PpfDotShape shape;
}

/// A production possibility frontier (PPF) for one island.
///
/// The straight line joins "all coconuts" (0, maxCoconuts) and "all fish"
/// (maxFish, 0): every basket the island can make on its own. A dot ON the
/// line is something it can make alone; a dot OUTSIDE the line (up and to the
/// right) is only reachable through trade.
class PpfChart extends StatelessWidget {
  const PpfChart({super.key, required this.island, required this.dots, this.height = 180});

  final Island island;
  final List<PpfDot> dots;
  final double height;

  Color _dotColor(ColorScheme scheme, PpfDotShape shape) => switch (shape) {
    PpfDotShape.circle => scheme.secondary,
    PpfDotShape.square => scheme.tertiary,
    PpfDotShape.cross => scheme.error,
  };

  FlDotPainter _painter(ColorScheme scheme, PpfDotShape shape) {
    final color = _dotColor(scheme, shape);
    return switch (shape) {
      PpfDotShape.circle => FlDotCirclePainter(radius: 7, color: color, strokeWidth: 2, strokeColor: scheme.surface),
      PpfDotShape.square => FlDotSquarePainter(size: 13, color: color, strokeWidth: 2, strokeColor: scheme.surface),
      PpfDotShape.cross => FlDotCrossPainter(size: 16, width: 4, color: color),
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    // Leave a little room around the line and dots so nothing sits on the edge.
    final maxX = [island.maxFish, for (final d in dots) d.bundle.fish].reduce(math.max) * 1.15;
    final maxY = [island.maxCoconuts, for (final d in dots) d.bundle.coconuts].reduce(math.max) * 1.15;

    final frontier = LineChartBarData(
      spots: [FlSpot(0, island.maxCoconuts.toDouble()), FlSpot(island.maxFish.toDouble(), 0)],
      color: scheme.primary,
      barWidth: 3,
      dotData: const FlDotData(show: false),
      belowBarData: BarAreaData(show: true, color: scheme.primary.withValues(alpha: 0.10)),
    );

    LineChartBarData dotBar(PpfDot d) => LineChartBarData(
      spots: [FlSpot(d.bundle.fish.toDouble(), d.bundle.coconuts.toDouble())],
      barWidth: 0,
      color: _dotColor(scheme, d.shape),
      dotData: FlDotData(show: true, getDotPainter: (_, _, _, _) => _painter(scheme, d.shape)),
    );

    return Semantics(
      label:
          '${island.name} frontier: from ${island.maxCoconuts} coconuts to ${island.maxFish} fish. '
          '${dots.map((d) => '${d.label}: ${d.bundle}').join('. ')}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: height,
            child: LineChart(
              LineChartData(
                minX: 0,
                minY: 0,
                maxX: maxX,
                maxY: maxY,
                lineTouchData: const LineTouchData(enabled: false),
                lineBarsData: [frontier, for (final d in dots) dotBar(d)],
                gridData: FlGridData(
                  getDrawingHorizontalLine: (_) => FlLine(color: scheme.outlineVariant, strokeWidth: 1),
                  getDrawingVerticalLine: (_) => FlLine(color: scheme.outlineVariant, strokeWidth: 1),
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
                    axisNameWidget: Text('Coconuts', style: text.labelSmall),
                    sideTitles: const SideTitles(showTitles: true, reservedSize: 32),
                  ),
                  bottomTitles: AxisTitles(
                    axisNameWidget: Text('Fish', style: text.labelSmall),
                    sideTitles: const SideTitles(showTitles: true, reservedSize: 24),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          // Legend: a sample of each mark next to its name (shape + words, not just colour).
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              _LegendItem(
                sample: Container(width: 18, height: 3, color: scheme.primary),
                label: 'Can make alone',
              ),
              for (final d in dots)
                _LegendItem(
                  sample: _ShapeSample(shape: d.shape, color: _dotColor(scheme, d.shape)),
                  label: '${d.label} (${d.bundle.fish} fish, ${d.bundle.coconuts} coconuts)',
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.sample, required this.label});

  final Widget sample;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      sample,
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: Theme.of(context).textTheme.labelSmall)),
    ],
  );
}

/// A small picture of a dot shape for the legend.
class _ShapeSample extends StatelessWidget {
  const _ShapeSample({required this.shape, required this.color});

  final PpfDotShape shape;
  final Color color;

  @override
  Widget build(BuildContext context) => switch (shape) {
    PpfDotShape.circle => Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
    PpfDotShape.square => Container(width: 12, height: 12, color: color),
    PpfDotShape.cross => Icon(Icons.close, size: 16, color: color),
  };
}
