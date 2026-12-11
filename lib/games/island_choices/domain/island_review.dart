import 'dart:math' as math;

import '../../../core/engine/play_review.dart';
import 'activity.dart';
import 'island_choices_game.dart';
import 'island_rules.dart';
import 'island_state.dart';

/// Supplies at the end of a day in the search for the best plan.
class _Stock {
  const _Stock(this.food, this.water, this.wood, this.shelter, this.parent, this.hours);

  final int food;
  final int water;
  final int wood;
  final int shelter;

  /// The stock the day started from, and the hours used that day (to rebuild the plan).
  final _Stock? parent;
  final Map<Activity, int>? hours;
}

/// The best 7-day plan found, and its score.
class BestIslandPlan {
  const BestIslandPlan({required this.days, required this.score});

  /// Hours for each day, day 1 first.
  final List<Map<Activity, int>> days;
  final double score;
}

/// The "optimized answer" for Island Choices.
///
/// We replay the island with the SAME night events the player had (storms,
/// rain, good catches) and search every way to split the hours, day by day,
/// for the plan with the highest score that survives every night.
class IslandReviewer {
  const IslandReviewer();

  /// The night events the player had: one per day (null = quiet night).
  /// Days after the game ended (if the player ran out early) count as quiet.
  static List<String?> nightsOf(IslandState end) {
    final r = end.rules;
    return [for (var day = 1; day <= r.days; day++) day <= end.log.length ? end.log[day - 1].eventId : null];
  }

  /// Searches for the best plan for [nights].
  ///
  /// How: start from the first morning's supplies. Each day, try every legal
  /// split of the hours from every supply level reached so far, and apply the
  /// night (event, then eating). Plans that run out are dropped. To keep the
  /// search small:
  ///  • shelter is never built above the safe level (an extra point of shelter
  ///    costs 2 hours for 2 points, while 2 hours of water give 6 points), and
  ///    wood is only gathered for that shelter;
  ///  • if two plans end a day with the same wood and shelter, and one has at
  ///    least as much food AND water, the other can never do better, so we drop it.
  /// At the end the score is days × 10 + food + water + 2 × shelter.
  static BestIslandPlan? bestPlan(IslandRules r, List<String?> nights) {
    final maxShelter = math.max(r.startShelter, r.safeShelter);

    var frontier = [_Stock(r.startFood, r.startWater, r.startWood, r.startShelter, null, null)];

    for (var day = 0; day < r.days; day++) {
      final night = day < nights.length ? nights[day] : null;
      final reached = <String, _Stock>{};

      for (final s in frontier) {
        // Wood worth gathering today: only what is still needed to reach the safe shelter.
        final woodNeeded = math.max(0, (maxShelter - s.shelter) * r.buildWoodCost - s.wood);
        final maxWoodHours = r.woodRate <= 0 ? 0 : (woodNeeded / r.woodRate).ceil();
        for (var wood = 0; wood <= math.min(maxWoodHours, r.hoursPerDay); wood++) {
          final woodNow = s.wood + wood * r.woodRate;
          final maxBuild = math.min(
            r.buildWoodCost <= 0 ? r.hoursPerDay : woodNow ~/ r.buildWoodCost,
            r.buildRate <= 0 ? 0 : ((maxShelter - s.shelter) / r.buildRate).ceil(),
          );
          for (var build = 0; build <= math.min(maxBuild, r.hoursPerDay - wood); build++) {
            final free = r.hoursPerDay - wood - build;
            for (var fish = 0; fish <= free; fish++) {
              final water = free - fish;
              // (1) produce, (2) build.
              var food = s.food + fish * r.fishRate;
              var drink = s.water + water * r.waterRate;
              final woodLeft = woodNow - build * r.buildWoodCost;
              final shelter = s.shelter + build * r.buildRate;
              // (3) the night event the player had.
              if (night == 'storm' && shelter < r.safeShelter) {
                food -= r.stormLoss;
                drink -= r.stormLoss;
              } else if (night == 'rain') {
                drink += r.rainWater;
              } else if (night == 'good_catch') {
                food += r.goodCatchFood;
              }
              // (4) eat and drink; (5) running out ends the plan.
              food -= r.needFood;
              drink -= r.needWater;
              if (food < 0 || drink < 0) continue;

              final key = '$food,$drink,$woodLeft,$shelter';
              reached.putIfAbsent(
                key,
                () => _Stock(food, drink, woodLeft, shelter, s, {
                  Activity.fish: fish,
                  Activity.collectWater: water,
                  Activity.gatherWood: wood,
                  Activity.build: build,
                }),
              );
            }
          }
        }
      }
      if (reached.isEmpty) return null;
      frontier = _dropDominated(reached.values);
    }

    // Best final score (wood left over scores nothing).
    _Stock? best;
    double bestScore = -1;
    for (final s in frontier) {
      final score = (r.days * 10 + s.food + s.water + 2 * s.shelter).toDouble();
      if (score > bestScore) {
        best = s;
        bestScore = score;
      }
    }
    final days = <Map<Activity, int>>[];
    // Walk back from the best end-of-game stock to day 1 to rebuild the plan.
    for (var s = best; s != null && s.hours != null; s = s.parent) {
      days.insert(0, s.hours!);
    }
    return BestIslandPlan(days: days, score: bestScore);
  }

  /// Keeps only stocks that no other stock (with the same wood and shelter)
  /// beats on both food and water.
  static List<_Stock> _dropDominated(Iterable<_Stock> all) {
    final groups = <String, List<_Stock>>{};
    for (final s in all) {
      groups.putIfAbsent('${s.wood},${s.shelter}', () => []).add(s);
    }
    final kept = <_Stock>[];
    for (final g in groups.values) {
      // Most food first; keep a stock only if it has more water than every stock before it.
      g.sort((x, y) => y.food != x.food ? y.food - x.food : y.water - x.water);
      var mostWater = -1 << 30;
      for (final s in g) {
        if (s.water > mostWater) {
          kept.add(s);
          mostWater = s.water;
        }
      }
    }
    return kept;
  }

