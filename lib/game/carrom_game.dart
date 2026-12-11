import 'dart:math' as math;
import 'dart:ui' show AppLifecycleState;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/particles.dart';
import 'package:flame_audio/flame_audio.dart';
import 'package:flame_forge2d/flame_forge2d.dart' hide World;
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:carrom_game/core/challenges.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/game/components/aim_indicator.dart';
import 'package:carrom_game/game/components/board.dart';
import 'package:carrom_game/game/components/coin.dart';
import 'package:carrom_game/game/components/pocket.dart';
import 'package:carrom_game/game/components/pocket_drop.dart';
import 'package:carrom_game/game/components/striker.dart';
import 'package:carrom_game/game/logic/aim_optics.dart';
import 'package:carrom_game/game/logic/computer_player.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';
import 'package:carrom_game/game/logic/turn_manager.dart';

/// Fixed-timestep Forge2D physics world with zero gravity for top-down Carrom.
class CarromWorld extends Forge2DWorld {
  CarromWorld({this.onPhysicsStepContacts})
      : super(
          gravity: Vector2.zero(),
          definition: WorldDef(
            gravity: Vector2.zero(),
            restitutionThreshold: 0.35,
            hitEventThreshold: GameConstants.minAudioHitSpeed,
          ),
        );

  void Function(ContactEvents events)? onPhysicsStepContacts;
  bool isPaused = false;
  double _accumulator = 0.0;

  @override
  void update(double dt) {
    if (isPaused) return;
    // Clamp frame delta to avoid spiral-of-death after app lifecycle pauses.
    final clampedDt = dt.clamp(0.0, 0.05);
    _accumulator += clampedDt;

    while (_accumulator >= GameConstants.fixedTimeStep) {
      physicsWorld.step(
        GameConstants.fixedTimeStep,
        subStepCount: GameConstants.physicsSubSteps,
      );
      final contactEvents = physicsWorld.contactEvents;
      final sensorEvents = physicsWorld.sensorEvents;
      contactEventsDispatcher.dispatch(contactEvents, sensorEvents);
      onPhysicsStepContacts?.call(contactEvents);
      _accumulator -= GameConstants.fixedTimeStep;
    }
  }
}

enum _DragMode { none, pendingStrikerDecision, sliding, aiming }

/// Main Flame + Forge2D Carrom game engine.
///
/// Renders a fixed logical `10x10` meter world scaled cleanly to the square
/// board widget on resize/orientation events without resetting match state.
class CarromGame extends Forge2DGame<CarromWorld> {
  CarromGame({required this.turnManager})
      : super(
          world: CarromWorld(),
        ) {
    world.onPhysicsStepContacts = _handlePhysicsContacts;
  }

  final TurnManager turnManager;

  late final Board _board;
  late final Striker _striker;
  late final AimIndicator _aimIndicator;
  final List<Coin> _activeCoins = <Coin>[];
  final math.Random _rng = math.Random();

  _DragMode _dragMode = _DragMode.none;
  final Vector2 _dragStartWorld = Vector2.zero();
  double _strikerStartX = 0.0;
  double _currentAimPower = 0.0;
  bool _isCancelingAim = false;
  final Vector2 _currentAimDirection = Vector2(0, -1);

  double _shotElapsed = 0.0;
  double _audioElapsedSeconds = 0.0;
  double _lastCollisionSfxSeconds = -1.0;
  double _lastCollisionHapticSeconds = -1.0;
  bool _audioLoaded = false;
  final Map<String, AudioPool> _sfxPools = <String, AudioPool>{};
  bool _isSettlingTurn = false;
  bool _isWorldReady = false;

  ComputerShotPlan? _computerPlan;
  double _computerThinkElapsed = 0.0;
  double _computerStartStrikerX = 0.0;
  double? _computerAimRayLength;

  PlayerId _shotShooter = PlayerId.player1;
  final List<CoinType> _shotPocketedCoins = <CoinType>[];
  final List<({CoinType type, Vector2 position})> _shotPocketSpots = [];
  bool _shotQueenPocketed = false;
  bool _shotStrikerPocketed = false;
  bool _shotStrikerOffBoard = false;
  Vector2? _lastPocketPosition;
  final List<BoardCoinSnapshot> _coinSnapshotCache = <BoardCoinSnapshot>[];

  TurnManager get _turnNotifier => turnManager;
  GameMatchState get _matchState => turnManager.currentState;
  GameSettings get _settings => turnManager.settings;
  bool get _isComputerTurn => _matchState.isComputerTurn;

  void _clearComputerPlan() {
    _computerPlan = null;
    _computerThinkElapsed = 0.0;
    _computerAimRayLength = null;
  }

  @override
  Color backgroundColor() => AppTheme.backgroundDark;

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    camera.viewfinder.visibleGameSize = Vector2.all(
      GameConstants.worldBoardSize,
    );
    camera.viewfinder.position = Vector2.zero();
    camera.viewfinder.anchor = Anchor.center;

    _board = Board(initialTheme: _settings.equippedBoardTheme);
    await world.add(_board);

    // Add 4 corner pockets as sensor bodies.
    const p = GameConstants.pocketCenterOffsetWorld;
    for (final offset in [
      Vector2(-p, -p),
      Vector2(p, -p),
      Vector2(-p, p),
      Vector2(p, p),
    ]) {
      await world.add(Pocket(position: offset));
    }

    // Input capture layer across the entire board.
    await world.add(_BoardInputLayer());

    // Aim overlay rendered above coins & striker.
    _aimIndicator = AimIndicator();
    await world.add(_aimIndicator);

    // Striker starts at Player 1's bottom baseline center.
    _striker = Striker(
      initialPosition: Vector2(0.0, GameConstants.baselineYOffsetWorld),
      initialSkin: _settings.equippedStrikerSkin,
    );
    await world.add(_striker);

    final resumeCoins = _turnNotifier.consumePendingResumeCoins();
    final activeChallenge = _matchState.activeChallenge;
    if (activeChallenge != null) {
      await _spawnCoinPlacements(activeChallenge.coins);
    } else if (resumeCoins != null && resumeCoins.isNotEmpty) {
      await _spawnCoinPlacements([
        for (final c in resumeCoins) CoinPlacement(type: c.type, x: c.x, y: c.y),
      ]);
    } else {
      await _spawnStandardRack();
    }
    final starter = _matchState.currentPlayer;
    _board.setActivePlayer(starter);
    _placeStrikerForTurn(starter);
    _isWorldReady = true;
    _turnNotifier.startTurnTimer();

