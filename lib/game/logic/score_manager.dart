import 'dart:math' as math;

import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/game/logic/rules.dart';

/// Pure scoring helpers built on top of the single points table in
/// [GameConstants]. Zero Flame/Flutter dependencies.
class ScoreManager {
  const ScoreManager._();

  /// Returns the point value of [coin] from [GameConstants].
  static int pointsForCoin(CoinType coin) => coin.points;

  /// Adds [delta] to [currentScore] and clamps at [GameConstants.minScore].
  static int applyDelta(int currentScore, int delta) {
    return math.max(GameConstants.minScore, currentScore + delta);
  }

  /// Deducts [penalty] from [currentScore] and clamps at [GameConstants.minScore].
  static int deductPenalty(int currentScore, int penalty) {
    return math.max(GameConstants.minScore, currentScore - penalty);
  }

  /// Sums points for an iterable of coins scored by a shooter.
  static int sumCoinPoints(Iterable<CoinType> coins) {
    var total = 0;
    for (final coin in coins) {
      total += coin.points;
    }
    return total;
  }
}
