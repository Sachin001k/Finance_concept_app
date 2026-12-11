# EconPlay — How we will build it

Companion to [DESIGN.md](DESIGN.md). DESIGN.md says **what** we build. This file says **how and in what order**, and records the decisions we made before starting.

_Last updated: 14 Nov 2026_

---

## 1. Decision: Android app or web app?

**Decision: an Android app built in Flutter. Keep the code platform-neutral so we can add a web build later if we need one.**

| Question | Android (Flutter) | Web app |
|---|---|---|
| Works fully offline, data stays on the phone (privacy for minors) | ✅ Built in | ⚠️ Needs PWA setup; browser storage can be wiped |
| SQLite logging (`sqflite`) as designed in §8 | ✅ Works as written | ❌ `sqflite` does not run on web; needs a different DB package |
| CSV share to WhatsApp / Drive (FR-8) | ✅ Native share sheet | ⚠️ Becomes a file download |
| Getting it to playtesters | ⚠️ Send an APK; testers allow "install unknown apps" | ✅ Send a link; works on iPhones too |
| Something to show off ("my app on my phone") | ✅ Strong | Medium |
| Matches DESIGN.md as written | ✅ No changes | ❌ Data layer and export need rework |

**Why Android:** the whole design (offline, SQLite, share sheet, APK releases) assumes it, and switching would mean redesigning the data layer for no learning benefit.

**When to add web:** if many playtesters use iPhones, or a competition or school wants a link. Flutter can build the same code for web. The only parts to swap are the database (`sqflite` → a web-capable package) and CSV export (download instead of share). The pure-Dart domain layer will not change, which is why rule §9.3 (no Flutter imports in `core/` and `domain/`) matters.

---

## 1b. Decision: where is data stored?

**Decision: on the phone only. Game history goes in SQLite (`sqflite`) and settings in SharedPreferences. No Supabase or any other server for now.**

| | Local SQLite (chosen) | Supabase (cloud) |
|---|---|---|
| Works offline | ✅ Always | ❌ Needs internet, or extra sync code |
| Privacy (testers may be minors) | ✅ Nothing leaves the phone | ⚠️ Children's data held on a server; needs consent and a privacy policy |
| Accounts / login | ✅ None needed | ❌ Needs sign-up, or anonymous auth |
| Cost and upkeep | ✅ Free, nothing to run | ⚠️ Free tier gets paused when inactive; keys to manage |
| Data Detective statistics + CSV | ✅ Enough for one player's games | ✅ |
| Compare scores across many players | ⚠️ Via CSV exports merged in Google Sheets | ✅ Automatic |

**When Supabase would make sense:** a class leaderboard, a teacher dashboard, or collecting every playtester's data in one place automatically. If we need that, add it later as an **optional "upload my results" button** that sends the same `sessions`/`turns` rows. The app stays offline-first and nothing else changes, because all storage goes through `SessionRepository`.

---

## 1c. Decision update (28 Nov 2026): optional Supabase accounts

**Decision: add log in / sign up with Supabase, with "Play as guest" kept.** This replaces the "no Supabase" part of §1b.

- The phone stays the main copy: every game is saved to SQLite first. Signed-in players also get their profile (nickname, coins, XP, streak, badges) and finished sessions copied to Supabase, plus a leaderboard (nicknames and XP only).
- Guests never touch the network, so the privacy point in §1b still holds for anyone who doesn't sign up.
- Builds without Supabase keys show only guest play.
- Schema and row-level security: `supabase/schema.sql`. Keys: `env.json` (git-ignored).
- **Before giving accounts to minors:** add a short privacy notice and get parental consent. Coin totals are written by the app, so a determined user could edit their own; that's fine for a learning leaderboard but not for anything with real prizes.

---

## 2. Schedule

The dates in DESIGN.md §9.1 started on 31 Oct. Today is 14 Nov and the repo is still empty, so the schedule moves back by three weeks. Proposed Saturdays:

| Sprint | Scope (unchanged from DESIGN §9.1) | New due date |
|---|---|---|
| S0a — Foundation | Project setup, engine, data layer, Home/Welcome/Settings, GameScaffold, Results | **21 Nov 2026** |
| S0b — Island Choices | Game 1 playable end-to-end, §7.1 tests, first APK on a phone | **28 Nov 2026** |
| S1 — Market Day | Game 2, SupplyDemandChart, Concept Intro | 5 Dec 2026 |
| S2 — Startup Stall | Game 3 | 12 Dec 2026 |
| S3 — Two-Island Trade | Game 4, PPF chart | 19 Dec 2026 |
| S4 — Central Bank | Game 5, dashboard | 2 Jan 2027 (holiday gap) |
| S5 — Data Detective | Stats, histogram, CSV, Glossary | 9 Jan 2027 |
| S6 — Stretch & release | Price War / Factory Flow, polish, signed APK | 23 Jan 2027 |

S0 is split in two because it is the largest sprint: every later game depends on the engine and data layer it builds.

---

## 3. Fixes to make in DESIGN.md before coding

These came up while checking the design against its own rules. None of them is large, but each should be settled before S0.