    // Preload sound effects asynchronously without blocking initial render.
    _preloadAudio();
  }

  Future<void> _preloadAudio() async {
    const sfxFiles = [
      GameConstants.sfxStrikerHit,
      GameConstants.sfxCoinHit,
      GameConstants.sfxWallHit,
      GameConstants.sfxPocketDrop,
      GameConstants.sfxWin,
      GameConstants.sfxFoul,
      GameConstants.sfxQueenCover,
    ];
    try {
      await FlameAudio.audioCache.loadAll(sfxFiles);
      for (final file in const [
        GameConstants.sfxStrikerHit,
        GameConstants.sfxCoinHit,
        GameConstants.sfxWallHit,
        GameConstants.sfxPocketDrop,
      ]) {
        try {
          _sfxPools[file] = await FlameAudio.createPool(
            file,
            minPlayers: 1,
            maxPlayers: 3,
          );
        } catch (_) {
          // Pool creation can fail in headless test bindings; fall back cleanly.
        }
      }
      _audioLoaded = true;
    } catch (_) {
      // Safe fallback in headless tests or devices without audio backend.
      _audioLoaded = false;
    }
  }

  @override
  void onRemove() {
    for (final pool in _sfxPools.values) {
      pool.dispose();
    }
    _sfxPools.clear();
    super.onRemove();
  }

  void _playSfx(String file, {double volume = 0.8}) {
    if (!_audioLoaded || !_settings.soundEnabled) return;
    final clampedVol = volume.clamp(0.05, 1.0);
    try {
      final pool = _sfxPools[file];
      if (pool != null) {
        pool.start(volume: clampedVol);
      } else {
        FlameAudio.play(file, volume: clampedVol);
      }
    } catch (_) {
      // Ignore audio errors on unsupported environments.
    }
  }

  void _hapticLight() {
    if (_settings.vibrationEnabled) {
      HapticFeedback.lightImpact();
    }
  }

  void _hapticMedium() {
    if (_settings.vibrationEnabled) {
      HapticFeedback.mediumImpact();
    }
  }

  void _hapticHeavy() {
    if (_settings.vibrationEnabled) {
      HapticFeedback.heavyImpact();
    }
  }

  void _hapticSelection() {
    if (_settings.vibrationEnabled) {
      HapticFeedback.selectionClick();
    }
  }

  Future<void> _spawnStandardRack() =>
      _spawnCoinPlacements(CarromRules.generateStandardRack());

  Future<void> _spawnCoinPlacements(List<CoinPlacement> placements) async {
    for (final item in placements) {
      final coin = Coin(
        coinType: item.type,
        initialPosition: Vector2(item.x, item.y),
      );
      _activeCoins.add(coin);
      await world.add(coin);
    }
  }

  Future<void> _resetBoardObjectsAndSpawn(
    List<CoinPlacement> placements,
    PlayerId starter,
  ) async {
    _dragMode = _DragMode.none;
    _shotElapsed = 0.0;
    _isSettlingTurn = false;
    _clearComputerPlan();
    _shotPocketedCoins.clear();
    _shotPocketSpots.clear();
    _shotQueenPocketed = false;
    _shotStrikerPocketed = false;
    _shotStrikerOffBoard = false;
    world.isPaused = false;

    if (!_isWorldReady) return;

    _aimIndicator.hide();
    _aimIndicator.setDrillHint(visible: false);
    _turnNotifier.setDrillHintVisible(false);
    for (final coin in _activeCoins) {
      coin.removeFromParent();
    }
    _activeCoins.clear();

    _board.setActivePlayer(starter);
    await _spawnCoinPlacements(placements);
    _placeStrikerForTurn(starter);
  }

  /// Launches or restarts a curated solo practice/trick-shot drill.
  Future<void> startChallenge(CarromChallenge challenge) async {
    _turnNotifier.startChallenge(challenge);
    await _resetBoardObjectsAndSpawn(challenge.coins, PlayerId.player1);
  }

  /// Resets the board and scores for a brand new match or color-swapped rematch.
  Future<void> resetMatch({
    bool swapColorsAndBreaker = false,
    bool restartCurrentRound = false,
    GameMode? gameMode,
    CarromRuleset? ruleset,
    MatchFormat? matchFormat,
    ComputerDifficulty? computerDifficulty,
    bool advanceSeriesRound = false,
  }) async {
    _turnNotifier.resetMatch(
      swapColorsAndBreaker: swapColorsAndBreaker,
      restartCurrentRound: restartCurrentRound,
      gameMode: gameMode,
      ruleset: ruleset,
      matchFormat: matchFormat,
      computerDifficulty: computerDifficulty,
      advanceSeriesRound: advanceSeriesRound,
    );
    await _resetBoardObjectsAndSpawn(
      CarromRules.generateStandardRack(),
      _matchState.currentPlayer,
    );
  }

  /// Pauses or resumes both Forge2D physics steps and the active turn timer.
  void setPaused(bool paused) {
    world.isPaused = paused;
    if (paused) {
      _cancelActiveDrag();
    }
    _turnNotifier.setPaused(paused);
  }

  @override
  void lifecycleStateChange(AppLifecycleState state) {
    super.lifecycleStateChange(state);
    onAppLifecycleChanged(state);
  }

  /// Pauses/resumes the Flame turn timer and cancels unsafe drags on backgrounding.
  void onAppLifecycleChanged(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _cancelActiveDrag();
        _turnNotifier.pauseTurnTimer();
      case AppLifecycleState.resumed:
        if (_isWorldReady) {
          _turnNotifier.resumeTurnTimer();
        }
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!_isWorldReady) return;

    _board.applyTheme(_settings.equippedBoardTheme);
    _board.setPlayer2AccentColor(
      ProfileColorPresets.colorAt(_settings.player2AvatarColorIndex),
    );
    _striker.applySkin(_settings.equippedStrikerSkin);

    final state = _matchState;
    _board.setShowBaselineHint(
      !_settings.hasSeenBaselineHint &&
          !state.isPracticeDrill &&
          state.phase == TurnPhase.positioning &&
          !state.isComputerTurn &&
          !state.isPaused &&
          !state.isGameOver,
    );
    if (state.isPaused) return;

    _audioElapsedSeconds += dt;

    if (state.phase == TurnPhase.moving && !_isSettlingTurn) {
      _shotElapsed += dt;
      if (_shotElapsed >= GameConstants.minShotActiveSeconds &&
          (_areAllPiecesAtRest() ||
              _shotElapsed >= GameConstants.maxShotActiveSeconds)) {
        _settleAndFinishTurn();
      }
      return;
    }

    final timerEnabled = _settings.timerEnabled;
    if (timerEnabled &&
        !state.isPracticeDrill &&
        state.isInputEnabled &&
        !state.isGameOver &&
        !_isSettlingTurn) {
      final tick = _turnNotifier.timer.tick(dt);
      if (tick.secondChanged &&
          tick.currentSecond > 0 &&
          tick.currentSecond <= GameConstants.criticalTimeThreshold) {
        _hapticLight();
      }
      if (tick.timedOut) {
        _handleTurnTimeout();
        return;
      }
    }

    if (_isComputerTurn &&
        state.isInputEnabled &&
        !state.isGameOver &&
        !_isSettlingTurn) {
      _stepComputerTurn(dt);
    }
  }

  void _stepComputerTurn(double dt) {
    if (_striker.isPocketed) return;

    if (_computerPlan == null) {
      final snapshots = <BoardCoinSnapshot>[
        for (final coin in _activeCoins)
          if (!coin.isPocketed && coin.body.isValid)
            BoardCoinSnapshot(
              type: coin.coinType,
              x: coin.body.position.x,
              y: coin.body.position.y,
            ),
      ];
      _computerStartStrikerX = _striker.body.position.x;
      _computerPlan = ComputerShotSolver.chooseBestShot(
        state: _matchState.gameState,
        coins: snapshots,
        computerPlayer: PlayerId.player2,
        difficulty: _matchState.computerDifficulty,
      );
      _computerThinkElapsed = 0.0;
    }

    final plan = _computerPlan!;
    _computerThinkElapsed += dt;

    const slideDur = GameConstants.computerSlideDurationSeconds;
    const aimDur = GameConstants.computerAimDurationSeconds;
    const totalPrep = slideDur + aimDur;
    final baselineY = _baselineYFor(PlayerId.player2);

    if (_computerThinkElapsed < slideDur) {
      final t = (_computerThinkElapsed / slideDur).clamp(0.0, 1.0);
      final eased = t * t * (3.0 - 2.0 * t);
      final nextX =
          _computerStartStrikerX +
          (plan.strikerX - _computerStartStrikerX) * eased;
      _slideStrikerToX(nextX, baselineY);
      return;
    }

    _slideStrikerToX(plan.strikerX, baselineY);
    final aimT = ((_computerThinkElapsed - slideDur) / aimDur).clamp(0.0, 1.0);
    final easedAim = aimT * aimT * (3.0 - 2.0 * aimT);
    final shownPower = plan.power * easedAim;

    final dir = Vector2(plan.aimDirectionX, plan.aimDirectionY);
    final strikerPos = _striker.body.position;
    const minPull = GameConstants.cancelAimRadiusWorld;
    const maxPull = GameConstants.maxPullDistanceWorld;
    final pullDist =
        minPull +
        math.pow(
              shownPower.clamp(0.0, 1.0),
              1.0 / GameConstants.powerCurveExponent,
            ) *
            (maxPull - minPull);
    final pullPos = strikerPos - dir * pullDist;
    final preview = _computeAimPreview(strikerPos, dir);
    _computerAimRayLength ??= preview.travelDistance;

    _aimIndicator.updateAim(
      strikerPos: strikerPos,
      pullPos: pullPos,
      aimDir: dir,
      normalizedPower: shownPower,
      isCanceling: false,
      maxAimLineLength: preview.travelDistance,
      showAimLine: _settings.showAimGuide,
      hasDeflection: preview.hasDeflection,
      isBankBounce: preview.isBankBounce,
      deflectStart: Vector2(preview.deflectStartX, preview.deflectStartY),
      deflectDir: Vector2(preview.deflectDirX, preview.deflectDirY),
    );
    _turnNotifier.updateAim(power: shownPower, isCanceling: false);

    if (_computerThinkElapsed >= totalPrep) {
      _aimIndicator.hide();
      _currentAimDirection.setFrom(dir);
      _currentAimPower = plan.power;
      _clearComputerPlan();
      _fireStriker();
    }
  }

  void _cancelActiveDrag() {
    if (_isComputerTurn) {
      _aimIndicator.hide();
    }
    if (_dragMode == _DragMode.aiming) {
      _aimIndicator.hide();
      _turnNotifier.cancelAim();
    }
    _dragMode = _DragMode.none;
    _isCancelingAim = false;
    _currentAimPower = 0.0;
  }

  Future<void> _handleTurnTimeout() async {
    if (_isSettlingTurn) return;
    _isSettlingTurn = true;
    try {
      _clearComputerPlan();
      _cancelActiveDrag();
      final outcome = _turnNotifier.handleTurnTimeout();
      if (outcome.queenReturns) {
        await _respawnCoinNearCenter(CoinType.queen);
      }
      for (final returnedType in outcome.coinsToReturn) {
        await _respawnCoinNearCenter(returnedType);
      }
      if (outcome.isFoul) {
        _playSfx(GameConstants.sfxFoul, volume: 0.78);
        _hapticHeavy();
      } else {
        _hapticMedium();
      }
      _board.setActivePlayer(outcome.nextPlayer);
      _placeStrikerForTurn(outcome.nextPlayer);
      _saveCurrentBoardSnapshot();
    } finally {
      _isSettlingTurn = false;
    }
  }

  void _saveCurrentBoardSnapshot() {
    _turnNotifier.saveSettledMatch([
      for (final coin in _activeCoins)
        if (!coin.isPocketed && coin.body.isValid)
          SavedCoinState(
            type: coin.coinType,
            x: coin.body.position.x,
            y: coin.body.position.y,
          ),
    ]);
  }

  bool _areAllPiecesAtRest() {
    const linThresholdSq =
        GameConstants.restLinearSpeedThreshold *
        GameConstants.restLinearSpeedThreshold;
    const angThreshold = GameConstants.restAngularSpeedThreshold;

    if (!_striker.isPocketed && _striker.body.isValid && _striker.body.isEnabled) {
      if (_striker.body.linearVelocity.length2 > linThresholdSq ||
          _striker.body.angularVelocity.abs() > angThreshold) {
        return false;
      }
    }

    for (final coin in _activeCoins) {
      if (coin.isPocketed || !coin.body.isValid || !coin.body.isEnabled) {
        continue;
      }
      if (coin.body.linearVelocity.length2 > linThresholdSq ||
          coin.body.angularVelocity.abs() > angThreshold) {
        return false;
      }
    }

    return true;
  }

  void _stopAllMotion() {
    if (_striker.body.isValid) {
      _striker.body.linearVelocity = Vector2.zero();
      _striker.body.angularVelocity = 0.0;
    }
    for (final coin in _activeCoins) {
      if (!coin.isPocketed && coin.body.isValid) {
        coin.body.linearVelocity = Vector2.zero();
        coin.body.angularVelocity = 0.0;
      }
    }
  }

  bool _isPositionOutOfBoard(Vector2 pos) {
    if (!pos.x.isFinite || !pos.y.isFinite) return true;
    const limit = GameConstants.playableHalfWorld +
        GameConstants.boardOutOfBoundsMarginWorld;
    return pos.x.abs() > limit || pos.y.abs() > limit;
  }

  Future<void> _settleAndFinishTurn() async {
    if (_isSettlingTurn) return;
    _isSettlingTurn = true;
    try {
      _clearComputerPlan();
      _stopAllMotion();
      _shotElapsed = 0.0;

      // Detect striker or any coin that jumped past the inner board perimeter.
      if (!_striker.isPocketed &&
          _striker.body.isValid &&
          _isPositionOutOfBoard(_striker.body.position)) {
        _shotStrikerOffBoard = true;
        _striker.hideInPocket();
      }

      final coinsOffBoard = <CoinType>[];
      for (final coin in List<Coin>.of(_activeCoins)) {
        if (!coin.isPocketed &&
            coin.body.isValid &&
            _isPositionOutOfBoard(coin.body.position)) {
          coin.isPocketed = true;
          _activeCoins.remove(coin);
          coin.removeFromParent();
          coinsOffBoard.add(coin.coinType);
        }
      }

      final report = ShotReport(
        shooter: _shotShooter,
        pocketedCoins: _shotPocketedCoins,
        queenPocketed: _shotQueenPocketed,
        strikerPocketed: _shotStrikerPocketed,
        strikerOffBoard: _shotStrikerOffBoard,
        coinsOffBoard: coinsOffBoard,
        timestamp: DateTime.now(),
      );

      final outcome = _turnNotifier.applyShotReport(report);
      _showConfirmedPocketScores(report, outcome);

      // Apply Rule A7: respawn returned Queen and any returned coins cleanly.
      if (outcome.queenReturns) {
        await _respawnCoinNearCenter(CoinType.queen);
      }
      for (final returnedType in outcome.coinsToReturn) {
        await _respawnCoinNearCenter(returnedType);
      }

      if (_matchState.isGameOver) {
        _striker.hideInPocket();
        if (!_matchState.isPracticeDrill) {
          _turnNotifier.clearSavedMatch();
        }
        final drillWon =
            _matchState.challengeResult?.isSuccess ?? outcome.gameOver != null;
        if (drillWon) {
          _playSfx(GameConstants.sfxWin, volume: 0.9);
        }
        _hapticHeavy();
        return;
      }

      final queenCoveredNow =
          outcome.nextQueenStatus == QueenStatus.covered &&
          outcome.previousQueenStatus != QueenStatus.covered;
      if (queenCoveredNow) {
        _spawnParticleBurst(
          _lastPocketPosition ?? Vector2.zero(),
          AppTheme.queenGold,
          count: 22,
          baseRadius: 0.072,
          lifespan: 0.52,
          maxSpeed: 3.6,
        );
      }
      if (outcome.isFoul) {
        _playSfx(GameConstants.sfxFoul, volume: 0.78);
        _hapticHeavy();
      } else if (queenCoveredNow) {
        _playSfx(GameConstants.sfxQueenCover, volume: 0.85);
        _hapticLight();
      } else if (outcome.events.isNotEmpty) {
        _hapticLight();
      }

      final nextTurnPlayer =
          _matchState.isPracticeDrill ? PlayerId.player1 : outcome.nextPlayer;
      _board.setActivePlayer(nextTurnPlayer);
      _placeStrikerForTurn(nextTurnPlayer);
      if (!_matchState.isPracticeDrill) {
        _saveCurrentBoardSnapshot();
      }
    } finally {
      _isSettlingTurn = false;
    }
  }

  Future<void> _respawnCoinNearCenter(CoinType type) async {
    final spot = _findFreeCenterSpot();
    final coin = Coin(coinType: type, initialPosition: spot);
    _activeCoins.add(coin);
    await world.add(coin);
  }

  /// Finds the nearest non-overlapping spot spiralling outward from (0, 0).
  Vector2 _findFreeCenterSpot() {
    const minSep = GameConstants.coinRadiusWorld * 2.0 +
        GameConstants.returnClearanceMarginWorld;
    const minSepSq = minSep * minSep;
    const pocketMinDist =
        GameConstants.pocketRadiusWorld + GameConstants.coinRadiusWorld;
    const pocketMinDistSq = pocketMinDist * pocketMinDist;
    const p = GameConstants.pocketCenterOffsetWorld;

    bool isClear(double x, double y) {
      if (x.abs() > GameConstants.playableHalfWorld - GameConstants.coinRadiusWorld ||
          y.abs() > GameConstants.playableHalfWorld - GameConstants.coinRadiusWorld) {
        return false;
      }
      for (final pocketCenter in const [
        (-p, -p),
        (p, -p),
        (-p, p),
        (p, p),
      ]) {
        final pdx = x - pocketCenter.$1;
        final pdy = y - pocketCenter.$2;
        if (pdx * pdx + pdy * pdy < pocketMinDistSq) {
          return false;
        }
      }
      for (final coin in _activeCoins) {
        if (coin.isPocketed || !coin.body.isValid) continue;
        final pos = coin.body.position;
        final dx = pos.x - x;
        final dy = pos.y - y;
        if (dx * dx + dy * dy < minSepSq) return false;
      }
      return true;
    }

    if (isClear(0.0, 0.0)) return Vector2.zero();

    var theta = 0.0;
    var radius = GameConstants.coinRadiusWorld * 0.6;
    while (radius <= GameConstants.returnSpiralMaxRadiusWorld) {
      final x = radius * math.cos(theta);
      final y = radius * math.sin(theta);
      if (isClear(x, y)) {
        return Vector2(x, y);
      }
      theta += GameConstants.returnSpiralAngleStepRad;
      radius += GameConstants.returnSpiralRadialStepWorld *
          (GameConstants.returnSpiralAngleStepRad / (2 * math.pi));
    }

    return Vector2.zero();
  }

  double _baselineYFor(PlayerId player) => player == PlayerId.player1
      ? GameConstants.baselineYOffsetWorld
      : -GameConstants.baselineYOffsetWorld;

  void _placeStrikerForTurn(PlayerId player) {
    final y = _baselineYFor(player);
    final x = _findBestInitialBaselineX(y);
    final pos = Vector2(x, y);
    final valid = _isStrikerPositionValid(pos);
    _striker.placeAt(pos, valid: valid);
    _turnNotifier.setStrikerPlacementValid(valid);
    _turnNotifier.syncStrikerNormalizedX(
      x / GameConstants.baselineHalfLengthWorld,
    );
  }

  double _findBestInitialBaselineX(double baselineY) {
    const maxX = GameConstants.baselineHalfLengthWorld;
    // Try center first, then nudge outward along the baseline in 0.04m increments.
    final candidates = <double>[0.0];
    for (var offset = 0.04; offset <= maxX; offset += 0.04) {
      candidates.add(offset);
      candidates.add(-offset);
    }

    for (final x in candidates) {
      if (_isStrikerPositionValid(Vector2(x, baselineY))) {
        return x;
      }
    }
    return 0.0;
  }

  bool _isStrikerPositionValid(Vector2 pos) {
    const minDist =
        GameConstants.strikerRadiusWorld + GameConstants.coinRadiusWorld + 0.02;
    const minDistSq = minDist * minDist;

    for (final coin in _activeCoins) {
      if (coin.isPocketed || !coin.body.isValid) continue;
      final cPos = coin.body.position;
      final dx = cPos.x - pos.x;
      final dy = cPos.y - pos.y;
      if (dx * dx + dy * dy < minDistSq) {
        return false;
      }
    }
    return true;
  }

  // ---------------------------------------------------------------------------
  // Pointer / Drag Controls (Baseline Slide & Slingshot Aim)
  // ---------------------------------------------------------------------------

  /// Allows quick tap-to-place anywhere along the active player's baseline.
  void onBoardTapUp(Vector2 worldPos) {
    if (!_isWorldReady ||
        !_matchState.isInputEnabled ||
        _striker.isPocketed ||
        _isComputerTurn) {
      return;
    }
    final activeY = _baselineYFor(_matchState.currentPlayer);
    if ((worldPos.y - activeY).abs() <= GameConstants.baselineTouchBandWorld &&
        worldPos.x.abs() <=
            GameConstants.baselineHalfLengthWorld +
                GameConstants.strikerRadiusWorld * 1.2) {
      _slideStrikerToX(worldPos.x, activeY);
    }
  }

  void onBoardDragStart(Vector2 worldPos) {
    if (!_isWorldReady ||
        !_matchState.isInputEnabled ||
        _striker.isPocketed ||
        _isComputerTurn) {
      return;
    }

    final strikerPos = _striker.body.position;
    final activeY = _baselineYFor(_matchState.currentPlayer);
    final distToStriker = worldPos.distanceTo(strikerPos);

    if (distToStriker <= GameConstants.strikerTouchRadiusWorld) {
      _dragMode = _DragMode.pendingStrikerDecision;
      _dragStartWorld.setFrom(worldPos);
      _strikerStartX = strikerPos.x;
      return;
    }

    // Touching anywhere else along the active baseline slides the striker there.
    if ((worldPos.y - activeY).abs() <= GameConstants.baselineTouchBandWorld &&
        worldPos.x.abs() <=
            GameConstants.baselineHalfLengthWorld +
                GameConstants.strikerRadiusWorld * 1.2) {
      _dragMode = _DragMode.sliding;
      _slideStrikerToX(worldPos.x, activeY);
    }
  }

  void onBoardDragUpdate(Vector2 worldPos) {
    if (!_isWorldReady ||
        !_matchState.isInputEnabled ||
        _isComputerTurn ||
        _dragMode == _DragMode.none) {
      return;
    }

    final activeY = _baselineYFor(_matchState.currentPlayer);

    if (_dragMode == _DragMode.sliding) {
      if (_dragMode == _DragMode.sliding) {
        _turnNotifier.markBaselineHintSeen();
      }
      _slideStrikerToX(worldPos.x, activeY);
      return;
    }

    if (_dragMode == _DragMode.pendingStrikerDecision) {
      final dx = worldPos.x - _dragStartWorld.x;
      final dy = worldPos.y - _dragStartWorld.y;
      final backwardPull = _matchState.currentPlayer == PlayerId.player1
          ? dy
          : -dy;
      final pullDist = _striker.body.position.distanceTo(worldPos);

      // Engage aiming if player pulls backward or clearly away from baseline.
      if (backwardPull > 0.14 ||
          (pullDist > GameConstants.aimEngageDistanceWorld &&
              dy.abs() > dx.abs() * 0.45)) {
        if (!_striker.isPlacementValid) {
          // Cannot shoot while overlapping a coin; slide instead.
          _dragMode = _DragMode.sliding;
          _slideStrikerToX(worldPos.x, activeY);
          return;
        }
        _slideStrikerToX(_strikerStartX, activeY);
        _dragMode = _DragMode.aiming;
        _turnNotifier.markBaselineHintSeen();
      } else if (dx.abs() > 0.18 && dy.abs() <= 0.16) {
        _dragMode = _DragMode.sliding;
        _turnNotifier.markBaselineHintSeen();
        _slideStrikerToX(worldPos.x, activeY);
        return;
      } else {
        return;
      }
    }

    if (_dragMode == _DragMode.aiming) {
      final strikerPos = _striker.body.position;
      final pullVec = strikerPos - worldPos;
      final pullDistance = pullVec.length;

      if (pullDistance <= GameConstants.cancelAimRadiusWorld) {
        _isCancelingAim = true;
        _currentAimPower = 0.0;
        _aimIndicator.updateAim(
          strikerPos: strikerPos,
          pullPos: worldPos,
          aimDir: _currentAimDirection,
          normalizedPower: 0.0,
          isCanceling: true,
          maxAimLineLength: 0.0,
        );
        _turnNotifier.updateAim(power: 0.0, isCanceling: true);
        return;
      }

      _isCancelingAim = false;
      _currentAimDirection.setFrom(pullVec..normalize());

      var effectivePull = pullDistance;
      if (_settings.compactEdgeAimAssist) {
        final isP1 = _matchState.currentPlayer == PlayerId.player1;
        const edgeStart =
            GameConstants.playableHalfWorld *
                (1.0 - GameConstants.edgeAimBoostZoneRatio);
        const edgeSpan = GameConstants.playableHalfWorld - edgeStart;
        if (edgeSpan > 0.01) {
          final edgeDepth = isP1
              ? (worldPos.y - edgeStart).clamp(0.0, edgeSpan)
              : (-edgeStart - worldPos.y).clamp(0.0, edgeSpan);
          effectivePull +=
              (edgeDepth / edgeSpan) * GameConstants.edgeAimMaxPullBonusWorld;
        }
      }

      const minPull = GameConstants.cancelAimRadiusWorld;
      const maxPull = GameConstants.maxPullDistanceWorld;
      final linear = (((effectivePull - minPull) * _settings.shotSensitivity) /
              (maxPull - minPull))
          .clamp(0.0, 1.0);
      _currentAimPower =
          math.pow(linear, GameConstants.powerCurveExponent).toDouble();

      _updateAimIndicatorFromPreview(
        strikerPos: strikerPos,
        pullPos: worldPos,
        aimDir: _currentAimDirection,
        power: _currentAimPower,
      );
      _turnNotifier.updateAim(power: _currentAimPower, isCanceling: false);
    }
  }

  /// Allows the optional side fine-power control to fine-tune power while aiming.
  void setFineAimPower(double normalizedPower) {
    if (!_isWorldReady ||
        !_matchState.isInputEnabled ||
        _isComputerTurn ||
        _matchState.phase != TurnPhase.aiming) {
      return;
    }
    final clamped = normalizedPower.clamp(0.06, 1.0);
    _isCancelingAim = false;
    _currentAimPower = clamped;
    final strikerPos = _striker.body.position;
    const minPull = GameConstants.cancelAimRadiusWorld;
    const maxPull = GameConstants.maxPullDistanceWorld;
    final pullDist =
        minPull +
        math.pow(clamped, 1.0 / GameConstants.powerCurveExponent) *
            (maxPull - minPull);
    final pullPos = strikerPos - _currentAimDirection * pullDist;
    _updateAimIndicatorFromPreview(
      strikerPos: strikerPos,
      pullPos: pullPos,
      aimDir: _currentAimDirection,
      power: clamped,
    );
    _turnNotifier.updateAim(power: clamped, isCanceling: false);
  }

  void _updateAimIndicatorFromPreview({
    required Vector2 strikerPos,
    required Vector2 pullPos,
    required Vector2 aimDir,
    required double power,
  }) {
    final preview = _computeAimPreview(strikerPos, aimDir);
    _aimIndicator.updateAim(
      strikerPos: strikerPos,
      pullPos: pullPos,
      aimDir: aimDir,
      normalizedPower: power,
      isCanceling: false,
      maxAimLineLength: preview.travelDistance,
      showAimLine: _settings.showAimGuide,
      hasDeflection: preview.hasDeflection,
      isBankBounce: preview.isBankBounce,
      deflectStart: Vector2(preview.deflectStartX, preview.deflectStartY),
      deflectDir: Vector2(preview.deflectDirX, preview.deflectDirY),
    );
  }

  void onBoardDragEnd() {
    if (!_isWorldReady || _isComputerTurn) {
      _dragMode = _DragMode.none;
      return;
    }
    if (_dragMode == _DragMode.aiming) {
      _aimIndicator.hide();
      if (!_isCancelingAim &&
          _currentAimPower > 0.01 &&
          _striker.isPlacementValid) {
        _fireStriker();
      } else {
        _turnNotifier.cancelAim();
      }
    }
    _dragMode = _DragMode.none;
    _isCancelingAim = false;
    _currentAimPower = 0.0;
  }

  void _slideStrikerToX(double rawX, double baselineY) {
    final clampedX = rawX.clamp(
      -GameConstants.baselineHalfLengthWorld,
      GameConstants.baselineHalfLengthWorld,
    );
    final pos = Vector2(clampedX, baselineY);
    final valid = _isStrikerPositionValid(pos);
    _striker.placeAt(pos, valid: valid);
    _turnNotifier.setStrikerPlacementValid(valid);
    _turnNotifier.syncStrikerNormalizedX(
      clampedX / GameConstants.baselineHalfLengthWorld,
    );
  }

  /// Toggles a tactical dashed hint trajectory in solo Practice Drills.
  void toggleDrillHint() {
    if (!_isWorldReady ||
        !_matchState.isPracticeDrill ||
        _matchState.isGameOver) {
      return;
    }
    final nextVisible = !_turnNotifier.drillHintVisibleNotifier.value;
    if (!nextVisible) {
      _aimIndicator.setDrillHint(visible: false);
      _turnNotifier.setDrillHintVisible(false);
      return;
    }
    _fillCoinSnapshotCache();
    if (_coinSnapshotCache.isEmpty) return;
    final plan = ComputerShotSolver.chooseBestShot(
      state: _matchState.gameState,
      coins: _coinSnapshotCache,
      computerPlayer: PlayerId.player1,
      difficulty: ComputerDifficulty.pro,
    );
    _aimIndicator.setDrillHint(
      visible: true,
      startPos: Vector2(plan.strikerX, _baselineYFor(PlayerId.player1)),
      aimDir: Vector2(plan.aimDirectionX, plan.aimDirectionY),
    );
    _turnNotifier.setDrillHintVisible(true);
    _hapticSelection();
  }

  /// Slides the striker from the optional UI baseline scrubber rail (`-1.0..1.0`).
  void setStrikerNormalizedX(double normalizedX) {
    if (!_isWorldReady ||
        !_matchState.isInputEnabled ||
        _isComputerTurn ||
        _matchState.phase != TurnPhase.positioning) {
      return;
    }
    final clamped = normalizedX.clamp(-1.0, 1.0);
    _turnNotifier.markBaselineHintSeen();
    _slideStrikerToX(
      clamped * GameConstants.baselineHalfLengthWorld,
      _baselineYFor(_matchState.currentPlayer),
    );
  }

  void _fillCoinSnapshotCache() {
    _coinSnapshotCache.clear();
    for (final coin in _activeCoins) {
      if (!coin.isPocketed && coin.body.isValid) {
        _coinSnapshotCache.add(
          BoardCoinSnapshot(
            type: coin.coinType,
            x: coin.body.position.x,
            y: coin.body.position.y,
          ),
        );
      }
    }
  }

  AimRayPreview _computeAimPreview(Vector2 origin, Vector2 direction) {
    _fillCoinSnapshotCache();
    return AimOptics.compute(
      originX: origin.x,
      originY: origin.y,
      dirX: direction.x,
      dirY: direction.y,
      coins: _coinSnapshotCache,
    );
  }

  void _fireStriker() {
    final speed =
        GameConstants.minShotSpeed +
        _currentAimPower *
            (GameConstants.maxShotSpeed - GameConstants.minShotSpeed);
    final velocity = _currentAimDirection * speed;

    _shotElapsed = 0.0;
    _shotShooter = _matchState.currentPlayer;
    _shotPocketedCoins.clear();
    _shotPocketSpots.clear();
    _shotQueenPocketed = false;
    _shotStrikerPocketed = false;
    _shotStrikerOffBoard = false;

    if (_currentAimPower >= 0.75) {
      _spawnParticleBurst(
        _striker.body.position.clone() -
            _currentAimDirection * (GameConstants.strikerRadiusWorld * 0.8),
        AppTheme.queenGold,
        count: 10,
        baseRadius: 0.048,
        lifespan: 0.28,
        maxSpeed: 2.2,
      );
    }

    if (!_isComputerTurn) {
      _turnNotifier.markBaselineHintSeen();
    }
    _aimIndicator.setDrillHint(visible: false);
    _turnNotifier.setDrillHintVisible(false);
    _turnNotifier.beginShot();
    _striker.shoot(velocity);

    _playSfx(
      GameConstants.sfxStrikerHit,
      volume: 0.45 + 0.55 * _currentAimPower,
    );
    _hapticLight();
  }

  // ---------------------------------------------------------------------------
  // Physics Contact & Pocket Events
  // ---------------------------------------------------------------------------

  /// Shows `+points` only for pocketed coins the rules engine kept.
  void _showConfirmedPocketScores(ShotReport report, ShotOutcome outcome) {
    final pendingReturns = List<CoinType>.from(outcome.coinsToReturn);
    for (final off in report.coinsOffBoard) {
      if (off != CoinType.queen) {
        pendingReturns.remove(off);
      }
    }

    final ruleset = outcome.nextState.ruleset;
    final ownColor = outcome.nextState.colorOf(report.shooter);
    for (final spot in _shotPocketSpots) {
      if (spot.type == CoinType.queen) {
        final covered = outcome.nextQueenStatus == QueenStatus.covered &&
            outcome.previousQueenStatus != QueenStatus.covered;
        if (covered && !outcome.queenReturns) {
          world.add(
            FloatingScorePopup(
              pocketPosition: spot.position,
              label: '+${outcome.nextState.queenPointsBonus}',
              color: AppTheme.queenGold,
              isFlippedForTopPlayer: report.shooter == PlayerId.player2,
            ),
          );
        }
        continue;
      }

      final returnIndex = pendingReturns.indexOf(spot.type);
      if (returnIndex != -1) {
        pendingReturns.removeAt(returnIndex);
        continue;
      }

      final pts = RulesEngine.coinPoints(ruleset, spot.type);
      final creditedToOpponent = ruleset == CarromRuleset.classicBlackWhite &&
          spot.type != ownColor;
      world.add(
        FloatingScorePopup(
          pocketPosition: spot.position,
          label: creditedToOpponent ? '+$pts OPP' : '+$pts',
          color: creditedToOpponent
              ? AppTheme.textSecondary
              : (spot.type == CoinType.white
                  ? AppTheme.player1Accent
                  : AppTheme.player2Accent),
          isFlippedForTopPlayer: report.shooter == PlayerId.player2,
        ),
      );
    }
  }

  void onCoinEnteredPocket(Coin coin, Vector2 pocketPosition) {
    if (coin.isPocketed) return;
    coin.isPocketed = true;
    final startPos = coin.body.position.clone();

    _activeCoins.remove(coin);
    coin.removeFromParent();

    final palette = PocketDropEffectComponent.paletteForCoin(coin.coinType);
    world.add(
      PocketDropEffectComponent(
        startPosition: startPos,
        pocketPosition: pocketPosition,
        radius: GameConstants.coinRadiusWorld,
        fillColor: palette.$1,
        rimColor: palette.$2,
        isQueen: coin.coinType == CoinType.queen,
      ),
    );

    // Point values are shown only after the rules engine keeps the coin.
    // A last-coin return, missed queen cover, or foul can send it back.
    final popupColor = switch (coin.coinType) {
      CoinType.queen => AppTheme.queenGold,
      CoinType.white => AppTheme.player1Accent,
      CoinType.black => AppTheme.player2Accent,
    };
    _shotPocketSpots.add((type: coin.coinType, position: pocketPosition.clone()));
    world.add(
      FloatingScorePopup(
        pocketPosition: pocketPosition,
        label: coin.coinType.displayLabel,
        color: popupColor,
        isFlippedForTopPlayer: _shotShooter == PlayerId.player2,
      ),
    );

    _lastPocketPosition = pocketPosition.clone();
    _spawnParticleBurst(pocketPosition, coin.burstColor);
    _playSfx(GameConstants.sfxPocketDrop, volume: 0.85);
    _hapticMedium();

    if (coin.coinType == CoinType.queen) {
      _shotQueenPocketed = true;
    } else {
      _shotPocketedCoins.add(coin.coinType);
    }
  }

  void onStrikerEnteredPocket(Striker striker, Vector2 pocketPosition) {
    if (striker.isPocketed) return;
    final startPos = striker.body.position.clone();
    striker.hideInPocket();

    final skin = _settings.equippedStrikerSkin;
    world.add(
      PocketDropEffectComponent(
        startPosition: startPos,
        pocketPosition: pocketPosition,
        radius: GameConstants.strikerRadiusWorld,
        fillColor: skin.gradientColors[1],
        rimColor: skin.rimColor,
        isStriker: true,
      ),
    );
    world.add(
      FloatingScorePopup(
        pocketPosition: pocketPosition,
        label: 'FOUL!',
        color: AppTheme.foulRed,
        isFlippedForTopPlayer: _shotShooter == PlayerId.player2,
      ),
    );

    _spawnParticleBurst(pocketPosition, AppTheme.strikerRim);
    _playSfx(GameConstants.sfxPocketDrop, volume: 0.85);
    _hapticMedium();

    _shotStrikerPocketed = true;
  }

  void _spawnParticleBurst(
    Vector2 position,
    Color color, {
    int count = 14,
    double baseRadius = 0.055,
    double lifespan = 0.36,
    double maxSpeed = 3.3,
  }) {
    final particle = Particle.generate(
      count: count,
      lifespan: lifespan,
      generator: (index) {
        final angle = (2 * math.pi * index) / count + (_rng.nextDouble() - 0.5) * 0.25;
        final speed = 1.2 + _rng.nextDouble() * (maxSpeed - 1.2);
        return AcceleratedParticle(
          acceleration: Vector2.zero(),
          speed: Vector2(math.cos(angle) * speed, math.sin(angle) * speed),
          child: CircleParticle(
            radius: baseRadius + _rng.nextDouble() * 0.032,
            paint: Paint()..color = color.withValues(alpha: 0.9),
          ),
        );
      },
    );

    world.add(
      ParticleSystemComponent(
        particle: particle,
        position: position.clone(),
        priority: 8,
      ),
    );
  }

  void _handlePhysicsContacts(ContactEvents events) {
    if (events.hit.isEmpty) return;

    final gapSeconds = GameConstants.minCollisionAudioGapMs / 1000.0;
    if (_audioElapsedSeconds - _lastCollisionSfxSeconds < gapSeconds) {
      return;
    }

    var strongestWall = 0.0;
    var strongestStriker = 0.0;
    var strongestCoin = 0.0;

    for (final hit in events.hit) {
      final a = hit.shapeA.isValid
          ? (hit.shapeA.userData ?? hit.shapeA.body.userData)
          : null;
      final b = hit.shapeB.isValid
          ? (hit.shapeB.userData ?? hit.shapeB.body.userData)
          : null;
      final speed = hit.approachSpeed;

      if (a is WallTag || b is WallTag) {
        if (speed > strongestWall) strongestWall = speed;
      } else if (a is Striker || b is Striker) {
        if (speed > strongestStriker) strongestStriker = speed;
      } else if (a is Coin && b is Coin) {
        if (speed > strongestCoin) strongestCoin = speed;
      }
    }

    final bestSpeed = math.max(
      strongestWall,
      math.max(strongestStriker, strongestCoin),
    );
    if (bestSpeed < GameConstants.minAudioHitSpeed) return;

    _lastCollisionSfxSeconds = _audioElapsedSeconds;
    final volume = ((bestSpeed - 0.5) / 18.0).clamp(0.18, 0.95);

    if (strongestStriker >= strongestCoin && strongestStriker >= strongestWall) {
      _playSfx(GameConstants.sfxStrikerHit, volume: volume);
      if (bestSpeed > 4.0) _tryCollisionHaptic(light: true);
    } else if (strongestWall > strongestCoin) {
      _playSfx(GameConstants.sfxWallHit, volume: volume);
      if (bestSpeed > 6.0) _tryCollisionHaptic(light: false);
    } else {
      _playSfx(GameConstants.sfxCoinHit, volume: volume);
      if (bestSpeed > 5.0) _tryCollisionHaptic(light: false);
    }
  }

  void _tryCollisionHaptic({required bool light}) {
    if (!_settings.vibrationEnabled) return;
    const minGap = GameConstants.minCollisionHapticGapMs / 1000.0;
    if (_audioElapsedSeconds - _lastCollisionHapticSeconds < minGap) return;
    _lastCollisionHapticSeconds = _audioElapsedSeconds;
    if (light) {
      _hapticLight();
    } else {
      _hapticSelection();
    }
  }
}

/// Captures pointer drags and taps across the entire board square and routes
/// world coordinates to [CarromGame].
class _BoardInputLayer extends PositionComponent
    with HasGameReference<CarromGame>, DragCallbacks, TapCallbacks {
  _BoardInputLayer()
      : super(
          position: Vector2.all(-GameConstants.worldHalfBoard),
          size: Vector2.all(GameConstants.worldBoardSize),
          priority: 20,
        );

  @override
  bool containsLocalPoint(Vector2 point) =>
      point.x >= 0 &&
      point.y >= 0 &&
      point.x <= size.x &&
      point.y <= size.y;

  @override
  void onTapUp(TapUpEvent event) {
    super.onTapUp(event);
    game.onBoardTapUp(game.screenToWorld(event.canvasPosition));
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    game.onBoardDragStart(game.screenToWorld(event.canvasPosition));
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    super.onDragUpdate(event);
    game.onBoardDragUpdate(game.screenToWorld(event.canvasEndPosition));
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    game.onBoardDragEnd();
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    game.onBoardDragEnd();
  }
}
