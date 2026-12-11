---
title: "EconPlay — Technical Design (HLD, LLD & Class Diagrams)"
subtitle: "Flutter Android app · v1.0 · 24 Oct 2026"
author: "Purvansh Gupta"
---

# 1. Purpose of this document

This document is the technical blueprint for **EconPlay**, a Flutter Android app that contains all the economics + engineering learning games described in the *EconPlay Project Proposal*. It covers:

- **HLD (High-Level Design)** — the big picture: layers, modules, screens, data flow and technology.
- **LLD (Low-Level Design)** — the detail for every game: state, actions, formulas, parameters, turn sequence, win/lose rules and data logged.
- **Class diagrams** — the core engine, the shared services and each game's domain model.
- **Implementation plan** — build order, acceptance criteria and coding conventions, written so it can be handed straight to Claude Code in VS Code.

> **How to use with Claude Code:** put this file in the repo as `docs/DESIGN.md` (and the accompanying `CLAUDE.md` in the repo root). Then ask Claude Code to "implement Sprint 0 from docs/DESIGN.md". Each sprint in Section 9 has acceptance criteria it can check against.

# 2. Requirements summary

## 2.1 Functional requirements

| ID | Requirement |
|---|---|
| FR-1 | One Android app with a home screen listing all games, with progress (played / best score / won). |
| FR-2 | Each game has a **Concept Intro** (3–5 swipe cards explaining the economics idea) before play. |
| FR-3 | Five core games (Island Choices, Market Day, Startup Stall, Two-Island Trade, Central Bank Challenge) and two stretch games (Price War, Factory Flow). |
| FR-4 | Games are **turn-based**: the player makes a decision, the simulation updates, the player sees results, events and an "insight" explaining the economics. |
| FR-5 | Games show **live charts** (line, bar, supply–demand) that update every turn. |
| FR-6 | Every session and every turn is **logged locally** (choices, state, score, outcome). |
| FR-7 | **Data Detective** screen: per game, shows mean, median, mode, range, standard deviation and a histogram of scores; compares first vs later attempts. |
| FR-8 | Export logged data to **CSV** and share it (WhatsApp, Drive, email) for spreadsheet analysis. |
| FR-9 | Settings: player name, difficulty (Easy / Normal / Hard), reset data, about. |
| FR-10 | A **Glossary** screen with the economics terms used in the games. |
| FR-11 | Game numbers (rates, prices, probabilities) live in **JSON config files**, so Purvansh can tune balance without touching game logic. |

## 2.2 Non-functional requirements

| Area | Requirement |
|---|---|
| Platform | Android phones, portrait orientation; Flutter's default minimum SDK. Code stays platform-neutral so web/iOS builds are possible later. |
| Offline | Works 100% offline. No network calls, no accounts. |
| Privacy | Only a first name/nickname is stored, on the device only. No analytics or ad SDKs (testers may be minors). |
| Performance | Turn processing < 50 ms; smooth 60 fps animations on mid-range phones. |
| Accessibility | Supports system font scaling; colour is never the only signal (icons/labels too); minimum 48 dp tap targets. |
| Testability | All game logic is pure Dart with a seedable random generator, so every formula is unit-tested and games are reproducible. |
| Learnability | Code is commented for a beginner: each formula has a comment explaining its economic meaning. |

# 3. Technology stack

| Concern | Choice | Notes |
|---|---|---|
| Framework | **Flutter (stable channel), Dart 3** | Uses Dart 3 features: sealed classes, records, pattern matching. |
| State management | **flutter_riverpod** (`Notifier` / `NotifierProvider`) | One controller per running game. |
| Navigation | **go_router** | Declarative routes, typed paths. |
| Charts | **fl_chart** | Line, bar and scatter charts; supply–demand chart built from `LineChart` with two series plus markers. |
| Local database | **sqflite** + **path** | Two tables: `sessions`, `turns`. Teaches basic SQL. |
| Settings | **shared_preferences** | Player name, difficulty, onboarding flag. |
| IDs | **uuid** | Session IDs. |
| CSV export | **csv** + **path_provider** + **share_plus** | Write file to temp dir, open Android share sheet. |
| Serialisation | Hand-written `toJson` / `fromJson` | Keeps code readable for a beginner (no code generation). |
| Testing | **flutter_test**, **flutter_lints** | Unit tests for domain; widget tests for key screens. |
| Version control | Git + GitHub | Releases hold the APK files. |

> Add packages with `flutter pub add <name>` so the latest compatible versions are used. Do not add packages beyond this list without agreeing first.

# 4. High-Level Design (HLD)

## 4.1 Architecture overview

The app uses a **layered, feature-first architecture**. The most important rule: **the domain layer is pure Dart** (no Flutter imports). All economics lives there, so it can be unit-tested and explained independently of the UI.

```mermaid
flowchart TB
  subgraph P["Presentation layer (Flutter widgets)"]
    direction LR
    HS[Home screen] --- CI[Concept Intro] --- GP[Game Play screens] --- RS[Results] --- DD[Data Detective] --- ST[Settings / Glossary]
    CW[Shared widgets: GameScaffold, charts, TurnResultSheet]
  end
  subgraph A["Application layer (Riverpod controllers)"]
    direction LR
    GC["GameController&lt;S, A&gt;"] --- SP[SettingsController] --- DDC[DataDetectiveController]
  end
  subgraph D["Domain layer (pure Dart)"]
    direction LR
    ENG["Core engine: EconGame, GameState, PlayerAction, TurnResult, EventDeck, RandomSource"]
    GAMES["Game modules: Island, Market, Stall, Trade, CentralBank, PriceWar, Factory"]
    STATS[StatsCalculator]
  end
  subgraph DATA["Data layer"]
    direction LR
    REPO[SessionRepository] --- DB[(SQLite: sessions, turns)]
    CFG[ConfigLoader] --- JSON[[assets/config/*.json]]
    PREF[SettingsRepository] --- SPREF[(SharedPreferences)]
    CSV[CsvExporter] --- SHARE[Android share sheet]
  end
  P --> A
  A --> D
  A --> DATA
  D -. "game parameters" .-> CFG
```

