import 'dart:math' as math;

import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';

/// Immutable snapshot of an active coin on the board in Forge2D world meters.
class BoardCoinSnapshot {
  const BoardCoinSnapshot({
    required this.type,
    required this.x,
    required this.y,
  });

  final CoinType type;
  final double x;
  final double y;
}

/// Complete deterministic shot instruction produced by [ComputerShotSolver].
class ComputerShotPlan {
  const ComputerShotPlan({
    required this.strikerX,
    required this.aimDirectionX,
    required this.aimDirectionY,
    required this.power,
    required this.shotDescription,
    required this.score,
  });

  final double strikerX;
  final double aimDirectionX;
  final double aimDirectionY;

  /// Normalized power in `[0.0, 1.0]`.
  final double power;

  final String shotDescription;
  final double score;
}

class _Vec2 {
  const _Vec2(this.x, this.y);

  final double x;
  final double y;

  _Vec2 operator +(_Vec2 other) => _Vec2(x + other.x, y + other.y);
  _Vec2 operator -(_Vec2 other) => _Vec2(x - other.x, y - other.y);
  _Vec2 operator *(double s) => _Vec2(x * s, y * s);

  double get length2 => x * x + y * y;
  double get length => math.sqrt(length2);

  double dot(_Vec2 other) => x * other.x + y * other.y;

  _Vec2 normalized() {
    final len = length;
    if (len < 1e-9) return const _Vec2(0, 1);
    return _Vec2(x / len, y / len);
  }
}

/// Deterministic geometric & physics-informed Carrom shot solver for the
/// Computer opponent.
///
/// Selects the highest-value legal baseline placement, target coin/pocket,
/// direct cut or single-cushion bank angle, and damping-compensated shot speed
/// while respecting Carrom Queen cover, last-coin protection, and striker
/// scratch safety.
class ComputerShotSolver {
  ComputerShotSolver._();

  static const double _playableHalf = GameConstants.playableHalfWorld;
  static const double _coinR = GameConstants.coinRadiusWorld;
  static const double _strikerR = GameConstants.strikerRadiusWorld;
  static const double _impactDist = _strikerR + _coinR;
  static const double _strikerClearLimit = _playableHalf - _strikerR;
  static const double _pocketOffset = GameConstants.pocketCenterOffsetWorld;

  static const List<_Vec2> _pockets = [
    _Vec2(-_pocketOffset, -_pocketOffset),
    _Vec2(_pocketOffset, -_pocketOffset),
    _Vec2(-_pocketOffset, _pocketOffset),
    _Vec2(_pocketOffset, _pocketOffset),
  ];

  // Physics constants derived from GameConstants masses & damping:
  // m_s / m_c = strikerDensity * R_s^2 / (coinDensity * R_c^2) ≈ 4.03
  static final double _massRatioFactor = _computeMassTransferFactor();
  static final double _strikerFollowFactor = _computeStrikerFollowFactor();

  static double _computeMassTransferFactor() {
    const ms =
        GameConstants.strikerDensity * _strikerR * _strikerR;
    const mc = GameConstants.coinDensity * _coinR * _coinR;
    const e = (GameConstants.coinRestitution + GameConstants.strikerRestitution) /
        2.0;
    return (1.0 + e) * ms / (ms + mc);
  }

  /// Freestyle points: white (20) outranks black (10). Both score for the shooter.
  static double _freestyleTargetValue(CoinType type) =>
      type == CoinType.white ? 160.0 : 110.0;

  static double _computeStrikerFollowFactor() {
    const ms =
        GameConstants.strikerDensity * _strikerR * _strikerR;
    const mc = GameConstants.coinDensity * _coinR * _coinR;
    const e = (GameConstants.coinRestitution + GameConstants.strikerRestitution) /
        2.0;
    return (1.0 + e) * mc / (ms + mc);
  }

