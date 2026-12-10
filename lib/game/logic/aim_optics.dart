import 'dart:math' as math;

import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/game/logic/computer_player.dart';

/// Pure-Dart result of sweeping the striker disc along an aim direction.
class AimRayPreview {
  const AimRayPreview({
    required this.travelDistance,
    required this.hitX,
    required this.hitY,
    required this.hasDeflection,
    required this.isBankBounce,
    required this.deflectStartX,
    required this.deflectStartY,
    required this.deflectDirX,
    required this.deflectDirY,
  });

  final double travelDistance;
  final double hitX;
  final double hitY;
  final bool hasDeflection;
  final bool isBankBounce;
  final double deflectStartX;
  final double deflectStartY;
  final double deflectDirX;
  final double deflectDirY;
}

/// Computes swept-circle intersection against active board coins and the four
/// cushion walls for realistic cut-shot deflection & cushion rebound previews.
class AimOptics {
  AimOptics._();

  static const double _strikerR = GameConstants.strikerRadiusWorld;
  static const double _coinR = GameConstants.coinRadiusWorld;
  static const double _combinedR = _strikerR + _coinR;
  static const double _wallClearLimit =
      GameConstants.playableHalfWorld - _strikerR;

  /// Computes the first contact along normalized ([dirX], [dirY]) from
  /// ([originX], [originY]) up to [maxDistance].
  static AimRayPreview compute({
    required double originX,
    required double originY,
    required double dirX,
    required double dirY,
    required List<BoardCoinSnapshot> coins,
    double maxDistance = 9.0,
  }) {
    final len = math.sqrt(dirX * dirX + dirY * dirY);
    if (len < 1e-6) {
      return AimRayPreview(
        travelDistance: 0.0,
        hitX: originX,
        hitY: originY,
        hasDeflection: false,
        isBankBounce: false,
        deflectStartX: originX,
        deflectStartY: originY,
        deflectDirX: 0.0,
        deflectDirY: -1.0,
      );
    }
    final ux = dirX / len;
    final uy = dirY / len;

    var bestT = maxDistance;
    BoardCoinSnapshot? hitCoin;
    var wallNormalX = 0.0;
    var wallNormalY = 0.0;
    var hitWall = false;

    // 1. Check inner cushion walls for striker center radius clearance.
    if (ux > 1e-6) {
      final t = (_wallClearLimit - originX) / ux;
      if (t > 0.01 && t < bestT) {
        bestT = t;
        hitWall = true;
        wallNormalX = -1.0;
        wallNormalY = 0.0;
      }
    } else if (ux < -1e-6) {
      final t = (-_wallClearLimit - originX) / ux;
      if (t > 0.01 && t < bestT) {
        bestT = t;
        hitWall = true;
        wallNormalX = 1.0;
        wallNormalY = 0.0;
      }
    }

    if (uy > 1e-6) {
      final t = (_wallClearLimit - originY) / uy;
      if (t > 0.01 && t < bestT) {
        bestT = t;
        hitWall = true;
        wallNormalX = 0.0;
        wallNormalY = -1.0;
      }
    } else if (uy < -1e-6) {
      final t = (-_wallClearLimit - originY) / uy;
      if (t > 0.01 && t < bestT) {
        bestT = t;
        hitWall = true;
        wallNormalX = 0.0;
        wallNormalY = 1.0;
      }
    }

    // 2. Swept-circle intersection with each coin: |origin + u*t - c| = _combinedR.
    const rSq = _combinedR * _combinedR;
    for (final c in coins) {
      final ocx = originX - c.x;
      final ocy = originY - c.y;
      final b = ocx * ux + ocy * uy;
      final cTerm = (ocx * ocx + ocy * ocy) - rSq;
      final disc = b * b - cTerm;
      if (disc < 0.0) continue;
      final t = -b - math.sqrt(disc);
      if (t > 0.02 && t < bestT) {
        bestT = t;
        hitCoin = c;
        hitWall = false;
      }
    }

    final hx = originX + ux * bestT;
    final hy = originY + uy * bestT;

    if (hitCoin != null) {
      final dx = hitCoin.x - hx;
      final dy = hitCoin.y - hy;
      final dLen = math.sqrt(dx * dx + dy * dy);
      if (dLen > 1e-5) {
        return AimRayPreview(
          travelDistance: bestT,
          hitX: hx,
          hitY: hy,
          hasDeflection: true,
          isBankBounce: false,
          deflectStartX: hitCoin.x,
          deflectStartY: hitCoin.y,
          deflectDirX: dx / dLen,
          deflectDirY: dy / dLen,
        );
      }
    }

    if (hitWall) {
      // Reflected direction R = U - 2*(U . N)*N
      final dot = ux * wallNormalX + uy * wallNormalY;
      final rx = ux - 2.0 * dot * wallNormalX;
      final ry = uy - 2.0 * dot * wallNormalY;
      final rLen = math.sqrt(rx * rx + ry * ry);
      if (rLen > 1e-5) {
        return AimRayPreview(
          travelDistance: bestT,
          hitX: hx,
          hitY: hy,
          hasDeflection: true,
          isBankBounce: true,
          deflectStartX: hx,
          deflectStartY: hy,
          deflectDirX: rx / rLen,
          deflectDirY: ry / rLen,
        );
      }
    }

    return AimRayPreview(
      travelDistance: bestT,
      hitX: hx,
      hitY: hy,
      hasDeflection: false,
      isBankBounce: false,
      deflectStartX: hx,
      deflectStartY: hy,
      deflectDirX: ux,
      deflectDirY: uy,
    );
  }
}