| Layer | Responsibility | Depends on |
|---|---|---|
| Presentation | Draws screens, collects input, shows charts and animations. Contains **no economics**. | Application |
| Application | Runs a game session: holds history, calls the engine, logs turns, exposes state to the UI. | Domain, Data |
| Domain | Game rules, formulas, events, scoring, statistics. Pure Dart. | Nothing |
| Data | SQLite, JSON config, settings, CSV export. | Domain models (for serialisation) |

## 4.2 Module / folder structure

```text
econplay/
├─ lib/
│  ├─ main.dart                      # ProviderScope + EconPlayApp
│  ├─ app/
│  │  ├─ app.dart                    # MaterialApp.router, theme
│  │  ├─ router.dart                 # go_router routes
│  │  └─ theme.dart                  # colours, text styles
│  ├─ core/
│  │  ├─ engine/                     # EconGame, GameState, PlayerAction, TurnResult,
│  │  │                              # GameOutcome, GameInfo, Insight, ValidationResult
│  │  ├─ events/                     # GameEvent, EventDeck
│  │  ├─ random/                     # RandomSource, SeededRandom
│  │  ├─ stats/                      # StatsCalculator, StatsSummary
│  │  └─ registry/                   # GameRegistry (list of all games)
│  ├─ data/
│  │  ├─ db/                         # AppDatabase (sqflite), migrations
│  │  ├─ repositories/               # SessionRepository, SettingsRepository
│  │  ├─ config/                     # ConfigLoader
│  │  └─ export/                     # CsvExporter
│  ├─ shared/
│  │  ├─ widgets/                    # GameScaffold, TurnResultSheet, StatTile, NumberStepper
│  │  └─ charts/                     # ChartSeries, EconLineChart, EconBarChart,
│  │                                 # SupplyDemandChart, HistogramChart
│  ├─ features/
│  │  ├─ home/  concept_intro/  results/  data_detective/  settings/  glossary/
│  └─ games/
│     ├─ island_choices/   { domain/  application/  presentation/ }
│     ├─ market_day/       { domain/  application/  presentation/ }
│     ├─ startup_stall/    { ... }
│     ├─ two_island_trade/ { ... }
│     ├─ central_bank/     { ... }
│     ├─ price_war/        { ... }   # stretch
│     └─ factory_flow/     { ... }   # stretch
├─ assets/
│  ├─ config/  island_choices.json  market_day.json  ...   # tunable numbers
│  └─ content/ concept_cards.json  glossary.json
└─ test/
   ├─ core/   games/<game>/   data/   widgets/
```

## 4.3 Screen flow (navigation)

```mermaid
flowchart LR
  S[Splash / first-run name entry] --> H[Home: game grid]
  H --> CI[Concept Intro cards]
  CI --> PLAY[Game Play]
  PLAY -->|each turn| TR[Turn Result sheet]
  TR --> PLAY
  PLAY -->|game over| R[Results]
  R -->|Play again| PLAY
  R --> H
  H --> DD[Data Detective]
  DD --> EXP[Export CSV / Share]
  H --> SET[Settings]
  H --> GL[Glossary]
```

| Route | Screen | Purpose |
|---|---|---|
| `/` | HomeScreen | Grid of game cards with best score, times played, won badge. |
| `/welcome` | WelcomeScreen | First run only: enter nickname, pick difficulty. |
| `/game/:gameId/intro` | ConceptIntroScreen | Swipeable concept cards from `concept_cards.json`. |
| `/game/:gameId/play` | Game-specific play screen | Main gameplay (wrapped in `GameScaffold`). |
| `/game/:gameId/results/:sessionId` | ResultsScreen | Outcome, score, learning line, charts of the session. |
| `/data` | DataDetectiveScreen | Statistics and histogram per game; CSV export. |
| `/settings` | SettingsScreen | Name, difficulty, reset data, about. |
| `/glossary` | GlossaryScreen | Searchable list of terms. |

## 4.4 Runtime data flow — one turn

```mermaid
sequenceDiagram
  actor Player
  participant UI as Play Screen
  participant C as GameController
  participant G as EconGame (domain)
  participant E as EventDeck
  participant R as SessionRepository
  Player->>UI: makes a decision (e.g. sets price = 30)
  UI->>C: submit(SetPriceAction(30))
  C->>G: validate(state, action)
  G-->>C: ValidationResult.ok
  C->>G: applyTurn(state, action, rng)
  G->>E: draw(rng, state)
  E-->>G: [Festival event]
  G-->>C: TurnResult(newState, events, insights)
  C->>R: logTurn(sessionId, turnNo, action, newState, events)
  C-->>UI: new ControllerState (history + last result)
  UI-->>Player: updated chart + Turn Result sheet
  alt newState.isOver
    C->>G: evaluate(newState)
    G-->>C: GameOutcome(win, score)
    C->>R: endSession(sessionId, outcome)
    UI-->>Player: navigate to Results
  end
```

## 4.5 Key design decisions

| Decision | Reason |
|---|---|
| Pure-Dart domain with a generic `EconGame<S, A>` interface | Every game follows the same turn cycle, so one controller, one logger and one results screen work for all games. New games plug in by implementing one interface. |
| **Immutable** state objects with `copyWith` | Each turn produces a new state; keeping the full history makes charts, undo and logging trivial. |
| Injectable `RandomSource` with a seed | Same seed → same game. Makes tests deterministic and lets two players play an identical game for fair comparison. |
| Numbers in JSON config, not code | Purvansh can balance games (a key design skill) by editing numbers only. |
| Log every turn as JSON in SQLite | Powers Data Detective and CSV export without changing the schema when a new game is added. |
| Riverpod over setState | Keeps game logic out of widgets; one well-known pattern across all games. |

# 5. Class diagrams

## 5.1 Core engine — the game contract