  /// Computes the best tactical shot plan for [computerPlayer] given the
  /// current [state] and active [coins] on the board.
  static ComputerShotPlan chooseBestShot({
    required GameState state,
    required List<BoardCoinSnapshot> coins,
    PlayerId computerPlayer = PlayerId.player2,
    ComputerDifficulty difficulty = ComputerDifficulty.medium,
    math.Random? random,
  }) {
    final baselineY = computerPlayer == PlayerId.player1
        ? GameConstants.baselineYOffsetWorld
        : -GameConstants.baselineYOffsetWorld;

    final scanStep = switch (difficulty) {
      ComputerDifficulty.easy => 0.25,
      ComputerDifficulty.medium => 0.10,
      ComputerDifficulty.pro => 0.06,
    };
    final validXs = _validBaselineXs(baselineY, coins, step: scanStep);
    final rng = difficulty == ComputerDifficulty.easy
        ? (random ?? math.Random())
        : null;
    final myColor = state.colorOf(computerPlayer);
    final oppColor = state.opponentColorOf(computerPlayer);

    final myCoins = coins.where((c) => c.type == myColor).toList();
    final oppCoins = coins.where((c) => c.type == oppColor).toList();
    final queens = coins.where((c) => c.type == CoinType.queen).toList();

    final mustCoverQueen =
        state.queenStatus == QueenStatus.pendingCover &&
        state.queenOwner == computerPlayer;
    final queenOnBoard =
        queens.isNotEmpty && state.queenStatus == QueenStatus.onBoard;
    final lastOwnLockedByQueen = myCoins.length == 1 && queenOnBoard;

    // 1. Evaluate opening break when full cluster sits tightly around center.
    final centerClusterCount = coins
        .where((c) => c.x * c.x + c.y * c.y <= 1.65 * 1.65)
        .length;
    if (centerClusterCount >= 14 && queens.isNotEmpty) {
      final breakPlan = _evaluateBreakShot(
        validXs: validXs,
        baselineY: baselineY,
        myCoins: myCoins,
        allCoins: coins,
        preferredForwardY: computerPlayer == PlayerId.player1 ? -1.0 : 1.0,
      );
      if (breakPlan != null) {
        return _applyDifficultyJitter(breakPlan, difficulty, rng);
      }
    }

    // Build prioritized targets respecting Carrom rules.
    final targets = <_TargetSpec>[];
    if (mustCoverQueen) {
      for (final c in myCoins) {
        targets.add(_TargetSpec(coin: c, valueBonus: 340.0));
      }
    } else if (lastOwnLockedByQueen) {
      for (final q in queens) {
        targets.add(_TargetSpec(coin: q, valueBonus: 320.0));
      }
      if (state.ruleset == CarromRuleset.freestylePoints) {
        for (final c in oppCoins) {
          targets.add(
            _TargetSpec(coin: c, valueBonus: _freestyleTargetValue(c.type)),
          );
        }
      }
    } else {
      if (queenOnBoard && myCoins.length >= 2) {
        for (final q in queens) {
          targets.add(_TargetSpec(coin: q, valueBonus: 175.0));
        }
      }
      final freestyle = state.ruleset == CarromRuleset.freestylePoints;
      for (final c in myCoins) {
        targets.add(
          _TargetSpec(
            coin: c,
            valueBonus: freestyle ? _freestyleTargetValue(c.type) : 120.0,
          ),
        );
      }
      if (freestyle) {
        for (final c in oppCoins) {
          targets.add(
            _TargetSpec(coin: c, valueBonus: _freestyleTargetValue(c.type)),
          );
        }
      }
    }

    ComputerShotPlan? bestDirect;

    // 2. Direct cut shots: Striker -> Ghost -> Pocket.
    for (final target in targets) {
      final tPos = _Vec2(target.coin.x, target.coin.y);
      for (final pocket in _pockets) {
        final aimTarget = _slightlyInsetPocket(pocket);
        final toPocket = aimTarget - tPos;
        final dTP = toPocket.length;
        if (dTP < 0.05) continue;
        final uTP = toPocket.normalized();

        final ghost = tPos - uTP * _impactDist;
        if (ghost.x.abs() > _strikerClearLimit ||
            ghost.y.abs() > _strikerClearLimit) {
          continue;
        }

        // Verify coin-to-pocket lane is clear of blockers.
        if (_hasLaneBlocker(
          start: tPos,
          end: aimTarget,
          sweepRadius: _coinR * 1.94,
          coins: coins,
          ignore: target.coin,
        )) {
          continue;
        }

        for (final sx in validXs) {
          final sPos = _Vec2(sx, baselineY);
          final toGhost = ghost - sPos;
          final dSG = toGhost.length;
          if (dSG < 0.08) continue;
          final uShot = toGhost.normalized();

          final cosCut = uShot.dot(uTP);
          if (cosCut < 0.38) continue;

          // Verify striker-to-ghost path is free of interfering coins.
          if (_hasLaneBlocker(
            start: sPos,
            end: ghost,
            sweepRadius: _strikerR + _coinR - 0.02,
            coins: coins,
            ignore: target.coin,
          )) {
            continue;
          }

          final speed = _neededLaunchSpeed(
            distToGhost: dSG,
            distToPocket: dTP,
            cosCut: cosCut,
          );
          final power = _speedToNormalizedPower(speed);
          final scratch = difficulty == ComputerDifficulty.easy
              ? false
              : _predictScratchRisk(
                  ghost: ghost,
                  uShot: uShot,
                  uTP: uTP,
                  cosCut: cosCut,
                  launchSpeed: speed,
                  distToGhost: dSG,
                );

          final oppHitPenalty = difficulty == ComputerDifficulty.easy
              ? 0.0
              : _opponentClusterRisk(
                  ghost: ghost,
                  uShot: uShot,
                  uTP: uTP,
                  cosCut: cosCut,
                  oppCoins: oppCoins,
                );

          final cutWeight =
              difficulty == ComputerDifficulty.pro ? 85.0 : 75.0;
          final distWeight =
              difficulty == ComputerDifficulty.pro ? 5.5 : 7.0;

          final score =
              target.valueBonus +
              cutWeight * cosCut -
              distWeight * dTP -
              4.5 * dSG -
              1.5 * sx.abs() -
              (scratch ? 240.0 : 0.0) -
              oppHitPenalty;

          if (bestDirect == null || score > bestDirect.score) {
            bestDirect = ComputerShotPlan(
              strikerX: sx,
              aimDirectionX: uShot.x,
              aimDirectionY: uShot.y,
              power: power,
              shotDescription: target.coin.type == CoinType.queen
                  ? 'Direct shot on Queen'
                  : 'Direct shot on ${target.coin.type.label}',
              score: score,
            );
          }
        }
      }
    }

    final directCutoff = difficulty == ComputerDifficulty.pro ? 120.0 : 85.0;
    if (bestDirect != null && bestDirect.score >= directCutoff) {
      return _applyDifficultyJitter(bestDirect, difficulty, rng);
    }

    // 3. Single-cushion bank shots when direct shots are blocked or weak.
    final bestBank = difficulty == ComputerDifficulty.easy
        ? null
        : _evaluateBankShots(
            targets: targets,
            validXs: validXs,
            baselineY: baselineY,
            coins: coins,
          );

    if (bestDirect != null && bestBank != null) {
      final chosen = bestDirect.score >= bestBank.score ? bestDirect : bestBank;
      return _applyDifficultyJitter(chosen, difficulty, rng);
    }
    if (bestDirect != null) {
      return _applyDifficultyJitter(bestDirect, difficulty, rng);
    }
    if (bestBank != null) {
      return _applyDifficultyJitter(bestBank, difficulty, rng);
    }

    // 4. Advance/split own coin toward its nearest pocket cleanly.
    final advancePlan = _evaluateSafetyOrAdvanceShot(
      targets: targets.isNotEmpty
          ? targets
          : [for (final c in myCoins) _TargetSpec(coin: c, valueBonus: 80.0)],
      validXs: validXs,
      baselineY: baselineY,
      coins: coins,
      preferredForwardY: computerPlayer == PlayerId.player1 ? -1.0 : 1.0,
    );
    return _applyDifficultyJitter(advancePlan, difficulty, rng);
  }

