import 'dart:math' as math;

import '../../../core/engine/play_review.dart';
import 'bundle.dart';
import 'island.dart';
import 'trade_deal.dart';
import 'trade_rules.dart';
import 'trade_state.dart';
import 'two_island_trade_game.dart';

/// The best Specialise + Trade choice for a given "Alone" baseline.
class BestTrade {
  const BestTrade({required this.fishHoursA, required this.fishHoursB, required this.deal, required this.gain});

  final int fishHoursA;
  final int fishHoursB;
  final TradeDeal deal;

  /// Total fish + coconuts gained by both islands (the game's score).
  final int gain;
}

/// The "optimized answer" for Two-Island Trade.
///
/// There is no luck in this game, so we can try EVERYTHING: every way to split
/// each island's hours, and every trade. We keep the player's own "Alone"
/// baseline (that is what the score is measured against).
class TradeReviewer {
  const TradeReviewer();

  /// Tries every Specialise choice and every trade, and returns the one with
  /// the biggest total gain where BOTH islands end up better off than alone.
  /// Ties go to the fairest split (the island that gains least gains most).
  /// Returns null if no choice makes both islands better off.
  static BestTrade? best(TradeRules r, Bundle aloneA, Bundle aloneB) {
    BestTrade? best;
    var bestFairness = -1;
    for (var ha = 0; ha <= r.a.hours; ha++) {
      for (var hb = 0; hb <= r.b.hours; hb++) {
        final prodA = r.a.produce(ha), prodB = r.b.produce(hb);
        // A can only send the fish it caught; B only the coconuts it picked.
        for (var fish = 0; fish <= prodA.fish; fish++) {
          for (var coconuts = 0; coconuts <= prodB.coconuts; coconuts++) {
            final deal = TradeDeal(fishFromA: fish, coconutsFromB: coconuts);
            final finalA = deal.finalA(prodA), finalB = deal.finalB(prodB);
            if (!finalA.dominates(aloneA) || !finalB.dominates(aloneB)) continue;
            final gainA = finalA.minus(aloneA).total, gainB = finalB.minus(aloneB).total;
            final gain = gainA + gainB;
            final fairness = math.min(gainA, gainB);
            if (best == null || gain > best.gain || (gain == best.gain && fairness > bestFairness)) {
              best = BestTrade(fishHoursA: ha, fishHoursB: hb, deal: deal, gain: gain);
              bestFairness = fairness;
            }
          }
        }
      }
    }
    return best;
  }

  static String _hours(Island i, int fishHours) => '${i.name}: fish ${fishHours}h, coconuts ${i.hours - fishHours}h';

