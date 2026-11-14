# EconPlay — notes for Claude Code

Flutter Android app of economics learning games. Design: `docs/DESIGN.md`. Build plan and decisions: `docs/PLAN.md`.
The code is read by a student (Purvansh), so write simple, well-commented code: every formula gets a comment explaining its economic meaning.

## Commands
- `flutter analyze` — must show no issues
- `flutter test` — must pass
- `flutter run` — on a USB phone or emulator

## Rules
- `lib/core/**` and `lib/games/*/domain/**` are pure Dart: never import `package:flutter`.
  Check with: `grep -rln "package:flutter" lib/core lib/games/*/domain`
- No `DateTime.now()` or `Random()` in domain code; use the injected `RandomSource`.
- State classes are immutable (`final` fields + `copyWith`). Each game's actions are `final class` subclasses of a `sealed` action type.
- Game numbers live in `assets/config/<game_id>.json`. Read them with `config.number('key', fallback: ...)`, always giving a fallback.
- Every formula has a unit test using the numbers in DESIGN.md §7.
- Storage is local only (SQLite + SharedPreferences). No network, analytics or ad SDKs.
- Only add packages from DESIGN.md §3; ask before adding anything else.
- Money is shown as `formatRupees` (₹, no decimals); percentages to one decimal place (`lib/app/theme.dart`).

## Adding a game (checklist)
1. `lib/games/<id>/domain/`: the state, a sealed action, and `<Name>Game extends EconGame<S, A>`.
2. `test/games/<id>/`: the DESIGN §7 test cases.
3. `assets/config/<id>.json`: `base`, `difficulty`, `events`.
4. `lib/games/<id>/presentation/<id>_screen.dart`: wrapped in `GameScaffold`; call `ref.read(gameControllerProvider.notifier).submit(action)`.
5. Register it in `lib/games/all_games.dart` and in `playScreens` in `lib/app/router.dart`.
