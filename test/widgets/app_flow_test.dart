import 'package:econplay/app/app.dart';
import 'package:econplay/app/providers.dart';
import 'package:econplay/app/router.dart';
import 'package:econplay/core/rewards/wallet.dart';
import 'package:econplay/data/auth/auth_service.dart';
import 'package:econplay/data/cloud/cloud_sync.dart';
import 'package:econplay/data/repositories/memory_session_repository.dart';
import 'package:econplay/data/repositories/rewards_repository.dart';
import 'package:econplay/data/repositories/settings_repository.dart';
import 'package:econplay/games/all_games.dart';
import 'package:econplay/games/island_choices/domain/activity.dart';
import 'package:econplay/games/island_choices/domain/island_action.dart';
import 'package:econplay/shared/application/game_controller.dart';
import 'package:econplay/shared/application/review_controller.dart';
import 'package:econplay/shared/application/rewards_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A pretend Supabase login that accepts one email/password.
class FakeAuth implements AuthService {
  AppUser? _user;

  @override
  bool get isConfigured => true;

  @override
  AppUser? get currentUser => _user;

  @override
  Future<AuthResult> signIn({required String email, required String password}) async {
    if (password != 'secret1') return const AuthResult.failed('Invalid login credentials');
    return AuthResult.ok(_user = AppUser(id: 'u1', email: email, nickname: 'Purv'));
  }

  @override
  Future<AuthResult> signUp({required String email, required String password, required String nickname}) async =>
      AuthResult.ok(_user = AppUser(id: 'u2', email: email, nickname: nickname));

  @override
  Future<void> signOut() async => _user = null;

  @override
  Future<String?> sendPasswordReset(String email) async => null;

  bool deleted = false;

  @override
  Future<String?> deleteAccount() async {
    deleted = true;
    _user = null;
    return null;
  }
}

/// A pretend cloud that remembers what was uploaded.
class FakeCloud implements CloudSync {
  Wallet? stored;
  final sessions = <SessionUpload>[];

  @override
  Future<Wallet?> pullWallet(String userId) async => stored;

  @override
  Future<void> pushWallet(String userId, String nickname, Wallet wallet) async => stored = wallet;

  @override
  Future<void> pushSession(String userId, SessionUpload s) async => sessions.add(s);

  @override
  Future<List<LeaderboardRow>> leaderboard(String userId) async => const [];
}

Future<ProviderContainer> launch(
  WidgetTester tester, {
  Map<String, Object> prefs = const {},
  AuthService auth = const OfflineAuthService(),
  CloudSync cloud = const NoCloudSync(),
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sessionRepositoryProvider.overrideWithValue(MemorySessionRepository()),
      settingsRepositoryProvider.overrideWithValue(SettingsRepository(p)),
      rewardsRepositoryProvider.overrideWithValue(RewardsRepository(p)),
      authServiceProvider.overrideWithValue(auth),
      cloudSyncProvider.overrideWithValue(cloud),
    ],
  );
  addTearDown(container.dispose);
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const EconPlayApp()));
  await tester.pumpAndSettle();
  return container;
}

