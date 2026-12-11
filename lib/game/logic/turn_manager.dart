import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:carrom_game/core/challenges.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';

/// Lightweight per-second turn timer driven by the Flame game loop (`dt`).
///
/// Whole-second updates flow strictly through [timeLeft] and [isRunning]
/// [ValueNotifier]s so countdown widgets never force HUD rebuilds every frame.
class TurnTimer {
  TurnTimer({
    this.totalSeconds = GameConstants.turnTimeSeconds,
  })  : _remaining = totalSeconds,
        timeLeft = ValueNotifier<int>(totalSeconds.ceil()),
        isRunning = ValueNotifier<bool>(false);

  final double totalSeconds;
  final ValueNotifier<int> timeLeft;
  final ValueNotifier<bool> isRunning;

  double _remaining;
  bool _disposed = false;

  double get remainingSeconds => _remaining;

  double get progress =>
      totalSeconds <= 0 ? 0.0 : (_remaining / totalSeconds).clamp(0.0, 1.0);

  void start() {
    if (_disposed || _remaining <= 0) return;
    if (!isRunning.value) {
      isRunning.value = true;
    }
  }

  void pause() {
    if (_disposed) return;
    if (isRunning.value) {
      isRunning.value = false;
    }
  }

  void reset() {
    if (_disposed) return;
    _remaining = totalSeconds;
    final whole = _remaining.ceil();
    if (timeLeft.value != whole) {
      timeLeft.value = whole;
    }
    if (isRunning.value) {
      isRunning.value = false;
    }
  }

  void resetAndStart() {
    if (_disposed) return;
    _remaining = totalSeconds;
    final whole = _remaining.ceil();
    if (timeLeft.value != whole) {
      timeLeft.value = whole;
    }
    if (!isRunning.value) {
      isRunning.value = true;
    }
  }

  /// Advances the countdown by [dt] seconds while running.
  ({bool secondChanged, int currentSecond, bool timedOut}) tick(double dt) {
    if (_disposed || !isRunning.value || dt <= 0) {
      return (
        secondChanged: false,
        currentSecond: timeLeft.value,
        timedOut: false,
      );
    }

    final step = math.min(dt, GameConstants.maxTurnTimerStepSeconds);
    _remaining = math.max(0.0, _remaining - step);
    final nextWhole = _remaining <= 0.0 ? 0 : _remaining.ceil();
    final changed = nextWhole != timeLeft.value;
    if (changed) {
      timeLeft.value = nextWhole;
    }

    if (_remaining <= 0.0) {
      isRunning.value = false;
      return (
        secondChanged: changed,
        currentSecond: 0,
        timedOut: true,
      );
    }

    return (
      secondChanged: changed,
      currentSecond: nextWhole,
      timedOut: false,
    );
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    timeLeft.dispose();
    isRunning.dispose();
  }
}

/// Combined immutable UI + authoritative [GameState] exposed to Flame and Flutter.
class GameMatchState {
  GameMatchState({
    GameState? gameState,
    this.gameMode = GameMode.twoPlayer,
    this.computerDifficulty = ComputerDifficulty.medium,
    this.series = const MatchSeriesState(),
    this.activeChallenge,
    this.challengeResult,
    this.phase = TurnPhase.positioning,
    this.turnNumber = 1,
    this.isPaused = false,
    this.isStrikerPlacementValid = true,
    this.isCancelingAim = false,
    this.aimPower = 0.0,
    this.lastAction = 'Slide striker on baseline & pull back to shoot',
    this.primaryBanner,
    List<OutcomeBanner> secondaryBanners = const [],
    List<ProfileTrophy> newlyUnlockedTrophies = const [],
    this.turnBannerSeq = 0,
    this.player1FouledInMatch = false,
    this.player2FouledInMatch = false,
  })  : gameState = gameState ?? GameState(),
        secondaryBanners = List.unmodifiable(secondaryBanners),
        newlyUnlockedTrophies = List.unmodifiable(newlyUnlockedTrophies);

