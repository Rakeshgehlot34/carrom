import 'dart:math' as math;

import 'package:carrom_game/core/constants.dart';

/// Pure geometric & kinematic pocket capture calculations.
///
/// Ensures coins and the striker only drop into a corner pocket once at least
/// 60% of the piece's circular area has entered the black pit, rather than
/// vanishing as soon as they brush or touch the rim.
class PocketPhysics {
  PocketPhysics._();

  /// Computes the fraction `[0.0, 1.0]` of a piece's circular area (radius
  /// [pieceRadius]) lying inside a circular pocket pit (radius [pocketRadius])
  /// when their centers are [distance] apart.
  static double overlapAreaFraction({
    required double pieceRadius,
    required double pocketRadius,
    required double distance,
  }) {
    if (pieceRadius <= 0 || pocketRadius <= 0) return 0.0;
    final d = distance.abs();
    if (d >= pieceRadius + pocketRadius) return 0.0;

    final pieceArea = math.pi * pieceRadius * pieceRadius;
    if (d <= (pocketRadius - pieceRadius).abs()) {
      final minR = math.min(pieceRadius, pocketRadius);
      return ((math.pi * minR * minR) / pieceArea).clamp(0.0, 1.0);
    }

    final r1Sq = pieceRadius * pieceRadius;
    final r2Sq = pocketRadius * pocketRadius;
    final dSq = d * d;

    final cos1 =
        ((dSq + r1Sq - r2Sq) / (2.0 * d * pieceRadius)).clamp(-1.0, 1.0);
    final cos2 =
        ((dSq + r2Sq - r1Sq) / (2.0 * d * pocketRadius)).clamp(-1.0, 1.0);

    final part1 = r1Sq * math.acos(cos1);
    final part2 = r2Sq * math.acos(cos2);
    final cross =
        (-d + pieceRadius + pocketRadius) *
        (d + pieceRadius - pocketRadius) *
        (d - pieceRadius + pocketRadius) *
        (d + pieceRadius + pocketRadius);
    final part3 = cross > 0 ? 0.5 * math.sqrt(cross) : 0.0;

    return ((part1 + part2 - part3) / pieceArea).clamp(0.0, 1.0);
  }

  /// Returns whether a piece has entered deep enough (`>= minEnterFraction`,
  /// defaulting to 60%) to drop completely into the pocket.
  static bool shouldCapturePiece({
    required double pieceRadius,
    required double distance,
    required double velocityX,
    required double velocityY,
    required double toPocketX,
    required double toPocketY,
    double pocketRadius = GameConstants.pocketRadiusWorld,
    double minEnterFraction = GameConstants.pocketMinEnterFraction,
  }) {
    final overlap = overlapAreaFraction(
      pieceRadius: pieceRadius,
      pocketRadius: pocketRadius,
      distance: distance,
    );
    if (overlap < minEnterFraction) {
      return false;
    }

    if (overlap >= GameConstants.pocketDeepEnterFraction) {
      return true;
    }

    // In the 60%..78% rim band, allow fast glancing shots moving outward away
    // from the pocket center to skim off the rim naturally.
    final speedSq = velocityX * velocityX + velocityY * velocityY;
    final movingOutward = velocityX * toPocketX + velocityY * toPocketY < 0.0;
    const fastRimOutSpeedSq =
        GameConstants.pocketFastRimOutSpeed * GameConstants.pocketFastRimOutSpeed;
    if (movingOutward && speedSq > fastRimOutSpeedSq) {
      return false;
    }

    return true;
  }
}

