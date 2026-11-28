/// The costs of running the stall: rent (fixed) plus ingredients (variable).
///
/// Economics idea: **fixed costs** stay the same however much you sell;
/// **variable costs** grow with every unit you make.
class CostModel {
  const CostModel({required this.fixed, required this.variablePerUnit});

  /// Rent per day (₹), paid no matter what.
  final double fixed;

  /// Ingredients per cup (₹).
  final double variablePerUnit;

  /// Ingredients for [quantity] cups: v × q.
  /// This is the cash you need up front to make the cups.
  double ingredientCost(int quantity) => variablePerUnit * quantity;

  /// Total cost = F + v × q.
  /// Rent plus ingredients for every cup you MADE (sold or not).
  double totalCost(int quantity) => fixed + ingredientCost(quantity);

  /// Each cup sold at [price] earns P − v towards paying the rent.
  /// Economists call this the **contribution margin**.
  double marginPerUnit(double price) => price - variablePerUnit;

  /// Break-even quantity = ⌈F / (P − v)⌉: how many cups you must sell just to
  /// pay the rent. Rounded UP because you can't sell part of a cup.
  ///
  /// If the price is not above the ingredient cost (P ≤ v), every cup earns
  /// nothing (or loses money), so you can never cover the rent: returns null
  /// ("never").
  int? breakEvenQty(double price) {
    final margin = marginPerUnit(price);
    if (margin <= 0) return null;
    return (fixed / margin).ceil();
  }
}