  final GameState gameState;
  final GameMode gameMode;
  final ComputerDifficulty computerDifficulty;
  final MatchSeriesState series;
  final CarromChallenge? activeChallenge;
  final ChallengeEvaluation? challengeResult;
  final TurnPhase phase;
  final int turnNumber;
  final bool isPaused;
  final bool isStrikerPlacementValid;
  final bool isCancelingAim;
  final double aimPower;

  /// One-line ticker displayed under the active player's HUD panel.
  final String lastAction;

  /// Center banner displayed for 1.2s, rotated toward the addressed player.
  final OutcomeBanner? primaryBanner;

  /// Additional same-shot events (e.g. Queen returned / Turn switched) rendered
  /// below [primaryBanner].
  final List<OutcomeBanner> secondaryBanners;

  /// Newly unlocked trophies triggered when this match ended cleanly.
  final List<ProfileTrophy> newlyUnlockedTrophies;

  /// Monotonically incremented each time a banner triggers its 1.2s animation.
  final int turnBannerSeq;

  /// Tracks per-side fouls within the current match for Clean Sweep milestones.
  final bool player1FouledInMatch;
  final bool player2FouledInMatch;

  // Convenient pass-through accessors to the pure GameState.
  PlayerId get currentPlayer => gameState.currentPlayer;
  PlayerId get breaker => gameState.breaker;
  int get player1Score => gameState.player1Score;
  int get player2Score => gameState.player2Score;
  CoinType get player1Color => gameState.player1Color;
  CoinType get player2Color => gameState.player2Color;
  QueenStatus get queenStatus => gameState.queenStatus;
  PlayerId? get queenOwner => gameState.queenOwner;
  GameOverResult? get gameOver => gameState.gameOver;
  PlayerId? get winner => gameState.gameOver?.winner;
  bool get isDraw => gameState.gameOver?.isDraw ?? false;
  bool get isGameOver => phase == TurnPhase.gameOver || gameState.isGameOver;
  bool get isPracticeDrill => activeChallenge != null;
  bool get isComputerMode => gameMode == GameMode.vsComputer;
  bool get isTeamMode => gameMode == GameMode.team;
  bool get isComputerTurn =>
      isComputerMode && currentPlayer == PlayerId.player2 && !isGameOver;
  bool get isInputEnabled =>
      !isPaused &&
      !isGameOver &&
      (phase == TurnPhase.positioning || phase == TurnPhase.aiming);

  GameMatchState copyWith({
    GameState? gameState,
    GameMode? gameMode,
    ComputerDifficulty? computerDifficulty,
    MatchSeriesState? series,
    CarromChallenge? activeChallenge,
    bool clearActiveChallenge = false,
    ChallengeEvaluation? challengeResult,
    bool clearChallengeResult = false,
    TurnPhase? phase,
    int? turnNumber,
    bool? isPaused,
    bool? isStrikerPlacementValid,
    bool? isCancelingAim,
    double? aimPower,
    String? lastAction,
    OutcomeBanner? primaryBanner,
    bool clearPrimaryBanner = false,
    List<OutcomeBanner>? secondaryBanners,
    List<ProfileTrophy>? newlyUnlockedTrophies,
    int? turnBannerSeq,
    bool? player1FouledInMatch,
    bool? player2FouledInMatch,
  }) {
    return GameMatchState(
      gameState: gameState ?? this.gameState,
      gameMode: gameMode ?? this.gameMode,
      computerDifficulty: computerDifficulty ?? this.computerDifficulty,
      series: series ?? this.series,
      activeChallenge: clearActiveChallenge
          ? null
          : (activeChallenge ?? this.activeChallenge),
      challengeResult: clearChallengeResult
          ? null
          : (challengeResult ?? this.challengeResult),
      phase: phase ?? this.phase,
      turnNumber: turnNumber ?? this.turnNumber,
      isPaused: isPaused ?? this.isPaused,
      isStrikerPlacementValid:
          isStrikerPlacementValid ?? this.isStrikerPlacementValid,
      isCancelingAim: isCancelingAim ?? this.isCancelingAim,
      aimPower: aimPower ?? this.aimPower,
      lastAction: lastAction ?? this.lastAction,
      primaryBanner:
          clearPrimaryBanner ? null : (primaryBanner ?? this.primaryBanner),
      secondaryBanners: secondaryBanners ?? this.secondaryBanners,
      newlyUnlockedTrophies:
          newlyUnlockedTrophies ?? this.newlyUnlockedTrophies,
      turnBannerSeq: turnBannerSeq ?? this.turnBannerSeq,
      player1FouledInMatch: player1FouledInMatch ?? this.player1FouledInMatch,
      player2FouledInMatch: player2FouledInMatch ?? this.player2FouledInMatch,
    );
  }
}