  static String _plan(Map<Activity, int> h) => [
    for (final a in Activity.values)
      if ((h[a] ?? 0) > 0) '${a.label} ${h[a]}h',
  ].join(' · ');

  static String _night(String? id, IslandRules r) => switch (id) {
    'storm' => 'Storm at night (−${r.stormLoss} food and water without a shelter of ${r.safeShelter})',
    'rain' => 'Rain at night (+${r.rainWater} water)',
    'good_catch' => 'Good catch at night (+${r.goodCatchFood} food)',
    _ => 'Quiet night',
  };

  PlayReview review(List<IslandState> history) {
    final end = history.last;
    final r = end.rules;
    final nights = nightsOf(end);
    final best = bestPlan(r, nights);
    final yourScore = IslandChoicesGame.score(end);
    final bestScore = best == null ? yourScore : math.max(best.score, yourScore);

    final steps = <ReviewStep>[
      for (var day = 1; day <= r.days; day++)
        ReviewStep(
          label: 'Day $day',
          yourMove: day <= end.log.length ? _plan(end.log[day - 1].hours) : 'Out of supplies',
          bestMove: best == null || day > best.days.length ? '—' : _plan(best.days[day - 1]),
          note: _night(nights[day - 1], r),
          matchedBest:
              best != null &&
              day <= end.log.length &&
              day <= best.days.length &&
              Activity.values.every((a) => (end.log[day - 1].hours[a] ?? 0) == (best.days[day - 1][a] ?? 0)),
        ),
    ];

    // Totals for the tips.
    int total(List<Map<Activity, int>> days, Activity a) => days.fold(0, (sum, d) => sum + (d[a] ?? 0));
    final yourDays = [for (final d in end.log) d.hours];
    final yourFish = total(yourDays, Activity.fish), bestFish = best == null ? 0 : total(best.days, Activity.fish);
    final yourWood = total(yourDays, Activity.gatherWood);
    final bestBuild = best == null ? 0 : total(best.days, Activity.build);
    var stormsHit = 0;
    for (final d in end.log) {
      if (d.eventId == 'storm') stormsHit++;
    }

    final tips = <String>[];
    if (end.status == IslandStatus.lost) {
      tips.add(
        'You ran out on day ${end.day}. Every night you eat ${r.needFood} food and drink ${r.needWater} water: '
        'check the "after tonight" numbers before you end the day.',
      );
    }
    if (stormsHit > 0 && bestBuild > 0) {
      tips.add(
        'Storms hit you $stormsHit time${stormsHit == 1 ? '' : 's'} without a strong shelter, costing '
        '${stormsHit * r.stormLoss} food and ${stormsHit * r.stormLoss} water. Building a shelter of '
        '${r.safeShelter} early is an investment that pays back.',
      );
    }
    if (end.shelter >= r.safeShelter && bestBuild == 0) {
      tips.add(
        'This time few storms came, so the shelter cost more hours than it saved. It is still good '
        'insurance — the risk was real when you chose it.',
      );
    }
    if (best != null && yourFish > bestFish + 2) {
      tips.add(
        'You fished ${yourFish}h; the best plan fished ${bestFish}h — just enough to eat. Spare hours on '
        'water earn ${r.waterRate} points an hour instead of ${r.fishRate}.',
      );
    }
    final unusedWood = end.wood;
    if (unusedWood > 0 && yourWood > 0) {
      tips.add('You ended with $unusedWood unused wood. Gather only the wood you will build with.');
    }
    if (tips.isEmpty) {
      tips.add(
        yourScore >= bestScore
            ? 'You found the best possible plan for this weather!'
            : 'Close! Compare your days with the best plan to see where the extra points came from.',
      );
    }

    return PlayReview(
      gameId: IslandChoicesGame.id,
      yourScore: yourScore,
      bestScore: bestScore,
      howBestWasFound:
          'We replayed your island with the same night events you had and searched every way to split '
          'the ${r.hoursPerDay} hours each day, keeping the plan with the highest score that never runs out.',
      bestPlan: best == null
          ? 'No plan could survive this weather.'
          : 'Score ${best.score.round()}: fish just enough to eat each night'
                '${bestBuild > 0 ? ', build a shelter of ${r.safeShelter} before the storms' : ''}, '
                'and spend every other hour collecting water (the best points per hour).',
      steps: steps,
      tips: tips,
      // The lesson matches the player's biggest mistake, checked in order of
      // how much it cost them.
      lesson: end.status == IslandStatus.lost
          ? 'Scarcity: you have only ${r.hoursPerDay} hours a day, but needs come every night. Meet the '
                'needs first (food and water), and only then spend spare hours on extras.'
          : stormsHit > 0 && bestBuild > 0
          ? 'Investment: hours spent building a shelter earn nothing today, but protect everything you '
                'make later. Giving up a little now to gain more later is what investing means.'
          : best != null && yourFish > bestFish + 2
          ? 'Opportunity cost: each extra hour of fishing cost you an hour of water, worth more points. '
                'The real cost of a choice is the best thing you gave up for it.'
          : unusedWood > 0 && yourWood > 0
          ? 'Wasted resources: the hours spent on wood you never used are gone for good. Make only what '
                'you will actually use — every hour has another use.'
          : 'Opportunity cost: an hour spent fishing is an hour NOT spent collecting water. The best plan '
                'gives each hour to whatever is worth most at that moment — first survival, then score.',
    );
  }
}