  static ComputerShotPlan _applyDifficultyJitter(
    ComputerShotPlan plan,
    ComputerDifficulty difficulty,
    math.Random? rng,
  ) {
    if (difficulty != ComputerDifficulty.easy || rng == null) {
      return plan;
    }
    final angleDelta =
        (rng.nextDouble() * 2.0 - 1.0) * GameConstants.easyAiAngleJitterRad;
    final cosA = math.cos(angleDelta);
    final sinA = math.sin(angleDelta);
    final nx = plan.aimDirectionX * cosA - plan.aimDirectionY * sinA;
    final ny = plan.aimDirectionX * sinA + plan.aimDirectionY * cosA;
    final len = math.sqrt(nx * nx + ny * ny);
    final ux = len > 1e-6 ? nx / len : plan.aimDirectionX;
    final uy = len > 1e-6 ? ny / len : plan.aimDirectionY;
    final powerDelta =
        (rng.nextDouble() * 2.0 - 1.0) * GameConstants.easyAiPowerJitter;
    final jitteredPower = (plan.power + powerDelta).clamp(0.18, 0.96);

    return ComputerShotPlan(
      strikerX: plan.strikerX,
      aimDirectionX: ux,
      aimDirectionY: uy,
      power: jitteredPower,
      shotDescription: plan.shotDescription,
      score: plan.score,
    );
  }

