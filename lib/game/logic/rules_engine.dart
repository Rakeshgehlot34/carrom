import 'dart:math' as math;

import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/game/logic/rules.dart';
import 'package:carrom_game/game/logic/score_manager.dart';

export 'package:carrom_game/game/logic/rules.dart';

/// Category of banner shown across the center of the board after a turn/shot.
enum BannerKind {
  extraTurn,
  turnSwitched,
  foul,
  queenPending,
  queenCovered,
  queenReturned,
  coinReturned,
  timeout,
}

/// Structured center banner event targeting a specific seated player.
class OutcomeBanner {
  const OutcomeBanner({
    required this.message,
    required this.kind,
    required this.targetPlayer,
    this.isHeavyHaptic = false,
  });

  final String message;
  final BannerKind kind;
  final PlayerId targetPlayer;
  final bool isHeavyHaptic;
}

/// Final match outcome once a color is cleared AND the Queen is resolved.
class GameOverResult {
  const GameOverResult({
    required this.winner,
    required this.isDraw,
    required this.player1Score,
    required this.player2Score,
    required this.clearedColor,
    required this.queenOwner,
  });

  final PlayerId? winner;
  final bool isDraw;
  final int player1Score;
  final int player2Score;
  final CoinType clearedColor;
  final PlayerId? queenOwner;
}

/// Input facts collected by the game physics loop when all pieces settle.
class ShotReport {
  ShotReport({
    required this.shooter,
    List<CoinType> pocketedCoins = const [],
    this.queenPocketed = false,
    this.strikerPocketed = false,
    this.strikerOffBoard = false,
    List<CoinType> coinsOffBoard = const [],
    DateTime? timestamp,
  })  : pocketedCoins = List.unmodifiable(pocketedCoins),
        coinsOffBoard = List.unmodifiable(coinsOffBoard),
        timestamp = timestamp ?? DateTime.now();

  final PlayerId shooter;

  /// Ordered list of coins pocketed during this shot.
  final List<CoinType> pocketedCoins;

  final bool queenPocketed;
  final bool strikerPocketed;
  final bool strikerOffBoard;

  /// Coins that jumped outside the inner cushion perimeter (never a foul).
  final List<CoinType> coinsOffBoard;

  final DateTime timestamp;
}

/// Complete authoritative pure-Dart state of a Carrom match.
class GameState {
  GameState({
    this.currentPlayer = PlayerId.player1,
    this.breaker = PlayerId.player1,
    this.player1Color = CoinType.white,
    this.player2Color = CoinType.black,
    this.player1Score = 0,
    this.player2Score = 0,
    List<CoinType> player1PocketedCoins = const [],
    List<CoinType> player2PocketedCoins = const [],
    this.remainingWhite = GameConstants.totalWhiteCoins,
    this.remainingBlack = GameConstants.totalBlackCoins,
    this.queenStatus = QueenStatus.onBoard,
    this.queenOwner,
    this.player1ConsecutiveTimeouts = 0,
    this.player2ConsecutiveTimeouts = 0,
    this.player1MemberIndex = 0,
    this.player2MemberIndex = 0,
    this.matchNumber = 1,
    this.gameOver,
  })  : player1PocketedCoins = List.unmodifiable(player1PocketedCoins),
        player2PocketedCoins = List.unmodifiable(player2PocketedCoins);

  final PlayerId currentPlayer;
  final PlayerId breaker;
  final CoinType player1Color;
  final CoinType player2Color;
  final int player1Score;
  final int player2Score;
  final List<CoinType> player1PocketedCoins;
  final List<CoinType> player2PocketedCoins;
  final int remainingWhite;
  final int remainingBlack;
  final QueenStatus queenStatus;
  final PlayerId? queenOwner;
  final int player1ConsecutiveTimeouts;
  final int player2ConsecutiveTimeouts;

  /// Active seat index (`0` or `1`) on each side for 2v2 [GameMode.team].
  final int player1MemberIndex;
  final int player2MemberIndex;

  final int matchNumber;
  final GameOverResult? gameOver;

  bool get isGameOver => gameOver != null;

  int memberIndexOf(PlayerId player) =>
      player == PlayerId.player1 ? player1MemberIndex : player2MemberIndex;

  CoinType colorOf(PlayerId player) =>
      player == PlayerId.player1 ? player1Color : player2Color;

  CoinType opponentColorOf(PlayerId player) => colorOf(player.opponent);

  int scoreOf(PlayerId player) =>
      player == PlayerId.player1 ? player1Score : player2Score;

  List<CoinType> pocketedCoinsOf(PlayerId player) =>
      player == PlayerId.player1 ? player1PocketedCoins : player2PocketedCoins;

