import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/layout.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';
import 'package:carrom_game/game/logic/turn_manager.dart';
import 'package:carrom_game/ui/widgets/profile_avatar_badge.dart';

/// Responsive player HUD card showing player name (P1/P2 or custom name),
/// coin color chip, own + opponent scores, pocketed coin progress, Queen
/// ownership, pulsing "YOUR TURN" badge, 1-line last-action ticker, active panel
/// glow/scale, and optional 30-second countdown ring.
class PlayerHudBar extends ConsumerWidget {
  const PlayerHudBar({
    super.key,
    required this.player,
    required this.layout,
    this.horizontalMarginOverride,
  });

  final PlayerId player;
  final BoardLayoutMetrics layout;
  final double? horizontalMarginOverride;

  static const Color _timerOrange = Color(0xFFFB923C);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentPlayer = ref.watch(currentPlayerProvider);
    final isGameOver = ref.watch(isGameOverProvider);
    final gameMode = ref.watch(gameModeProvider);
    final isActive = currentPlayer == player && !isGameOver;

    final p1Score = ref.watch(player1ScoreProvider);
    final p2Score = ref.watch(player2ScoreProvider);
    final p1Cleared = ref.watch(player1ClearedProvider);
    final p2Cleared = ref.watch(player2ClearedProvider);
    final p1Color = ref.watch(player1ColorProvider);
    final p2Color = ref.watch(player2ColorProvider);
    final queenStatus = ref.watch(queenStatusProvider);
    final queenHolder = ref.watch(queenHolderProvider);
    final lastAction = ref.watch(lastActionProvider);
    final timer = ref.watch(turnTimerProvider);
    final settings = ref.watch(
      settingsProvider.select(
        (s) => (
          p1Name: s.player1Name,
          p2Name: s.player2Name,
          team1PartnerName: s.team1PartnerName,
          team2Player1Name: s.team2Player1Name,
          team2Player2Name: s.team2Player2Name,
          timerEnabled: s.timerEnabled,
          equippedTrophy: s.equippedProfileIcon,
          equippedFrame: s.equippedProfileFrame,
          p2ColorIndex: s.player2AvatarColorIndex,
        ),
      ),
    );
    final pocketedCoins = ref.watch(
      turnManagerProvider.select((s) => s.gameState.pocketedCoinsOf(player)),
    );
    final p1MemberIdx = ref.watch(
      turnManagerProvider.select((s) => s.gameState.player1MemberIndex),
    );
    final p2MemberIdx = ref.watch(
      turnManagerProvider.select((s) => s.gameState.player2MemberIndex),
    );

    final isP1 = player == PlayerId.player1;
    final isComputer = !isP1 && gameMode == GameMode.vsComputer;
    final isTeam = gameMode == GameMode.team;
    final activeMemberIdx = isP1 ? p1MemberIdx : p2MemberIdx;
    final myColor = isP1 ? p1Color : p2Color;
    final isWhiteCoin = myColor == CoinType.white;
    final ownScore = isP1 ? p1Score : p2Score;
    final opponentScore = isP1 ? p2Score : p1Score;
    final clearedCount = isP1 ? p1Cleared : p2Cleared;
    final totalCount = isWhiteCoin
        ? GameConstants.totalWhiteCoins
        : GameConstants.totalBlackCoins;

    final String? partnerName;
    final String displayName;
    if (isTeam) {
      if (isP1) {
        displayName =
            activeMemberIdx == 0 ? settings.p1Name : settings.team1PartnerName;
        partnerName =
            activeMemberIdx == 0 ? settings.team1PartnerName : settings.p1Name;
      } else {
        displayName = activeMemberIdx == 0
            ? settings.team2Player1Name
            : settings.team2Player2Name;
        partnerName = activeMemberIdx == 0
            ? settings.team2Player2Name
            : settings.team2Player1Name;
      }
    } else if (isComputer) {
      displayName = GameConstants.computerPlayerName;
      partnerName = null;
    } else {
      final rawName = isP1 ? settings.p1Name : settings.p2Name;
      displayName = rawName == (isP1 ? 'Player 1' : 'Player 2')
          ? player.shortLabel
          : rawName;
      partnerName = null;
    }