  static List<double> _validBaselineXs(
    double baselineY,
    List<BoardCoinSnapshot> coins, {
    double step = 0.10,
  }) {
    const maxX = GameConstants.baselineHalfLengthWorld;
    final valid = <double>[];

    for (var x = -maxX; x <= maxX + 1e-6; x += step) {
      final clamped = x.clamp(-maxX, maxX);
      if (_isStrikerClear(clamped, baselineY, coins)) {
        valid.add(clamped);
      }
    }

    if (valid.isEmpty) {
      for (var offset = 0.0; offset <= maxX; offset += 0.04) {
        if (_isStrikerClear(offset, baselineY, coins)) {
          valid.add(offset);
          break;
        }
        if (offset > 0 && _isStrikerClear(-offset, baselineY, coins)) {
          valid.add(-offset);
          break;
        }
      }
    }

    return valid.isEmpty ? const [0.0] : valid;
  }

  static bool _isStrikerClear(
    double sx,
    double sy,
    List<BoardCoinSnapshot> coins,
  ) {
    const minDist = _strikerR + _coinR + 0.025;
    const minDistSq = minDist * minDist;
    for (final c in coins) {
      final dx = c.x - sx;
      final dy = c.y - sy;
      if (dx * dx + dy * dy < minDistSq) return false;
    }
    return true;
  }

  static _Vec2 _slightlyInsetPocket(_Vec2 pocket) {
    final sx = pocket.x > 0 ? pocket.x - 0.035 : pocket.x + 0.035;
    final sy = pocket.y > 0 ? pocket.y - 0.035 : pocket.y + 0.035;
    return _Vec2(sx, sy);
  }

  static bool _hasLaneBlocker({
    required _Vec2 start,
    required _Vec2 end,
    required double sweepRadius,
    required List<BoardCoinSnapshot> coins,
    BoardCoinSnapshot? ignore,
  }) {
    final ab = end - start;
    final lenSq = ab.length2;
    if (lenSq < 1e-9) return false;
    final rSq = sweepRadius * sweepRadius;

    for (final c in coins) {
      if (identical(c, ignore)) continue;
      final ap = _Vec2(c.x - start.x, c.y - start.y);
      final t = (ap.dot(ab) / lenSq).clamp(0.0, 1.0);
      final closest = start + ab * t;
      final dx = c.x - closest.x;
      final dy = c.y - closest.y;
      if (dx * dx + dy * dy < rSq) {
        return true;
      }
    }
    return false;
  }