/// Manages turn lifecycle, shot outcome resolution via [RulesEngine], live
/// [TurnTimer] synchronization, and HUD banner/ticker state.
class TurnManager extends Notifier<GameMatchState> {
  final TurnTimer timer = TurnTimer();

  final ValueNotifier<GameState> gameStateNotifier =
      ValueNotifier<GameState>(GameState());
  final ValueNotifier<PlayerId> currentPlayerNotifier =
      ValueNotifier<PlayerId>(PlayerId.player1);
  final ValueNotifier<int> player1ClearedNotifier = ValueNotifier<int>(0);
  final ValueNotifier<int> player2ClearedNotifier = ValueNotifier<int>(0);
  final ValueNotifier<double> strikerNormalizedXNotifier =
      ValueNotifier<double>(0.0);
  final ValueNotifier<bool> drillHintVisibleNotifier = ValueNotifier<bool>(false);

  bool _isDisposed = false;
  GameSettings _cachedSettings = const GameSettings();
  List<SavedCoinState>? _pendingResumeCoins;

  bool get _inactive => _isDisposed || !ref.mounted;

  GameMatchState get currentState =>
      _inactive ? GameMatchState() : state;

  GameSettings get settings => _cachedSettings;

  GameSettings get _settings => _cachedSettings;

  @override
  GameMatchState build() {
    _isDisposed = false;
    _cachedSettings = ref.read(settingsProvider);
    ref.listen<GameSettings>(settingsProvider, (previous, next) {
      _cachedSettings = next;
      if (previous?.timerEnabled != next.timerEnabled) {
        applyTimerSetting(next.timerEnabled);
      }
    });
    ref.onDispose(() {
      _isDisposed = true;
      timer.dispose();
      gameStateNotifier.dispose();
      currentPlayerNotifier.dispose();
      player1ClearedNotifier.dispose();
      player2ClearedNotifier.dispose();
      strikerNormalizedXNotifier.dispose();
      drillHintVisibleNotifier.dispose();
    });
    return GameMatchState();
  }

  void _syncNotifiers(GameMatchState next) {
    if (_isDisposed) return;
    gameStateNotifier.value = next.gameState;
    currentPlayerNotifier.value = next.currentPlayer;
    player1ClearedNotifier.value = next.gameState.clearedOwnCount(PlayerId.player1);
    player2ClearedNotifier.value = next.gameState.clearedOwnCount(PlayerId.player2);
  }

  void _commitState(GameMatchState next) {
    if (_isDisposed) return;
    state = next;
    _syncNotifiers(next);
  }

  /// Syncs the turn timer whenever the user toggles "Turn Timer" in Settings.
  void applyTimerSetting(bool enabled) {
    if (_inactive) return;
    if (!enabled) {
      timer.pause();
    } else if (!state.isPaused &&
        !state.isGameOver &&
        (state.phase == TurnPhase.positioning ||
            state.phase == TurnPhase.aiming)) {
      timer.start();
    }
  }

  void startTurnTimer({bool reset = true}) {
    if (_inactive ||
        state.isGameOver ||
        state.isPaused ||
        state.isPracticeDrill) {
      return;
    }
    if (!_settings.timerEnabled) {
      timer.reset();
      return;
    }
    if (reset) {
      timer.resetAndStart();
    } else {
      timer.start();
    }
  }

  void pauseTurnTimer() {
    if (_inactive) return;
    timer.pause();
  }

  void resumeTurnTimer() {
    if (_inactive ||
        state.isPaused ||
        state.isGameOver ||
        state.isPracticeDrill) {
      return;
    }
    if (!_settings.timerEnabled) return;
    if (state.phase == TurnPhase.positioning ||
        state.phase == TurnPhase.aiming) {
      timer.start();
    }
  }

