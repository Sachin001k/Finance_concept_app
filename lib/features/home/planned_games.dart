/// The games we plan to build, shown on Home as "coming soon" until their
/// sprint is done. Once a game is in `allGames` its real card replaces this.
class PlannedGame {
  const PlannedGame(this.id, this.title, this.concept, this.iconName, this.sprint);

  final String id;
  final String title;
  final String concept;
  final String iconName;
  final String sprint;
}

const List<PlannedGame> plannedGames = [
  PlannedGame('island_choices', 'Island Choices', 'Scarcity & opportunity cost', 'island', 'S0b'),
  PlannedGame('market_day', 'Market Day', 'Supply, demand & equilibrium', 'market', 'S1'),
  PlannedGame('startup_stall', 'Startup Stall', 'Costs, profit & break-even', 'stall', 'S2'),
  PlannedGame('two_island_trade', 'Two-Island Trade', 'Comparative advantage', 'trade', 'S3'),
  PlannedGame('central_bank', 'Central Bank Challenge', 'Inflation & interest rates', 'bank', 'S4'),
  PlannedGame('price_war', 'Price War', 'Game theory', 'price_war', 'S6'),
  PlannedGame('factory_flow', 'Factory Flow', 'Production & bottlenecks', 'factory', 'S6'),
];
