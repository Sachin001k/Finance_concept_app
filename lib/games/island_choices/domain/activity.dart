/// The four things you can spend your hours on each day on the island.
enum Activity {
  fish('Fishing', 'food'),
  collectWater('Collecting water', 'water'),
  gatherWood('Gathering wood', 'wood'),
  build('Building shelter', 'shelter');

  const Activity(this.label, this.produces);

  /// Name shown to the player.
  final String label;

  /// What one hour of this activity produces.
  final String produces;
}