  void setPaused(bool paused) {
    if (_inactive || state.isPaused == paused) return;
    if (paused) {
      timer.pause();
      _commitState(state.copyWith(isPaused: true));
    } else {
      final next = state.copyWith(isPaused: false);
      _commitState(next);
      resumeTurnTimer();
    }
  }

  void setStrikerPlacementValid(bool valid) {
    if (_inactive || state.isStrikerPlacementValid == valid) return;
    _commitState(state.copyWith(isStrikerPlacementValid: valid));
  }

  /// Syncs the normalized `[-1.0, 1.0]` baseline coordinate for HUD rail display.
  void syncStrikerNormalizedX(double normalizedX) {
    if (_isDisposed) return;
    final clamped = normalizedX.clamp(-1.0, 1.0);
    if ((clamped - strikerNormalizedXNotifier.value).abs() >= 0.002) {
      strikerNormalizedXNotifier.value = clamped;
    }
  }

  void setDrillHintVisible(bool visible) {
    if (_isDisposed) return;
    if (drillHintVisibleNotifier.value != visible) {
      drillHintVisibleNotifier.value = visible;
    }
  }

  void updateAim({required double power, required bool isCanceling}) {
    if (_inactive || state.isGameOver || state.isPaused) return;
    final clamped = power.clamp(0.0, 1.0);
    if (state.phase == TurnPhase.aiming &&
        state.isCancelingAim == isCanceling &&
        (clamped - state.aimPower).abs() < 0.01) {
      return;
    }
    _commitState(
      state.copyWith(
        phase: TurnPhase.aiming,
        aimPower: clamped,
        isCancelingAim: isCanceling,
      ),
    );
  }

  void cancelAim() {
    if (_inactive) return;
    if (state.phase == TurnPhase.aiming ||
        state.aimPower != 0.0 ||
        state.isCancelingAim) {
      _commitState(
        state.copyWith(
          phase: TurnPhase.positioning,
          aimPower: 0.0,
          isCancelingAim: false,
        ),
      );
    }
  }

  /// Locks input and stops the countdown clock while pieces are moving.
  void beginShot() {
    if (_inactive || state.isGameOver) return;
    if (state.phase != TurnPhase.positioning && state.phase != TurnPhase.aiming) {
      return;
    }
    timer.pause();
    _commitState(
      state.copyWith(
        phase: TurnPhase.moving,
        aimPower: 0.0,
        isCancelingAim: false,
      ),
    );
  }

  String _effectivePlayer2Name(GameSettings settings, GameMode mode) {
    switch (mode) {
      case GameMode.vsComputer:
        return GameConstants.computerPlayerName;
      case GameMode.team:
        return settings.team2Player1Name;
      case GameMode.twoPlayer:
        return settings.player2Name;
    }
  }

