/// One (x, y) point on a chart, e.g. (day 3, food 12).
class ChartPoint {
  const ChartPoint(this.x, this.y);
  final double x;
  final double y;
}

/// Which kind of chart a series should be drawn on.
enum ChartKind { line, bar, scatter }

/// What a series means, so the UI can style it (the player's choice stands out,
/// targets are dashed, and so on).
enum SeriesRole { primary, secondary, player, target, reference }

/// A named list of points that the game hands to the UI to draw.
///
/// This is plain data, not a Flutter widget, so the game logic stays pure Dart.
class ChartSeries {
  const ChartSeries({
    required this.id,
    required this.label,
    required this.points,
    this.kind = ChartKind.line,
    this.role = SeriesRole.primary,
    this.group = 'main',
  });

  final String id;
  final String label;
  final List<ChartPoint> points;
  final ChartKind kind;
  final SeriesRole role;

  /// Series with the same group are drawn on the same chart.
  final String group;
}