  int clearedCountForColor(CoinType color) {
    return color == CoinType.white
        ? GameConstants.totalWhiteCoins - remainingWhite
        : GameConstants.totalBlackCoins - remainingBlack;
  }

  /// Number of the player's assigned color coins cleared from the board (0–9).
  int clearedOwnCount(PlayerId player) => clearedCountForColor(colorOf(player));

  /// Total coins pocketed (scored) by [player] in chronological order.
  int totalPocketedBy(PlayerId player) => pocketedCoinsOf(player).length;

  int consecutiveTimeoutsOf(PlayerId player) => player == PlayerId.player1
      ? player1ConsecutiveTimeouts
      : player2ConsecutiveTimeouts;

  bool isQueenHighlightedFor(PlayerId player) =>
      queenStatus != QueenStatus.onBoard && queenOwner == player;

  /// Creates the initial state for a Rematch with swapped coin colors and
  /// alternating first breaker (Rule A1 & A8).
  GameState forRematch() {
    final nextBreaker = breaker.opponent;
    return GameState(
      currentPlayer: nextBreaker,
      breaker: nextBreaker,
      player1Color: player2Color,
      player2Color: player1Color,
      matchNumber: matchNumber + 1,
    );
  }

  GameState copyWith({
    PlayerId? currentPlayer,
    PlayerId? breaker,
    CoinType? player1Color,
    CoinType? player2Color,
    int? player1Score,
    int? player2Score,
    List<CoinType>? player1PocketedCoins,
    List<CoinType>? player2PocketedCoins,
    int? remainingWhite,
    int? remainingBlack,
    QueenStatus? queenStatus,
    PlayerId? queenOwner,
    bool clearQueenOwner = false,
    int? player1ConsecutiveTimeouts,
    int? player2ConsecutiveTimeouts,
    int? player1MemberIndex,
    int? player2MemberIndex,
    int? matchNumber,
    GameOverResult? gameOver,
    bool clearGameOver = false,
  }) {
    return GameState(
      currentPlayer: currentPlayer ?? this.currentPlayer,
      breaker: breaker ?? this.breaker,
      player1Color: player1Color ?? this.player1Color,
      player2Color: player2Color ?? this.player2Color,
      player1Score: player1Score ?? this.player1Score,
      player2Score: player2Score ?? this.player2Score,
      player1PocketedCoins: player1PocketedCoins ?? this.player1PocketedCoins,
      player2PocketedCoins: player2PocketedCoins ?? this.player2PocketedCoins,
      remainingWhite: remainingWhite ?? this.remainingWhite,
      remainingBlack: remainingBlack ?? this.remainingBlack,
      queenStatus: queenStatus ?? this.queenStatus,
      queenOwner: clearQueenOwner ? null : (queenOwner ?? this.queenOwner),
      player1ConsecutiveTimeouts:
          player1ConsecutiveTimeouts ?? this.player1ConsecutiveTimeouts,
      player2ConsecutiveTimeouts:
          player2ConsecutiveTimeouts ?? this.player2ConsecutiveTimeouts,
      player1MemberIndex: player1MemberIndex ?? this.player1MemberIndex,
      player2MemberIndex: player2MemberIndex ?? this.player2MemberIndex,
      matchNumber: matchNumber ?? this.matchNumber,
      gameOver: clearGameOver ? null : (gameOver ?? this.gameOver),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GameState &&
          currentPlayer == other.currentPlayer &&
          breaker == other.breaker &&
          player1Color == other.player1Color &&
          player2Color == other.player2Color &&
          player1Score == other.player1Score &&
          player2Score == other.player2Score &&
          _listEquals(player1PocketedCoins, other.player1PocketedCoins) &&
          _listEquals(player2PocketedCoins, other.player2PocketedCoins) &&
          remainingWhite == other.remainingWhite &&
          remainingBlack == other.remainingBlack &&
          queenStatus == other.queenStatus &&
          queenOwner == other.queenOwner &&
          player1ConsecutiveTimeouts == other.player1ConsecutiveTimeouts &&
          player2ConsecutiveTimeouts == other.player2ConsecutiveTimeouts &&
          player1MemberIndex == other.player1MemberIndex &&
          player2MemberIndex == other.player2MemberIndex &&
          matchNumber == other.matchNumber &&
          gameOver == other.gameOver;

  @override
  int get hashCode => Object.hash(
        currentPlayer,
        breaker,
        player1Color,
        player2Color,
        player1Score,
        player2Score,
        Object.hashAll(player1PocketedCoins),
        Object.hashAll(player2PocketedCoins),
        remainingWhite,
        remainingBlack,
        queenStatus,
        queenOwner,
        player1ConsecutiveTimeouts,
        player2ConsecutiveTimeouts,
        player1MemberIndex,
        player2MemberIndex,
        matchNumber,
        gameOver,
      );

  static bool _listEquals(List<CoinType> a, List<CoinType> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Immutable result of resolving one completed shot or timeout via [RulesEngine].
class ShotOutcome {
  ShotOutcome({
    required this.player1ScoreDelta,
    required this.player2ScoreDelta,
    List<CoinType> coinsToReturn = const [],
    this.queenReturns = false,
    required this.previousQueenStatus,
    required this.nextQueenStatus,
    this.nextQueenOwner,
    required this.nextPlayer,
    required this.isExtraTurn,
    required this.isFoul,
    List<String> events = const [],
    List<OutcomeBanner> banners = const [],
    required this.lastAction,
    this.gameOver,
    required this.nextState,
  })  : coinsToReturn = List.unmodifiable(coinsToReturn),
        events = List.unmodifiable(events),
        banners = List.unmodifiable(banners);

  final int player1ScoreDelta;
  final int player2ScoreDelta;
  final List<CoinType> coinsToReturn;
  final bool queenReturns;
  final QueenStatus previousQueenStatus;
  final QueenStatus nextQueenStatus;
  final PlayerId? nextQueenOwner;
  final PlayerId nextPlayer;
  final bool isExtraTurn;
  final bool isFoul;
  final List<String> events;
  final List<OutcomeBanner> banners;
  final String lastAction;
  final GameOverResult? gameOver;
  final GameState nextState;

  ({int player1, int player2}) get scoreDeltas =>
      (player1: player1ScoreDelta, player2: player2ScoreDelta);

  bool get queenStatusChanged => previousQueenStatus != nextQueenStatus;
}

/// Pure Carrom rules engine implementing setup, shooter scoring, queen cover,
/// last-coin protection, foul penalties, off-board coin returns, timeouts,
/// and match completion (Rules A1–A8).
class RulesEngine {
  RulesEngine._();

  static String _memberNameFor({
    required _WorkingMatchState w,
    required PlayerId side,
    required String player1Name,
    required String player2Name,
    required bool isTeamMode,
    required String? team1PartnerName,
    required String? team2PartnerName,
  }) {
    final idx = w.memberIndexOf(side);
    if (!isTeamMode || idx == 0) {
      return side == PlayerId.player1 ? player1Name : player2Name;
    }
    return side == PlayerId.player1
        ? (team1PartnerName ?? GameConstants.defaultTeam1PartnerName)
        : (team2PartnerName ?? GameConstants.defaultTeam2Player2Name);
  }

  /// Resolves a completed shot once all bodies on the board have settled.
  static ShotOutcome resolveShot(
    GameState state,
    ShotReport report, {
    String player1Name = GameConstants.defaultPlayer1Name,
    String player2Name = GameConstants.defaultPlayer2Name,
    bool isTeamMode = false,
    String? team1PartnerName,
    String? team2PartnerName,
  }) {
    if (state.isGameOver) {
      return ShotOutcome(
        player1ScoreDelta: 0,
        player2ScoreDelta: 0,
        previousQueenStatus: state.queenStatus,
        nextQueenStatus: state.queenStatus,
        nextQueenOwner: state.queenOwner,
        nextPlayer: state.currentPlayer,
        isExtraTurn: false,
        isFoul: false,
        lastAction: 'Game over',
        gameOver: state.gameOver,
        nextState: state,
      );
    }

    final shooter = report.shooter;
    final opponent = shooter.opponent;
    final ownColor = state.colorOf(shooter);
    final oppColor = state.opponentColorOf(shooter);

    final pocketedNonQueen =
        report.pocketedCoins.where((c) => c != CoinType.queen).toList();
    final queenWasPocketed =
        report.queenPocketed || report.pocketedCoins.contains(CoinType.queen);
    final isFoul = report.strikerPocketed || report.strikerOffBoard;

    final w = _WorkingMatchState(state);
    // Taking a physical shot clears the shooter's consecutive timeout streak.
    w.resetTimeouts(shooter);

    final opponentName = _memberNameFor(
      w: w,
      side: opponent,
      player1Name: player1Name,
      player2Name: player2Name,
      isTeamMode: isTeamMode,
      team1PartnerName: team1PartnerName,
      team2PartnerName: team2PartnerName,
    );

    // Rule A6: coins jumping off-board never cause a foul; return without score changes.
    for (final coin in report.coinsOffBoard) {
      if (coin == CoinType.queen) {
        w.queenReturns = true;
        w.queenStatus = QueenStatus.onBoard;
        w.queenOwner = null;
      } else {
        w.coinsToReturn.add(coin);
      }
    }

    if (isFoul) {
      return _resolveFoulShot(
        baseState: state,
        w: w,
        shooter: shooter,
        opponent: opponent,
        ownColor: ownColor,
        opponentName: opponentName,
        pocketedNonQueen: pocketedNonQueen,
        queenWasPocketed: queenWasPocketed,
        hadOffBoardCoins: report.coinsOffBoard.isNotEmpty,
      );
    }

    return _resolveLegalShot(
      baseState: state,
      w: w,
      shooter: shooter,
      opponent: opponent,
      ownColor: ownColor,
      oppColor: oppColor,
      opponentName: opponentName,
      pocketedNonQueen: pocketedNonQueen,
      queenWasPocketed: queenWasPocketed,
      hadOffBoardCoins: report.coinsOffBoard.isNotEmpty,
    );
  }

  /// Resolves a 30-second turn expiration for `state.currentPlayer` (Rule A3).
  static ShotOutcome resolveTimeout(
    GameState state, {
    String player1Name = GameConstants.defaultPlayer1Name,
    String player2Name = GameConstants.defaultPlayer2Name,
    bool isTeamMode = false,
    String? team1PartnerName,
    String? team2PartnerName,
  }) {
    if (state.isGameOver) {
      return ShotOutcome(
        player1ScoreDelta: 0,
        player2ScoreDelta: 0,
        previousQueenStatus: state.queenStatus,
        nextQueenStatus: state.queenStatus,
        nextQueenOwner: state.queenOwner,
        nextPlayer: state.currentPlayer,
        isExtraTurn: false,
        isFoul: false,
        lastAction: 'Game over',
        gameOver: state.gameOver,
        nextState: state,
      );
    }

    final shooter = state.currentPlayer;
    final opponent = shooter.opponent;

    final w = _WorkingMatchState(state);
    final opponentName = _memberNameFor(
      w: w,
      side: opponent,
      player1Name: player1Name,
      player2Name: player2Name,
      isTeamMode: isTeamMode,
      team1PartnerName: team1PartnerName,
      team2PartnerName: team2PartnerName,
    );
    final nextStreak = w.timeoutsOf(shooter) + 1;
    final isFoul = nextStreak >= GameConstants.timeoutFoulAfter;

    if (w.queenStatus == QueenStatus.pendingCover) {
      w.queenReturns = true;
      w.queenStatus = QueenStatus.onBoard;
      w.queenOwner = null;
    }

    final banners = <OutcomeBanner>[];
    String lastAction;

    if (isFoul) {
      w.setTimeouts(shooter, 0);
      w.deductScore(shooter, GameConstants.foulFlatPenalty);
      banners.add(
        OutcomeBanner(
          message:
              'FOUL! ${GameConstants.timeoutFoulAfter}rd timeout (-${GameConstants.foulFlatPenalty} pts)',
          kind: BannerKind.foul,
          targetPlayer: shooter,
          isHeavyHaptic: true,
        ),
      );
      if (w.queenReturns) {
        banners.add(
          OutcomeBanner(
            message: 'Queen returned to center',
            kind: BannerKind.queenReturned,
            targetPlayer: opponent,
          ),
        );
      }
      banners.add(
        OutcomeBanner(
          message: '$opponentName\'s turn',
          kind: BannerKind.turnSwitched,
          targetPlayer: opponent,
        ),
      );
      lastAction =
          'Timeout x${GameConstants.timeoutFoulAfter} foul -${GameConstants.foulFlatPenalty} pts';
    } else {
      w.setTimeouts(shooter, nextStreak);
      if (w.queenReturns) {
        banners.add(
          OutcomeBanner(
            message: 'Queen returned — cover timed out',
            kind: BannerKind.queenReturned,
            targetPlayer: opponent,
          ),
        );
      }
      banners.add(
        OutcomeBanner(
          message: 'Time\'s up! $opponentName\'s turn',
          kind: BannerKind.timeout,
          targetPlayer: opponent,
        ),
      );
      lastAction =
          'Timed out ($nextStreak/${GameConstants.timeoutFoulAfter}), turn lost';
    }

    final gameOver = _evaluateGameOver(w);
    final nextPlayer = gameOver != null ? shooter : opponent;
    if (gameOver == null) {
      w.advanceTeamMember(shooter);
    }
    final nextState = w.buildNextState(
      nextPlayer: nextPlayer,
      gameOver: gameOver,
    );

    return ShotOutcome(
      player1ScoreDelta: nextState.player1Score - state.player1Score,
      player2ScoreDelta: nextState.player2Score - state.player2Score,
      coinsToReturn: const [],
      queenReturns: w.queenReturns,
      previousQueenStatus: state.queenStatus,
      nextQueenStatus: nextState.queenStatus,
      nextQueenOwner: nextState.queenOwner,
      nextPlayer: opponent,
      isExtraTurn: false,
      isFoul: isFoul,
      events: banners.map((b) => b.message).toList(),
      banners: banners,
      lastAction: lastAction,
      gameOver: nextState.gameOver,
      nextState: nextState,
    );
  }

  static ShotOutcome _resolveFoulShot({
    required GameState baseState,
    required _WorkingMatchState w,
    required PlayerId shooter,
    required PlayerId opponent,
    required CoinType ownColor,
    required String opponentName,
    required List<CoinType> pocketedNonQueen,
    required bool queenWasPocketed,
    required bool hadOffBoardCoins,
  }) {
    // A5 #2: Coins pocketed on the foul shot stay pocketed and keep their points.
    for (final coin in pocketedNonQueen) {
      w.pocketCoinFor(shooter, coin);
    }

    // A5 #3 & #4: Return most recently pocketed own-color coin & deduct its points;
    // otherwise deduct flat penalty.
    final String foulMessage;
    final String lastAction;
    final returnedOwn = w.popLastOwnCoin(shooter, ownColor);
    if (returnedOwn != null) {
      final pts = returnedOwn.points;
      w.deductScore(shooter, pts);
      w.coinsToReturn.add(returnedOwn);
      foulMessage = 'FOUL! -$pts pts, ${returnedOwn.label} coin returned';
      lastAction = 'Foul -$pts pts, ${returnedOwn.label} returned';
    } else {
      const penalty = GameConstants.foulFlatPenalty;
      w.deductScore(shooter, penalty);
      foulMessage = 'FOUL! -$penalty pts penalty';
      lastAction = 'Foul -$penalty pts, turn lost';
    }

    // A5 #5: Pending queen or queen pocketed on foul returns to center.
    if (w.queenStatus == QueenStatus.pendingCover || queenWasPocketed) {
      w.queenReturns = true;
      w.queenStatus = QueenStatus.onBoard;
      w.queenOwner = null;
    }

    final banners = <OutcomeBanner>[
      OutcomeBanner(
        message: foulMessage,
        kind: BannerKind.foul,
        targetPlayer: shooter,
        isHeavyHaptic: true,
      ),
      if (w.queenReturns)
        OutcomeBanner(
          message: 'Queen returned to center',
          kind: BannerKind.queenReturned,
          targetPlayer: shooter,
        ),
      if (hadOffBoardCoins)
        OutcomeBanner(
          message: 'Off-board coin returned',
          kind: BannerKind.coinReturned,
          targetPlayer: opponent,
        ),
      OutcomeBanner(
        message: '$opponentName\'s turn',
        kind: BannerKind.turnSwitched,
        targetPlayer: opponent,
      ),
    ];

    final gameOver = _evaluateGameOver(w);
    final nextPlayer = gameOver != null ? shooter : opponent;
    if (gameOver == null) {
      w.advanceTeamMember(shooter);
    }
    final nextState = w.buildNextState(
      nextPlayer: nextPlayer,
      gameOver: gameOver,
    );

    return ShotOutcome(
      player1ScoreDelta: nextState.player1Score - baseState.player1Score,
      player2ScoreDelta: nextState.player2Score - baseState.player2Score,
      coinsToReturn: w.coinsToReturn,
      queenReturns: w.queenReturns,
      previousQueenStatus: baseState.queenStatus,
      nextQueenStatus: nextState.queenStatus,
      nextQueenOwner: nextState.queenOwner,
      nextPlayer: nextPlayer,
      isExtraTurn: false,
      isFoul: true,
      events: banners.map((b) => b.message).toList(),
      banners: banners,
      lastAction: lastAction,
      gameOver: gameOver,
      nextState: nextState,
    );
  }

  static ShotOutcome _resolveLegalShot({
    required GameState baseState,
    required _WorkingMatchState w,
    required PlayerId shooter,
    required PlayerId opponent,
    required CoinType ownColor,
    required CoinType oppColor,
    required String opponentName,
    required List<CoinType> pocketedNonQueen,
    required bool queenWasPocketed,
    required bool hadOffBoardCoins,
  }) {
    final hasOwnInShot = pocketedNonQueen.any((c) => c == ownColor);

    var queenCoveredNow = false;
    var queenPendingNow = false;
    var queenFailedCoverNow = false;

    // Step 1: Evaluate Queen transitions (A4).
    if (queenWasPocketed) {
      if (hasOwnInShot) {
        w.queenStatus = QueenStatus.covered;
        w.queenOwner = shooter;
        queenCoveredNow = true;
      } else {
        w.queenStatus = QueenStatus.pendingCover;
        w.queenOwner = shooter;
        queenPendingNow = true;
      }
    } else if (w.queenStatus == QueenStatus.pendingCover &&
        w.queenOwner == shooter) {
      if (hasOwnInShot) {
        w.queenStatus = QueenStatus.covered;
        w.queenOwner = shooter;
        queenCoveredNow = true;
      } else {
        w.queenStatus = QueenStatus.onBoard;
        w.queenOwner = null;
        w.queenReturns = true;
        queenFailedCoverNow = true;
      }
    }

    // Step 2: Score pocketed coins in order & enforce A4 last-coin protection.
    var scoredOwnCount = 0;
    var scoredTotalCount = 0;
    var pointsEarnedFromCoins = 0;
    CoinType? lastScoredCoin;
    var lastCoinReturned = false;

    final queenUnresolved = w.queenStatus == QueenStatus.onBoard ||
        w.queenStatus == QueenStatus.pendingCover;

    for (final coin in pocketedNonQueen) {
      if (coin == ownColor) {
        if (w.remainingOf(ownColor) == 1 && queenUnresolved) {
          // Last-coin rule: return to center, no points, turn passes.
          w.coinsToReturn.add(coin);
          lastCoinReturned = true;
          continue;
        }
        if (w.pocketCoinFor(shooter, coin)) {
          scoredOwnCount++;
          scoredTotalCount++;
          pointsEarnedFromCoins += coin.points;
          lastScoredCoin = coin;
        }
      } else if (coin == oppColor) {
        if (w.pocketCoinFor(shooter, coin)) {
          scoredTotalCount++;
          pointsEarnedFromCoins += coin.points;
          lastScoredCoin = coin;
        }
      }
    }

    if (queenCoveredNow) {
      w.addScore(shooter, GameConstants.queenPoints);
    }

    // Step 3: Check win / draw condition (A8).
    final gameOver = _evaluateGameOver(w);

    // Step 4: Determine turn continuation (A3 & A4).
    final bool isExtraTurn;
    if (gameOver != null || lastCoinReturned || queenFailedCoverNow) {
      isExtraTurn = false;
    } else if (queenPendingNow || queenCoveredNow || scoredOwnCount > 0) {
      isExtraTurn = true;
    } else {
      isExtraTurn = false;
    }

    final nextPlayer = (gameOver != null || isExtraTurn) ? shooter : opponent;
    if (gameOver == null && !isExtraTurn) {
      w.advanceTeamMember(shooter);
    }
    final nextState = w.buildNextState(
      nextPlayer: nextPlayer,
      gameOver: gameOver,
    );

    final banners = _buildLegalShotBanners(
      shooter: shooter,
      opponent: opponent,
      ownColor: ownColor,
      nextPlayer: nextPlayer,
      opponentName: opponentName,
      queenCoveredNow: queenCoveredNow,
      queenPendingNow: queenPendingNow,
      queenFailedCoverNow: queenFailedCoverNow,
      lastCoinReturned: lastCoinReturned,
      hadOffBoardCoins: hadOffBoardCoins,
      isExtraTurn: isExtraTurn,
      gameOver: gameOver,
    );

    final lastAction = _buildLastActionText(
      queenCoveredNow: queenCoveredNow,
      queenPendingNow: queenPendingNow,
      queenFailedCoverNow: queenFailedCoverNow,
      lastCoinReturned: lastCoinReturned,
      scoredTotalCount: scoredTotalCount,
      lastScoredCoin: lastScoredCoin,
      pointsEarnedFromCoins: pointsEarnedFromCoins,
      hadOffBoardCoins: hadOffBoardCoins,
      isExtraTurn: isExtraTurn,
    );

    return ShotOutcome(
      player1ScoreDelta: nextState.player1Score - baseState.player1Score,
      player2ScoreDelta: nextState.player2Score - baseState.player2Score,
      coinsToReturn: w.coinsToReturn,
      queenReturns: w.queenReturns,
      previousQueenStatus: baseState.queenStatus,
      nextQueenStatus: nextState.queenStatus,
      nextQueenOwner: nextState.queenOwner,
      nextPlayer: nextPlayer,
      isExtraTurn: isExtraTurn,
      isFoul: false,
      events: banners.map((b) => b.message).toList(),
      banners: banners,
      lastAction: lastAction,
      gameOver: gameOver,
      nextState: nextState,
    );
  }

  static List<OutcomeBanner> _buildLegalShotBanners({
    required PlayerId shooter,
    required PlayerId opponent,
    required CoinType ownColor,
    required PlayerId nextPlayer,
    required String opponentName,
    required bool queenCoveredNow,
    required bool queenPendingNow,
    required bool queenFailedCoverNow,
    required bool lastCoinReturned,
    required bool hadOffBoardCoins,
    required bool isExtraTurn,
    required GameOverResult? gameOver,
  }) {
    final banners = <OutcomeBanner>[];

    if (queenCoveredNow) {
      banners.add(
        OutcomeBanner(
          message: 'Queen covered! +${GameConstants.queenPoints} pts',
          kind: BannerKind.queenCovered,
          targetPlayer: shooter,
        ),
      );
    } else if (queenPendingNow) {
      banners.add(
        OutcomeBanner(
          message: 'Queen pocketed! Cover with ${ownColor.label}',
          kind: BannerKind.queenPending,
          targetPlayer: shooter,
        ),
      );
    } else if (queenFailedCoverNow) {
      banners.add(
        OutcomeBanner(
          message: 'Queen returned to center',
          kind: BannerKind.queenReturned,
          targetPlayer: opponent,
        ),
      );
    }

    if (lastCoinReturned) {
      banners.add(
        OutcomeBanner(
          message: 'Last ${ownColor.label} coin returned',
          kind: BannerKind.coinReturned,
          targetPlayer: opponent,
        ),
      );
    } else if (hadOffBoardCoins) {
      banners.add(
        OutcomeBanner(
          message: 'Off-board coin returned',
          kind: BannerKind.coinReturned,
          targetPlayer: nextPlayer,
        ),
      );
    }

    if (gameOver == null) {
      if (isExtraTurn && !queenPendingNow && !queenCoveredNow) {
        banners.add(
          OutcomeBanner(
            message: 'Extra turn! Shoot again',
            kind: BannerKind.extraTurn,
            targetPlayer: shooter,
          ),
        );
      } else if (!isExtraTurn) {
        banners.add(
          OutcomeBanner(
            message: '$opponentName\'s turn',
            kind: BannerKind.turnSwitched,
            targetPlayer: opponent,
          ),
        );
      }
    }

    return banners;
  }

  static String _buildLastActionText({
    required bool queenCoveredNow,
    required bool queenPendingNow,
    required bool queenFailedCoverNow,
    required bool lastCoinReturned,
    required int scoredTotalCount,
    required CoinType? lastScoredCoin,
    required int pointsEarnedFromCoins,
    required bool hadOffBoardCoins,
    required bool isExtraTurn,
  }) {
    if (queenCoveredNow) {
      final totalPts = pointsEarnedFromCoins + GameConstants.queenPoints;
      return 'Queen covered +$totalPts pts!';
    }
    if (queenPendingNow) {
      return 'Queen pending, cover it!';
    }
    if (lastCoinReturned) {
      return 'Last coin returned — Queen first';
    }
    if (queenFailedCoverNow) {
      if (scoredTotalCount > 0) {
        return 'Cover missed (+$pointsEarnedFromCoins pts), Queen returned';
      }
      return 'Cover missed, Queen returned';
    }
    if (scoredTotalCount == 1 && lastScoredCoin != null) {
      return isExtraTurn
          ? 'Pocketed ${lastScoredCoin.label} +$pointsEarnedFromCoins'
          : 'Opponent ${lastScoredCoin.label} +$pointsEarnedFromCoins';
    }
    if (scoredTotalCount > 1) {
      return 'Pocketed $scoredTotalCount coins +$pointsEarnedFromCoins';
    }
    if (hadOffBoardCoins) {
      return 'Off-board coin returned';
    }
    return 'No coin pocketed';
  }

  /// Evaluates A8: Match ends when all 9 coins of one color are pocketed AND
  /// the Queen is resolved (`QueenStatus.covered`).
  static GameOverResult? _evaluateGameOver(_WorkingMatchState w) {
    final whiteCleared = w.remainingWhite <= 0;
    final blackCleared = w.remainingBlack <= 0;
    if (!whiteCleared && !blackCleared) {
      return null;
    }

    // Queen must be resolved (covered); if still onBoard or pendingCover, play continues.
    if (w.queenStatus != QueenStatus.covered) {
      return null;
    }

    final isDraw = w.player1Score == w.player2Score;
    final PlayerId? winner;
    if (isDraw) {
      winner = null;
    } else {
      winner =
          w.player1Score > w.player2Score ? PlayerId.player1 : PlayerId.player2;
    }

    return GameOverResult(
      winner: winner,
      isDraw: isDraw,
      player1Score: w.player1Score,
      player2Score: w.player2Score,
      clearedColor: whiteCleared ? CoinType.white : CoinType.black,
      queenOwner: w.queenOwner,
    );
  }
}

class _WorkingMatchState {
  _WorkingMatchState(GameState state)
      : breaker = state.breaker,
        player1Color = state.player1Color,
        player2Color = state.player2Color,
        player1Score = state.player1Score,
        player2Score = state.player2Score,
        p1Pocketed = List<CoinType>.from(state.player1PocketedCoins),
        p2Pocketed = List<CoinType>.from(state.player2PocketedCoins),
        remainingWhite = state.remainingWhite,
        remainingBlack = state.remainingBlack,
        queenStatus = state.queenStatus,
        queenOwner = state.queenOwner,
        p1Timeouts = state.player1ConsecutiveTimeouts,
        p2Timeouts = state.player2ConsecutiveTimeouts,
        p1MemberIndex = state.player1MemberIndex,
        p2MemberIndex = state.player2MemberIndex,
        matchNumber = state.matchNumber;

  final PlayerId breaker;
  final CoinType player1Color;
  final CoinType player2Color;
  int player1Score;
  int player2Score;
  final List<CoinType> p1Pocketed;
  final List<CoinType> p2Pocketed;
  int remainingWhite;
  int remainingBlack;
  QueenStatus queenStatus;
  PlayerId? queenOwner;
  int p1Timeouts;
  int p2Timeouts;
  int p1MemberIndex;
  int p2MemberIndex;
  final int matchNumber;

  int memberIndexOf(PlayerId player) =>
      player == PlayerId.player1 ? p1MemberIndex : p2MemberIndex;

  void advanceTeamMember(PlayerId player) {
    if (player == PlayerId.player1) {
      p1MemberIndex = (p1MemberIndex + 1) % 2;
    } else {
      p2MemberIndex = (p2MemberIndex + 1) % 2;
    }
  }

  final List<CoinType> coinsToReturn = [];
  bool queenReturns = false;

  int remainingOf(CoinType color) =>
      color == CoinType.white ? remainingWhite : remainingBlack;

  int timeoutsOf(PlayerId player) =>
      player == PlayerId.player1 ? p1Timeouts : p2Timeouts;

  void resetTimeouts(PlayerId player) => setTimeouts(player, 0);

  void setTimeouts(PlayerId player, int count) {
    if (player == PlayerId.player1) {
      p1Timeouts = count;
    } else {
      p2Timeouts = count;
    }
  }

  void addScore(PlayerId player, int delta) {
    if (player == PlayerId.player1) {
      player1Score = ScoreManager.applyDelta(player1Score, delta);
    } else {
      player2Score = ScoreManager.applyDelta(player2Score, delta);
    }
  }

  void deductScore(PlayerId player, int penalty) {
    if (player == PlayerId.player1) {
      player1Score = ScoreManager.deductPenalty(player1Score, penalty);
    } else {
      player2Score = ScoreManager.deductPenalty(player2Score, penalty);
    }
  }

  bool pocketCoinFor(PlayerId shooter, CoinType coin) {
    if (coin == CoinType.white) {
      if (remainingWhite <= 0) return false;
      remainingWhite--;
    } else if (coin == CoinType.black) {
      if (remainingBlack <= 0) return false;
      remainingBlack--;
    } else {
      return false;
    }

    final list = shooter == PlayerId.player1 ? p1Pocketed : p2Pocketed;
    list.add(coin);
    addScore(shooter, coin.points);
    return true;
  }

  CoinType? popLastOwnCoin(PlayerId shooter, CoinType ownColor) {
    final list = shooter == PlayerId.player1 ? p1Pocketed : p2Pocketed;
    final idx = list.lastIndexWhere((c) => c == ownColor);
    if (idx == -1) return null;

    final removed = list.removeAt(idx);
    if (removed == CoinType.white) {
      remainingWhite = math.min(GameConstants.totalWhiteCoins, remainingWhite + 1);
    } else if (removed == CoinType.black) {
      remainingBlack = math.min(GameConstants.totalBlackCoins, remainingBlack + 1);
    }
    return removed;
  }

  GameState buildNextState({
    required PlayerId nextPlayer,
    required GameOverResult? gameOver,
  }) {
    return GameState(
      currentPlayer: nextPlayer,
      breaker: breaker,
      player1Color: player1Color,
      player2Color: player2Color,
      player1Score: player1Score,
      player2Score: player2Score,
      player1PocketedCoins: p1Pocketed,
      player2PocketedCoins: p2Pocketed,
      remainingWhite: remainingWhite,
      remainingBlack: remainingBlack,
      queenStatus: queenStatus,
      queenOwner: queenOwner,
      player1ConsecutiveTimeouts: p1Timeouts,
      player2ConsecutiveTimeouts: p2Timeouts,
      player1MemberIndex: p1MemberIndex,
      player2MemberIndex: p2MemberIndex,
      matchNumber: matchNumber,
      gameOver: gameOver,
    );
  }
}