  /// Calls pure [RulesEngine.resolveShot] with [report] and applies the
  /// resulting [ShotOutcome] cleanly to match state and banners.
  ShotOutcome applyShotReport(
    ShotReport report, {
    String? player1Name,
    String? player2Name,
  }) {
    final settings = _settings;
    final p1Name = player1Name ?? settings.player1Name;
    final p2Name =
        player2Name ?? _effectivePlayer2Name(settings, state.gameMode);

    if (_isDisposed || !ref.mounted) {
      return RulesEngine.resolveShot(
        GameState(),
        report,
        player1Name: p1Name,
        player2Name: p2Name,
      );
    }

    final wasGameOver = state.isGameOver;
    final outcome = RulesEngine.resolveShot(
      state.gameState,
      report,
      player1Name: p1Name,
      player2Name: p2Name,
      isTeamMode: state.isTeamMode,
      team1PartnerName: settings.team1PartnerName,
      team2PartnerName: settings.team2Player2Name,
    );

    if (state.activeChallenge != null) {
      final challenge = state.activeChallenge!;
      final drillGameState = outcome.nextState.copyWith(
        currentPlayer: PlayerId.player1,
        breaker: PlayerId.player1,
      );
      final eval = challenge.evaluate(drillGameState);
      if (eval.isFinished && eval.isSuccess) {
        ref.read(settingsProvider.notifier).recordChallengeStars(
              challenge.id,
              eval.starsEarned,
            );
      }
      final drillBanner = OutcomeBanner(
        message: eval.isFinished
            ? (eval.isSuccess
                ? 'Drill Complete! ${'★' * eval.starsEarned}'
                : 'Drill Failed — Try Again')
            : 'Shot ${eval.shotsUsed}/${challenge.maxShots} • ${outcome.lastAction}',
        kind: eval.isSuccess ? BannerKind.queenCovered : BannerKind.foul,
        targetPlayer: PlayerId.player1,
        isHeavyHaptic: eval.isFinished && !eval.isSuccess,
      );
      _commitState(
        GameMatchState(
          gameState: drillGameState.copyWith(clearGameOver: !eval.isFinished),
          gameMode: GameMode.twoPlayer,
          activeChallenge: challenge,
          challengeResult: eval.isFinished ? eval : null,
          phase: eval.isFinished ? TurnPhase.gameOver : TurnPhase.positioning,
          turnNumber: state.turnNumber + 1,
          isPaused: state.isPaused,
          lastAction: eval.isFinished
              ? (eval.failureReason ?? 'Drill completed in ${eval.shotsUsed} shots')
              : outcome.lastAction,
          primaryBanner: drillBanner,
          secondaryBanners: const [],
          turnBannerSeq: state.turnBannerSeq + 1,
        ),
      );
      timer.reset();
      return outcome;
    }

    final p1Fouled = state.player1FouledInMatch ||
        (outcome.isFoul && report.shooter == PlayerId.player1);
    final p2Fouled = state.player2FouledInMatch ||
        (outcome.isFoul && report.shooter == PlayerId.player2);

    final nextSeries = outcome.gameOver != null
        ? state.series.advanceAfterRound(outcome.gameOver!)
        : state.series;
    final recordCareer = !wasGameOver &&
        outcome.gameOver != null &&
        (!nextSeries.isSeries || nextSeries.isSeriesOver);

    List<ProfileTrophy> unlocked = state.newlyUnlockedTrophies;
    if (recordCareer) {
      final result = outcome.gameOver!;
      final matchWinner = result.winner;
      final winnerCoveredQueen =
          matchWinner != null && result.queenOwner == matchWinner;
      final winnerCleanSweep = matchWinner == PlayerId.player1
          ? !p1Fouled
          : (matchWinner == PlayerId.player2 ? !p2Fouled : false);

      final String side1Label = state.isTeamMode ? 'Team 1 ($p1Name)' : p1Name;
      final String side2Label = state.isTeamMode ? 'Team 2 ($p2Name)' : p2Name;
      final String winnerLabel = result.isDraw
          ? 'Draw'
          : (matchWinner == PlayerId.player1 ? side1Label : side2Label);
      final String? queenOwnerLabel = result.queenOwner == null
          ? null
          : (result.queenOwner == PlayerId.player1 ? side1Label : side2Label);

      final historyEntry = MatchHistoryEntry(
        timestampMs: DateTime.now().millisecondsSinceEpoch,
        gameMode: state.gameMode,
        player1Name: side1Label,
        player2Name: side2Label,
        player1Score: result.player1Score,
        player2Score: result.player2Score,
        winnerLabel: winnerLabel,
        isDraw: result.isDraw,
        player1Won: matchWinner == PlayerId.player1,
        queenOwnerLabel: queenOwnerLabel,
        player1Clean: !p1Fouled,
      );

      unlocked = ref.read(settingsProvider.notifier).recordMatchResult(
            isDraw: result.isDraw,
            isPlayer1Winner: matchWinner == PlayerId.player1,
            isPlayer2Winner: matchWinner == PlayerId.player2,
            gameMode: state.gameMode,
            winnerCoveredQueen: winnerCoveredQueen,
            winnerCleanSweep: winnerCleanSweep,
            player1Score: result.player1Score,
            opponentName: p2Name,
            historyEntry: historyEntry,
          );
      ref.read(settingsProvider.notifier).clearSavedMatchSnapshot();
    }

    final primary = outcome.banners.isNotEmpty ? outcome.banners.first : null;
    final secondary = outcome.banners.length > 1
        ? outcome.banners.sublist(1)
        : const <OutcomeBanner>[];
    final nextSeq = primary != null ? state.turnBannerSeq + 1 : state.turnBannerSeq;

    final nextPhase =
        outcome.gameOver != null ? TurnPhase.gameOver : TurnPhase.positioning;

    final nextMatchState = GameMatchState(
      gameState: outcome.nextState,
      gameMode: state.gameMode,
      computerDifficulty: state.computerDifficulty,
      series: nextSeries,
      phase: nextPhase,
      turnNumber: state.turnNumber + 1,
      isPaused: state.isPaused,
      lastAction: outcome.lastAction,
      primaryBanner: primary,
      secondaryBanners: secondary,
      newlyUnlockedTrophies: unlocked,
      turnBannerSeq: nextSeq,
      player1FouledInMatch: p1Fouled,
      player2FouledInMatch: p2Fouled,
    );

    _commitState(nextMatchState);

    if (outcome.gameOver != null || !settings.timerEnabled || state.isPaused) {
      timer.reset();
    } else {
      timer.resetAndStart();
    }

    return outcome;
  }

