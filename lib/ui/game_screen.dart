import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/layout.dart';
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
            _game.resetMatch(swapColorsAndBreaker: false);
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
                                    child: Center(
                                      child: gameMode == GameMode.vsComputer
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
                                                horizontalMarginOverride: 0,
                                              ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _PauseCornerButton(
                                    size: pauseSize,
                                    onPressed: _openPauseMenu,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: layout.verticalGap),
                        // Square Carrom board + outcome banner centered cleanly.
                        Expanded(
                          child: Center(
                            child: SizedBox.square(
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
                                        child: GameWidget<CarromGame>(game: _game),
                                      ),
                                    ),
                                  ),
                                  TurnChangeBanner(layout: layout),
                                ],
                              ),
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
              if (isGameOver)
                _GameOverOverlay(
                  onRematch: () {
                    _game.resetMatch(swapColorsAndBreaker: true);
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

class _GameOverOverlay extends ConsumerWidget {
  const _GameOverOverlay({
    required this.onRematch,
    required this.onHome,
  });

  final VoidCallback onRematch;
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
      onRematch: onRematch,
      onHome: onHome,
    );
  }
}