```mermaid
classDiagram
  direction LR
  class EconGame~S,A~ {
    <<abstract>>
    +GameInfo info
    +initialState(GameConfig config, RandomSource rng) S
    +validate(S state, A action) ValidationResult
    +applyTurn(S state, A action, RandomSource rng) TurnResult~S~
    +evaluate(S state) GameOutcome
    +charts(List~S~ history) List~ChartSeries~
    +toLog(S state) Map
  }
  class GameState {
    <<abstract>>
    +int turn
    +bool isOver
  }
  class PlayerAction {
    <<abstract>>
    +toJson() Map
  }
  class TurnResult~S~ {
    +S state
    +List~GameEvent~ events
    +List~Insight~ insights
  }
  class GameOutcome {
    +OutcomeType type
    +double score
    +String summary
    +String learningLine
  }
  class OutcomeType {
    <<enumeration>>
    win
    lose
    abandoned
  }
  class ValidationResult {
    +bool isValid
    +String? message
  }
  class Insight {
    +String title
    +String body
    +InsightKind kind
  }
  EconGame ..> GameState : uses S
  EconGame ..> PlayerAction : uses A
  EconGame ..> TurnResult : returns
  EconGame ..> GameOutcome : returns
  EconGame ..> ValidationResult : returns
  TurnResult --> Insight
  GameOutcome --> OutcomeType
```

## 5.2 Core engine — metadata, events, randomness and registry

```mermaid
classDiagram
  direction LR
  class GameInfo {
    +String id
    +String title
    +String pitch
    +String econConcept
    +String mathConcept
    +String engConcept
    +int difficulty
    +String iconAsset
  }
  class GameConfig {
    +Difficulty difficulty
    +Map params
    +num(String key) double
  }
  class GameEvent {
    +String id
    +String title
    +String description
    +double probability
  }
  class EventCard~S~ {
    +GameEvent event
    +canOccur(S state) bool
    +apply(S state) S
  }
  class EventDeck~S~ {
    +List~EventCard~ cards
    +int maxPerTurn
    +draw(RandomSource rng, S state) List~EventCard~
  }
  class RandomSource {
    <<interface>>
    +nextDouble() double
    +nextInt(int max) int
    +chance(double p) bool
    +uniform(double min, double max) double
  }
  class SeededRandom {
    +int seed
  }
  class GameRegistry {
    +List~GameEntry~ games
    +byId(String id) GameEntry
  }
  class GameEntry {
    +GameInfo info
    +EconGame game
    +String configAsset
    +WidgetBuilder playScreen
  }
  EventDeck *-- EventCard
  EventCard --> GameEvent
  RandomSource <|.. SeededRandom
  GameRegistry *-- GameEntry
  GameEntry --> GameInfo
  GameEntry --> GameConfig : loads
```

## 5.3 Application, data and shared services

```mermaid
classDiagram
  direction LR
  class GameController~S, A~ {
    <<Riverpod Notifier>>
    -EconGame~S, A~ game
    -RandomSource rng
    -SessionRepository repo
    +ControllerState~S~ state
    +start(String gameId, GameConfig config, int? seed)
    +submit(A action)
    +abandon()
  }
  class ControllerState~S~ {
    +String sessionId
    +List~S~ history
    +S current
    +TurnResult~S~? lastResult
    +GameOutcome? outcome
    +String? error
  }
  class SessionRepository {
    +Future~String~ startSession(SessionMeta meta)
    +Future logTurn(TurnRecord record)
    +Future endSession(String id, GameOutcome outcome)
    +Future~List~SessionRecord~~ sessionsFor(String gameId)
    +Future~List~TurnRecord~~ turnsFor(String sessionId)
    +Future clearAll()
  }
  class AppDatabase {
    +Future~Database~ open()
    -onCreate(db, version)
    -onUpgrade(db, old, new)
  }
  class SessionRecord {
    +String id
    +String gameId
    +String playerName
    +String difficulty
    +int seed
    +DateTime startedAt
    +DateTime? endedAt
    +OutcomeType? outcome
    +double? score
    +int turnsPlayed
  }
  class TurnRecord {
    +String sessionId
    +int turnNo
    +Map action
    +Map state
    +List events
    +DateTime createdAt
  }
  class ConfigLoader {
    +Future~GameConfig~ load(String gameId, Difficulty d)
  }
  class SettingsRepository {
    +String playerName
    +Difficulty difficulty
    +bool onboarded
  }
  class CsvExporter {
    +Future~File~ exportSessions(String? gameId)
    +Future~File~ exportTurns(String gameId)
    +Future share(File file)
  }
  class StatsCalculator {
    <<static>>
    +double mean(List~double~ xs)
    +double median(List~double~ xs)
    +List~double~ modes(List~double~ xs)
    +double range(List~double~ xs)
    +double variance(List~double~ xs)
    +double stdDev(List~double~ xs)
    +List~HistogramBin~ histogram(List~double~ xs, int bins)
    +StatsSummary summarise(List~double~ xs)
  }
  class StatsSummary {
    +int count
    +double mean
    +double median
    +List~double~ modes
    +double min
    +double max
    +double stdDev
  }
  class DataDetectiveController {
    +String selectedGameId
    +StatsSummary summary
    +List~HistogramBin~ histogram
    +double firstAttemptAvg
    +double laterAttemptsAvg
  }
  class ChartSeries {
    +String id
    +String label
    +List~ChartPoint~ points
    +ChartKind kind
    +SeriesRole role
  }
  GameController --> ControllerState
  GameController --> SessionRepository
  SessionRepository --> AppDatabase
  SessionRepository ..> SessionRecord
  SessionRepository ..> TurnRecord
  CsvExporter --> SessionRepository
  DataDetectiveController --> SessionRepository
  DataDetectiveController --> StatsCalculator
  StatsCalculator ..> StatsSummary
```

## 5.4 Game domain models — core games

Each game class extends `EconGame<S, A>` with its own state `S` and action `A`.

### Island Choices

```mermaid
classDiagram
  direction LR
  class IslandChoicesGame {
    +applyTurn(IslandState s, AllocateHoursAction a, RandomSource r) TurnResult
  }
  class IslandState {
    +int day
    +int food
    +int water
    +int wood
    +int shelter
    +List~DayLog~ log
  }
  class Activity {
    <<enumeration>>
    fish
    collectWater
    gatherWood
    build
  }
  class AllocateHoursAction {
    +Map~Activity,int~ hours
  }
  class OpportunityCostCalculator {
    +forgone(Map hours, IslandConfig c) Map
  }
  IslandChoicesGame ..> IslandState
  IslandChoicesGame ..> AllocateHoursAction
  IslandChoicesGame --> OpportunityCostCalculator
  AllocateHoursAction --> Activity
```