  /// Handles 30-second countdown expiration via [RulesEngine.resolveTimeout].
  ShotOutcome handleTurnTimeout({
    String? player1Name,
    String? player2Name,
  }) {
    final settings = _settings;
    final p1Name = player1Name ?? settings.player1Name;
    final p2Name =
        player2Name ?? _effectivePlayer2Name(settings, state.gameMode);

    if (_isDisposed || !ref.mounted) {
      return RulesEngine.resolveTimeout(
        GameState(),
        player1Name: p1Name,
        player2Name: p2Name,
      );
    }

    final outcome = RulesEngine.resolveTimeout(
      state.gameState,
      player1Name: p1Name,
      player2Name: p2Name,
      isTeamMode: state.isTeamMode,
      team1PartnerName: settings.team1PartnerName,
      team2PartnerName: settings.team2Player2Name,
    );

    final primary = outcome.banners.isNotEmpty ? outcome.banners.first : null;
    final secondary = outcome.banners.length > 1
        ? outcome.banners.sublist(1)
        : const <OutcomeBanner>[];

    final p1Fouled = state.player1FouledInMatch ||
        (outcome.isFoul && state.currentPlayer == PlayerId.player1);
    final p2Fouled = state.player2FouledInMatch ||
        (outcome.isFoul && state.currentPlayer == PlayerId.player2);

    final nextSeries = outcome.gameOver != null
        ? state.series.advanceAfterRound(outcome.gameOver!)
        : state.series;
    if (outcome.gameOver != null && !_inactive) {
      ref.read(settingsProvider.notifier).clearSavedMatchSnapshot();
    }

    final nextMatchState = GameMatchState(
      gameState: outcome.nextState,
      gameMode: state.gameMode,
      computerDifficulty: state.computerDifficulty,
      series: nextSeries,
      phase: outcome.gameOver != null ? TurnPhase.gameOver : TurnPhase.positioning,
      turnNumber: state.turnNumber + 1,
      isPaused: state.isPaused,
      lastAction: outcome.lastAction,
      primaryBanner: primary,
      secondaryBanners: secondary,
      turnBannerSeq:
          primary != null ? state.turnBannerSeq + 1 : state.turnBannerSeq,
      player1FouledInMatch: p1Fouled,
      player2FouledInMatch: p2Fouled,
    );

    _commitState(nextMatchState);

    if (outcome.gameOver != null || !settings.timerEnabled || state.isPaused) {
      timer.reset();
    } else {
      timer.resetAndStart();
    }

    return outcome;
  }

  /// Switches the active match mode on demand (primarily used by tests).
  void setGameMode(GameMode mode) {
    if (_inactive || state.gameMode == mode) return;
    _commitState(state.copyWith(gameMode: mode));
  }

