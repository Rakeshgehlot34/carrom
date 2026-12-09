import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';

/// Curated solo practice & trick-shot drill definition.
@immutable
class CarromChallenge {
  const CarromChallenge({
    required this.id,
    required this.number,
    required this.title,
    required this.subtitle,
    required this.targetSummary,
    required this.hint,
    required this.maxShots,
    required this.threeStarMaxShots,
    required this.twoStarMaxShots,
    required this.coins,
    this.targetWhiteCount = 0,
    this.targetBlackCount = 0,
    this.requireQueenCovered = false,
    this.requireNoFoul = true,
  });

  final String id;
  final int number;
  final String title;
  final String subtitle;
  final String targetSummary;
  final String hint;
  final int maxShots;
  final int threeStarMaxShots;
  final int twoStarMaxShots;
  final List<CoinPlacement> coins;
  final int targetWhiteCount;
  final int targetBlackCount;
  final bool requireQueenCovered;
  final bool requireNoFoul;

  int get initialWhiteCount =>
      coins.where((c) => c.type == CoinType.white).length;

  int get initialBlackCount =>
      coins.where((c) => c.type == CoinType.black).length;

  /// Creates the matching initial [GameState] for this drill so standard
  /// [RulesEngine] mechanics remain consistent.
  GameState buildInitialGameState() => GameState(
        currentPlayer: PlayerId.player1,
        breaker: PlayerId.player1,
        player1Color: CoinType.white,
        player2Color: CoinType.black,
        ruleset: CarromRuleset.freestylePoints,
        remainingWhite: initialWhiteCount,
        remainingBlack: initialBlackCount,
        queenStatus: coins.any((c) => c.type == CoinType.queen)
            ? QueenStatus.onBoard
            : QueenStatus.covered,
      );

  /// Computes 1–3 stars for a completed drill based on shots taken.
  int starsForShots(int shotsTaken) {
    if (shotsTaken <= threeStarMaxShots) return 3;
    if (shotsTaken <= twoStarMaxShots) return 2;
    return 1;
  }

  /// Evaluates current progress of an in-flight drill after a settled shot.
  ChallengeEvaluation evaluate(GameState state) {
    final whiteCleared = initialWhiteCount - state.remainingWhite;
    final blackCleared = initialBlackCount - state.remainingBlack;
    final queenCovered =
        !requireQueenCovered || state.queenStatus == QueenStatus.covered;
    final clean = !requireNoFoul || state.player1Fouls == 0;

    final goalMet = whiteCleared >= targetWhiteCount &&
        blackCleared >= targetBlackCount &&
        queenCovered;

    if (!clean) {
      return ChallengeEvaluation(
        isFinished: true,
        isSuccess: false,
        starsEarned: 0,
        shotsUsed: state.player1Shots,
        failureReason: 'Foul committed! Keep the striker out of the pockets.',
      );
    }

    if (goalMet) {
      return ChallengeEvaluation(
        isFinished: true,
        isSuccess: true,
        starsEarned: starsForShots(state.player1Shots),
        shotsUsed: state.player1Shots,
      );
    }

    if (state.player1Shots >= maxShots) {
      return ChallengeEvaluation(
        isFinished: true,
        isSuccess: false,
        starsEarned: 0,
        shotsUsed: state.player1Shots,
        failureReason: 'Shot limit ($maxShots) reached before completing target.',
      );
    }

    return ChallengeEvaluation(
      isFinished: false,
      isSuccess: false,
      starsEarned: 0,
      shotsUsed: state.player1Shots,
    );
  }
}

/// Result of evaluating a [CarromChallenge] after a settled shot.
@immutable
class ChallengeEvaluation {
  const ChallengeEvaluation({
    required this.isFinished,
    required this.isSuccess,
    required this.starsEarned,
    required this.shotsUsed,
    this.failureReason,
  });

  final bool isFinished;
  final bool isSuccess;
  final int starsEarned;
  final int shotsUsed;
  final String? failureReason;
}

/// Registry of all solo practice & trick-shot drills (`max 18 stars`).
class CarromChallenges {
  CarromChallenges._();

  static const int maxStarsPerDrill = 3;

  static int get maxTotalStars => catalog.length * maxStarsPerDrill;

  static List<CoinPlacement> _diamondCluster() {
    const ringRadius = GameConstants.coinRadiusWorld * 2.85;
    final diag = ringRadius * math.cos(math.pi / 4);
    return [
      const CoinPlacement(type: CoinType.queen, x: 0.0, y: 0.0),
      const CoinPlacement(type: CoinType.white, x: -ringRadius, y: 0.0),
      const CoinPlacement(type: CoinType.white, x: ringRadius, y: 0.0),
      const CoinPlacement(type: CoinType.white, x: 0.0, y: -ringRadius),
      const CoinPlacement(type: CoinType.white, x: 0.0, y: ringRadius),
      CoinPlacement(type: CoinType.black, x: -diag, y: -diag),
      CoinPlacement(type: CoinType.black, x: diag, y: -diag),
      CoinPlacement(type: CoinType.black, x: -diag, y: diag),
      CoinPlacement(type: CoinType.black, x: diag, y: diag),
    ];
  }