### Market Day

```mermaid
classDiagram
  direction LR
  class MarketDayGame
  class MarketState {
    +int round
    +Market market
    +List~RoundResult~ results
  }
  class Market {
    +DemandCurve demand
    +SupplyCurve supply
    +equilibrium() Equilibrium
    +trade(double price) RoundResult
  }
  class DemandCurve {
    +double a
    +double b
    +quantityAt(double p) double
    +priceAt(double q) double
  }
  class SupplyCurve {
    +double c
    +double d
    +quantityAt(double p) double
  }
  class SetPriceAction {
    +double price
  }
  class RoundResult {
    +double price
    +double qd
    +double qs
    +double traded
    +double shortage
    +double surplus
    +double balanceScore
  }
  MarketDayGame ..> MarketState
  MarketDayGame ..> SetPriceAction
  MarketState --> Market
  MarketState *-- RoundResult
  Market *-- DemandCurve
  Market *-- SupplyCurve
```

### Startup Stall

```mermaid
classDiagram
  direction LR
  class StartupStallGame
  class CostModel {
    +double fixed
    +double variablePerUnit
    +totalCost(int q) double
    +breakEvenQty(double p) int?
  }
  class StallDemand {
    +double a
    +double b
    +customers(double p, DayConditions c, RandomSource r) int
  }
  class DayConditions {
    +Weather weather
    +bool examDay
    +Weather forecast
  }
  class StallState {
    +int day
    +double cash
    +DayConditions next
    +List~DayReport~ reports
  }
  class DailyPlanAction {
    +double price
    +int quantity
  }
  class DayReport {
    +int customers
    +int sold
    +int unsold
    +double revenue
    +double cost
    +double profit
    +int? breakEvenQty
  }
  StartupStallGame --> CostModel
  StartupStallGame --> StallDemand
  StartupStallGame ..> StallState
  StartupStallGame ..> DailyPlanAction
  StallState --> DayConditions
  StallState *-- DayReport
```

### Two-Island Trade

```mermaid
classDiagram
  direction LR
  class TwoIslandTradeGame
  class TradeState {
    +TradePhase phase
    +Island a
    +Island b
    +Bundle autarkyA
    +Bundle autarkyB
    +Bundle prodA
    +Bundle prodB
    +TradeDeal? deal
  }
  class Island {
    +String name
    +double fishPerHour
    +double coconutsPerHour
    +int hours
    +ocOfFish() double
    +ocOfCoconut() double
  }
  class Bundle {
    +double fish
    +double coconuts
    +dominates(Bundle other) bool
  }
  class TradePhase {
    <<enumeration>>
    autarky
    specialise
    trade
    review
  }
  class TradeAction {
    <<sealed>>
  }
  class AllocateAction {
    +String islandId
    +int fishHours
  }
  class ProposeTradeAction {
    +double fishFromA
    +double coconutsFromB
  }
  TwoIslandTradeGame ..> TradeState
  TwoIslandTradeGame ..> TradeAction
  TradeAction <|-- AllocateAction
  TradeAction <|-- ProposeTradeAction
  TradeState *-- Island
  TradeState *-- Bundle
  TradeState --> TradePhase
```

### Central Bank Challenge

```mermaid
classDiagram
  direction LR
  class CentralBankGame
  class EconomyModel {
    +EconomyParams p
    +step(EconomyState s, Shock? shock) EconomyState
  }
  class EconomyParams {
    +double targetInflation
    +double neutralReal
    +double persistence
    +double rateSensitivity
    +double phillips
    +double okun
    +double naturalUnemployment
    +double potentialGrowth
  }
  class EconomyState {
    +int quarter
    +double inflation
    +double outputGap
    +double unemployment
    +double growth
    +double policyRate
    +double prevRate
  }
  class SetRateAction {
    +double rate
  }
  class Shock {
    +String id
    +double inflationDelta
    +double gapDelta
  }
  CentralBankGame --> EconomyModel
  CentralBankGame ..> EconomyState
  CentralBankGame ..> SetRateAction
  EconomyModel --> EconomyParams
  EconomyModel ..> Shock
```

## 5.5 Game domain models — stretch games

```mermaid
classDiagram
  direction LR
  class EconGame~S, A~ { <<abstract>> }
  class PriceWarGame
  class PayoffMatrix {
    +Payoff get(PriceChoice me, PriceChoice them)
  }
  class PriceChoice {
    <<enumeration>> high
    low
  }
  class OpponentStrategy {
    <<interface>> +String name
    +PriceChoice choose(List~RoundPlay~ history, RandomSource r)
  }
  class AlwaysLow
  class Copycat
  class Grudger
  class RandomStrategy
  class PriceWarState {
    +int round
    +OpponentStrategy opponent
    +List~RoundPlay~ plays
    +double myTotal
    +double theirTotal
  }
  class ChoosePriceAction {
    +PriceChoice choice
  }

  class FactoryFlowGame
  class ProductionFunction {
    +double tfp
    +double alpha
    +double output(double labour, double capital)
    +double marginalProductOfLabour(double l, double k)
  }
  class Station {
    +String name
    +int workers
    +double ratePerWorker
    +double capacity()
  }
  class FactoryState {
    +int round
    +double budget
    +int workers
    +int machines
    +List~Station~ stations
    +double throughput
  }
  class HireAndBuyAction {
    +int workers
    +int machines
  }
  class AssignWorkersAction {
    +Map~String,int~ perStation
  }

  EconGame <|-- PriceWarGame
  EconGame <|-- FactoryFlowGame
  OpponentStrategy <|.. AlwaysLow
  OpponentStrategy <|.. Copycat
  OpponentStrategy <|.. Grudger
  OpponentStrategy <|.. RandomStrategy
  PriceWarGame --> PayoffMatrix
  PriceWarGame ..> PriceWarState
  PriceWarState --> OpponentStrategy
  PriceWarGame ..> ChoosePriceAction
  FactoryFlowGame --> ProductionFunction
  FactoryFlowGame ..> FactoryState
  FactoryState *-- Station
  FactoryFlowGame ..> HireAndBuyAction
  FactoryFlowGame ..> AssignWorkersAction
```