    final oppRawName = isP1 ? settings.p2Name : settings.p1Name;
    final oppShortName = isTeam
        ? (isP1 ? 'T2' : 'T1')
        : ((isP1 && gameMode == GameMode.vsComputer)
            ? 'CPU'
            : (isComputer
                ? (settings.p1Name == 'Player 1' ? 'P1' : settings.p1Name)
                : (oppRawName == (isP1 ? 'Player 2' : 'Player 1')
                    ? player.opponent.shortLabel
                    : oppRawName)));

    final p2CustomColor = ProfileColorPresets.colorAt(settings.p2ColorIndex);
    final accentColor = isP1
        ? (isWhiteCoin ? AppTheme.player1Accent : AppTheme.strikerRim)
        : p2CustomColor;

    final bool ownsQueen =
        queenStatus != QueenStatus.onBoard && queenHolder == player;
    final String? queenLabel = ownsQueen
        ? (queenStatus == QueenStatus.covered ? 'covered' : 'needs cover')
        : null;

    const animDuration =
        Duration(milliseconds: GameConstants.turnTransitionDurationMs);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: horizontalMarginOverride ?? layout.hudHorizontalMargin,
      ),
      child: AnimatedOpacity(
        duration: animDuration,
        curve: Curves.easeOutCubic,
        opacity: isActive
            ? GameConstants.activePanelOpacity
            : GameConstants.inactivePanelOpacity,
        child: AnimatedScale(
          duration: animDuration,
          curve: Curves.easeOutCubic,
          scale: isActive ? GameConstants.activePanelScale : 1.0,
          child: AnimatedContainer(
            duration: animDuration,
            curve: Curves.easeOutCubic,
            height: layout.playerHudHeight,
            decoration: BoxDecoration(
              color:
                  isActive ? AppTheme.hudSurfaceActive : AppTheme.hudSurface,
              borderRadius: BorderRadius.circular(
                (layout.availableWidth * 0.036).clamp(12.0, 20.0),
              ),
              border: Border.all(
                color: isActive
                    ? accentColor.withValues(alpha: 0.92)
                    : AppTheme.hudBorder,
                width: isActive ? 2.2 : 1.0,
              ),
              boxShadow: isActive
                  ? [
                      BoxShadow(
                        color: accentColor.withValues(alpha: 0.28),
                        blurRadius: 16,
                        spreadRadius: 1.5,
                      ),
                    ]
                  : const [],
            ),
            padding: EdgeInsets.symmetric(
              horizontal: (layout.availableWidth * 0.028).clamp(8.0, 18.0),
              vertical: (layout.playerHudHeight * 0.06).clamp(3.0, 8.0),
            ),
            child: Row(
              children: [
                _AvatarCountdownRing(
                  size: layout.avatarRingSize,
                  isWhite: isWhiteCoin,
                  isActive: isActive,
                  timerEnabled: settings.timerEnabled,
                  timer: timer,
                  timerFontSize: layout.timerFontSize,
                  orangeColor: _timerOrange,
                ),
                SizedBox(
                  width: (layout.availableWidth * 0.022).clamp(6.0, 14.0),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isP1 && (!isTeam || activeMemberIdx == 0)) ...[
                                ProfileAvatarBadge(
                                  trophy: settings.equippedTrophy,
                                  frame: settings.equippedFrame,
                                  size: layout.titleFontSize + 5,
                                  selected: isActive,
                                  borderWidth: 1.4,
                                ),
                                const SizedBox(width: 5),
                              ] else if (isComputer) ...[
                                Icon(
                                  Icons.computer_rounded,
                                  color: accentColor,
                                  size: layout.titleFontSize + 2,
                                ),
                                const SizedBox(width: 5),
                              ] else if (isTeam) ...[
                                Icon(
                                  Icons.groups_rounded,
                                  color: accentColor,
                                  size: layout.titleFontSize + 2,
                                ),
                                const SizedBox(width: 5),
                              ],
                              Text(
                                displayName,
                                style: TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: layout.titleFontSize,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.3,
                                ),
                              ),
                              if (isTeam) ...[
                                const SizedBox(width: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: accentColor.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    isP1 ? 'T1' : 'T2',
                                    style: TextStyle(
                                      color: accentColor,
                                      fontSize: layout.badgeFontSize * 0.9,
                                      fontWeight: FontWeight.w800,
                                      height: 1.05,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 6),
                              _CoinColorChip(
                                isWhite: isWhiteCoin,
                                fontSize: layout.badgeFontSize,
                              ),
                              if (isActive) ...[
                                const SizedBox(width: 6),
                                _PulsingTurnBadge(
                                  accentColor: accentColor,
                                  fontSize: layout.badgeFontSize,
                                  label: isComputer ? 'CPU TURN' : 'YOUR TURN',
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$clearedCount/$totalCount',
                                style: TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: layout.bodyFontSize,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              if (pocketedCoins.isNotEmpty ||
                                  (queenStatus == QueenStatus.covered &&
                                      queenHolder == player)) ...[
                                const SizedBox(width: 6),
                                _PocketedCoinsTray(
                                  coins: pocketedCoins,
                                  hasQueen: queenStatus == QueenStatus.covered &&
                                      queenHolder == player,
                                  discSize: (layout.badgeFontSize * 0.78)
                                      .clamp(8.0, 11.0),
                                ),
                              ],
                              if (queenLabel != null) ...[
                                const SizedBox(width: 8),
                                _QueenStatusChip(
                                  isCovered: queenStatus == QueenStatus.covered,
                                  label: queenLabel,
                                  fontSize: layout.badgeFontSize,
                                ),
                              ] else if (isActive) ...[
                                const SizedBox(width: 8),
                                _LiveShotHint(
                                  fontSize: layout.bodyFontSize,
                                  accentColor: accentColor,
                                  fallbackTicker: isTeam && partnerName != null
                                      ? 'Partner: $partnerName'
                                      : lastAction,
                                  isComputerTurn: isComputer,
                                ),
                              ] else if (isTeam && partnerName != null) ...[
                                const SizedBox(width: 8),
                                Text(
                                  'Next: $partnerName',
                                  style: TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: layout.bodyFontSize * 0.9,
                                    fontWeight: FontWeight.w600,
                                    height: 1.05,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (isActive && queenLabel != null)
                        Flexible(
                          child: Text(
                            lastAction,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: layout.bodyFontSize * 0.86,
                              fontWeight: FontWeight.w600,
                              height: 1.08,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  width: (layout.availableWidth * 0.018).clamp(5.0, 12.0),
                ),
                _DualScoreBlock(
                  ownScore: ownScore,
                  opponentShortName: oppShortName,
                  opponentScore: opponentScore,
                  accentColor: accentColor,
                  scoreFontSize: layout.scoreFontSize,
                  opponentFontSize: layout.bodyFontSize,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CoinColorChip extends StatelessWidget {
  const _CoinColorChip({
    required this.isWhite,
    required this.fontSize,
  });

  final bool isWhite;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final dotSize = (fontSize * 0.85).clamp(11.0, 16.0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppTheme.backgroundDark.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.hudBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: dotSize,
            height: dotSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isWhite
                  ? AppTheme.player1Accent
                  : const Color(0xFF1A2029),
              border: Border.all(
                color: isWhite
                    ? const Color(0xFF8C6B3F)
                    : AppTheme.player2Accent,
                width: 1.3,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            isWhite ? 'White' : 'Black',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              height: 1.05,
            ),
          ),
        ],
      ),
    );
  }
}

class _QueenStatusChip extends StatelessWidget {
  const _QueenStatusChip({
    required this.isCovered,
    required this.label,
    required this.fontSize,
  });

  final bool isCovered;
  final String label;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final fgColor =
        isCovered ? AppTheme.queenGold : const Color(0xFFFF8A96);
    final borderColor = isCovered ? AppTheme.queenGold : AppTheme.queenRed;
    final bgColor = borderColor.withValues(alpha: 0.20);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor, width: 1.1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.workspace_premium_rounded,
            size: fontSize,
            color: fgColor,
          ),
          const SizedBox(width: 3),
          Text(
            label,
            style: TextStyle(
              color: fgColor,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              height: 1.05,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact mini coin strip showing coins pocketed & covered Queen inside the HUD.
class _PocketedCoinsTray extends StatelessWidget {
  const _PocketedCoinsTray({
    required this.coins,
    required this.hasQueen,
    required this.discSize,
  });

  final List<CoinType> coins;
  final bool hasQueen;
  final double discSize;

  @override
  Widget build(BuildContext context) {
    final visibleCoins = coins.length <= 9 ? coins : coins.sublist(coins.length - 9);
    return Row(
      key: const ValueKey<String>('hud_pocketed_tray'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < visibleCoins.length; i++)
          Transform.translate(
            offset: Offset(i == 0 ? 0 : -discSize * 0.22 * i, 0),
            child: Container(
              width: discSize,
              height: discSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: visibleCoins[i] == CoinType.white
                    ? AppTheme.player1Accent
                    : const Color(0xFF1F2733),
                border: Border.all(
                  color: visibleCoins[i] == CoinType.white
                      ? const Color(0xFF8C6B3F)
                      : AppTheme.player2Accent,
                  width: 1.0,
                ),
              ),
            ),
          ),
        if (hasQueen) ...[
          if (visibleCoins.isNotEmpty) const SizedBox(width: 2),
          Container(
            width: discSize + 1.5,
            height: discSize + 1.5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppTheme.queenRed,
              border: Border.all(color: AppTheme.queenGold, width: 1.1),
            ),
          ),
        ],
      ],
    );
  }
}

/// Compact live aim / last-action ticker under the active player's panel.
class _LiveShotHint extends ConsumerWidget {
  const _LiveShotHint({
    required this.fontSize,
    required this.accentColor,
    required this.fallbackTicker,
    this.isComputerTurn = false,
  });

  final double fontSize;
  final Color accentColor;
  final String fallbackTicker;
  final bool isComputerTurn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isValid = ref.watch(
      turnManagerProvider.select((s) => s.isStrikerPlacementValid),
    );
    final phase = ref.watch(turnPhaseProvider);
    final isCanceling = ref.watch(
      turnManagerProvider.select((s) => s.isCancelingAim),
    );
    final aimPower = ref.watch(
      turnManagerProvider.select((s) => s.aimPower),
    );

    final String text;
    final Color color;

    if (isComputerTurn && phase != TurnPhase.moving) {
      if (phase == TurnPhase.aiming) {
        text = 'Computer aiming ${(aimPower * 100).round()}%';
        color = AppTheme.validGlow;
      } else {
        text = 'Computer planning shot...';
        color = AppTheme.strikerRim;
      }
    } else if (!isValid) {
      text = 'Move striker';
      color = AppTheme.foulRed;
    } else if (phase == TurnPhase.aiming) {
      if (isCanceling) {
        text = 'Cancel shot';
        color = AppTheme.foulRed;
      } else {
        text = 'Power ${(aimPower * 100).round()}%';
        color = AppTheme.validGlow;
      }
    } else if (phase == TurnPhase.moving) {
      text = 'Rolling...';
      color = AppTheme.queenGold;
    } else {
      text = fallbackTicker;
      color = AppTheme.textSecondary;
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 165),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontSize: fontSize * 0.9,
          fontWeight: FontWeight.w700,
          height: 1.05,
        ),
      ),
    );
  }
}

class _PulsingTurnBadge extends StatefulWidget {
  const _PulsingTurnBadge({
    required this.accentColor,
    required this.fontSize,
    this.label = 'YOUR TURN',
  });

  final Color accentColor;
  final double fontSize;
  final String label;

  @override
  State<_PulsingTurnBadge> createState() => _PulsingTurnBadgeState();
}

class _PulsingTurnBadgeState extends State<_PulsingTurnBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.65, end: 1.0).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
      ),
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.96, end: 1.04).animate(
          CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: widget.accentColor.withValues(alpha: 0.22),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: widget.accentColor.withValues(alpha: 0.9),
              width: 1.1,
            ),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              color: widget.accentColor,
              fontSize: widget.fontSize,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
              height: 1.05,
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular 30s countdown ring around the player's avatar chip.
///
/// Rebuilds only when [TurnTimer.timeLeft] (whole seconds) or
/// [TurnTimer.isRunning] changes, smoothly animating critical pulse below 5s.
class _AvatarCountdownRing extends StatefulWidget {
  const _AvatarCountdownRing({
    required this.size,
    required this.isWhite,
    required this.isActive,
    required this.timerEnabled,
    required this.timer,
    required this.timerFontSize,
    required this.orangeColor,
  });

