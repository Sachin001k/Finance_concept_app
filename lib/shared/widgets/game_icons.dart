import 'package:flutter/material.dart';

/// Turns the icon *name* stored in a game's GameInfo into a Flutter icon.
/// (The game logic stores a name because it is not allowed to use Flutter.)
IconData gameIcon(String name) => switch (name) {
  'island' => Icons.beach_access,
  'market' => Icons.storefront,
  'stall' => Icons.local_cafe,
  'trade' => Icons.sailing,
  'bank' => Icons.account_balance,
  'price_war' => Icons.sports_kabaddi,
  'factory' => Icons.precision_manufacturing,
  _ => Icons.videogame_asset,
};