# 6. Low-Level Design — core engine

## 6.1 Engine contract (Dart)

```dart
/// Every game implements this. S = the game's state, A = the player's action.
abstract class EconGame<S extends GameState, A extends PlayerAction> {
  GameInfo get info;

  /// Builds day/round 0 from the JSON config.
  S initialState(GameConfig config, RandomSource rng);

  /// Checks the action is legal BEFORE applying it (e.g. hours add up to 10).
  ValidationResult validate(S state, A action);

  /// The heart of the game: old state + decision -> new state, events, insights.
  /// Must be pure: no I/O, no DateTime.now(), randomness only via [rng].
  TurnResult<S> applyTurn(S state, A action, RandomSource rng);

  /// Called when state.isOver: win/lose, score, summary, learning line.
  GameOutcome evaluate(S state);

  /// Chart data for the play and results screens.
  List<ChartSeries> charts(List<S> history);

  /// What gets stored in the `turns.state_json` column.
  Map<String, dynamic> toLog(S state);
}
```

## 6.2 Turn algorithm (GameController.submit)

1. If `outcome != null`, ignore input.
2. `validate(current, action)` — if invalid, set `error` (shown as a snackbar) and stop.
3. `result = applyTurn(current, action, rng)`.
4. Append `result.state` to `history`; set `lastResult`.
5. `repo.logTurn(TurnRecord(sessionId, turnNo, action.toJson(), game.toLog(result.state), events))`.
6. If `result.state.isOver`: `outcome = evaluate(result.state)`; `repo.endSession(...)`; UI navigates to Results.
7. Errors from the repository are caught and shown; they never crash a game.

## 6.3 Randomness and events

- `SeededRandom(seed)` wraps `dart:math Random(seed)`. Seed is chosen at session start (`DateTime.now().millisecondsSinceEpoch % 1e9`) and stored in `sessions.seed`, so any game can be replayed exactly.
- `EventDeck.draw` checks each `EventCard` in order: if `canOccur(state)` and `rng.chance(probability)`, it is triggered. At most `maxEventsPerTurn` (config, default 1) per turn.
- Events are applied **after** the player's action and **before** end-of-turn checks.

## 6.4 Config file format

```json
{
  "gameId": "market_day",
  "version": 1,
  "base": { "rounds": 8, "demandA": 100, "demandB": 2, "supplyC": 10, "supplyD": 1,
            "minPrice": 5, "maxPrice": 60, "winAvgBalance": 80, "shockStartRound": 3 },
  "difficulty": {
    "easy":   { "showCurves": true,  "shockProbability": 0.2 },
    "normal": { "showCurves": true,  "shockProbability": 0.35 },
    "hard":   { "showCurves": false, "shockProbability": 0.5 }
  },
  "events": [
    { "id": "festival", "title": "Festival in town!", "probability": 1.0, "effect": { "demandA": 30 } }
  ]
}
```

`ConfigLoader` merges `base` with the chosen difficulty block. Unknown keys are ignored; missing keys fall back to defaults in code, so a bad edit never crashes the app.

# 7. Low-Level Design — games

Every game section lists: **state**, **action**, **parameters**, **turn sequence**, **formulas**, **win/lose & score**, **insights**, **charts**, **logged data**, **UI** and **test cases**. All quantities are rounded for display only; internal maths uses `double`.

## 7.1 Game 1 — Island Choices (scarcity, opportunity cost)

**State** — `IslandState { day, food, water, wood, shelter, log }`. **Action** — `AllocateHoursAction(hours: {fish, collectWater, gatherWood, build})`.

| Parameter | Default | Meaning |
|---|---|---|
| `hoursPerDay` | 10 | Total hours to allocate each day |
| `days` | 7 | Days to survive |
| `start` | food 6, water 6, wood 0, shelter 0 | Starting stock |
| `rate.fish` | 2 food / hour | |
| `rate.water` | 3 water / hour | |
| `rate.wood` | 2 wood / hour | |
| `rate.build` | +1 shelter / hour, uses 2 wood / hour | Can't build without wood |
| `need.food`, `need.water` | 6, 6 per day | Eaten at night |
| `stormProb` | 0.25 | If shelter < 3: lose 3 food and 3 water |
| `rainProb` | 0.20 | +6 water |
| `goodCatchProb` | 0.10 | +4 food |

**Validation** — all hours ≥ 0; sum = `hoursPerDay`; `build` hours ≤ ⌊(wood + 2·gatherWood hours)/2⌋ (wood gathered today can be used today).

**Turn sequence** — (1) produce resources; (2) build shelter (consume wood); (3) draw night event; (4) consume needs; (5) if food < 0 or water < 0 → game over (lose); (6) day += 1; if day > days → game over (win).

**Opportunity cost insight** — for each activity with h > 0, show what those h hours would have produced in the **best alternative** activity: e.g. *"Your 4 hours fishing cost you 12 water (or 8 wood)."*

**Score** — `daysSurvived × 10 + food + water + 2 × shelter`.

**Charts** — stacked bar of hours per activity per day; line chart of food, water, shelter over days.

**Logged** — hours per activity, stocks after the day, event id.

**UI** — four `NumberStepper` rows with a "hours left" counter; "End day" button enabled only when hours left = 0.

**Tests** — (a) 3h fish + 2h water + 5h wood from start → food 12, water 12, wood 10 before night; after night (no event) food 6, water 6. (b) Sum ≠ 10 is invalid. (c) Storm with shelter 2 subtracts 3/3. (d) Seeded 7-day run is reproducible.

## 7.2 Game 2 — Market Day (supply, demand, equilibrium)

**State** — `MarketState { round, market(demand, supply), results }`. **Action** — `SetPriceAction(price)`.

