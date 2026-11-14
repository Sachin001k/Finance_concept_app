import '../../../core/engine/game_config.dart';
import 'activity.dart';

/// All the numbers that make Island Choices easy or hard (DESIGN.md §7.1).
///
/// They come from `assets/config/island_choices.json`. The values after
/// `fallback:` are the defaults used if the JSON is missing a number.
class IslandRules {
  const IslandRules({
    this.hoursPerDay = 10,
    this.days = 7,
    this.startFood = 6,
    this.startWater = 6,
    this.startWood = 0,
    this.startShelter = 0,
    this.fishRate = 2,
    this.waterRate = 3,
    this.woodRate = 2,
    this.buildRate = 1,
    this.buildWoodCost = 2,
    this.needFood = 6,
    this.needWater = 6,
    this.stormProb = 0.25,
    this.stormLoss = 3,
    this.safeShelter = 3,
    this.rainProb = 0.20,
    this.rainWater = 6,
    this.goodCatchProb = 0.10,
    this.goodCatchFood = 4,
    this.maxEventsPerNight = 1,
  });

  factory IslandRules.fromConfig(GameConfig c) => IslandRules(
    hoursPerDay: c.integer('hoursPerDay', fallback: 10),
    days: c.integer('days', fallback: 7),
    startFood: c.integer('start.food', fallback: 6),
    startWater: c.integer('start.water', fallback: 6),
    startWood: c.integer('start.wood', fallback: 0),
    startShelter: c.integer('start.shelter', fallback: 0),
    fishRate: c.integer('rate.fish', fallback: 2),
    waterRate: c.integer('rate.water', fallback: 3),
    woodRate: c.integer('rate.wood', fallback: 2),
    buildRate: c.integer('rate.build', fallback: 1),
    buildWoodCost: c.integer('rate.buildWoodCost', fallback: 2),
    needFood: c.integer('need.food', fallback: 6),
    needWater: c.integer('need.water', fallback: 6),
    stormProb: c.number('stormProb', fallback: 0.25),
    stormLoss: c.integer('stormLoss', fallback: 3),
    safeShelter: c.integer('safeShelter', fallback: 3),
    rainProb: c.number('rainProb', fallback: 0.20),
    rainWater: c.integer('rainWater', fallback: 6),
    goodCatchProb: c.number('goodCatchProb', fallback: 0.10),
    goodCatchFood: c.integer('goodCatchFood', fallback: 4),
    maxEventsPerNight: c.integer('maxEventsPerTurn', fallback: 1),
  );

  /// Hours to share out each day. This limit is what makes time *scarce*.
  final int hoursPerDay;

  /// Days you must survive to win.
  final int days;

  final int startFood;
  final int startWater;
  final int startWood;
  final int startShelter;

  /// Food per hour of fishing.
  final int fishRate;

  /// Water per hour of collecting.
  final int waterRate;

  /// Wood per hour of gathering.
  final int woodRate;

  /// Shelter per hour of building.
  final int buildRate;

  /// Wood used up per hour of building (you can't build without wood).
  final int buildWoodCost;

  /// Food and water eaten every night.
  final int needFood;
  final int needWater;

  /// Storm: chance per night, and food AND water lost if shelter < [safeShelter].
  final double stormProb;
  final int stormLoss;
  final int safeShelter;

  /// Rain: chance per night, and water gained.
  final double rainProb;
  final int rainWater;

  /// Good catch: chance per night, and food gained.
  final double goodCatchProb;
  final int goodCatchFood;

  final int maxEventsPerNight;

  /// How much one hour of [a] produces.
  int ratePerHour(Activity a) => switch (a) {
    Activity.fish => fishRate,
    Activity.collectWater => waterRate,
    Activity.gatherWood => woodRate,
    Activity.build => buildRate,
  };
}