1. **`GameEntry` breaks the "no Flutter in core" rule.** §5.2 puts `GameRegistry`/`GameEntry` in `lib/core/registry/`, but `GameEntry` holds a `WidgetBuilder`, which is a Flutter type. **Fix:** keep `GameRegistry` in `lib/core/` with domain data only (info, game, config asset). Put the `gameId → play screen` map in `lib/app/router.dart`.
2. **Market Day draws events at a different time from the engine.** §6.3 says events are drawn *after* the player's action. §7.2 says Market Day shocks happen at the *start* of the round, before the player sets a price. **Fix:** in `applyTurn`, Market Day draws the shock for the *next* round and stores it in state, so the play screen can announce it before the next decision. The engine stays the same.
3. **Central Bank score may be 0 most of the time.** Inflation starts at 6.5 against a target of 4, so `2·Σ|π − 4|` over 12 quarters can easily exceed 100. **Action:** add a test that plays a reasonable strategy and prints the score, then let Purvansh tune the weights in JSON.
4. **Rounding rule for Startup Stall customers.** Test (b) needs 27.5 → 28. Dart's `round()` rounds halves away from zero, so it gives 28. Note this in a code comment.

All other worked numbers in §7 were checked by hand and match the formulas: Island (a), Market (a–d), Stall (a, b, best price ≈ ₹34), Trade worked example, Central Bank first step, Price War 600, Factory Q ≈ 70.7.

---

## 4. One-time setup (mentor, before S0a)

1. **Flutter:** installed (`/opt/homebrew/bin/flutter`). Run `flutter upgrade`, then `flutter doctor` and fix anything red.
2. **Android toolchain:** `adb` is not on PATH yet. Install Android Studio (or the command-line tools), accept licences with `flutter doctor --android-licenses`, and create one emulator (a mid-range Pixel, portrait).
3. **Phones:** turn on Developer options and USB debugging on Purvansh's phone and on one test phone.
4. **Repo:** push this repo to GitHub (private) and add Purvansh as a collaborator.
5. **VS Code:** install the Flutter and Dart extensions.

---

## 5. How each sprint runs

The same loop every week:

```text
Mon–Fri   Mentor (with Claude Code) builds the sprint on a branch: sprint/sN-<name>
            1. Write the domain + unit tests first (pure Dart, numbers from DESIGN §7)
            2. Then the controller, then the screen
            3. flutter analyze && flutter test must be clean
Saturday  Walkthrough with Purvansh (DESIGN §9.2 item 6)
            - Purvansh plays it on his phone and edits the JSON config to balance it
            - Read one formula file together and explain the economics
            - Merge to main, tag v0.N.0, attach the APK to a GitHub Release
```

**Prompt for Claude Code each sprint:**
> "Implement sprint SN from docs/DESIGN.md, following docs/PLAN.md section 3 fixes and CLAUDE.md conventions. Write the §7.x tests first."

**Definition of done:** DESIGN.md §9.2, without exception.

---

## 6. Sprint S0a in detail (the first thing we build)

Build in this order. Each step should compile and pass its tests before the next one starts.

1. `flutter create --org <your.org> --platforms android,web econplay`. Add `web` now even though it is unused, so we notice early if anything breaks it.
2. Add packages from DESIGN §3 with `flutter pub add` and set up `flutter_lints`.
3. `CLAUDE.md` at the repo root: the rules from DESIGN §9.3 plus the commands (`flutter analyze`, `flutter test`).
4. **Core engine** (`lib/core/`): `EconGame`, `GameState`, `PlayerAction`, `TurnResult`, `GameOutcome`, `ValidationResult`, `Insight`, `GameInfo`, `GameConfig`, `RandomSource`/`SeededRandom`, `GameEvent`/`EventCard`/`EventDeck`. Add unit tests: same seed gives the same sequence, and `EventDeck` respects `maxPerTurn`.
5. **Data layer:** `ConfigLoader` (base + difficulty merge, with defaults), `AppDatabase` (schema from §8.1), `SessionRepository`, `SettingsRepository`. Add tests that use an in-memory DB (the `sqflite_common_ffi` dev dependency; agree on this first, as §3 requires).
6. **Application:** a generic `GameController` that follows the turn algorithm in §6.2, and marks unfinished sessions as `abandoned` on launch.
7. **App shell:** theme, go_router routes from §4.3, Welcome, Home (empty grid), Settings, `GameScaffold`, a basic `ResultsScreen`.

**Status (14 Nov 2026): steps 1–7 done.** `flutter analyze` is clean and 24 tests pass. Changes from DESIGN.md: `GameRegistry` holds no widgets (fix 1 in section 3), and play screens are mapped in `lib/app/router.dart` (`playScreens`). Intro, Data Detective and Glossary show "coming soon" placeholders.

S0b then adds Island Choices on top: domain, tests (a–d), JSON config, play screen with `NumberStepper`s, and charts.

**Status (14 Nov 2026): S0b code done.** The §7.1 tests (a)–(d) pass, plus tests for build limits, win/lose/score, opportunity cost and config loading (39 tests in total). `flutter analyze` is clean and `flutter build apk --debug` succeeds. **Still to do:** play it on a real phone with large system font (Definition of done, item 5) and a balance playtest with Purvansh.
Choices made where the design was silent:
- A day that ends with exactly 0 food or water is survived; only below 0 loses.
- Negative stocks count as 0 in the score.
- The insight shows the opportunity cost of the activity with the most hours.
- Easy and Hard change only the event chances (and storm loss on Hard); Purvansh can tune these in `assets/config/island_choices.json`.

---

## 7. Decisions still open

| # | Question | Who | Needed by |
|---|---|---|---|
| 1 | Agree to the new dates in section 2 | Mentor + Purvansh | 21 Nov |
| 2 | ~~Allow dev dependency `sqflite_common_ffi` for DB tests~~ — added (dev only) | Mentor | done |
| 3 | GitHub repo name. Android package id is `in.purvansh.econplay` (changed 10 Dec 2026, before the first Play upload; it can never change after that) | Mentor | S0b |
| 4 | App name, icon and colour theme | Purvansh | S1 |