**Formulas**

- Demand: **Qd = a − b·P** (clamped ≥ 0). Supply: **Qs = c + d·P** (clamped ≥ 0).
- Equilibrium: **P\* = (a − c) / (b + d)**, **Q\* = a − b·P\***.
- Traded quantity = min(Qd, Qs). Shortage = max(0, Qd − Qs). Surplus = max(0, Qs − Qd).
- Balance score for the round = **100 × (1 − |Qd − Qs| / max(Qd, Qs, 1))**, clamped to [0, 100].

**Defaults** — a = 100, b = 2, c = 10, d = 1 → P\* = 30, Q\* = 40. Rounds = 8; price 5–60 (step 1).

**Shock events** (from round 3, probability by difficulty) — Festival (a + 30), Bad harvest (c − 15), New sellers arrive (c + 15), Rumour of cheaper fruit (a − 20). Shocks persist for the rest of the game (curves shift).

**Turn sequence** — (1) apply any shock drawn at the *start* of the round and announce it; (2) player sets price; (3) compute Qd, Qs, traded, balance; (4) round += 1.

**Win / score** — average balance score ≥ 80 → win. Score = average balance (0–100).

**Insights** — price above P\* → "Surplus: sellers brought more than buyers wanted. Try a lower price." Below P\* → "Shortage: buyers left empty-handed." After a shock: "Demand shifted right — the equilibrium price rose from 30 to 40."

**Charts** — `SupplyDemandChart`: demand line, supply line, horizontal line at the player's price, dot at equilibrium (hidden on Hard until after the round). Line chart of player price vs P\* by round.

**Tests** — (a) defaults give P\* = 30, Q\* = 40; (b) Festival → P\* = 40, Q\* = 50; (c) price 30 → balance 100; (d) price 40 → Qd 20, Qs 50, balance 40.

## 7.3 Game 3 — Startup Stall (costs, profit, break-even)

**State** — `StallState { day, cash, next: DayConditions, reports }`. **Action** — `DailyPlanAction(price, quantity)`.

| Parameter | Default |
|---|---|
| `startCash` | ₹500 |
| `days` | 15 |
| `fixedCostPerDay` (rent) | ₹200 |
| `variableCostPerUnit` (ingredients) | ₹15 |
| `demandA`, `demandB` | 80, 1.5 |
| Weather multipliers | sunny 1.2 (p 0.4), normal 1.0 (p 0.4), rainy 0.6 (p 0.2) |
| Exam day | × 0.7 (p 0.15) |
| Forecast accuracy | 0.8 (Easy 1.0, Hard 0.6) |
| Noise | uniform 0.9 – 1.1 |

**Formulas**

- Customers **N = max(0, round((A − B·P) × weatherMult × examMult × noise))**.
- Sold = min(quantity, N); unsold = quantity − sold (wasted).
- Revenue = P × sold. **Total cost = F + v × quantity**. **Profit = Revenue − Total cost**.
- **Break-even quantity = ⌈F / (P − v)⌉** if P > v, otherwise "never".

**Validation** — price within range; quantity ≥ 0; `v × quantity ≤ cash` (can't buy ingredients you can't afford).

**Turn sequence** — (1) show forecast; (2) player sets plan; (3) reveal actual conditions; (4) compute report; (5) cash += profit; (6) if cash < F → bankrupt (lose); if day = days → end.

**Win / score** — survive 15 days **and** finish with cash > startCash. Score = final cash − startCash.

**Insights** — "You needed to sell 10 cups just to cover rent. You sold 28, so 18 cups made profit." Price too low/high hint based on (P − v)·(A − B·P), whose best price with defaults is ≈ ₹34.

**Charts** — line chart of cash by day; bar chart of revenue vs total cost per day; break-even line on a profit-vs-quantity chart for the current price.

**Tests** — (a) F 200, v 15, P 25 → break-even 20; (b) P 35, normal weather, noise 1.0 → N = 28, profit = 35·28 − 200 − 15·28 = ₹360 when quantity = 28; (c) P ≤ v → break-even "never"; (d) bankrupt detection.

## 7.4 Game 4 — Two-Island Trade (comparative advantage)

**State** — `TradeState { phase, a, b, autarkyA, autarkyB, prodA, prodB, deal }`. **Actions** — `AllocateAction(islandId, fishHours)`, `ProposeTradeAction(fishFromA, coconutsFromB)`.

| Island | Fish / hour | Coconuts / hour | Hours | Opportunity cost of 1 fish |
|---|---|---|---|---|
| A (Big Island) | 6 | 3 | 8 | 0.5 coconut |
| B (Small Island) | 1 | 2 | 8 | 2 coconuts |

A is better at **both** goods (absolute advantage) but B has the **comparative advantage** in coconuts.

**Phases**

1. **Autarky** — player allocates hours for each island alone; bundles saved as baseline (e.g. 4/4 → A 24 fish 12 coconuts; B 4 fish 8 coconuts).
2. **Specialise** — reallocate hours (hint: each island leans towards its comparative advantage).
3. **Trade** — choose how many fish A sends and coconuts B sends. Terms of trade = coconuts per fish; mutually beneficial range is between the two opportunity costs (0.5 – 2).
4. **Review** — compare final bundles against autarky.

**Formulas** — production = rate × hours; `Bundle.dominates(other)` = fish ≥ other.fish AND coconuts ≥ other.coconuts AND at least one strictly greater.

**Win / score** — win if final A dominates autarkyA **and** final B dominates autarkyB. Score = (total fish gained + total coconuts gained) across both islands.

**Worked example (used in tests)** — A: 6h fish, 2h coconut → 36 fish, 6 coconuts; B: 8h coconut → 16 coconuts. A sends 11 fish, B sends 7 coconuts (rate ≈ 0.64). Final A 25 fish 13 coconuts (beats 24/12); B 11 fish 9 coconuts (beats 4/8). ✔

**Charts** — production possibility frontier (line) for each island with dots for autarky and final consumption (points outside the PPF show gains from trade).

## 7.5 Game 5 — Central Bank Challenge (inflation, interest rates, feedback control)

