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
    this.ruleset = CarromRuleset.freestylePoints,
  });

  final PlayerId? winner;
  final bool isDraw;
  final int player1Score;
  final int player2Score;
  final CoinType clearedColor;
  final PlayerId? queenOwner;
  final CarromRuleset ruleset;

  Map<String, dynamic> toJson() => {
        'winner': winner?.name,
        'isDraw': isDraw,
        'player1Score': player1Score,
        'player2Score': player2Score,
        'clearedColor': clearedColor.name,
        'queenOwner': queenOwner?.name,
        'ruleset': ruleset.name,
      };

  factory GameOverResult.fromJson(Map<String, dynamic> json) {
    return GameOverResult(
      winner: _enumByNameOrNull(PlayerId.values, json['winner'] as String?),
      isDraw: json['isDraw'] as bool? ?? false,
      player1Score: (json['player1Score'] as num?)?.toInt() ?? 0,
      player2Score: (json['player2Score'] as num?)?.toInt() ?? 0,
      clearedColor: _enumByNameOrNull(
              CoinType.values, json['clearedColor'] as String?) ??
          CoinType.white,
      queenOwner:
          _enumByNameOrNull(PlayerId.values, json['queenOwner'] as String?),
      ruleset:
          _enumByNameOrNull(CarromRuleset.values, json['ruleset'] as String?) ??
              CarromRuleset.freestylePoints,
    );
  }
}