  static final List<CarromChallenge> catalog = List.unmodifiable([
    const CarromChallenge(
      id: 'drill_corner_twin',
      number: 1,
      title: 'Corner Twin Cuts',
      subtitle: 'Line up both top corner pockets smoothly.',
      targetSummary: 'Sink 2 White coins in ≤ 3 shots',
      hint: 'Slide the striker left/right to straighten each corner cut.',
      maxShots: 3,
      threeStarMaxShots: 2,
      twoStarMaxShots: 2,
      targetWhiteCount: 2,
      coins: [
        CoinPlacement(type: CoinType.white, x: -2.35, y: -1.85),
        CoinPlacement(type: CoinType.white, x: 2.35, y: -1.85),
      ],
    ),
    const CarromChallenge(
      id: 'drill_queen_cover',
      number: 2,
      title: 'Queen & Cover',
      subtitle: 'Pocket the red Queen and seal it with White.',
      targetSummary: 'Cover the Queen cleanly in ≤ 3 shots',
      hint: 'Shoot around the center blocker — same-shot cover earns 3 stars!',
      maxShots: 3,
      threeStarMaxShots: 1,
      twoStarMaxShots: 2,
      targetWhiteCount: 1,
      requireQueenCovered: true,
      coins: [
        CoinPlacement(type: CoinType.queen, x: 0.0, y: 0.0),
        CoinPlacement(type: CoinType.white, x: -1.65, y: -1.45),
        CoinPlacement(type: CoinType.white, x: 1.65, y: -1.45),
        CoinPlacement(type: CoinType.black, x: 0.0, y: 1.25),
      ],
    ),
    const CarromChallenge(
      id: 'drill_cannon_chain',
      number: 3,
      title: 'Cannon Combo Sweep',
      subtitle: 'Drive the front coin into the pocket chain.',
      targetSummary: 'Clear all 3 White coins in ≤ 4 shots',
      hint: 'Hit the lined pair first for a 2-coin cannon, then sweep right.',
      maxShots: 4,
      threeStarMaxShots: 2,
      twoStarMaxShots: 3,
      targetWhiteCount: 3,
      coins: [
        CoinPlacement(type: CoinType.white, x: -2.45, y: -2.35),
        CoinPlacement(type: CoinType.white, x: -1.78, y: -1.68),
        CoinPlacement(type: CoinType.white, x: 2.15, y: -2.05),
      ],
    ),
    const CarromChallenge(
      id: 'drill_cushion_bank',
      number: 4,
      title: 'Back-Pocket Bank',
      subtitle: 'Use the top cushion or subtle cut behind center guards.',
      targetSummary: 'Sink the guarded White coin in ≤ 3 shots',
      hint: 'Slide near the baseline edge or rebound cleanly off a cushion.',
      maxShots: 3,
      threeStarMaxShots: 1,
      twoStarMaxShots: 2,
      targetWhiteCount: 1,
      coins: [
        CoinPlacement(type: CoinType.white, x: 2.35, y: -2.15),
        CoinPlacement(type: CoinType.black, x: 0.85, y: 0.25),
        CoinPlacement(type: CoinType.black, x: 1.45, y: 0.85),
        CoinPlacement(type: CoinType.black, x: -0.25, y: 0.55),
      ],
    ),
    const CarromChallenge(
      id: 'drill_traffic_split',
      number: 5,
      title: 'Traffic Split',
      subtitle: 'Thread the striker between Black guards for Queen + Whites.',
      targetSummary: 'Pocket & cover Queen + 2 Whites in ≤ 4 shots',
      hint: 'Thread through a side gap to avoid disturbing the Black center block.',
      maxShots: 4,
      threeStarMaxShots: 2,
      twoStarMaxShots: 3,
      targetWhiteCount: 2,
      requireQueenCovered: true,
      coins: [
        CoinPlacement(type: CoinType.queen, x: 0.0, y: -0.55),
        CoinPlacement(type: CoinType.white, x: -0.82, y: -1.35),
        CoinPlacement(type: CoinType.white, x: 0.82, y: -1.35),
        CoinPlacement(type: CoinType.black, x: -1.65, y: -0.45),
        CoinPlacement(type: CoinType.black, x: 1.65, y: -0.45),
        CoinPlacement(type: CoinType.black, x: 0.0, y: 0.72),
      ],
    ),
    CarromChallenge(
      id: 'drill_diamond_blitz',
      number: 6,
      title: 'Diamond Break Blitz',
      subtitle: 'Master drill: clear all 4 Whites and cover the Queen.',
      targetSummary: 'Clear 4 Whites + cover Queen in ≤ 5 shots',
      hint: 'Blast the center diamond slightly off-axis with max power.',
      maxShots: 5,
      threeStarMaxShots: 3,
      twoStarMaxShots: 4,
      targetWhiteCount: 4,
      requireQueenCovered: true,
      coins: _diamondCluster(),
    ),
  ]);

  static CarromChallenge? nextAfter(CarromChallenge current) {
    final idx = catalog.indexWhere((c) => c.id == current.id);
    if (idx == -1 || idx + 1 >= catalog.length) return null;
    return catalog[idx + 1];
  }
}
