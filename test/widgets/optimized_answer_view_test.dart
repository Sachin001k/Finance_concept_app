import 'package:econplay/core/engine/play_review.dart';
import 'package:econplay/shared/widgets/optimized_answer_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const review = PlayReview(
  gameId: 'startup_stall',
  scoreUnit: ScoreUnit.rupees,
  yourScore: 1240,
  bestScore: 4100,
  howBestWasFound: 'Same weather and luck, every price tried.',
  bestPlan: 'Charge about ₹34 a cup and make as many cups as customers come.',
  steps: [
    ReviewStep(
      label: 'Day 1',
      yourMove: '₹25 × 60 cups → profit −₹350',
      bestMove: '₹35 × 28 cups → profit ₹360',
      note: 'Cloudy (forecast said Sunny) · exam day · 31 cups wasted',
    ),
  ],
  tips: ['You threw away 31 cups (₹465 of ingredients).'],
  lesson: 'Profit = revenue − total cost.',
);

void main() {
  test('optimality = your score ÷ best score, kept within 0–100', () {
    expect(review.optimality, closeTo(100 * 1240 / 4100, 1e-9));
    expect(
      const PlayReview(
        gameId: 'x',
        yourScore: -50,
        bestScore: 100,
        howBestWasFound: '',
        bestPlan: '',
        steps: [],
        tips: [],
        lesson: '',
      ).optimality,
      0,
    );
  });

  test('a review survives being saved and read back', () {
    final back = PlayReview.fromJson(review.toJson());
    expect(back.optimality, review.optimality);
    expect(back.scoreUnit, ScoreUnit.rupees);
    expect(back.steps.single.bestMove, review.steps.single.bestMove);
  });

  testWidgets('fits a small phone at very large system font', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: OptimizedAnswerView(review: review)),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('You: ₹1240 · Best possible: ₹4100'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