T? _enumByNameOrNull<T extends Enum>(List<T> values, String? name) {
  if (name == null) return null;
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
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
    this.ruleset = CarromRuleset.freestylePoints,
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
    this.player1Shots = 0,
    this.player2Shots = 0,
    this.player1Fouls = 0,
    this.player2Fouls = 0,
    this.matchNumber = 1,
    this.gameOver,
  })  : player1PocketedCoins = List.unmodifiable(player1PocketedCoins),
        player2PocketedCoins = List.unmodifiable(player2PocketedCoins);

  final PlayerId currentPlayer;
  final PlayerId breaker;
  final CoinType player1Color;
  final CoinType player2Color;
  final CarromRuleset ruleset;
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

  /// Per-side match breakdown counters.
  final int player1Shots;
  final int player2Shots;
  final int player1Fouls;
  final int player2Fouls;

  final int matchNumber;
  final GameOverResult? gameOver;

  bool get isGameOver => gameOver != null;

  int shotsOf(PlayerId player) =>
      player == PlayerId.player1 ? player1Shots : player2Shots;

  int foulsOf(PlayerId player) =>
      player == PlayerId.player1 ? player1Fouls : player2Fouls;

  int pointsForCoin(CoinType coin) => RulesEngine.coinPoints(ruleset, coin);

  int get queenPointsBonus => RulesEngine.queenPoints(ruleset);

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
      ruleset: ruleset,
      matchNumber: matchNumber + 1,
    );
  }

  GameState copyWith({
    PlayerId? currentPlayer,
    PlayerId? breaker,
    CoinType? player1Color,
    CoinType? player2Color,
    CarromRuleset? ruleset,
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
    int? player1Shots,
    int? player2Shots,
    int? player1Fouls,
    int? player2Fouls,
    int? matchNumber,
    GameOverResult? gameOver,
    bool clearGameOver = false,
  }) {
    return GameState(
      currentPlayer: currentPlayer ?? this.currentPlayer,
      breaker: breaker ?? this.breaker,
      player1Color: player1Color ?? this.player1Color,
      player2Color: player2Color ?? this.player2Color,
      ruleset: ruleset ?? this.ruleset,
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
      player1Shots: player1Shots ?? this.player1Shots,
      player2Shots: player2Shots ?? this.player2Shots,
      player1Fouls: player1Fouls ?? this.player1Fouls,
      player2Fouls: player2Fouls ?? this.player2Fouls,
      matchNumber: matchNumber ?? this.matchNumber,
      gameOver: clearGameOver ? null : (gameOver ?? this.gameOver),
    );
  }

  Map<String, dynamic> toJson() => {
        'currentPlayer': currentPlayer.name,
        'breaker': breaker.name,
        'player1Color': player1Color.name,
        'player2Color': player2Color.name,
        'ruleset': ruleset.name,
        'player1Score': player1Score,
        'player2Score': player2Score,
        'player1PocketedCoins':
            player1PocketedCoins.map((c) => c.name).toList(),
        'player2PocketedCoins':
            player2PocketedCoins.map((c) => c.name).toList(),
        'remainingWhite': remainingWhite,
        'remainingBlack': remainingBlack,
        'queenStatus': queenStatus.name,
        'queenOwner': queenOwner?.name,
        'player1ConsecutiveTimeouts': player1ConsecutiveTimeouts,
        'player2ConsecutiveTimeouts': player2ConsecutiveTimeouts,
        'player1MemberIndex': player1MemberIndex,
        'player2MemberIndex': player2MemberIndex,
        'player1Shots': player1Shots,
        'player2Shots': player2Shots,
        'player1Fouls': player1Fouls,
        'player2Fouls': player2Fouls,
        'matchNumber': matchNumber,
        'gameOver': gameOver?.toJson(),
      };

  factory GameState.fromJson(Map<String, dynamic> json) {
    List<CoinType> decodeCoins(dynamic raw) {
      if (raw is! List) return const [];
      return raw
          .map((item) => _enumByNameOrNull(CoinType.values, item as String?))
          .whereType<CoinType>()
          .toList();
    }

    final rawGameOver = json['gameOver'];
    return GameState(
      currentPlayer: _enumByNameOrNull(
              PlayerId.values, json['currentPlayer'] as String?) ??
          PlayerId.player1,
      breaker:
          _enumByNameOrNull(PlayerId.values, json['breaker'] as String?) ??
              PlayerId.player1,
      player1Color:
          _enumByNameOrNull(CoinType.values, json['player1Color'] as String?) ??
              CoinType.white,
      player2Color:
          _enumByNameOrNull(CoinType.values, json['player2Color'] as String?) ??
              CoinType.black,
      ruleset:
          _enumByNameOrNull(CarromRuleset.values, json['ruleset'] as String?) ??
              CarromRuleset.freestylePoints,
      player1Score: (json['player1Score'] as num?)?.toInt() ?? 0,
      player2Score: (json['player2Score'] as num?)?.toInt() ?? 0,
      player1PocketedCoins: decodeCoins(json['player1PocketedCoins']),
      player2PocketedCoins: decodeCoins(json['player2PocketedCoins']),
      remainingWhite: (json['remainingWhite'] as num?)?.toInt() ??
          GameConstants.totalWhiteCoins,
      remainingBlack: (json['remainingBlack'] as num?)?.toInt() ??
          GameConstants.totalBlackCoins,
      queenStatus: _enumByNameOrNull(
              QueenStatus.values, json['queenStatus'] as String?) ??
          QueenStatus.onBoard,
      queenOwner:
          _enumByNameOrNull(PlayerId.values, json['queenOwner'] as String?),
      player1ConsecutiveTimeouts:
          (json['player1ConsecutiveTimeouts'] as num?)?.toInt() ?? 0,
      player2ConsecutiveTimeouts:
          (json['player2ConsecutiveTimeouts'] as num?)?.toInt() ?? 0,
      player1MemberIndex: (json['player1MemberIndex'] as num?)?.toInt() ?? 0,
      player2MemberIndex: (json['player2MemberIndex'] as num?)?.toInt() ?? 0,
      player1Shots: (json['player1Shots'] as num?)?.toInt() ?? 0,
      player2Shots: (json['player2Shots'] as num?)?.toInt() ?? 0,
      player1Fouls: (json['player1Fouls'] as num?)?.toInt() ?? 0,
      player2Fouls: (json['player2Fouls'] as num?)?.toInt() ?? 0,
      matchNumber: (json['matchNumber'] as num?)?.toInt() ?? 1,
      gameOver: rawGameOver is Map<String, dynamic>
          ? GameOverResult.fromJson(rawGameOver)
          : null,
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
          ruleset == other.ruleset &&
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
          player1Shots == other.player1Shots &&
          player2Shots == other.player2Shots &&
          player1Fouls == other.player1Fouls &&
          player2Fouls == other.player2Fouls &&
          matchNumber == other.matchNumber &&
          gameOver == other.gameOver;

  @override
  int get hashCode => Object.hashAll([
        currentPlayer,
        breaker,
        player1Color,
        player2Color,
        ruleset,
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
        player1Shots,
        player2Shots,
        player1Fouls,
        player2Fouls,
        matchNumber,
        gameOver,
      ]);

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
    w.recordShot(shooter);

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
      w.recordFoul(shooter);
      w.setTimeouts(shooter, 0);
      final returnedOwn = w.popLastOwnCoin(shooter, w.colorOf(shooter));
      final String foulMessage;
      if (returnedOwn != null) {
        final pts = w.coinPoints(returnedOwn);
        w.deductScore(shooter, pts);
        w.coinsToReturn.add(returnedOwn);
        foulMessage =
            'FOUL! ${GameConstants.timeoutFoulAfter}rd timeout (-$pts pts, ${returnedOwn.label} returned)';
        lastAction = 'Timeout foul -$pts pts, ${returnedOwn.label} returned';
      } else {
        final penalty = w.flatFoulPenalty;
        w.deductScore(shooter, penalty);
        foulMessage =
            'FOUL! ${GameConstants.timeoutFoulAfter}rd timeout (-$penalty pts)';
        lastAction =
            'Timeout x${GameConstants.timeoutFoulAfter} foul -$penalty pts';
      }
      banners.add(
        OutcomeBanner(
          message: foulMessage,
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
      coinsToReturn: w.coinsToReturn,
      queenReturns: w.queenReturns,
      previousQueenStatus: state.queenStatus,
      nextQueenStatus: nextState.queenStatus,
      nextQueenOwner: nextState.queenOwner,
      nextPlayer: nextPlayer,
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
    w.recordFoul(shooter);
    // A5 #2: Coins pocketed on the foul shot stay pocketed and keep their points.
    for (final coin in pocketedNonQueen) {
      final beneficiary = w.ruleset == CarromRuleset.classicBlackWhite &&
              coin != ownColor
          ? opponent
          : shooter;
      w.pocketCoinFor(beneficiary, coin);
    }

    // A5 #3 & #4: Return most recently pocketed own-color coin & deduct its points;
    // otherwise deduct flat penalty.
    final String foulMessage;
    final String lastAction;
    final returnedOwn = w.popLastOwnCoin(shooter, ownColor);
    if (returnedOwn != null) {
      final pts = w.coinPoints(returnedOwn);
      w.deductScore(shooter, pts);
      w.coinsToReturn.add(returnedOwn);
      foulMessage = 'FOUL! -$pts pts, ${returnedOwn.label} coin returned';
      lastAction = 'Foul -$pts pts, ${returnedOwn.label} returned';
    } else {
      final penalty = w.flatFoulPenalty;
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
    var creditedOppCount = 0;
    var pointsEarnedFromCoins = 0;
    CoinType? lastScoredCoin;
    CoinType? returnedLastColor;
    var lastCoinReturned = false;

    final queenUnresolved = w.queenStatus == QueenStatus.onBoard ||
        w.queenStatus == QueenStatus.pendingCover;

    for (final coin in pocketedNonQueen) {
      if (coin == ownColor) {
        if (w.remainingOf(ownColor) == 1 && queenUnresolved) {
          // Last-coin rule: return to center, no points, turn passes.
          w.coinsToReturn.add(coin);
          lastCoinReturned = true;
          returnedLastColor = coin;
          continue;
        }
        if (w.pocketCoinFor(shooter, coin)) {
          scoredOwnCount++;
          scoredTotalCount++;
          pointsEarnedFromCoins += w.coinPoints(coin);
          lastScoredCoin = coin;
        }
      } else if (coin == oppColor) {
        if (w.ruleset == CarromRuleset.classicBlackWhite) {
          if (w.remainingOf(oppColor) == 1 && queenUnresolved) {
            w.coinsToReturn.add(coin);
            lastCoinReturned = true;
            returnedLastColor = coin;
            continue;
          }
          if (w.pocketCoinFor(opponent, coin)) {
            creditedOppCount++;
            lastScoredCoin = coin;
          }
        } else {
          if (w.pocketCoinFor(shooter, coin)) {
            scoredTotalCount++;
            pointsEarnedFromCoins += w.coinPoints(coin);
            lastScoredCoin = coin;
          }
        }
      }
    }

    if (queenCoveredNow) {
      w.addScore(shooter, w.queenBonus);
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
      returnedLastColor: returnedLastColor ?? ownColor,
      queenBonus: w.queenBonus,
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
      creditedOppCount: creditedOppCount,
      lastScoredCoin: lastScoredCoin,
      pointsEarnedFromCoins: pointsEarnedFromCoins,
      queenBonus: w.queenBonus,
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
    required CoinType returnedLastColor,
    required int queenBonus,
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
          message: 'Queen covered! +$queenBonus pts',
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
          message: 'Last ${returnedLastColor.label} coin returned',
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
    required int creditedOppCount,
    required CoinType? lastScoredCoin,
    required int pointsEarnedFromCoins,
    required int queenBonus,
    required bool hadOffBoardCoins,
    required bool isExtraTurn,
  }) {
    if (queenCoveredNow) {
      final totalPts = pointsEarnedFromCoins + queenBonus;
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
    if (creditedOppCount > 0 && lastScoredCoin != null) {
      return 'Opponent ${lastScoredCoin.label} pocketed';
    }
    if (hadOffBoardCoins) {
      return 'Off-board coin returned';
    }
    return 'No coin pocketed';
  }

  /// Ruleset-aware coin point lookup.
  static int coinPoints(CarromRuleset ruleset, CoinType coin) {
    if (coin == CoinType.queen) return queenPoints(ruleset);
    if (ruleset == CarromRuleset.classicBlackWhite) {
      return GameConstants.classicCoinPoints;
    }
    return coin.points;
  }

  /// Ruleset-aware covered Queen bonus points.
  static int queenPoints(CarromRuleset ruleset) =>
      ruleset == CarromRuleset.classicBlackWhite
          ? GameConstants.classicQueenPoints
          : GameConstants.queenPoints;

  /// Ruleset-aware flat foul penalty when no own coin can be returned.
  static int foulFlatPenalty(CarromRuleset ruleset) =>
      ruleset == CarromRuleset.classicBlackWhite
          ? GameConstants.classicFoulFlatPenalty
          : GameConstants.foulFlatPenalty;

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

    final clearedColor = whiteCleared ? CoinType.white : CoinType.black;
    final bool isDraw;
    final PlayerId? winner;

    if (w.ruleset == CarromRuleset.classicBlackWhite &&
        !(whiteCleared && blackCleared)) {
      winner = w.player1Color == clearedColor
          ? PlayerId.player1
          : PlayerId.player2;
      isDraw = false;
    } else {
      isDraw = w.player1Score == w.player2Score;
      if (isDraw) {
        winner = null;
      } else {
        winner =
            w.player1Score > w.player2Score ? PlayerId.player1 : PlayerId.player2;
      }
    }

    return GameOverResult(
      winner: winner,
      isDraw: isDraw,
      player1Score: w.player1Score,
      player2Score: w.player2Score,
      clearedColor: clearedColor,
      queenOwner: w.queenOwner,
      ruleset: w.ruleset,
    );
  }
}

class _WorkingMatchState {
  _WorkingMatchState(GameState state)
      : breaker = state.breaker,
        player1Color = state.player1Color,
        player2Color = state.player2Color,
        ruleset = state.ruleset,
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
        p1Shots = state.player1Shots,
        p2Shots = state.player2Shots,
        p1Fouls = state.player1Fouls,
        p2Fouls = state.player2Fouls,
        matchNumber = state.matchNumber;

  final PlayerId breaker;
  final CoinType player1Color;
  final CoinType player2Color;
  final CarromRuleset ruleset;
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
  int p1Shots;
  int p2Shots;
  int p1Fouls;
  int p2Fouls;
  final int matchNumber;

  int coinPoints(CoinType coin) => RulesEngine.coinPoints(ruleset, coin);
  int get queenBonus => RulesEngine.queenPoints(ruleset);
  int get flatFoulPenalty => RulesEngine.foulFlatPenalty(ruleset);

  void recordShot(PlayerId player) {
    if (player == PlayerId.player1) {
      p1Shots++;
    } else {
      p2Shots++;
    }
  }

  void recordFoul(PlayerId player) {
    if (player == PlayerId.player1) {
      p1Fouls++;
    } else {
      p2Fouls++;
    }
  }

  int memberIndexOf(PlayerId player) =>
      player == PlayerId.player1 ? p1MemberIndex : p2MemberIndex;

  CoinType colorOf(PlayerId player) =>
      player == PlayerId.player1 ? player1Color : player2Color;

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
    addScore(shooter, coinPoints(coin));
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
      ruleset: ruleset,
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
      player1Shots: p1Shots,
      player2Shots: p2Shots,
      player1Fouls: p1Fouls,
      player2Fouls: p2Fouls,
      matchNumber: matchNumber,
      gameOver: gameOver,
    );
  }
}

/// Tracks win tally and round progress for Single Match or Best-of-3 series.
class MatchSeriesState {
  const MatchSeriesState({
    this.format = MatchFormat.singleMatch,
    this.roundNumber = 1,
    this.player1Wins = 0,
    this.player2Wins = 0,
  });

  final MatchFormat format;
  final int roundNumber;
  final int player1Wins;
  final int player2Wins;

  bool get isSeries => format == MatchFormat.bestOfThree;

  int get roundsToWin =>
      isSeries ? GameConstants.bestOfThreeRoundsToWin : 1;

  bool get isSeriesOver =>
      player1Wins >= roundsToWin || player2Wins >= roundsToWin;

  PlayerId? get seriesWinner {
    if (player1Wins >= roundsToWin) return PlayerId.player1;
    if (player2Wins >= roundsToWin) return PlayerId.player2;
    return null;
  }

  /// Records a completed round outcome (draws keep the current score tied).
  MatchSeriesState advanceAfterRound(GameOverResult result) {
    final p1Win = result.winner == PlayerId.player1 ? 1 : 0;
    final p2Win = result.winner == PlayerId.player2 ? 1 : 0;
    return MatchSeriesState(
      format: format,
      roundNumber: roundNumber,
      player1Wins: player1Wins + p1Win,
      player2Wins: player2Wins + p2Win,
    );
  }

  /// Advances to the next round counter in an ongoing series.
  MatchSeriesState startNextRound() => MatchSeriesState(
        format: format,
        roundNumber: roundNumber + 1,
        player1Wins: player1Wins,
        player2Wins: player2Wins,
      );

  Map<String, dynamic> toJson() => {
        'f': format.name,
        'r': roundNumber,
        'w1': player1Wins,
        'w2': player2Wins,
      };

  static MatchSeriesState fromJson(dynamic raw) {
    if (raw is! Map) return const MatchSeriesState();
    return MatchSeriesState(
      format: _enumByNameOrNull(MatchFormat.values, raw['f'] as String?) ??
          MatchFormat.singleMatch,
      roundNumber: math.max(1, (raw['r'] as num?)?.toInt() ?? 1),
      player1Wins: math.max(0, (raw['w1'] as num?)?.toInt() ?? 0),
      player2Wins: math.max(0, (raw['w2'] as num?)?.toInt() ?? 0),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MatchSeriesState &&
          format == other.format &&
          roundNumber == other.roundNumber &&
          player1Wins == other.player1Wins &&
          player2Wins == other.player2Wins;

  @override
  int get hashCode =>
      Object.hash(format, roundNumber, player1Wins, player2Wins);
}

/// Serializable board coin coordinates used in mid-match auto-save snapshots.
class SavedCoinState {
  const SavedCoinState({
    required this.type,
    required this.x,
    required this.y,
  });

  final CoinType type;
  final double x;
  final double y;

  Map<String, dynamic> toJson() => {
        't': type.name,
        'x': x,
        'y': y,
      };

  static SavedCoinState? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final type = _enumByNameOrNull(CoinType.values, raw['t'] as String?);
    final x = (raw['x'] as num?)?.toDouble();
    final y = (raw['y'] as num?)?.toDouble();
    if (type == null || x == null || y == null) return null;
    return SavedCoinState(type: type, x: x, y: y);
  }
}

/// Complete settled match state saved so a player can resume from Home.
class SavedMatchSnapshot {
  SavedMatchSnapshot({
    required this.gameMode,
    required this.computerDifficulty,
    required this.gameState,
    required this.series,
    required this.player1Name,
    required this.player2Name,
    required this.team1PartnerName,
    required this.team2Player1Name,
    required this.team2Player2Name,
    required this.player2AvatarColorIndex,
    required List<SavedCoinState> coins,
    this.lastAction = 'Resumed match',
    int? savedAtMs,
  })  : coins = List.unmodifiable(coins),
        savedAtMs = savedAtMs ?? DateTime.now().millisecondsSinceEpoch;

  final GameMode gameMode;
  final ComputerDifficulty computerDifficulty;
  final GameState gameState;
  final MatchSeriesState series;
  final String player1Name;
  final String player2Name;
  final String team1PartnerName;
  final String team2Player1Name;
  final String team2Player2Name;
  final int player2AvatarColorIndex;
  final List<SavedCoinState> coins;
  final String lastAction;
  final int savedAtMs;

  Map<String, dynamic> toJson() => {
        'v': 1,
        'mode': gameMode.name,
        'diff': computerDifficulty.name,
        'state': gameState.toJson(),
        'series': series.toJson(),
        'p1': player1Name,
        'p2': player2Name,
        't1b': team1PartnerName,
        't2a': team2Player1Name,
        't2b': team2Player2Name,
        'p2c': player2AvatarColorIndex,
        'coins': [for (final c in coins) c.toJson()],
        'last': lastAction,
        'ts': savedAtMs,
      };

  static SavedMatchSnapshot? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    try {
      final rawState = raw['state'];
      if (rawState is! Map<String, dynamic>) {
        if (rawState is! Map) return null;
      }
      final stateMap = Map<String, dynamic>.from(rawState as Map);
      final state = GameState.fromJson(stateMap);
      if (state.isGameOver) return null;

      final rawCoins = raw['coins'];
      final coins = <SavedCoinState>[];
      if (rawCoins is List) {
        for (final item in rawCoins) {
          final parsed = SavedCoinState.fromJson(item);
          if (parsed != null) coins.add(parsed);
        }
      }
      if (coins.isEmpty) return null;

      return SavedMatchSnapshot(
        gameMode:
            _enumByNameOrNull(GameMode.values, raw['mode'] as String?) ??
                GameMode.twoPlayer,
        computerDifficulty: _enumByNameOrNull(
                ComputerDifficulty.values, raw['diff'] as String?) ??
            ComputerDifficulty.medium,
        gameState: state,
        series: MatchSeriesState.fromJson(raw['series']),
        player1Name:
            (raw['p1'] as String?) ?? GameConstants.defaultPlayer1Name,
        player2Name:
            (raw['p2'] as String?) ?? GameConstants.defaultPlayer2Name,
        team1PartnerName: (raw['t1b'] as String?) ??
            GameConstants.defaultTeam1PartnerName,
        team2Player1Name: (raw['t2a'] as String?) ??
            GameConstants.defaultTeam2Player1Name,
        team2Player2Name: (raw['t2b'] as String?) ??
            GameConstants.defaultTeam2Player2Name,
        player2AvatarColorIndex:
            math.max(0, (raw['p2c'] as num?)?.toInt() ?? 0),
        coins: coins,
        lastAction: (raw['last'] as String?) ?? 'Resumed match',
        savedAtMs: (raw['ts'] as num?)?.toInt(),
      );
    } catch (_) {
      return null;
    }
  }
}