  final double size;
  final bool isWhite;
  final bool isActive;
  final bool timerEnabled;
  final TurnTimer timer;
  final double timerFontSize;
  final Color orangeColor;

  @override
  State<_AvatarCountdownRing> createState() => _AvatarCountdownRingState();
}

class _AvatarCountdownRingState extends State<_AvatarCountdownRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    widget.timer.timeLeft.addListener(_onTimerChanged);
    widget.timer.isRunning.addListener(_onTimerChanged);
    _syncPulse();
  }

  @override
  void didUpdateWidget(_AvatarCountdownRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.timer != widget.timer) {
      oldWidget.timer.timeLeft.removeListener(_onTimerChanged);
      oldWidget.timer.isRunning.removeListener(_onTimerChanged);
      widget.timer.timeLeft.addListener(_onTimerChanged);
      widget.timer.isRunning.addListener(_onTimerChanged);
    }
    if (oldWidget.isActive != widget.isActive ||
        oldWidget.timerEnabled != widget.timerEnabled) {
      _syncPulse();
    }
  }

  @override
  void dispose() {
    widget.timer.timeLeft.removeListener(_onTimerChanged);
    widget.timer.isRunning.removeListener(_onTimerChanged);
    _pulseController.dispose();
    super.dispose();
  }

  void _onTimerChanged() {
    if (mounted) _syncPulse();
  }

  void _syncPulse() {
    final seconds = widget.timer.timeLeft.value;
    final running = widget.timer.isRunning.value;
    final shouldPulse =
        widget.isActive &&
        widget.timerEnabled &&
        running &&
        seconds < GameConstants.criticalTimeThreshold &&
        seconds > 0;
    if (shouldPulse && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    } else if (!shouldPulse && _pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.value = 0.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive || !widget.timerEnabled) {
      return _CoinAvatarDisc(size: widget.size, isWhite: widget.isWhite);
    }

    return ValueListenableBuilder<bool>(
      valueListenable: widget.timer.isRunning,
      builder: (context, isRunning, _) {
        return ValueListenableBuilder<int>(
          valueListenable: widget.timer.timeLeft,
          builder: (context, secondsLeft, _) {
            final Color ringColor;
            if (secondsLeft > GameConstants.lowTimeThreshold) {
              ringColor = AppTheme.validGlow;
            } else if (secondsLeft >= GameConstants.criticalTimeThreshold) {
              ringColor = widget.orangeColor;
            } else {
              ringColor = AppTheme.foulRed;
            }

            final progress =
                (secondsLeft / GameConstants.turnTimeSeconds).clamp(0.0, 1.0);

            return ScaleTransition(
              scale: Tween<double>(begin: 1.0, end: 1.10).animate(
                CurvedAnimation(
                  parent: _pulseController,
                  curve: Curves.easeInOut,
                ),
              ),
              child: SizedBox(
                width: widget.size,
                height: widget.size,
                child: CustomPaint(
                  painter: _CountdownRingPainter(
                    progress: progress,
                    ringColor: ringColor,
                    trackColor: AppTheme.hudBorder,
                  ),
                  child: Center(
                    child: Container(
                      width: widget.size * 0.74,
                      height: widget.size * 0.74,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.backgroundDark.withValues(alpha: 0.90),
                        border: Border.all(
                          color: widget.isWhite
                              ? AppTheme.player1Accent.withValues(alpha: 0.45)
                              : AppTheme.player2Accent.withValues(alpha: 0.45),
                          width: 1.2,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$secondsLeft',
                        style: TextStyle(
                          color: isRunning
                              ? ringColor
                              : AppTheme.textSecondary,
                          fontSize: widget.timerFontSize,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _CountdownRingPainter extends CustomPainter {
  const _CountdownRingPainter({
    required this.progress,
    required this.ringColor,
    required this.trackColor,
  });

  final double progress;
  final Color ringColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    const strokeWidth = 4.0;
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2.0;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = trackColor.withValues(alpha: 0.55);

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = ringColor;

    canvas.drawCircle(center, radius, trackPaint);
    if (progress > 0.0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_CountdownRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.ringColor != ringColor ||
      oldDelegate.trackColor != trackColor;
}

class _CoinAvatarDisc extends StatelessWidget {
  const _CoinAvatarDisc({
    required this.size,
    required this.isWhite,
  });

  final double size;
  final bool isWhite;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.3, -0.3),
          colors: isWhite
              ? const [Color(0xFFFFFDF8), Color(0xFFE7CE9C), Color(0xFFB38E56)]
              : const [Color(0xFF475161), Color(0xFF1F242E), Color(0xFF0A0D12)],
        ),
        border: Border.all(
          color: AppTheme.hudBorder,
          width: 1.5,
        ),
      ),
      child: Center(
        child: Container(
          width: size * 0.48,
          height: size * 0.48,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: isWhite
                  ? const Color(0x668C6B3F)
                  : const Color(0x667E8CA0),
              width: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}

/// Displays the player's own animated score prominently alongside the
/// opponent's score so both players read both totals from their own side.
class _DualScoreBlock extends StatelessWidget {
  const _DualScoreBlock({
    required this.ownScore,
    required this.opponentShortName,
    required this.opponentScore,
    required this.accentColor,
    required this.scoreFontSize,
    required this.opponentFontSize,
  });

  final int ownScore;
  final String opponentShortName;
  final int opponentScore;
  final Color accentColor;
  final double scoreFontSize;
  final double opponentFontSize;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<int>(
            tween: IntTween(begin: 0, end: ownScore),
            duration: const Duration(
              milliseconds: GameConstants.scoreCountDurationMs,
            ),
            builder: (context, value, _) {
              return Text(
                '$value',
                style: TextStyle(
                  color: accentColor,
                  fontSize: scoreFontSize,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  height: 1.0,
                ),
              );
            },
          ),
          const SizedBox(height: 2),
          Text(
            '$opponentShortName: $opponentScore',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: opponentFontSize,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
              height: 1.05,
            ),
          ),
        ],
      ),
    );
  }
}

/// Short center toast banner announcing shot outcomes, fouls, Queen status, and
/// turn switches, rotated toward the addressed player and fading after 1.2s.
class TurnChangeBanner extends ConsumerWidget {
  const TurnChangeBanner({
    super.key,
    required this.layout,
  });

  final BoardLayoutMetrics layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bannerSeq = ref.watch(
      turnManagerProvider.select((s) => s.turnBannerSeq),
    );
    final isGameOver = ref.watch(isGameOverProvider);
    final gameMode = ref.watch(gameModeProvider);

    if (bannerSeq == 0 || isGameOver) {
      return const SizedBox.shrink();
    }

    final state = ref.read(turnManagerProvider);
    final primary = state.primaryBanner;
    if (primary == null) {
      return const SizedBox.shrink();
    }

    final subText = state.secondaryBanners.isEmpty
        ? null
        : state.secondaryBanners.map((b) => b.message).join(' • ');

    return _AnimatedTurnBannerCard(
      key: ValueKey<int>(bannerSeq),
      layout: layout,
      banner: primary,
      subMessage: subText,
      rotateForPlayer2: gameMode != GameMode.vsComputer,
    );
  }
}

class _AnimatedTurnBannerCard extends StatefulWidget {
  const _AnimatedTurnBannerCard({
    super.key,
    required this.layout,
    required this.banner,
    required this.subMessage,
    required this.rotateForPlayer2,
  });

  final BoardLayoutMetrics layout;
  final OutcomeBanner banner;
  final String? subMessage;
  final bool rotateForPlayer2;

  @override
  State<_AnimatedTurnBannerCard> createState() =>
      _AnimatedTurnBannerCardState();
}

class _AnimatedTurnBannerCardState extends State<_AnimatedTurnBannerCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(
        milliseconds: GameConstants.turnBannerDurationMs,
      ),
    );
    _opacity = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 16,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 56,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 28,
      ),
    ]).animate(_controller);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color _accentFor(BannerKind kind, PlayerId target) {
    switch (kind) {
      case BannerKind.foul:
      case BannerKind.timeout:
        return AppTheme.foulRed;
      case BannerKind.queenCovered:
      case BannerKind.queenPending:
      case BannerKind.queenReturned:
        return AppTheme.queenGold;
      case BannerKind.extraTurn:
        return AppTheme.validGlow;
      case BannerKind.turnSwitched:
      case BannerKind.coinReturned:
        return target == PlayerId.player1
            ? AppTheme.player1Accent
            : AppTheme.player2Accent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final banner = widget.banner;
    final accentColor = _accentFor(banner.kind, banner.targetPlayer);

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _opacity,
        builder: (context, child) {
          if (_opacity.value <= 0.01) {
            return const SizedBox.shrink();
          }
          return Opacity(
            opacity: _opacity.value,
            child: child,
          );
        },
        child: Transform.rotate(
          angle: (widget.rotateForPlayer2 &&
                  banner.targetPlayer == PlayerId.player2)
              ? math.pi
              : 0.0,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: widget.layout.boardSize * 0.86,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.backgroundDark.withValues(alpha: 0.90),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: accentColor.withValues(alpha: 0.92),
                  width: 1.6,
                ),
                boxShadow: [
                  BoxShadow(
                    color: accentColor.withValues(alpha: 0.25),
                    blurRadius: 16,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    banner.message,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: widget.layout.titleFontSize,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                  if (widget.subMessage != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      widget.subMessage!,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.queenGold,
                        fontSize: widget.layout.bodyFontSize * 0.92,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