/// Lets a few seconds of animations (confetti, coin counters) finish.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  // Assets cached by one test can't finish loading in the next test's fake
  // clock, so start every test with an empty asset cache.
  setUp(rootBundle.clear);

  const onboarded = {'player_name': 'Purvansh', 'onboarded': true, 'difficulty': 'normal'};

  testWidgets('first launch without accounts: straight to nickname → home, no login or leaderboard', (tester) async {
    final c = await launch(tester); // no Supabase keys

    expect(find.text('Welcome back!'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Purvansh');
    await tester.pump();
    await tester.tap(find.text("Let's play"));
    await tester.pumpAndSettle();

    expect(find.text('Hi, Purvansh 👋'), findsOneWidget);
    expect(find.text('Daily bonus ready!'), findsOneWidget);
    expect(find.text('Leaderboard'), findsNothing);

    // Account pages can't be opened when accounts are off.
    c.read(routerProvider).go('/leaderboard');
    await tester.pumpAndSettle();
    expect(find.text('Hi, Purvansh 👋'), findsOneWidget);
  });

  testWidgets('first launch with accounts: login screen → play as guest → nickname', (tester) async {
    await launch(tester, auth: FakeAuth());

    expect(find.text('Welcome back!'), findsOneWidget);
    await tester.tap(find.text('Play as a guest'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Purvansh');
    await tester.pump();
    await tester.tap(find.text("Let's play"));
    await tester.pumpAndSettle();

    expect(find.text('Hi, Purvansh 👋'), findsOneWidget);
    expect(find.text('Leaderboard'), findsOneWidget);
  });

  testWidgets('daily bonus pays once and starts a streak', (tester) async {
    final c = await launch(tester, prefs: onboarded);
    await tester.tap(find.widgetWithText(FilledButton, '+5'));
    await settle(tester);

    expect(c.read(walletProvider).coins, 5);
    expect(c.read(walletProvider).streak, 1);
    expect(find.text('Daily bonus collected'), findsOneWidget);
  });

  testWidgets('every game opens its intro and its play screen without errors', (tester) async {
    final c = await launch(tester, prefs: onboarded);
    for (final entry in allGames) {
      final id = entry.info.id;
      await tester.runAsync(() async {}); // let asset loading finish
      final router = c.read(routerProvider);
      router.go('/game/$id/intro');
      await tester.pumpAndSettle();
      expect(find.text('Goal'), findsOneWidget, reason: '$id intro shows its goal');

      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$id play screen built cleanly');
      expect(c.read(gameControllerProvider)?.gameId, id);
      expect(find.byTooltip('Quit game'), findsOneWidget);

      await c.read(gameControllerProvider.notifier).abandon();
      router.go('/');
      await tester.pumpAndSettle();
    }
  });

  testWidgets('finishing Island Choices pays coins and shows them on Results', (tester) async {
    final c = await launch(tester, prefs: onboarded);
    c.read(routerProvider).go('/game/island_choices/play');
    // The game's config file loads from real assets; give that time to finish.
    for (var i = 0; i < 5 && c.read(gameControllerProvider) == null; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(c.read(gameControllerProvider)?.gameId, 'island_choices');

    // A plan that feeds you exactly every day; the game ends by winning or by a storm.
    const plan = AllocateHoursAction({Activity.fish: 3, Activity.collectWater: 2, Activity.gatherWood: 5});
    for (var day = 0; day < 7 && !(c.read(gameControllerProvider)?.isOver ?? true); day++) {
      await c.read(gameControllerProvider.notifier).submit(plan);
    }
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.textContaining(RegExp(r'^(You won!|Game over)$')), findsOneWidget);
    expect(find.text(' coins'), findsOneWidget); // the "+N coins" reward card
    // The "Your game" tab scrolls up and down (the tabs themselves swipe sideways).
    final downList = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    await tester.scrollUntilVisible(find.text('Play again'), 300, scrollable: downList.first);
    expect(find.text('Play again'), findsOneWidget);
    final wallet = c.read(walletProvider);
    expect(wallet.gamesFinished, 1);
    expect(wallet.coins, greaterThanOrEqualTo(10)); // at least the finish coins
    expect(wallet.achievements, contains('first_game'));
  });

  testWidgets('after a game: the Optimized answer tab, then the answer again from Home', (tester) async {
    final c = await launch(tester, prefs: onboarded);
    // Before playing, Home offers no optimized answer.
    expect(find.text('See the optimized answer'), findsNothing);

    c.read(routerProvider).go('/game/island_choices/play');
    for (var i = 0; i < 5 && c.read(gameControllerProvider) == null; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    const plan = AllocateHoursAction({Activity.fish: 3, Activity.collectWater: 2, Activity.gatherWood: 5});
    for (var day = 0; day < 7 && !(c.read(gameControllerProvider)?.isOver ?? true); day++) {
      await c.read(gameControllerProvider.notifier).submit(plan);
    }
    await settle(tester);

    // The teaser card on "Your game" opens the second tab.
    expect(find.text('Tap to see the optimized answer'), findsOneWidget);
    await tester.tap(find.text('Optimized answer'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('How to improve'), findsOneWidget);
    expect(c.read(lastReviewProvider)?.review.gameId, 'island_choices');

    // Back on Home the card now offers the answer, and it opens.
    c.read(routerProvider).go('/');
    await settle(tester);
    expect(find.textContaining('% optimal'), findsOneWidget);
    await tester.tap(find.text('See the optimized answer'));
    await settle(tester);
    expect(find.text('Island Choices: optimized answer'), findsOneWidget);
    expect(find.text('From your last game'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Android back on Results goes to Home instead of closing the app', (tester) async {
    final c = await launch(tester, prefs: onboarded);
    c.read(routerProvider).go('/game/island_choices/play');
    for (var i = 0; i < 5 && c.read(gameControllerProvider) == null; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    const plan = AllocateHoursAction({Activity.fish: 3, Activity.collectWater: 2, Activity.gatherWood: 5});
    for (var day = 0; day < 7 && !(c.read(gameControllerProvider)?.isOver ?? true); day++) {
      await c.read(gameControllerProvider.notifier).submit(plan);
    }
    await settle(tester);
    expect(find.textContaining(RegExp(r'^(You won!|Game over)$')), findsOneWidget);

    final handled = await tester.binding.handlePopRoute(); // the phone's back button
    await settle(tester);
    expect(handled, isTrue, reason: 'the app handled back itself, so Android does not close it');
    expect(find.text('Hi, Purvansh 👋'), findsOneWidget);
  });

  testWidgets('badges screen fits at very large system font', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final c = await launch(tester, prefs: onboarded);
    c.read(routerProvider).go('/badges');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'no RenderFlex overflow');
    expect(find.text('Rewards & badges'), findsOneWidget);
  });

  testWidgets('log in with an account keeps guest coins and syncs them to the cloud', (tester) async {
    final cloud = FakeCloud();
    final c = await launch(tester, auth: FakeAuth(), cloud: cloud);
    // Earned 40 coins as a guest earlier on this phone.
    await c.read(rewardsRepositoryProvider).save(RewardsRepository.guestKey, const Wallet(coins: 40, xp: 40));

    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'p@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'wrong');
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid login credentials'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();

    expect(find.text('Hi, Purv 👋'), findsOneWidget);
    expect(c.read(walletProvider).coins, 40);
    expect(cloud.stored?.coins, 40);

    // Logging out returns to the login screen.
    await c.read(accountProvider.notifier).signOut();
    c.read(routerProvider).go('/');
    await tester.pumpAndSettle();
    expect(find.text('Welcome back!'), findsOneWidget);
  });

  testWidgets('a signed-in player can delete their account from Settings', (tester) async {
    final auth = FakeAuth();
    final c = await launch(tester, auth: auth, cloud: FakeCloud());
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'p@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();

    c.read(routerProvider).push('/settings');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete account'));
    await tester.pumpAndSettle();

    expect(auth.deleted, isTrue);
    expect(c.read(accountProvider), isNull);
    expect(find.text('Welcome back!'), findsOneWidget); // back on the login screen
  });

  // Google Play requires a privacy policy link inside the app.
  testWidgets('Settings shows the privacy policy link', (tester) async {
    final c = await launch(tester, auth: FakeAuth(), cloud: FakeCloud());
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'p@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, 'Log in'));
    await tester.pumpAndSettle();
    c.read(routerProvider).push('/settings');
    await tester.pumpAndSettle();

    // The row is near the bottom of the Settings list, so scroll to it.
    await tester.scrollUntilVisible(find.text('Privacy policy'), 100, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();

    expect(find.text(kPrivacyPolicyUrl), findsOneWidget);
    expect(find.text('Copy link'), findsOneWidget);
  });
}
