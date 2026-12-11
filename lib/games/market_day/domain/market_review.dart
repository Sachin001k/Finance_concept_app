import '../../../core/engine/play_review.dart';
import 'market_curves.dart';
import 'market_day_game.dart';
import 'market_state.dart';

/// The "optimized answer" for Market Day.
///
/// Each round the best price is simply the whole-rupee price with the highest
/// balance score in THAT round's market (news included). Because the market
/// of each round is saved in the history, this is exact.
class MarketReviewer {
  const MarketReviewer();

  /// The whole-rupee price with the best balance score in [m].
  /// Economics: the closest price to the equilibrium P* = (a − c) / (b + d),
  /// where buyers want exactly as much as sellers bring.
  static int bestPrice(MarketCurves m, int minPrice, int maxPrice) {
    var best = minPrice;
    var bestBalance = -1.0;
    for (var p = minPrice; p <= maxPrice; p++) {
      final balance = MarketDayGame.balanceScore(m.quantityDemanded(p.toDouble()), m.quantitySupplied(p.toDouble()));
      // Ties go to the price nearer the equilibrium.
      final nearer = (p - m.equilibriumPrice).abs() < (best - m.equilibriumPrice).abs();
      if (balance > bestBalance + 1e-9 || ((balance - bestBalance).abs() <= 1e-9 && nearer)) {
        best = p;
        bestBalance = balance;
      }
    }
    return best;
  }

  PlayReview review(List<MarketState> history) {
    final end = history.last;
    final r = end.rules;
    final steps = <ReviewStep>[];
    var bestTotal = 0.0;
    var tooHigh = 0, tooLow = 0, missedAfterNews = 0;
    String? newsExample;

    for (var i = 0; i < end.results.length; i++) {
      final played = end.results[i];
      // history[i] is the market the player saw at the start of round i + 1.
      final before = i < history.length ? history[i] : end;
      final m = before.market;
      final best = bestPrice(m, r.minPrice, r.maxPrice);
      final bestBalance = MarketDayGame.balanceScore(
        m.quantityDemanded(best.toDouble()),
        m.quantitySupplied(best.toDouble()),
      );
      bestTotal += bestBalance;

      final matched = played.balance >= bestBalance - 1e-9;
      if (!matched) {
        if (played.price > best) tooHigh++;
        if (played.price < best) tooLow++;
      }

      String? note;
      final news = before.newShock;
      if (news != null) {
        note = 'News: ${news.title}. The balance price moved to ₹${m.equilibriumPrice.round()}.';
        if (!matched) {
          missedAfterNews++;
          newsExample ??=
              '${news.title} moved the balance price to ₹${m.equilibriumPrice.round()}, '
              'but you chose ₹${played.price}.';
        }
      } else if (played.surplus > 0.5) {
        note = 'Surplus: ${played.surplus.round()} kg unsold — the price was too high.';
      } else if (played.shortage > 0.5) {
        note = 'Shortage: ${played.shortage.round()} kg of orders unfilled — the price was too low.';
      }

      steps.add(
        ReviewStep(
          label: 'Round ${played.round}',
          yourMove: '₹${played.price} → balance ${oneDecimal(played.balance)}',
          bestMove: '₹$best → balance ${oneDecimal(bestBalance)}',
          note: note,
          matchedBest: matched,
        ),
      );
    }

    final rounds = end.results.length;
    final bestAverage = rounds == 0 ? 0.0 : bestTotal / rounds;

    final tips = <String>[
      if (tooHigh > 0)
        'In $tooHigh round${tooHigh == 1 ? '' : 's'} your price was above the balance price, so fruit was left '
            'unsold (a surplus). When sellers bring more than buyers want, lower the price.',
      if (tooLow > 0)
        'In $tooLow round${tooLow == 1 ? '' : 's'} your price was below the balance price, so buyers went '
            'home empty-handed (a shortage). When buyers want more than sellers bring, raise the price.',
      if (newsExample != null) '$newsExample When news arrives, move your price the same way the balance price moves.',
      if (!r.showCurves)
        'On Hard the crossing point is hidden. Work it out: P* = (a − c) ÷ (b + d), using the demand '
            'line Qd = a − b·P and the supply line Qs = c + d·P.',
      if (tooHigh == 0 && tooLow == 0) 'Every price you picked was the best one. Try Hard next!',
    ];

    return PlayReview(
      gameId: MarketDayGame.id,
      yourScore: end.averageBalance,
      bestScore: bestAverage,
      howBestWasFound:
          'For every round we tried every price from ₹${r.minPrice} to ₹${r.maxPrice} in that round\'s '
          'market (including the news) and kept the price with the best balance score.',
      bestPlan:
          'Pick the price where the demand and supply lines cross (the equilibrium), and move it '
          'whenever news shifts a line. That gives an average balance of ${oneDecimal(bestAverage)}.',
      steps: steps,
      tips: tips,
      // The lesson matches the player's biggest mistake (news missed, mostly
      // too dear, or mostly too cheap); a perfect game gets the core idea.
      lesson: missedAfterNews > 0
          ? 'A shock shifts a whole line. More buyers (demand right) or fewer sellers (supply left) '
                'raise the equilibrium price; the opposite lowers it. The price must follow the news.'
          : tooHigh > 0 && tooHigh >= tooLow
          ? 'Surplus: above the equilibrium price sellers want to sell more than buyers want to buy, so '
                'goods are left over. In a real market sellers would cut prices until the surplus is gone.'
          : tooLow > 0
          ? 'Shortage: below the equilibrium price buyers want more than sellers bring, so some go home '
                'empty-handed. In a real market buyers would bid the price up until the shortage is gone.'
          : 'At the equilibrium price nothing is wasted and nobody is left out. Above it you get a '
                'surplus; below it, a shortage.',
    );
  }
}
