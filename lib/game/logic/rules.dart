import 'dart:math' as math;

import 'package:carrom_game/core/constants.dart';

/// Identifies the two local players on one device.
enum PlayerId {
  /// Bottom side of the board. Starts Match 1 as White and breaks first.
  player1,

  /// Top side of the board (HUD rotated 180°). Starts Match 1 as Black.
  player2,
}

extension PlayerIdX on PlayerId {
  PlayerId get opponent =>
      this == PlayerId.player1 ? PlayerId.player2 : PlayerId.player1;

  String get label => this == PlayerId.player1 ? 'Player 1' : 'Player 2';

  String get shortLabel => this == PlayerId.player1 ? 'P1' : 'P2';
}

/// Active match mode on this device.
enum GameMode {
  /// Two real human players on opposite sides of the device.
  twoPlayer,

  /// Current User (Player 1) plays against the tactical Computer solver (Player 2).
  vsComputer,

  /// Two teams of two real players (`Team 1` vs `Team 2`), playing in sequence.
  team,
}

/// Disc types on the Carrom board.
enum CoinType { white, black, queen }

extension CoinTypeX on CoinType {
  /// Points value from the single points table in [GameConstants].
  int get points {
    switch (this) {
      case CoinType.white:
        return GameConstants.whiteCoinPoints;
      case CoinType.black:
        return GameConstants.blackCoinPoints;
      case CoinType.queen:
        return GameConstants.queenPoints;
    }
  }

  /// Lowercase color word for rules banners (e.g. `"white coin returned"`).
  String get label {
    switch (this) {
      case CoinType.white:
        return 'white';
      case CoinType.black:
        return 'black';
      case CoinType.queen:
        return 'queen';
    }
  }

  /// Title-cased coin name for badges and tables.
  String get displayLabel {
    switch (this) {
      case CoinType.white:
        return 'White';
      case CoinType.black:
        return 'Black';
      case CoinType.queen:
        return 'Queen';
    }
  }
}

/// Lifecycle state of the red Queen coin.
enum QueenStatus {
  /// Still on the playing surface.
  onBoard,

  /// Pocketed by a player who has one extra shot left to cover it.
  pendingCover,

  /// Legally covered with an own-color coin by `queenOwner`.
  covered,
}

/// Current interaction/simulation phase of a turn.
enum TurnPhase {
  /// Active player can slide striker on baseline or start aiming.
  positioning,

  /// Active player is pulling back to aim and set shot power.
  aiming,

  /// Pieces are sliding/colliding on the board; input disabled.
  moving,

  /// Match ended; result overlay shown.
  gameOver,
}

/// Computer opponent skill presets.
enum ComputerDifficulty {
  /// Coarse baseline scan, mild aim jitter, skips cushion banks.
  easy,

  /// Balanced scan and safety checks (default).
  medium,

  /// High-precision baseline scan, bank shots, zero artificial jitter.
  pro,
}

/// Scoring & win-condition rule variant for Carrom matches.
enum CarromRuleset {
  /// Points table: White = 20, Black = 10, Queen = 50; any pocket scores for shooter.
  freestylePoints,

  /// Traditional Black & White: P1 clears White, P2 clears Black; Queen gives +3 pts bonus.
  classicBlackWhite,
}

/// Match series length.
enum MatchFormat {
  /// Single standalone game.
  singleMatch,

  /// First player/team to win 2 games wins the series.
  bestOfThree,
}

/// Starting board position for a coin in Forge2D world coordinates.
class CoinPlacement {
  const CoinPlacement({
    required this.type,
    required this.x,
    required this.y,
  });

  final CoinType type;
  final double x;
  final double y;
}

/// Pure Carrom initial rack generator.
class CarromRules {
  CarromRules._();

  /// Generates the standard 19-coin hexagonal Carrom rack around (0, 0):
  /// - 1 Queen in the center
  /// - Inner ring of 6 alternating White/Black coins
  /// - Outer ring of 12 alternating White/Black coins
  static List<CoinPlacement> generateStandardRack() {
    final placements = <CoinPlacement>[
      const CoinPlacement(type: CoinType.queen, x: 0.0, y: 0.0),
    ];

    // Small 2% gap prevents initial interpenetration jitter in Forge2D.
    final spacing = GameConstants.coinRadiusWorld * 2.02;

    // Inner ring: 6 coins at 60-degree intervals starting toward Player 1 (pi/2).
    for (var i = 0; i < 6; i++) {
      final angle = math.pi / 2 + i * (math.pi / 3);
      final type = i.isEven ? CoinType.white : CoinType.black;
      placements.add(
        CoinPlacement(
          type: type,
          x: spacing * math.cos(angle),
          y: spacing * math.sin(angle),
        ),
      );
    }

    // Outer ring: 12 coins forming a tight hexagonal ring alternating colors.
    final sqrt3Spacing = math.sqrt(3.0) * spacing;
    for (var i = 0; i < 12; i++) {
      final angle = math.pi / 2 + i * (math.pi / 6);
      final radius = i.isEven ? 2.0 * spacing : sqrt3Spacing;
      final type = i.isEven ? CoinType.white : CoinType.black;
      placements.add(
        CoinPlacement(
          type: type,
          x: radius * math.cos(angle),
          y: radius * math.sin(angle),
        ),
      );
    }

    return placements;
  }
}
