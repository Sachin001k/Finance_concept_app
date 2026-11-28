import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/rewards/wallet.dart';

/// Saves each player's [Wallet] on the phone as a JSON string.
///
/// Guests and each signed-in account get their own key, so two people sharing
/// a phone don't mix up their coins.
class RewardsRepository {
  RewardsRepository(this._prefs);

  final SharedPreferences _prefs;

  static const guestKey = 'guest';

  String _key(String owner) => 'wallet_v1_$owner';

  /// True if a wallet has been saved for [owner] before.
  bool has(String owner) => _prefs.containsKey(_key(owner));

  /// The saved wallet, or an empty one if nothing (or something broken) is saved.
  Wallet load(String owner) {
    final raw = _prefs.getString(_key(owner));
    if (raw == null) return const Wallet();
    try {
      final json = jsonDecode(raw);
      return json is Map<String, dynamic> ? Wallet.fromJson(json) : const Wallet();
    } catch (_) {
      return const Wallet();
    }
  }

  Future<void> save(String owner, Wallet wallet) => _prefs.setString(_key(owner), jsonEncode(wallet.toJson()));

  /// Settings → Reset data also clears coins.
  Future<void> clear(String owner) => _prefs.remove(_key(owner));
}