  PlayReview review(List<TradeState> history) {
    final s = history.last;
    final r = s.rules;
    final aloneA = s.autarkyA, aloneB = s.autarkyB;

    // Without an "Alone" baseline there is nothing to compare (the game always
    // has one at the end, but be safe).
    if (aloneA == null || aloneB == null) {
      return PlayReview(
        gameId: TwoIslandTradeGame.id,
        yourScore: 0,
        bestScore: 0,
        howBestWasFound: 'The game ended before the islands planned their day alone.',
        bestPlan: '',
        steps: const [],
        tips: const ['Play all four steps: Alone, Specialise, Trade and Review.'],
        lesson: '',
      );
    }

    final b = best(r, aloneA, aloneB);
    final yourScore = TwoIslandTradeGame.score(s);
    final cheapFish = r.a.opportunityCostOfFish <= r.b.opportunityCostOfFish ? r.a : r.b;
    final cheapCoconuts = cheapFish == r.a ? r.b : r.a;
    final low = formatAmount(r.lowTerms), high = formatAmount(r.highTerms);

    final steps = <ReviewStep>[
      ReviewStep(
        label: 'Alone',
        yourMove: '${_hours(r.a, s.autarkyHoursA ?? 0)}; ${_hours(r.b, s.autarkyHoursB ?? 0)}',
        bestMove: 'Keep your baseline: the score is measured from it.',
        note: 'Alone: ${r.a.name} $aloneA, ${r.b.name} $aloneB.',
        matchedBest: true,
      ),
      if (b != null)
        ReviewStep(
          label: 'Specialise',
          yourMove: s.prodHoursA == null
              ? 'Not played'
              : '${_hours(r.a, s.prodHoursA!)}; ${_hours(r.b, s.prodHoursB!)}',
          bestMove: '${_hours(r.a, b.fishHoursA)}; ${_hours(r.b, b.fishHoursB)}',
          note:
              '${cheapFish.name} gives up only ${formatAmount(cheapFish.opportunityCostOfFish)} coconut per fish, '
              'so it should fish. ${cheapCoconuts.name} gives up only '
              '${formatAmount(cheapCoconuts.opportunityCostOfCoconut)} fish per coconut, so it should pick coconuts.',
          matchedBest: s.prodHoursA == b.fishHoursA && s.prodHoursB == b.fishHoursB,
        ),
      if (b != null)
        ReviewStep(
          label: 'Trade',
          yourMove: s.deal == null
              ? 'No trade'
              : '${s.deal!.fishFromA} fish for ${s.deal!.coconutsFromB} coconuts '
                    '(${formatAmount(s.deal!.termsOfTrade)} coconut per fish)',
          bestMove:
              '${b.deal.fishFromA} fish for ${b.deal.coconutsFromB} coconuts '
              '(${formatAmount(b.deal.termsOfTrade)} coconut per fish)',
          note: 'A fair price is between $low and $high coconuts per fish — between the two opportunity costs.',
          matchedBest: yourScore >= b.gain,
        ),
    ];

    final tips = <String>[];
    // The idea behind the player's biggest mistake (null = no mistake found).
    String? lesson;
    if (b != null) {
      if (s.prodHoursA != null && s.prodHoursB != null) {
        // Fishing hours now and alone, for the island that should fish and the one that should pick coconuts.
        int now(Island i) => i == r.a ? s.prodHoursA! : s.prodHoursB!;
        int alone(Island i) => (i == r.a ? s.autarkyHoursA : s.autarkyHoursB) ?? 0;
        final rightWay = now(cheapFish) >= alone(cheapFish) && now(cheapCoconuts) <= alone(cheapCoconuts);
        if (!rightWay) {
          lesson =
              'Comparative advantage: what matters is what each island GIVES UP to make something, not '
              'how fast it is. Even the island that is slower at everything is the cheaper maker of one good.';
          tips.add(
            'Specialise by COMPARATIVE advantage: ${cheapFish.name} should fish more and '
            '${cheapCoconuts.name} should pick more coconuts — even though ${r.a.name} is faster at both.',
          );
        } else if (s.prodHoursA != b.fishHoursA || s.prodHoursB != b.fishHoursB) {
          lesson ??=
              'Specialisation grows the pie: when each island makes only what it gives up least for, '
              'together they make more in total, so there is more to share.';
          tips.add(
            'You specialised the right way, but not all the way. Making more of what each island is '
            'relatively best at makes the "pie" bigger before you share it.',
          );
        }
      }
      final deal = s.deal;
      if (deal != null && deal.fishFromA > 0 && !r.isFairPrice(deal.termsOfTrade)) {
        lesson ??=
            'Terms of trade: a trade helps both sides only if the price lies between their two '
            'opportunity costs. Outside that range one island pays more than making the good itself.';
        tips.add(
          'Your price of ${formatAmount(deal.termsOfTrade)} coconut per fish was outside the fair range '
          '($low–$high), so one island lost out. Pick a price between the two opportunity costs.',
        );
      }
      if (!s.aBetterOff || !s.bBetterOff) {
        lesson ??=
            'Voluntary trade must be win-win: if one side ends up worse off than alone, it would '
            'simply refuse to trade.';
        tips.add(
          'Check both baskets before you trade: each island needs at least as much of BOTH goods as '
          'alone, and more of one.',
        );
      }
      if (tips.isEmpty && yourScore < b.gain) {
        tips.add('Your trade worked! Specialising further would have left even more to share.');
      }
      if (tips.isEmpty) tips.add('You found the best possible answer. Try Hard, where there are no hints!');
    } else {
      tips.add('With this "Alone" plan no trade could help both islands. Try a more balanced plan alone.');
    }

    return PlayReview(
      gameId: TwoIslandTradeGame.id,
      yourScore: yourScore,
      bestScore: b?.gain.toDouble() ?? yourScore,
      howBestWasFound:
          'There is no luck in this game, so we tried every way to split both islands\' hours and '
          'every possible trade, starting from your own "Alone" plan.',
      bestPlan: b == null
          ? 'No trade beats this baseline.'
          : '${_hours(r.a, b.fishHoursA)} and ${_hours(r.b, b.fishHoursB)}. Then ${r.a.name} sends '
                '${b.deal.fishFromA} fish and ${r.b.name} sends ${b.deal.coconutsFromB} coconuts. '
                'Both islands gain ${b.gain} items in total.',
      steps: steps,
      tips: tips,
      lesson:
          lesson ??
          'Comparative advantage: what matters is what each island GIVES UP to make something, not '
              'how fast it is. Specialise in your cheapest good, then trade at a fair price — both sides win.',
    );
  }
}