  static double _neededLaunchSpeed({
    required double distToGhost,
    required double distToPocket,
    required double cosCut,
    double bounceFactor = 1.0,
  }) {
    const damping = GameConstants.boardLinearDamping;
    final neededCoinSpeed = damping * (distToPocket + 0.95);
    final impactStrikerSpeed =
        neededCoinSpeed / (_massRatioFactor * math.max(0.35, cosCut));
    return (damping * distToGhost + impactStrikerSpeed) / bounceFactor;
  }

  static double _speedToNormalizedPower(double speed) {
    const minS = GameConstants.minShotSpeed;
    const maxS = GameConstants.maxShotSpeed;
    return ((speed - minS) / (maxS - minS)).clamp(0.18, 0.96);
  }

  static bool _predictScratchRisk({
    required _Vec2 ghost,
    required _Vec2 uShot,
    required _Vec2 uTP,
    required double cosCut,
    required double launchSpeed,
    required double distToGhost,
  }) {
    final impactSpeed = math.max(
      0.0,
      launchSpeed - GameConstants.boardLinearDamping * distToGhost,
    );
    final postVec = uShot - uTP * (_strikerFollowFactor * cosCut);
    final postSpeed = impactSpeed * postVec.length;
    if (postSpeed < 1.2) return false;

    final postDir = postVec.normalized();
    final stopDist = postSpeed / GameConstants.boardLinearDamping;
    final end = ghost + postDir * stopDist;
    final ab = end - ghost;
    final lenSq = ab.length2;
    if (lenSq < 1e-6) return false;

    const dangerRadius = GameConstants.pocketCaptureDistanceWorld + 0.08;
    const dangerSq = dangerRadius * dangerRadius;

    for (final pocket in _pockets) {
      final ap = pocket - ghost;
      final t = (ap.dot(ab) / lenSq).clamp(0.0, 1.0);
      final closest = ghost + ab * t;
      final d = (pocket - closest).length2;
      if (d <= dangerSq) return true;
    }
    return false;
  }

  static double _opponentClusterRisk({
    required _Vec2 ghost,
    required _Vec2 uShot,
    required _Vec2 uTP,
    required double cosCut,
    required List<BoardCoinSnapshot> oppCoins,
  }) {
    final postDir = (uShot - uTP * (_strikerFollowFactor * cosCut)).normalized();
    var penalty = 0.0;
    for (final opp in oppCoins) {
      final toOpp = _Vec2(opp.x - ghost.x, opp.y - ghost.y);
      final along = toOpp.dot(postDir);
      if (along > 0 && along < 1.4) {
        final perpSq = toOpp.length2 - along * along;
        if (perpSq < (_strikerR + _coinR) * (_strikerR + _coinR)) {
          penalty += 22.0;
        }
      }
    }
    return penalty;
  }