**State** — `EconomyState { quarter, inflation π, outputGap y, unemployment u, growth g, policyRate i, prevRate }`. **Action** — `SetRateAction(rate)` (0–15 %, step 0.25).

**Model (one step = one quarter; all in %)** — the rate set **last** quarter affects the economy **this** quarter (policy delay):

- Real rate: **r = i(t−1) − π(t)**
- Output gap: **y(t+1) = ρ·y(t) − σ·(r − r\*) + shockY**, clamped to [−6, 6]
- Inflation: **π(t+1) = π(t) + κ·y(t) + shockπ**
- Unemployment (Okun): **u(t+1) = u\* − θ·y(t+1)**
- Growth: **g(t+1) = gPotential + y(t+1)**

| Parameter | Value |
|---|---|
| Target inflation π\* | 4.0 |
| Neutral real rate r\* | 1.5 |
| Persistence ρ | 0.75 |
| Rate sensitivity σ | 0.4 |
| Phillips slope κ | 0.25 |
| Okun coefficient θ | 0.5 |
| Natural unemployment u\* | 6.0 |
| Potential growth | 6.0 |
| Starting values | π 6.5, y 1.0, i 6.0, u 5.5 |
| Quarters | 12 |

**Shocks** (p 0.3 per quarter) — Oil price spike (π + 1.0), Good monsoon (π − 0.7), Global slowdown (y − 1.0), Investment boom (y + 0.8).

**Win / lose** — Lose immediately ("crisis") if π > 12 or u > 10. Win if the average inflation of the last 4 quarters is within 2–6 and unemployment never exceeded 9. Score = max(0, 100 − 2·Σ|π − 4| − 3·Σ max(0, u − 7)).

**Engineering insight** — explained as a **thermostat with a delay**: reacting too strongly causes overshoot and oscillation; the Results screen shows the inflation line against the 2–6 % target band to make this visible.

**Charts** — dashboard of four line charts (π with target band, i, u, g) by quarter.

**Tests** — first step with i held at 6: r = 6 − 6.5 = −0.5; y = 0.75·1 − 0.4·(−0.5 − 1.5) = **1.55**; π = 6.5 + 0.25·1 = **6.75**; u = 6 − 0.5·1.55 = **5.225**.

## 7.6 Stretch — Price War (game theory)

Payoff matrix (₹ profit per round, me / them): High–High 60/60; Low–Low 30/30; High–Low 10/80; Low–High 80/10. 10 rounds (shown to player as "about 10"). Opponents: **Copycat** (tit-for-tat: starts High, then copies your last move), **Always Low**, **Grudger** (High until you go Low once, then Low forever), **Random** (50/50). Score = your total; the Results screen compares it with "both always High = ₹600" to show the value of cooperation. Tests: Copycat vs always-High player → 600 each.

## 7.7 Stretch — Factory Flow (production, diminishing returns, bottlenecks)

- Mode 1 (budget): **Q = A·L^α·K^(1−α)**, A = 10, α = 0.5; wage ₹100/worker, machine ₹200; budget ₹2,000. Optimum spends half on each → L = 10, K = 5, Q ≈ 70.7. Marginal product of labour **MPL = α·Q / L** shown as the player adds workers (diminishing returns).
- Mode 2 (line): stations Cut → Assemble → Paint with rates 5, 3, 4 units/worker; 8 workers to assign; **throughput = min(station capacities)**. Insight highlights the bottleneck station.

## 7.8 Optimized answer (play review)

After every game the Results screen has a second tab, **Optimized answer**. It shows the best play for *the same luck the player had* (same weather, shocks, news), so the only difference is the decisions. Each game implements `review(history)` in `lib/games/<id>/domain/<id>_review.dart` and returns a `PlayReview`: optimality score, the best plan, a turn-by-turn comparison, tips and the lesson.

**Optimality score = 100 × your score ÷ best score**, kept in 0–100 (shown to one decimal).

| Game | How the best answer is found | Exact? |
|---|---|---|
| Island Choices | Search every split of the hours, day by day, with the player's night events; drop plans that run out; keep only plans not beaten on both food and water (same wood and shelter). Shelter is never built above the safe level. | Yes (checked against brute force in tests) |
| Market Day | For each round, every price min–max in that round's market; keep the highest balance score. | Yes |
| Startup Stall | For each day, the same weather/exam/luck (luck recovered from customers), every price, cups = customers. Default normal day: ₹35 × 28 cups → ₹360 (§7.3 test b). | Yes, given the recovered luck |
| Two-Island Trade | No luck: every Specialise split and every trade, from the player's own Alone baseline. Worked example (§7.4) → gain 10 = optimal. | Yes |
| Central Bank | Same shocks; start from Taylor rules and the player's rates, then improve one quarter at a time. Rate changes are limited to under 2% a quarter, like a real central bank. | Very good, not guaranteed |

The latest review per game is saved on the phone (`ReviewRepository`, per player) and opened from the game's Home card ("See the optimized answer"). Signed-in players also upload `optimality` with each finished game (`game_sessions.optimality`).

# 8. Data design

## 8.1 Entity–relationship diagram

```mermaid
erDiagram
  SESSIONS ||--o{ TURNS : contains
  SESSIONS {
    TEXT id PK "uuid v4"
    TEXT game_id "e.g. market_day"
    TEXT player_name
    TEXT difficulty "easy | normal | hard"
    INTEGER seed
    TEXT app_version
    INTEGER started_at "epoch ms"
    INTEGER ended_at "nullable"
    TEXT outcome "win | lose | abandoned, nullable"
    REAL score "nullable"
    INTEGER turns_played
  }
  TURNS {
    INTEGER id PK "autoincrement"
    TEXT session_id FK
    INTEGER turn_no
    TEXT action_json
    TEXT state_json
    TEXT events_json
    INTEGER created_at "epoch ms"
  }
```