  /// Starts a Rematch, replays the current round, or begins a clean Match 1.
  ///
  /// [restartCurrentRound] keeps the series score, ruleset, colors, and breaker
  /// and only clears the board. A full restart (both flags false) uses the
  /// saved setup preferences and a new series.
  void resetMatch({
    bool swapColorsAndBreaker = false,
    bool restartCurrentRound = false,
    GameMode? gameMode,
    CarromRuleset? ruleset,
    MatchFormat? matchFormat,
    ComputerDifficulty? computerDifficulty,
    bool advanceSeriesRound = false,
  }) {
    if (_inactive) return;
    _pendingResumeCoins = null;
    final settings = _settings;
    final activeMode = gameMode ?? state.gameMode;
    final activeDifficulty =
        computerDifficulty ?? settings.preferredComputerDifficulty;
    final freshGame = restartCurrentRound
        ? GameState(
            currentPlayer: state.gameState.breaker,
            breaker: state.gameState.breaker,
            player1Color: state.gameState.player1Color,
            player2Color: state.gameState.player2Color,
            ruleset: state.gameState.ruleset,
            matchNumber: state.gameState.matchNumber,
          )
        : swapColorsAndBreaker
            ? state.gameState.forRematch()
            : GameState(ruleset: ruleset ?? settings.preferredRuleset);
    final nextSeries = restartCurrentRound
        ? state.series
        : swapColorsAndBreaker
            ? (advanceSeriesRound
                ? state.series.startNextRound()
                : state.series)
            : MatchSeriesState(
                format: matchFormat ?? settings.preferredMatchFormat,
              );
    final breakerName = freshGame.breaker == PlayerId.player1
        ? settings.player1Name
        : _effectivePlayer2Name(settings, activeMode);
    final breakerLabel = activeMode == GameMode.team
        ? '${freshGame.breaker == PlayerId.player1 ? 'Team 1' : 'Team 2'} • $breakerName'
        : breakerName;
    final breakerColor = freshGame.colorOf(freshGame.breaker).displayLabel;

    final startBanner = OutcomeBanner(
      message: '$breakerLabel breaks ($breakerColor)',
      kind: BannerKind.turnSwitched,
      targetPlayer: freshGame.breaker,
    );

    _commitState(
      GameMatchState(
        gameState: freshGame,
        gameMode: activeMode,
        computerDifficulty: activeDifficulty,
        series: nextSeries,
        phase: TurnPhase.positioning,
        turnNumber: 1,
        isPaused: false,
        lastAction: '$breakerLabel ($breakerColor) breaks first',
        primaryBanner: startBanner,
        secondaryBanners: const [],
        turnBannerSeq: state.turnBannerSeq + 1,
      ),
    );
    clearSavedMatch();

    if (settings.timerEnabled) {
      timer.resetAndStart();
    } else {
      timer.reset();
    }
  }

  /// Restores an in-progress match snapshot saved after a settled shot.
  void resumeSavedMatch(SavedMatchSnapshot snapshot) {
    if (_inactive) return;
    _pendingResumeCoins = List<SavedCoinState>.from(snapshot.coins);
    final active = snapshot.gameState.currentPlayer;
    final bannerName = active == PlayerId.player1
        ? snapshot.player1Name
        : (snapshot.gameMode == GameMode.vsComputer
            ? GameConstants.computerPlayerName
            : snapshot.player2Name);

    _commitState(
      GameMatchState(
        gameState: snapshot.gameState,
        gameMode: snapshot.gameMode,
        computerDifficulty: snapshot.computerDifficulty,
        series: snapshot.series,
        phase: TurnPhase.positioning,
        turnNumber: math.max(
          1,
          snapshot.gameState.player1Shots + snapshot.gameState.player2Shots + 1,
        ),
        isPaused: false,
        lastAction: snapshot.lastAction,
        primaryBanner: OutcomeBanner(
          message: 'Resumed • $bannerName\'s turn',
          kind: BannerKind.turnSwitched,
          targetPlayer: active,
        ),
        secondaryBanners: const [],
        turnBannerSeq: state.turnBannerSeq + 1,
      ),
    );

    if (_settings.timerEnabled) {
      timer.resetAndStart();
    } else {
      timer.reset();
    }
  }

  /// Returns and clears any queued board coin coordinates for a resumed match.
  List<SavedCoinState>? consumePendingResumeCoins() {
    final pending = _pendingResumeCoins;
    _pendingResumeCoins = null;
    return pending;
  }

