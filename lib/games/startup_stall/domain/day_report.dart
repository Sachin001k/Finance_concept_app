import 'day_conditions.dart';

/// What happened on one day at the stall, kept for charts and the results screen.
class DayReport {
  const DayReport({
    required this.day,
    required this.price,
    required this.quantity,
    required this.conditions,
    required this.customers,
    required this.sold,
    required this.unsold,
    required this.revenue,
    required this.cost,
    required this.profit,
    required this.breakEvenQty,
    required this.cashAfter,
  });

  final int day;

  /// The player's plan: price per cup and cups made.
  final double price;
  final int quantity;

  /// The real weather, exam day and what the forecast had said.
  final DayConditions conditions;

  /// People who wanted to buy.
  final int customers;

  /// Cups actually sold = min(cups made, customers).
  final int sold;

  /// Cups made but not sold (wasted ingredients).
  final int unsold;

  /// Money from sales = P × sold.
  final double revenue;

  /// Total cost = rent + ingredients for every cup made.
  final double cost;

  /// Profit = revenue − total cost (negative means a loss).
  final double profit;

  /// Cups you needed to sell to pay the rent (null = "never" at this price).
  final int? breakEvenQty;

  /// Cash at the end of the day.
  final double cashAfter;

  /// Customers who wanted a cup but you had run out.
  int get missedCustomers => customers - sold;

  Map<String, dynamic> toJson() => {
    'day': day,
    'price': price,
    'quantity': quantity,
    ...conditions.toJson(),
    'customers': customers,
    'sold': sold,
    'unsold': unsold,
    'revenue': revenue,
    'cost': cost,
    'profit': profit,
    'breakEvenQty': breakEvenQty,
    'cash': cashAfter,
  };
}
