import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/engine/game_config.dart';
import '../../core/engine/game_outcome.dart';
import '../../core/rewards/reward_engine.dart';
import '../../core/rewards/wallet.dart';
import '../../data/auth/auth_service.dart';
import '../../data/cloud/cloud_sync.dart';
import '../../data/repositories/rewards_repository.dart';
import 'review_controller.dart';

/// Turns a date into 'yyyy-mm-dd' (the format the daily bonus uses).
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

// ───────────────────────────── Account ─────────────────────────────

/// Who is playing: a signed-in account, or null for a guest.
final accountProvider = NotifierProvider<AccountController, AppUser?>(AccountController.new);

class AccountController extends Notifier<AppUser?> {
  @override
  AppUser? build() => ref.read(authServiceProvider).currentUser;

  /// Logs in, then makes the account's nickname the player name.
  Future<AuthResult> signIn(String email, String password) async {
    final result = await ref.read(authServiceProvider).signIn(email: email, password: password);
    if (result.isOk) await _enter(result.user!);
    return result;
  }

  /// Creates an account. If the project needs email confirmation, the player
  /// is told to check their inbox and then log in.
  Future<AuthResult> signUp(String email, String password, String nickname) async {
    final result = await ref.read(authServiceProvider).signUp(email: email, password: password, nickname: nickname);
    if (result.isOk) await _enter(result.user!);
    return result;
  }

  /// Deletes the account online, then forgets its coins on this phone and
  /// goes back to the first screen. Returns an error message, or null if done.
  Future<String?> deleteAccount() async {
    final user = state;
    if (user == null) return 'You are not logged in.';
    final error = await ref.read(authServiceProvider).deleteAccount();
    if (error != null) return error;
    await ref.read(rewardsRepositoryProvider).clear(user.id);
    await ref.read(reviewRepositoryProvider).clear(user.id);
    await signOut();
    return null;
  }

  Future<void> signOut() async {
    await ref.read(authServiceProvider).signOut();
    state = null;
    final settings = ref.read(settingsProvider);
    await ref.read(settingsProvider.notifier).update(settings.copyWith(onboarded: false));
  }

  /// At app start: if signed in, fetch the latest coins from the cloud
  /// (they may have played on another phone).
  Future<void> syncOnLaunch() async {
    final user = state;
    if (user != null) await _mergeWallet(user);
    ref.invalidate(walletProvider);
  }

  Future<void> _enter(AppUser user) async {
    await _mergeWallet(user);
    final settings = ref.read(settingsProvider);
    await ref.read(settingsProvider.notifier).update(settings.copyWith(playerName: user.nickname, onboarded: true));
    state = user; // the wallet provider reloads for this account
  }

  /// Joins the phone's coins with the cloud's: whichever has more XP wins
  /// (XP never goes down, so more XP = more recent progress). A guest who
  /// signs up for the first time keeps the coins they earned as a guest.
  Future<void> _mergeWallet(AppUser user) async {
    final repo = ref.read(rewardsRepositoryProvider);
    final cloud = ref.read(cloudSyncProvider);
    final local = repo.has(user.id) ? repo.load(user.id) : repo.load(RewardsRepository.guestKey);
    final remote = await cloud.pullWallet(user.id);
    final merged = (remote != null && remote.xp >= local.xp) ? remote : local;
    await repo.save(user.id, merged);
    if (!identical(merged, remote)) await cloud.pushWallet(user.id, user.nickname, merged);
  }
}

// ───────────────────────────── Wallet ─────────────────────────────

/// The current player's coins, XP, streak and badges.
final walletProvider = NotifierProvider<WalletController, Wallet>(WalletController.new);

/// The reward from the game that just ended, so the Results screen can celebrate it.
final lastRewardProvider = NotifierProvider<LastRewardController, ({String sessionId, RewardResult result})?>(
  LastRewardController.new,
);

class LastRewardController extends Notifier<({String sessionId, RewardResult result})?> {
  @override
  ({String sessionId, RewardResult result})? build() => null;

  void set(String sessionId, RewardResult result) => state = (sessionId: sessionId, result: result);
}

class WalletController extends Notifier<Wallet> {
  /// Whose wallet this is: the account id, or 'guest'.
  String get _owner => ref.read(accountProvider)?.id ?? RewardsRepository.guestKey;

  RewardEngine get _engine => RewardEngine(ref.read(rewardRulesProvider));

  @override
  Wallet build() {
    final owner = ref.watch(accountProvider)?.id ?? RewardsRepository.guestKey;
    return ref.read(rewardsRepositoryProvider).load(owner);
  }

  Future<void> _save(Wallet w) async {
    state = w;
    await ref.read(rewardsRepositoryProvider).save(_owner, w);
    final user = ref.read(accountProvider);
    if (user != null) {
      // Fire and forget: a slow or missing internet never blocks the game.
      ref.read(cloudSyncProvider).pushWallet(user.id, user.nickname, w);
    }
  }

  /// Pays out for a finished game and remembers it for the Results screen.
  Future<RewardResult> recordGame({
    required String sessionId,
    required String gameId,
    required GameOutcome outcome,
    required Difficulty difficulty,
    required int seed,
    required int turnsPlayed,
    double? optimality,
  }) async {
    final result = _engine.forGame(wallet: state, gameId: gameId, outcome: outcome, difficulty: difficulty);
    ref.read(lastRewardProvider.notifier).set(sessionId, result);
    await _save(result.wallet);
    final user = ref.read(accountProvider);
    // 'unsaved' means the phone's database failed, so there's no real session id to upload.
    if (user != null && sessionId != 'unsaved') {
      ref
          .read(cloudSyncProvider)
          .pushSession(
            user.id,
            SessionUpload(
              sessionId: sessionId,
              gameId: gameId,
              difficulty: difficulty,
              seed: seed,
              outcome: outcome.type,
              score: outcome.score,
              turnsPlayed: turnsPlayed,
              coinsEarned: result.coinsEarned,
              optimality: optimality,
              endedAt: DateTime.now(),
            ),
          );
    }
    return result;
  }

  bool get canClaimDaily => _engine.canClaimDaily(state, dayKey(DateTime.now()));

  /// Coins today's bonus would pay (shown on the claim button).
  int get dailyPreview {
    final now = DateTime.now();
    final streak = _engine.streakIfClaimed(
      state,
      today: dayKey(now),
      yesterday: dayKey(now.subtract(const Duration(days: 1))),
    );
    return _engine.dailyCoins(streak);
  }

  Future<RewardResult> claimDaily() async {
    final now = DateTime.now();
    final result = _engine.claimDaily(
      state,
      today: dayKey(now),
      yesterday: dayKey(now.subtract(const Duration(days: 1))),
    );
    if (result.coinsEarned > 0) await _save(result.wallet);
    return result;
  }

  /// Settings → Reset data.
  Future<void> reset() => _save(const Wallet());
}