```sql
CREATE TABLE sessions (
  id TEXT PRIMARY KEY, game_id TEXT NOT NULL, player_name TEXT NOT NULL,
  difficulty TEXT NOT NULL, seed INTEGER NOT NULL, app_version TEXT NOT NULL,
  started_at INTEGER NOT NULL, ended_at INTEGER, outcome TEXT, score REAL,
  turns_played INTEGER NOT NULL DEFAULT 0
);
CREATE TABLE turns (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  session_id TEXT NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
  turn_no INTEGER NOT NULL, action_json TEXT NOT NULL, state_json TEXT NOT NULL,
  events_json TEXT NOT NULL, created_at INTEGER NOT NULL
);
CREATE INDEX idx_sessions_game ON sessions(game_id);
CREATE INDEX idx_turns_session ON turns(session_id);
```

Sessions left unfinished when the app closes are marked `abandoned` on next launch.

## 8.2 CSV export

- `sessions_<game>_<date>.csv` — one row per session: id, game, player, difficulty, started, duration (s), outcome, score, turns.
- `turns_<game>_<date>.csv` — one row per turn with the action and state JSON **flattened** into columns (e.g. `action.price`, `state.cash`), ready for Google Sheets.

## 8.3 Data Detective statistics

| Statistic | Definition used |
|---|---|
| Mean | Σx / n |
| Median | middle value of sorted list; average of the two middle values when n is even |
| Mode(s) | most frequent value(s) after rounding scores to whole numbers; "no mode" if all unique |
| Range | max − min |
| Standard deviation | population SD √(Σ(x − mean)² / n), labelled "spread" for beginners |
| Histogram | `bins` equal-width bins between min and max (default 5) |
| Learning curve | average score of each player's 1st attempt vs their later attempts |

Edge cases: n = 0 shows "Play a few games first"; n = 1 shows the value with SD = 0.

# 9. Implementation plan (for Claude Code)

## 9.1 Sprints, aligned with the Saturday timeline

| Sprint | Due (Saturday) | Scope | Acceptance criteria |
|---|---|---|---|
| **S0 — Foundation** | 31 Oct 2026 | Flutter project, theme, go_router, Riverpod, core engine (§6), SeededRandom, EventDeck, ConfigLoader, AppDatabase + SessionRepository, GameRegistry, Home, Welcome, Settings, GameScaffold, ResultsScreen, **Game 1 Island Choices** | App runs on an Android phone; Island Choices playable end-to-end; sessions/turns saved in SQLite; all §7.1 tests pass; `flutter analyze` clean. |
| **S1 — Market Day** | 7 Nov 2026 | Game 2 + `SupplyDemandChart`; ConceptIntro screen + `concept_cards.json` | §7.2 tests pass; curves shift visibly after a shock; **v0.2 APK** installed on Purvansh's phone. |
| **S2 — Startup Stall** | 21 Nov 2026 | Game 3 + cash/revenue/cost charts | §7.3 tests pass; forecast vs actual shown; bankruptcy path works. |
| **S3 — Two-Island Trade** | 28 Nov 2026 | Game 4 + PPF chart; multi-phase flow | §7.4 worked example passes as a test; phases cannot be skipped. |
| **S4 — Central Bank** | 12 Dec 2026 | Game 5 + four-chart dashboard with target band | §7.5 first-step test passes; crisis lose path works. |
| **S5 — Data Detective** | 19 Dec 2026 | StatsCalculator, DataDetective screen, histogram, CSV export + share, Glossary | Stats unit tests (even/odd n, multi-mode, n = 0/1) pass; CSV opens correctly in Google Sheets. |
| **S6 — Stretch & release** | 2 Jan 2027 | Price War and/or Factory Flow; polish; app icon; signed release APK | Release APK on GitHub Releases; no analyzer warnings; all tests green. |

## 9.2 Definition of done (every sprint)

1. `flutter analyze` shows no issues; `flutter test` passes.
2. Every formula in the domain layer has a unit test with the numbers from this document.
3. Each new public class/method has a short doc comment written for a beginner.
4. Game numbers come from `assets/config/<game>.json`, not hard-coded.
5. Tested on a real Android phone in portrait, with large system font.
6. The mentor walks Purvansh through the new code in the Saturday session.

## 9.3 Coding conventions

- `lib/core/**` and `lib/games/*/domain/**` must **not** import `package:flutter`.
- State classes are immutable (`final` fields, `copyWith`); actions are `final class` subclasses of a `sealed` per-game action type.
- No `DateTime.now()` or `Random()` inside the domain layer — use injected values.
- File names `snake_case.dart`; one public class per file where reasonable.
- Money shown with `₹` and no decimals; percentages to one decimal place.
- Commit per feature with clear messages; tag releases `v0.x.y`.

## 9.4 Build and release

- Debug: `flutter run` on a USB-connected phone.
- Release: the upload keystore lives outside the repo (`~/econplay-upload-keystore.jks`, set up in `android/key.properties`). Build the Play bundle with `flutter build appbundle --release --dart-define-from-file=env.json`.
- Version scheme `MAJOR.MINOR.PATCH+BUILD` in `pubspec.yaml`; bump MINOR for each new game.

# 10. Risks and technical mitigations

| Risk | Mitigation |
|---|---|
| Game balance feels too easy/hard | Numbers in JSON; Data Detective shows score spread; adjust after playtests. |
| Charts cluttered on small phones | Max 2 series per chart on play screens; full dashboards only on Results. |
| Too much code for Purvansh to follow | Strict layer separation; each game's domain is one small folder; Saturday walkthroughs. |
| Data loss on app update | `onUpgrade` migrations; never drop tables; CSV export before reset. |
| Scope creep | Core five games first; stretch games only in S6. |

# Appendix — Glossary of technical terms

| Term | Meaning |
|---|---|
| HLD | High-Level Design: the main parts of the system and how they connect. |
| LLD | Low-Level Design: the detailed rules, data and logic inside each part. |
| Class diagram | A picture of the classes in the code, their fields/methods and how they relate. |
| Domain layer | The part of the code that holds the real rules (here: the economics). |
| Immutable state | Data that is never changed in place; each turn creates a new copy. |
| Seed | A starting number for the random generator; same seed → same "random" game. |
| Riverpod / Notifier | A Flutter tool for holding app state outside the widgets. |
| Repository | A class that hides how data is stored (SQLite) from the rest of the app. |
