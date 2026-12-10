import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/game/logic/aim_optics.dart';
import 'package:carrom_game/game/logic/computer_player.dart';
import 'package:carrom_game/game/logic/rules.dart';

void main() {
  group('AimOptics swept-circle preview & reflection math', () {
    test('detects swept-circle cut impact on coin and computes line-of-centers deflection', () {
      // Coin centered slightly right of striker aim line, still within R_s + R_c.
      const offsetX = GameConstants.coinRadiusWorld + GameConstants.strikerRadiusWorld * 0.5;
      final preview = AimOptics.compute(
        originX: 0.0,
        originY: 3.12,
        dirX: 0.0,
        dirY: -1.0,
        coins: const [
          BoardCoinSnapshot(type: CoinType.white, x: offsetX, y: 0.0),
        ],
      );

      expect(preview.hasDeflection, isTrue);
      expect(preview.isBankBounce, isFalse);
      // Striker stops above impact (hitY > 0 because impact happens at combinedR before y=0).
      expect(preview.hitY, greaterThan(0.0));
      // Struck coin gets pushed rightward (+X) and upward (-Y).
      expect(preview.deflectDirX, greaterThan(0.2));
      expect(preview.deflectDirY, lessThan(-0.3));
      final norm = math.sqrt(
        preview.deflectDirX * preview.deflectDirX +
            preview.deflectDirY * preview.deflectDirY,
      );
      expect(norm, closeTo(1.0, 1e-5));
    });

    test('computes mirror cushion bounce when aiming diagonally at right wall', () {
      const diag = 0.70710678;
      final preview = AimOptics.compute(
        originX: 0.0,
        originY: 3.12,
        dirX: diag,
        dirY: -diag,
        coins: const [],
      );

      expect(preview.hasDeflection, isTrue);
      expect(preview.isBankBounce, isTrue);
      // Bounce reflects horizontal direction from +X to -X while keeping upward -Y.
      expect(preview.deflectDirX, closeTo(-diag, 0.01));
      expect(preview.deflectDirY, closeTo(-diag, 0.01));
    });
  });
}

