import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/engine/play_review.dart';
import '../../data/repositories/review_repository.dart';
import '../../data/repositories/rewards_repository.dart';
import 'rewards_controller.dart';

/// Where optimized answers are saved. main.dart swaps in a phone-storage
/// version; tests use this in-memory one.
final reviewRepositoryProvider = Provider<ReviewRepository>((ref) => ReviewRepository());

/// The optimized answer of the game that just ended (for the Results screen).
final lastReviewProvider = NotifierProvider<LastReviewController, ({String sessionId, PlayReview review})?>(
  LastReviewController.new,
);

class LastReviewController extends Notifier<({String sessionId, PlayReview review})?> {
  @override
  ({String sessionId, PlayReview review})? build() => null;

  void set(String sessionId, PlayReview review) => state = (sessionId: sessionId, review: review);
}

/// The current player's saved optimized answer for each game (by game id),
/// for the Home screen. Games not finished yet are missing.
final savedReviewsProvider = NotifierProvider<SavedReviewsController, Map<String, SavedReview>>(
  SavedReviewsController.new,
);

class SavedReviewsController extends Notifier<Map<String, SavedReview>> {
  /// Whose reviews these are: the account id, or 'guest' (same as coins).
  String get _owner => ref.read(accountProvider)?.id ?? RewardsRepository.guestKey;

  @override
  Map<String, SavedReview> build() {
    final owner = ref.watch(accountProvider)?.id ?? RewardsRepository.guestKey;
    final repo = ref.read(reviewRepositoryProvider);
    // The `?` leaves out games that have no saved review yet.
    return {for (final g in ref.read(gameRegistryProvider).games) g.info.id: ?repo.load(owner, g.info.id)};
  }

  /// Remembers [review] for the game that just ended.
  Future<SavedReview> save(String sessionId, PlayReview review) async {
    ref.read(lastReviewProvider.notifier).set(sessionId, review);
    final saved = await ref.read(reviewRepositoryProvider).save(_owner, review);
    state = {...state, review.gameId: saved};
    return saved;
  }

  /// Settings → Reset data.
  Future<void> clear() async {
    await ref.read(reviewRepositoryProvider).clear(_owner);
    state = const {};
  }
}