  /// Begins a curated solo practice or trick-shot drill.
  void startChallenge(CarromChallenge challenge) {
    if (_inactive) return;
    _pendingResumeCoins = null;
    final initialState = challenge.buildInitialGameState();
    _commitState(
      GameMatchState(
        gameState: initialState,
        gameMode: GameMode.twoPlayer,
        activeChallenge: challenge,
        phase: TurnPhase.positioning,
        turnNumber: 1,
        isPaused: false,
        lastAction: challenge.targetSummary,
        primaryBanner: OutcomeBanner(
          message: 'Drill #${challenge.number}: ${challenge.title}',
          kind: BannerKind.turnSwitched,
          targetPlayer: PlayerId.player1,
        ),
        secondaryBanners: const [],
        turnBannerSeq: state.turnBannerSeq + 1,
      ),
    );
    timer.reset();
  }

  /// Persists the current settled board & match snapshot for Resume Match.
  void saveSettledMatch(List<SavedCoinState> coins) {
    if (_inactive ||
        state.isGameOver ||
        state.isPracticeDrill ||
        coins.isEmpty) {
      return;
    }
    final s = _settings;
    final snapshot = SavedMatchSnapshot(
      gameMode: state.gameMode,
      computerDifficulty: state.computerDifficulty,
      gameState: state.gameState,
      series: state.series,
      player1Name: s.player1Name,
      player2Name: s.player2Name,
      team1PartnerName: s.team1PartnerName,
      team2Player1Name: s.team2Player1Name,
      team2Player2Name: s.team2Player2Name,
      player2AvatarColorIndex: s.player2AvatarColorIndex,
      coins: coins,
      lastAction: state.lastAction,
    );
    ref.read(settingsProvider.notifier).saveMatchSnapshot(snapshot);
  }

  void clearSavedMatch() {
    if (_inactive) return;
    ref.read(settingsProvider.notifier).clearSavedMatchSnapshot();
  }

  void markBaselineHintSeen() {
    if (_inactive) return;
    ref.read(settingsProvider.notifier).markBaselineHintSeen();
  }
}

final activeChallengeProvider = Provider<CarromChallenge?>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.activeChallenge)),
);

final challengeResultProvider = Provider<ChallengeEvaluation?>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.challengeResult)),
);

final turnManagerProvider =
    NotifierProvider<TurnManager, GameMatchState>(TurnManager.new);

final gameStateProvider = Provider<GameState>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.gameState)),
);

final gameModeProvider = Provider<GameMode>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.gameMode)),
);

final matchSeriesProvider = Provider<MatchSeriesState>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.series)),
);

final rulesetProvider = Provider<CarromRuleset>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.gameState.ruleset)),
);

final computerDifficultyProvider = Provider<ComputerDifficulty>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.computerDifficulty)),
);

final currentPlayerProvider = Provider<PlayerId>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.currentPlayer)),
);

final turnPhaseProvider = Provider<TurnPhase>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.phase)),
);

final isGameOverProvider = Provider<bool>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.isGameOver)),
);

final isPausedProvider = Provider<bool>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.isPaused)),
);

final player1ScoreProvider = Provider<int>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.player1Score)),
);

final player2ScoreProvider = Provider<int>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.player2Score)),
);

final player1ColorProvider = Provider<CoinType>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.player1Color)),
);

final player2ColorProvider = Provider<CoinType>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.player2Color)),
);

final player1ClearedProvider = Provider<int>(
  (ref) => ref.watch(
    turnManagerProvider.select((s) => s.gameState.clearedOwnCount(PlayerId.player1)),
  ),
);

final player2ClearedProvider = Provider<int>(
  (ref) => ref.watch(
    turnManagerProvider.select((s) => s.gameState.clearedOwnCount(PlayerId.player2)),
  ),
);

final queenStatusProvider = Provider<QueenStatus>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.queenStatus)),
);

final queenHolderProvider = Provider<PlayerId?>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.queenOwner)),
);

final lastActionProvider = Provider<String>(
  (ref) => ref.watch(turnManagerProvider.select((s) => s.lastAction)),
);

final turnTimerProvider = Provider<TurnTimer>(
  (ref) => ref.watch(turnManagerProvider.notifier).timer,
);
