import 'activity.dart';
import 'island_rules.dart';

/// Something you could have had instead, e.g. "12 water".
class ForgoneOption {
  const ForgoneOption(this.activity, this.amount);

  final Activity activity;
  final int amount;

  @override
  String toString() => '$amount ${activity.produces}';
}

/// Works out the **opportunity cost** of each choice: what the same hours
/// would have produced if spent on something else.
///
/// Economics idea: the real cost of anything is the best thing you gave up
/// to get it. Hours spent fishing are hours NOT spent collecting water.
class OpportunityCostCalculator {
  const OpportunityCostCalculator();

  /// For every activity with hours > 0, the alternatives those hours could
  /// have produced, biggest amount first (the first one is the "best alternative").
  Map<Activity, List<ForgoneOption>> forgone(Map<Activity, int> hours, IslandRules rules) {
    final result = <Activity, List<ForgoneOption>>{};
    for (final chosen in Activity.values) {
      final h = hours[chosen] ?? 0;
      if (h <= 0) continue;
      final options = [
        for (final other in Activity.values)
          if (other != chosen) ForgoneOption(other, h * rules.ratePerHour(other)),
      ]..sort((a, b) => b.amount.compareTo(a.amount));
      result[chosen] = options;
    }
    return result;
  }

  /// A sentence like "Your 4 hours fishing cost you 12 water (or 8 wood, 4 shelter)."
  String describe(Activity chosen, int hours, List<ForgoneOption> options) {
    final best = options.first;
    final rest = options.skip(1).join(', ');
    final hourWord = hours == 1 ? 'hour' : 'hours';
    final restText = rest.isEmpty ? '' : ' (or $rest)';
    return 'Your $hours $hourWord ${chosen.label.toLowerCase()} cost you $best$restText.';
  }
}