  static ComputerShotPlan? _evaluateBankShots({
    required List<_TargetSpec> targets,
    required List<double> validXs,
    required double baselineY,
    required List<BoardCoinSnapshot> coins,
  }) {
    ComputerShotPlan? bestBank;

    final walls = <_ReflectWall>[
      const _ReflectWall(isVertical: true, coord: -_strikerClearLimit),
      const _ReflectWall(isVertical: true, coord: _strikerClearLimit),
      const _ReflectWall(isVertical: false, coord: -_strikerClearLimit),
      const _ReflectWall(isVertical: false, coord: _strikerClearLimit),
    ];

    for (final target in targets) {
      final tPos = _Vec2(target.coin.x, target.coin.y);
      for (final pocket in _pockets) {
        final aimTarget = _slightlyInsetPocket(pocket);
        final toPocket = aimTarget - tPos;
        final dTP = toPocket.length;
        if (dTP < 0.05) continue;
        final uTP = toPocket.normalized();

        final ghost = tPos - uTP * _impactDist;
        if (ghost.x.abs() > _strikerClearLimit ||
            ghost.y.abs() > _strikerClearLimit) {
          continue;
        }

        if (_hasLaneBlocker(
          start: tPos,
          end: aimTarget,
          sweepRadius: _coinR * 1.94,
          coins: coins,
          ignore: target.coin,
        )) {
          continue;
        }

        for (final wall in walls) {
          final mirroredGhost = wall.isVertical
              ? _Vec2(2.0 * wall.coord - ghost.x, ghost.y)
              : _Vec2(ghost.x, 2.0 * wall.coord - ghost.y);

          for (var i = 0; i < validXs.length; i += 2) {
            final sx = validXs[i];
            final sPos = _Vec2(sx, baselineY);
            final bounce = _intersectWall(sPos, mirroredGhost, wall);
            if (bounce == null) continue;

            // Avoid cushion corners where pockets sit.
            var tooCloseToPocket = false;
            for (final pk in _pockets) {
              if ((pk - bounce).length <
                  GameConstants.pocketRadiusWorld + _strikerR + 0.08) {
                tooCloseToPocket = true;
                break;
              }
            }
            if (tooCloseToPocket) continue;

            final seg1 = bounce - sPos;
            final seg2 = ghost - bounce;
            final d1 = seg1.length;
            final d2 = seg2.length;
            if (d1 < 0.12 || d2 < 0.12) continue;

            final uShot = seg1.normalized();
            final uSecond = seg2.normalized();
            final cosCut = uSecond.dot(uTP);
            if (cosCut < 0.52) continue;

            if (_hasLaneBlocker(
                  start: sPos,
                  end: bounce,
                  sweepRadius: _strikerR + _coinR - 0.02,
                  coins: coins,
                  ignore: target.coin,
                ) ||
                _hasLaneBlocker(
                  start: bounce,
                  end: ghost,
                  sweepRadius: _strikerR + _coinR - 0.02,
                  coins: coins,
                  ignore: target.coin,
                )) {
              continue;
            }

            final speed = _neededLaunchSpeed(
              distToGhost: d1 + d2,
              distToPocket: dTP,
              cosCut: cosCut,
              bounceFactor: 0.78,
            );
            final power = _speedToNormalizedPower(speed).clamp(0.35, 0.96);

            final score =
                target.valueBonus +
                55.0 * cosCut -
                7.0 * dTP -
                5.5 * (d1 + d2) -
                42.0; // Bank shot difficulty discount vs direct shot.

            if (bestBank == null || score > bestBank.score) {
              bestBank = ComputerShotPlan(
                strikerX: sx,
                aimDirectionX: uShot.x,
                aimDirectionY: uShot.y,
                power: power,
                shotDescription: 'Cushion bank shot',
                score: score,
              );
            }
          }
        }
      }
    }

    return bestBank;
  }

  static _Vec2? _intersectWall(_Vec2 a, _Vec2 b, _ReflectWall wall) {
    if (wall.isVertical) {
      final denom = b.x - a.x;
      if (denom.abs() < 1e-6) return null;
      final t = (wall.coord - a.x) / denom;
      if (t <= 0.02 || t >= 0.98) return null;
      final y = a.y + (b.y - a.y) * t;
      if (y.abs() >= _strikerClearLimit) return null;
      return _Vec2(wall.coord, y);
    } else {
      final denom = b.y - a.y;
      if (denom.abs() < 1e-6) return null;
      final t = (wall.coord - a.y) / denom;
      if (t <= 0.02 || t >= 0.98) return null;
      final x = a.x + (b.x - a.x) * t;
      if (x.abs() >= _strikerClearLimit) return null;
      return _Vec2(x, wall.coord);
    }
  }

