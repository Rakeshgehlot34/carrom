import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:carrom_game/core/challenges.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/layout.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/game/carrom_game.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';
import 'package:carrom_game/game/logic/turn_manager.dart';
import 'package:carrom_game/ui/hud.dart';
import 'package:carrom_game/ui/pause_menu.dart';
import 'package:carrom_game/ui/result_dialog.dart';

/// Main game screen hosting the Flame [GameWidget], face-to-face top/bottom
/// player HUDs, safe-corner pause button, center turn/outcome banner, and
/// winner dialog inside [SafeArea].
class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen>
    with WidgetsBindingObserver {
  late final CarromGame _game;
  bool _isPauseOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _game = CarromGame(
      turnManager: ref.read(turnManagerProvider.notifier),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _game.onAppLifecycleChanged(state);
  }

  Future<void> _openPauseMenu() async {
    if (_isPauseOpen || !mounted) return;
    if (ref.read(isGameOverProvider)) {
      _exitToHome();
      return;
    }

    _isPauseOpen = true;
    _game.setPaused(true);

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return PauseMenuDialog(
          onResume: () {
            Navigator.of(dialogContext).pop();
          },
          onRestart: () {
            Navigator.of(dialogContext).pop();
            final drill = ref.read(activeChallengeProvider);
            if (drill != null) {
              _game.startChallenge(drill);
            } else {
              _game.resetMatch(swapColorsAndBreaker: false);
            }
          },
          onQuitToHome: () {
            Navigator.of(dialogContext).pop();
            _exitToHome();
          },
        );
      },
    );

    _isPauseOpen = false;
    if (mounted) {
      _game.setPaused(false);
    }
  }

  void _exitToHome() {
    _game.setPaused(false);
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isGameOver = ref.watch(isGameOverProvider);
    final gameMode = ref.watch(gameModeProvider);
    final series = ref.watch(matchSeriesProvider);
    final activeChallenge = ref.watch(activeChallengeProvider);
    final challengeResult = ref.watch(challengeResultProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _openPauseMenu();
        }
      },
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.center,
              radius: 1.15,
              colors: [
                AppTheme.backgroundGlow,
                AppTheme.backgroundDark,
              ],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final layout =
                        BoardLayoutMetrics.fromConstraints(constraints);
                    final pauseSize =
                        (layout.availableWidth * 0.095).clamp(34.0, 44.0);
                    final extraH = math.max(
                      0.0,
                      layout.availableHeight - layout.hudHeight - layout.boardSize,
                    );
                    final showRail = extraH >= 26.0;
                    final railHeight = math.min(28.0, extraH - 4.0);

                    return Column(
                      children: [
                        // Top bar: Player 2 rotated HUD + corner Pause button.
                        RepaintBoundary(
                          child: SizedBox(
                            height: layout.playerHudHeight,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: layout.hudHorizontalMargin,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: activeChallenge != null
                                        ? _ChallengeHeaderBar(
                                            challenge: activeChallenge,
                                            layout: layout,
                                            onToggleHint: _game.toggleDrillHint,
                                          )
                                        : Center(
                                            child: gameMode ==
                                                    GameMode.vsComputer
                                                ? PlayerHudBar(
                                                    player: PlayerId.player2,
                                                    layout: layout,
                                                    horizontalMarginOverride: 0,
                                                  )
                                                : Transform.rotate(
                                                    angle: math.pi,
                                                    child: PlayerHudBar(
                                                      player: PlayerId.player2,
                                                      layout: layout,
                                                      horizontalMarginOverride:
                                                          0,
                                                    ),
                                                  ),
                                          ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _PauseCornerButton(
                                        size: pauseSize,
                                        onPressed: _openPauseMenu,
                                      ),
                                      if (series.isSeries) ...[
                                        const SizedBox(height: 3),
                                        Container(
                                          key: const ValueKey<String>(
                                            'game_series_pill',
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppTheme.hudSurface,
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            border: Border.all(
                                              color: AppTheme.queenGold
                                                  .withValues(alpha: 0.55),
                                            ),
                                          ),
                                          child: Text(
                                            'R${series.roundNumber}/3 • ${series.player1Wins}-${series.player2Wins}',
                                            style: const TextStyle(
                                              color: AppTheme.queenGold,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                              height: 1.05,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: layout.verticalGap),
                        // Square Carrom board + outcome banner + tactile Striker Rail centered cleanly.
                        Expanded(
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox.square(
                                  dimension: layout.boardSize,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Positioned.fill(
                                        child: RepaintBoundary(
                                          child: ClipRRect(
                                            clipBehavior: Clip.hardEdge,
                                            borderRadius: BorderRadius.circular(
                                              layout.boardSize * 0.042,
                                            ),
                                            child: GameWidget<CarromGame>(
                                              game: _game,
                                            ),
                                          ),
                                        ),
                                      ),
                                      _CompactFinePowerRail(
                                        game: _game,
                                        boardSize: layout.boardSize,
                                      ),
                                      TurnChangeBanner(layout: layout),
                                    ],
                                  ),
                                ),
                                if (showRail) ...[
                                  const SizedBox(height: 4),
                                  SizedBox(
                                    height: railHeight,
                                    width: layout.boardSize * 0.64,
                                    child: _StrikerPositionRail(game: _game),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: layout.verticalGap),
                        // Player 1 HUD at the bottom.
                        RepaintBoundary(
                          child: SizedBox(
                            height: layout.playerHudHeight,
                            child: Center(
                              child: PlayerHudBar(
                                player: PlayerId.player1,
                                layout: layout,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              if (isGameOver && activeChallenge != null && challengeResult != null)
                _ChallengeResultDialog(
                  challenge: activeChallenge,
                  result: challengeResult,
                  onRetry: () => _game.startChallenge(activeChallenge),
                  onNext: () {
                    final next = CarromChallenges.nextAfter(activeChallenge);
                    if (next != null) {
                      _game.startChallenge(next);
                    } else {
                      _exitToHome();
                    }
                  },
                  onBackToList: _exitToHome,
                )
              else if (isGameOver)
                _GameOverOverlay(
                  onRematch: () {
                    _game.resetMatch(swapColorsAndBreaker: true);
                  },
                  onNextRound: () {
                    _game.resetMatch(
                      swapColorsAndBreaker: true,
                      advanceSeriesRound: true,
                    );
                  },
                  onNewSeries: () {
                    _game.resetMatch(swapColorsAndBreaker: false);
                  },
                  onHome: _exitToHome,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PauseCornerButton extends StatelessWidget {
  const _PauseCornerButton({
    required this.size,
    required this.onPressed,
  });

  final double size;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Pause',
      child: Material(
        color: AppTheme.hudSurface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: const ValueKey<String>('pause_button'),
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppTheme.queenGold.withValues(alpha: 0.55),
                width: 1.4,
              ),
            ),
            child: Icon(
              Icons.pause_rounded,
              color: AppTheme.textPrimary,
              size: size * 0.58,
            ),
          ),
        ),
      ),
    );
  }
}

class _StrikerPositionRail extends ConsumerWidget {
  const _StrikerPositionRail({required this.game});

  final CarromGame game;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(turnManagerProvider.notifier);
    final phase = ref.watch(turnPhaseProvider);
    final isComputerTurn = ref.watch(
      turnManagerProvider.select((s) => s.isComputerTurn),
    );
    final isPaused = ref.watch(isPausedProvider);
    final isGameOver = ref.watch(isGameOverProvider);
    final isValid = ref.watch(
      turnManagerProvider.select((s) => s.isStrikerPlacementValid),
    );
    final activeColor = ref.watch(currentPlayerProvider) == PlayerId.player1
        ? AppTheme.queenGold
        : AppTheme.strikerRim;

    final enabled = !isPaused &&
        !isGameOver &&
        !isComputerTurn &&
        phase == TurnPhase.positioning;
    final tint = isValid ? activeColor : AppTheme.foulRed;
    final railAlpha = enabled ? 1.0 : 0.4;

    void handleTouch(BuildContext trackCtx, Offset localPos) {
      if (!enabled) return;
      final box = trackCtx.findRenderObject() as RenderBox?;
      final w = box?.size.width ?? 180.0;
      const knobPad = 10.0;
      final usable = math.max(1.0, w - knobPad * 2.0);
      final norm = (((localPos.dx - knobPad) / usable) * 2.0 - 1.0).clamp(
        -1.0,
        1.0,
      );
      game.setStrikerNormalizedX(norm);
    }

    return Container(
      key: const ValueKey<String>('striker_position_rail'),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppTheme.hudSurface.withValues(alpha: enabled ? 0.96 : 0.65),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: tint.withValues(alpha: enabled ? 0.65 : 0.25),
          width: 1.1,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.swap_horiz_rounded,
            size: 14,
            color: AppTheme.textSecondary.withValues(alpha: railAlpha),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Builder(
              builder: (trackCtx) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => handleTouch(trackCtx, d.localPosition),
                  onHorizontalDragStart: (d) =>
                      handleTouch(trackCtx, d.localPosition),
                  onHorizontalDragUpdate: (d) =>
                      handleTouch(trackCtx, d.localPosition),
                  child: SizedBox(
                    height: double.infinity,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Baseline bar + end-circle markers.
                        Container(
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: AppTheme.hudBorder.withValues(
                              alpha: railAlpha,
                            ),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _RailEndCircle(color: tint.withValues(alpha: railAlpha)),
                            _RailEndCircle(color: tint.withValues(alpha: railAlpha)),
                          ],
                        ),
                        ValueListenableBuilder<double>(
                          valueListenable: notifier.strikerNormalizedXNotifier,
                          builder: (context, normX, _) {
                            return Align(
                              alignment: Alignment(normX.clamp(-1.0, 1.0), 0),
                              child: Container(
                                key: const ValueKey<String>(
                                  'striker_rail_puck',
                                ),
                                width: 16,
                                height: 16,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppTheme.player1Accent
                                      .withValues(alpha: railAlpha),
                                  border: Border.all(
                                    color: tint.withValues(alpha: railAlpha),
                                    width: 2.2,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _RailEndCircle extends StatelessWidget {
  const _RailEndCircle({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppTheme.markingCrimson.withValues(alpha: 0.75),
        border: Border.all(color: color, width: 1.0),
      ),
    );
  }
}

class _CompactFinePowerRail extends ConsumerWidget {
  const _CompactFinePowerRail({
    required this.game,
    required this.boardSize,
  });

  final CarromGame game;
  final double boardSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(
      settingsProvider.select((s) => s.compactEdgeAimAssist),
    );
    final phase = ref.watch(turnPhaseProvider);
    final isComputerTurn = ref.watch(
      turnManagerProvider.select((s) => s.isComputerTurn),
    );
    final power = ref.watch(
      turnManagerProvider.select((s) => s.aimPower),
    );
    final isCanceling = ref.watch(
      turnManagerProvider.select((s) => s.isCancelingAim),
    );

    if (!enabled ||
        phase != TurnPhase.aiming ||
        isComputerTurn ||
        isCanceling) {
      return const SizedBox.shrink();
    }

    final barHeight = (boardSize * 0.34).clamp(96.0, 152.0);
    final fillColor = power > 0.75 ? AppTheme.foulRed : AppTheme.queenGold;

    void handlePowerTouch(BuildContext trackCtx, Offset localPos) {
      final box = trackCtx.findRenderObject() as RenderBox?;
      final h = math.max(1.0, box?.size.height ?? barHeight);
      final normalized = (1.0 - (localPos.dy / h)).clamp(0.06, 1.0);
      game.setFineAimPower(normalized);
    }

    return Positioned(
      right: 4,
      child: Container(
        key: const ValueKey<String>('compact_power_rail'),
        width: 30,
        height: barHeight,
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
        decoration: BoxDecoration(
          color: AppTheme.backgroundDark.withValues(alpha: 0.80),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: AppTheme.queenGold.withValues(alpha: 0.65),
            width: 1.1,
          ),
        ),
        child: Column(
          children: [
            Text(
              '${(power * 100).round()}',
              style: const TextStyle(
                color: AppTheme.queenGold,
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: Builder(
                builder: (trackCtx) {
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) => handlePowerTouch(trackCtx, d.localPosition),
                    onVerticalDragUpdate: (d) =>
                        handlePowerTouch(trackCtx, d.localPosition),
                    child: Container(
                      width: 8,
                      decoration: BoxDecoration(
                        color: AppTheme.hudBorder,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: power.clamp(0.04, 1.0),
                        widthFactor: 1.0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: fillColor,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GameOverOverlay extends ConsumerWidget {
  const _GameOverOverlay({
    required this.onRematch,
    required this.onNextRound,
    required this.onNewSeries,
    required this.onHome,
  });

  final VoidCallback onRematch;
  final VoidCallback onNextRound;
  final VoidCallback onNewSeries;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matchState = ref.watch(turnManagerProvider);
    final settings = ref.watch(settingsProvider);
    final String p1Label;
    final String p2Label;
    if (matchState.isTeamMode) {
      p1Label =
          'Team 1 (${settings.player1Name} & ${settings.team1PartnerName})';
      p2Label =
          'Team 2 (${settings.team2Player1Name} & ${settings.team2Player2Name})';
    } else {
      p1Label = settings.player1Name;
      p2Label = matchState.isComputerMode
          ? GameConstants.computerPlayerName
          : settings.player2Name;
    }
    return ResultDialog(
      matchState: matchState,
      player1Name: p1Label,
      player2Name: p2Label,
      player2Accent: ProfileColorPresets.colorAt(
        settings.player2AvatarColorIndex,
      ),
      onRematch: onRematch,
      onNextRound: onNextRound,
      onNewSeries: onNewSeries,
      onHome: onHome,
    );
  }
}

class _ChallengeHeaderBar extends ConsumerWidget {
  const _ChallengeHeaderBar({
    required this.challenge,
    required this.layout,
    required this.onToggleHint,
  });

  final CarromChallenge challenge;
  final BoardLayoutMetrics layout;
  final VoidCallback onToggleHint;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(turnManagerProvider.notifier);
    final shots = ref.watch(
      turnManagerProvider.select((s) => s.gameState.player1Shots),
    );
    return Container(
      key: const ValueKey<String>('challenge_header_bar'),
      height: layout.playerHudHeight * 0.86,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.hudSurfaceActive,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.strikerRim.withValues(alpha: 0.7),
          width: 1.4,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Drill #${challenge.number}: ${challenge.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  challenge.targetSummary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          ValueListenableBuilder<bool>(
            valueListenable: notifier.drillHintVisibleNotifier,
            builder: (context, hintVisible, _) {
              return InkWell(
                key: const ValueKey<String>('challenge_hint_btn'),
                onTap: onToggleHint,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: hintVisible
                        ? AppTheme.strikerRim.withValues(alpha: 0.22)
                        : AppTheme.backgroundDark,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: hintVisible
                          ? AppTheme.strikerRim
                          : AppTheme.hudBorder,
                    ),
                  ),
                  child: Icon(
                    Icons.lightbulb_outline_rounded,
                    size: 16,
                    color: hintVisible
                        ? AppTheme.strikerRim
                        : AppTheme.textSecondary,
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.backgroundDark,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.hudBorder),
            ),
            child: Text(
              '$shots/${challenge.maxShots}',
              style: const TextStyle(
                color: AppTheme.queenGold,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChallengeResultDialog extends StatelessWidget {
  const _ChallengeResultDialog({
    required this.challenge,
    required this.result,
    required this.onRetry,
    required this.onNext,
    required this.onBackToList,
  });

  final CarromChallenge challenge;
  final ChallengeEvaluation result;
  final VoidCallback onRetry;
  final VoidCallback onNext;
  final VoidCallback onBackToList;

  @override
  Widget build(BuildContext context) {
    final nextDrill = CarromChallenges.nextAfter(challenge);
    final success = result.isSuccess;

    return ColoredBox(
      color: const Color(0xAA070A0F),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 344),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Material(
              key: const ValueKey<String>('challenge_result_dialog'),
              color: AppTheme.hudSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: success ? AppTheme.queenGold : AppTheme.foulRed,
                  width: 1.5,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 1; i <= 3; i++)
                          Icon(
                            Icons.star_rounded,
                            size: 34,
                            color: i <= result.starsEarned
                                ? AppTheme.queenGold
                                : AppTheme.hudBorder,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      success ? 'Drill Complete!' : 'Try Again',
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      success
                          ? '${challenge.title} cleared in ${result.shotsUsed} shot${result.shotsUsed == 1 ? '' : 's'}'
                          : (result.failureReason ?? challenge.hint),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: onBackToList,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.textPrimary,
                              side: const BorderSide(color: AppTheme.hudBorder),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Drills'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            key: const ValueKey<String>('challenge_retry_btn'),
                            onPressed: onRetry,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.strikerRim,
                              side: const BorderSide(color: AppTheme.strikerRim),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Retry'),
                          ),
                        ),
                        if (success && nextDrill != null) ...[
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              key: const ValueKey<String>('challenge_next_btn'),
                              onPressed: onNext,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.queenGold,
                                foregroundColor: AppTheme.primaryButtonText,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text('Next'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