  static ComputerShotPlan? _evaluateBreakShot({
    required List<double> validXs,
    required double baselineY,
    required List<BoardCoinSnapshot> myCoins,
    required List<BoardCoinSnapshot> allCoins,
    required double preferredForwardY,
  }) {
    // Prefer hitting slightly off-center (x ≈ ±0.35) through the center rack to
    // scatter outer own coins cleanly without scratching striker into pockets.
    final aimTargets = <_Vec2>[
      const _Vec2(0.34, 0.0),
      const _Vec2(-0.34, 0.0),
      const _Vec2(0.0, 0.0),
      for (final c in myCoins.take(3)) _Vec2(c.x, c.y),
    ];

    ComputerShotPlan? best;
    for (final sx in validXs) {
      if (sx.abs() > 0.95) continue;
      final sPos = _Vec2(sx, baselineY);
      for (final aim in aimTargets) {
        final dir = (aim - sPos).normalized();
        if (dir.y * preferredForwardY <= 0.25) continue;

        final score = 50.0 + (sx - aim.x).abs() * 8.0 - sx.abs() * 3.0;
        if (best == null || score > best.score) {
          best = ComputerShotPlan(
            strikerX: sx,
            aimDirectionX: dir.x,
            aimDirectionY: dir.y,
            power: 0.86,
            shotDescription: 'Break shot',
            score: score,
          );
        }
      }
    }
    return best;
  }

  static ComputerShotPlan _evaluateSafetyOrAdvanceShot({
    required List<_TargetSpec> targets,
    required List<double> validXs,
    required double baselineY,
    required List<BoardCoinSnapshot> coins,
    required double preferredForwardY,
  }) {
    ComputerShotPlan? bestAdvance;

    for (final target in targets) {
      final tPos = _Vec2(target.coin.x, target.coin.y);

      // Find nearest pocket direction for this coin.
      _Vec2? bestPocketDir;
      var bestPocketDist = double.infinity;
      for (final pocket in _pockets) {
        final d = (pocket - tPos).length;
        if (d < bestPocketDist) {
          bestPocketDist = d;
          bestPocketDir = (pocket - tPos).normalized();
        }
      }
      if (bestPocketDir == null) continue;

      final ghost = tPos - bestPocketDir * _impactDist;
      for (final sx in validXs) {
        final sPos = _Vec2(sx, baselineY);
        final toCoin = (ghost.x.abs() <= _strikerClearLimit &&
                ghost.y.abs() <= _strikerClearLimit)
            ? (ghost - sPos)
            : (tPos - sPos);
        final dist = toCoin.length;
        if (dist < 0.08) continue;
        final uShot = toCoin.normalized();

        if (_hasLaneBlocker(
          start: sPos,
          end: tPos,
          sweepRadius: _strikerR + _coinR - 0.03,
          coins: coins,
          ignore: target.coin,
        )) {
          continue;
        }

        final alignment = uShot.dot(bestPocketDir);
        final scratch = _predictScratchRisk(
          ghost: tPos - uShot * _impactDist,
          uShot: uShot,
          uTP: bestPocketDir,
          cosCut: math.max(0.2, alignment),
          launchSpeed: 16.0,
          distToGhost: dist,
        );
        if (scratch) continue;

        final score = target.valueBonus * 0.4 + alignment * 40.0 - dist * 2.5;
        if (bestAdvance == null || score > bestAdvance.score) {
          bestAdvance = ComputerShotPlan(
            strikerX: sx,
            aimDirectionX: uShot.x,
            aimDirectionY: uShot.y,
            power: 0.56,
            shotDescription: 'Tactical setup shot',
            score: score,
          );
        }
      }
    }

    if (bestAdvance != null) return bestAdvance;

    // Ultimate fallback: safe forward shot toward center away from pockets.
    final fallbackX = validXs.first;
    final dir = (_Vec2(0.0, 0.0) - _Vec2(fallbackX, baselineY)).normalized();
    return ComputerShotPlan(
      strikerX: fallbackX,
      aimDirectionX: dir.x.abs() < 1e-6 && dir.y.abs() < 1e-6
          ? 0.0
          : dir.x,
      aimDirectionY: dir.x.abs() < 1e-6 && dir.y.abs() < 1e-6
          ? preferredForwardY
          : dir.y,
      power: 0.52,
      shotDescription: 'Tactical clear shot',
      score: 0.0,
    );
  }
}

class _TargetSpec {
  const _TargetSpec({required this.coin, required this.valueBonus});

  final BoardCoinSnapshot coin;
  final double valueBonus;
}

class _ReflectWall {
  const _ReflectWall({required this.isVertical, required this.coord});

  final bool isVertical;
  final double coord;
}
