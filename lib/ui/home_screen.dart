import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';
import 'package:carrom_game/game/logic/turn_manager.dart';
import 'package:carrom_game/ui/game_screen.dart';
import 'package:carrom_game/ui/leaderboard_screen.dart';
import 'package:carrom_game/ui/profile_screen.dart';
import 'package:carrom_game/ui/settings_screen.dart';
import 'package:carrom_game/ui/widgets/menu_button.dart';
import 'package:carrom_game/ui/widgets/profile_avatar_badge.dart';

/// Home screen displaying the top bar, animated Logo 1 hero, thumb-zone actions,
/// and footer.
///
/// Layout zones:
/// - Top bar (SafeArea, 24dp L/R): Top-left User Profile pill (opens quick
///   popover with Sound, Vibration, separate User Profile, and Settings & Rules)
///   vs Top-right ONLY borderless Logout / Exit button.
/// - Center hero (with generous spacing): Animated Logo 1 crest + CARROM title.
/// - Lower-middle thumb zone: Primary `Start Game` (opens prefilled Player 1
///   Current User & Player 2 modal) + `Leaderboard`.
/// - Footer: App version label inside SafeArea.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with TickerProviderStateMixin {
  late final AnimationController _bgController;
  late final AnimationController _logoController;

  @override
  void initState() {
    super.initState();
    _bgController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: GameConstants.homeBgDriftSeconds),
    )..repeat();

    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: GameConstants.homeLogoPulseMs),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _bgController.dispose();
    _logoController.dispose();
    super.dispose();
  }

  void _triggerLightHaptic() {
    if (ref.read(settingsProvider).vibrationEnabled) {
      HapticFeedback.lightImpact();
    }
  }

  Future<void> _openProfilePopover() async {
    _triggerLightHaptic();
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black54,
      builder: (dialogCtx) => _ProfileQuickPopover(
        onOpenProfile: () {
          Navigator.of(dialogCtx).pop();
          _openProfileScreen();
        },
        onOpenSettings: () {
          Navigator.of(dialogCtx).pop();
          _openSettings();
        },
      ),
    );
  }

  void _openProfileScreen() {
    Navigator.of(context).push(
      _smoothRoute(const ProfileScreen()),
    );
  }

  void _openSettings() {
    Navigator.of(context).push(
      _smoothRoute(const SettingsScreen()),
    );
  }

  void _openLeaderboard() {
    Navigator.of(context).push(
      _smoothRoute(const LeaderboardScreen()),
    );
  }

  Future<void> _openPlayerSetupAndStart() async {
    final settings = ref.read(settingsProvider);
    final chosenMode = await showDialog<GameMode>(
      context: context,
      builder: (dialogCtx) => _PlayerSetupDialog(
        initialGameMode: settings.preferredGameMode,
        initialPlayer1Name: settings.player1Name,
        initialPlayer2Name: settings.player2Name,
        initialTeam1PartnerName: settings.team1PartnerName,
        initialTeam2Player1Name: settings.team2Player1Name,
        initialTeam2Player2Name: settings.team2Player2Name,
        equippedTrophy: settings.equippedProfileIcon,
        onConfirm: (
          selectedMode,
          p1Name,
          p2Name,
          t1PartnerName,
          t2P1Name,
          t2P2Name,
        ) {
          final notifier = ref.read(settingsProvider.notifier);
          notifier.setPreferredGameMode(selectedMode);
          notifier.setPlayer1Name(p1Name);
          if (selectedMode == GameMode.twoPlayer) {
            notifier.setPlayer2Name(p2Name);
          } else if (selectedMode == GameMode.team) {
            notifier.setTeam1PartnerName(t1PartnerName);
            notifier.setTeam2Player1Name(t2P1Name);
            notifier.setTeam2Player2Name(t2P2Name);
          }
          Navigator.of(dialogCtx).pop(selectedMode);
        },
      ),
    );

    if (chosenMode != null && mounted) {
      ref.read(turnManagerProvider.notifier).resetMatch(
            swapColorsAndBreaker: false,
            gameMode: chosenMode,
          );
      Navigator.of(context).push(
        _smoothRoute(const GameScreen()),
      );
    }
  }

  PageRoute<void> _smoothRoute(Widget page) {
    return PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.32),
              radius: 1.15,
              colors: [
                AppTheme.frameMid,
                AppTheme.backgroundGlow,
                AppTheme.backgroundDark,
              ],
            ),
          ),
          child: Stack(
            children: [
              // Animated stylized board & slow-drifting coins in RepaintBoundary.
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _bgController,
                      builder: (context, _) {
                        return CustomPaint(
                          painter: _DriftingCarromBackdropPainter(
                            progress: _bgController.value,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final w = constraints.maxWidth;
                    final h = constraints.maxHeight;
                    final compact = h < 660;
                    final titleSize = (w * 0.112).clamp(34.0, 48.0);
                    final logoSize = compact ? 88.0 : (h * 0.145).clamp(92.0, 118.0);

                    return SingleChildScrollView(
                      padding: EdgeInsets.symmetric(
                        horizontal: GameConstants.space24,
                        vertical: compact
                            ? GameConstants.space8
                            : GameConstants.space12,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: math.max(
                            0.0,
                            h -
                                (compact
                                    ? GameConstants.space16
                                    : GameConstants.space24),
                          ),
                        ),
                        child: IntrinsicHeight(
                          child: Column(
                            children: [
                              // Top bar: Left = User Profile, Right = ONLY borderless Exit icon
                              _HomeTopBar(
                                player1Name: settings.player1Name,
                                stage: settings.currentStage,
                                totalWins: settings.totalWins,
                                equippedTrophy: settings.equippedProfileIcon,
                                equippedFrame: settings.equippedProfileFrame,
                                maxLeftWidth: math.max(140.0, w - 120.0),
                                onProfileTap: _openProfilePopover,
                                onExitTap: () {
                                  _triggerLightHaptic();
                                  SystemNavigator.pop();
                                },
                              ),
                              // Sufficient open space separating top bar & Logo 1 hero.
                              SizedBox(
                                height: compact
                                    ? GameConstants.space24
                                    : math.max(36.0, h * 0.065),
                              ),
                              _AnimatedCarromLogo(
                                animation: _logoController,
                                logoSize: logoSize,
                                titleSize: titleSize,
                              ),
                              const Spacer(),
                              SizedBox(
                                height: compact
                                    ? GameConstants.space24
                                    : GameConstants.space24 + GameConstants.space8,
                              ),
                              // Thumb-zone lower-middle menu stack (equal width, 12dp gap).
                              Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: GameConstants.homeMaxContentWidthDp,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      MenuButton(
                                        key: const ValueKey<String>(
                                          'home_start_game_btn',
                                        ),
                                        label: 'Start Game',
                                        icon: Icons.play_arrow_rounded,
                                        trailingBadge: '3 MODES',
                                        semanticLabel: 'Start Game',
                                        isPrimary: true,
                                        height: compact
                                            ? GameConstants.menuSecondaryButtonHeightDp
                                            : GameConstants.menuPrimaryButtonHeightDp,
                                        onPressed: _openPlayerSetupAndStart,
                                      ),
                                      const SizedBox(height: GameConstants.space12),
                                      MenuButton(
                                        key: const ValueKey<String>(
                                          'home_leaderboard_btn',
                                        ),
                                        label: 'Leaderboard',
                                        icon: Icons.leaderboard_rounded,
                                        semanticLabel: 'Leaderboard',
                                        height: compact
                                            ? GameConstants.menuSmallButtonHeightDp
                                            : GameConstants.menuSecondaryButtonHeightDp,
                                        onPressed: _openLeaderboard,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              SizedBox(
                                height: compact
                                    ? GameConstants.space16
                                    : math.max(24.0, h * 0.055),
                              ),
                              const Text(
                                '${GameConstants.appVersionLabel} • Rules inside Settings',
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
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
      ),
    );
  }
}

class _HomeTopBar extends StatelessWidget {
  const _HomeTopBar({
    required this.player1Name,
    required this.stage,
    required this.totalWins,
    required this.equippedTrophy,
    this.equippedFrame,
    required this.maxLeftWidth,
    required this.onProfileTap,
    required this.onExitTap,
  });

  final String player1Name;
  final ProfileTrophy stage;
  final int totalWins;
  final ProfileTrophy equippedTrophy;
  final ProfileFrameStyle? equippedFrame;
  final double maxLeftWidth;
  final VoidCallback onProfileTap;
  final VoidCallback onExitTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxLeftWidth),
            child: Semantics(
              button: true,
              label: 'User Profile Menu',
              child: Material(
                color: AppTheme.hudSurface.withValues(alpha: 0.94),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    GameConstants.space24,
                  ),
                  side: BorderSide(
                    color: AppTheme.queenGold.withValues(alpha: 0.58),
                    width: 1.4,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const ValueKey<String>('home_profile_btn'),
                  onTap: onProfileTap,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: GameConstants.minTouchTargetDp,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        GameConstants.space4 + 1,
                        GameConstants.space4,
                        GameConstants.space12,
                        GameConstants.space4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ProfileAvatarBadge(
                            trophy: equippedTrophy,
                            frame: equippedFrame,
                            size: 38,
                            selected: true,
                            borderWidth: 1.6,
                          ),
                          const SizedBox(width: GameConstants.space8),
                          Flexible(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  player1Name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    height: 1.15,
                                  ),
                                ),
                                Text(
                                  '${stage.stageLabel} • ${totalWins}W ▾',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppTheme.queenGold,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    height: 1.15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: GameConstants.space16),
        Semantics(
          button: true,
          label: 'Exit Game',
          child: IconButton(
            key: const ValueKey<String>('home_exit_btn'),
            tooltip: 'Exit Game',
            onPressed: onExitTap,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(
              minWidth: GameConstants.minTouchTargetDp,
              minHeight: GameConstants.minTouchTargetDp,
            ),
            icon: const Icon(
              Icons.exit_to_app_rounded,
              color: AppTheme.foulRed,
              size: GameConstants.menuIconSizeDp,
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileQuickPopover extends ConsumerWidget {
  const _ProfileQuickPopover({
    required this.onOpenProfile,
    required this.onOpenSettings,
  });

  final VoidCallback onOpenProfile;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

    return Align(
      alignment: Alignment.topLeft,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            GameConstants.space24,
            GameConstants.minTouchTargetDp + GameConstants.space16,
            GameConstants.space24,
            GameConstants.space16,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 312),
            child: Material(
              color: AppTheme.hudSurface,
              elevation: 18,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  GameConstants.menuButtonRadiusDp,
                ),
                side: BorderSide(
                  color: AppTheme.queenGold.withValues(alpha: 0.65),
                  width: 1.5,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(GameConstants.space12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(
                        left: GameConstants.space4,
                        bottom: GameConstants.space8,
                      ),
                      child: Text(
                        '${settings.player1Name} • ${settings.totalWins} Wins',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.queenGold,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _PopoverToggleTile(
                      key: const ValueKey<String>('popover_sound_toggle'),
                      icon: Icons.volume_up_rounded,
                      label: 'Sound Effects',
                      value: settings.soundEnabled,
                      onChanged: (v) {
                        if (settings.vibrationEnabled) {
                          HapticFeedback.selectionClick();
                        }
                        notifier.setSoundEnabled(v);
                      },
                    ),
                    const SizedBox(height: GameConstants.space8),
                    _PopoverToggleTile(
                      key: const ValueKey<String>('popover_vibration_toggle'),
                      icon: Icons.vibration_rounded,
                      label: 'Vibration & Haptics',
                      value: settings.vibrationEnabled,
                      onChanged: (v) {
                        if (v) HapticFeedback.lightImpact();
                        notifier.setVibrationEnabled(v);
                      },
                    ),
                    const SizedBox(height: GameConstants.space8),
                    Visibility(
                      visible: GameConstants.showProfileOptionInPopover,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _PopoverNavTile(
                            key: const ValueKey<String>(
                              'popover_profile_settings',
                            ),
                            icon: Icons.person_rounded,
                            label: 'User Profile & Trophies',
                            highlight: true,
                            onTap: onOpenProfile,
                          ),
                          const SizedBox(height: GameConstants.space8),
                        ],
                      ),
                    ),
                    _PopoverNavTile(
                      key: const ValueKey<String>('popover_all_settings'),
                      icon: Icons.settings_rounded,
                      label: 'All Settings & Rules',
                      onTap: onOpenSettings,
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

class _PopoverToggleTile extends StatelessWidget {
  const _PopoverToggleTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.backgroundDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppTheme.hudBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: GameConstants.space12,
        ),
        value: value,
        onChanged: onChanged,
        activeThumbColor: AppTheme.queenGold,
        activeTrackColor: AppTheme.queenGold.withValues(alpha: 0.35),
        secondary: Icon(
          icon,
          size: GameConstants.menuIconSizeDp,
          color: value ? AppTheme.queenGold : AppTheme.textSecondary,
        ),
        title: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _PopoverNavTile extends StatelessWidget {
  const _PopoverNavTile({
    super.key,
    required this.icon,
    required this.label,
    this.highlight = false,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool highlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.backgroundDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: highlight
              ? AppTheme.queenGold.withValues(alpha: 0.45)
              : AppTheme.hudBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: GameConstants.minTouchTargetDp,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: GameConstants.space12,
              vertical: GameConstants.space8,
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: GameConstants.menuIconSizeDp,
                  color: highlight
                      ? AppTheme.player1Accent
                      : AppTheme.textSecondary,
                ),
                const SizedBox(width: GameConstants.space12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.queenGold,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PlayerSetupDialog extends StatefulWidget {
  const _PlayerSetupDialog({
    required this.initialGameMode,
    required this.initialPlayer1Name,
    required this.initialPlayer2Name,
    required this.initialTeam1PartnerName,
    required this.initialTeam2Player1Name,
    required this.initialTeam2Player2Name,
    required this.equippedTrophy,
    required this.onConfirm,
  });

  final GameMode initialGameMode;
  final String initialPlayer1Name;
  final String initialPlayer2Name;
  final String initialTeam1PartnerName;
  final String initialTeam2Player1Name;
  final String initialTeam2Player2Name;
  final ProfileTrophy equippedTrophy;
  final void Function(
    GameMode mode,
    String p1Name,
    String p2Name,
    String t1PartnerName,
    String t2P1Name,
    String t2P2Name,
  ) onConfirm;

  @override
  State<_PlayerSetupDialog> createState() => _PlayerSetupDialogState();
}

class _PlayerSetupDialogState extends State<_PlayerSetupDialog> {
  late GameMode _selectedMode;
  late final TextEditingController _p1Controller;
  late final TextEditingController _p2Controller;
  late final TextEditingController _t1PartnerController;
  late final TextEditingController _t2P1Controller;
  late final TextEditingController _t2P2Controller;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _selectedMode = widget.initialGameMode;
    _p1Controller = TextEditingController(text: widget.initialPlayer1Name);
    _p2Controller = TextEditingController(text: widget.initialPlayer2Name);
    _t1PartnerController = TextEditingController(
      text: widget.initialTeam1PartnerName,
    );
    _t2P1Controller = TextEditingController(
      text: widget.initialTeam2Player1Name,
    );
    _t2P2Controller = TextEditingController(
      text: widget.initialTeam2Player2Name,
    );
  }

  @override
  void dispose() {
    _p1Controller.dispose();
    _p2Controller.dispose();
    _t1PartnerController.dispose();
    _t2P1Controller.dispose();
    _t2P2Controller.dispose();
    super.dispose();
  }

  void _onModeSelected(GameMode mode) {
    if (_selectedMode == mode) return;
    setState(() {
      _selectedMode = mode;
      _validationError = null;
    });
  }

  void _clearValidation() {
    if (_validationError != null) {
      setState(() => _validationError = null);
    } else if (_selectedMode == GameMode.team) {
      // Refresh live turn-order preview chips as names change.
      setState(() {});
    }
  }

  String _previewLabel(TextEditingController c, String fallback) {
    final t = c.text.trim();
    return t.isEmpty ? fallback : t;
  }

  void _validateAndConfirm() {
    final p1 = _p1Controller.text.trim();
    final p2 = _p2Controller.text.trim();
    final t1Partner = _t1PartnerController.text.trim();
    final t2P1 = _t2P1Controller.text.trim();
    final t2P2 = _t2P2Controller.text.trim();

    if (p1.isEmpty) {
      setState(() => _validationError = 'Please enter Player 1 name.');
      return;
    }

    switch (_selectedMode) {
      case GameMode.vsComputer:
        if (p1.toLowerCase() ==
            GameConstants.computerPlayerName.toLowerCase()) {
          setState(
            () => _validationError = 'Player 1 cannot be named "Computer".',
          );
          return;
        }
      case GameMode.twoPlayer:
        if (p2.isEmpty) {
          setState(() => _validationError = 'Please enter Player 2 name.');
          return;
        }
        if (p1.toLowerCase() == p2.toLowerCase()) {
          setState(
            () => _validationError = 'Both player names must be unique.',
          );
          return;
        }
      case GameMode.team:
        if (t1Partner.isEmpty || t2P1.isEmpty || t2P2.isEmpty) {
          setState(
            () => _validationError = 'Enter all 4 player names for Team mode.',
          );
          return;
        }
        final unique = {
          p1.toLowerCase(),
          t1Partner.toLowerCase(),
          t2P1.toLowerCase(),
          t2P2.toLowerCase(),
        };
        if (unique.length < 4) {
          setState(
            () => _validationError = 'All 4 team player names must be unique.',
          );
          return;
        }
    }

    widget.onConfirm(_selectedMode, p1, p2, t1Partner, t2P1, t2P2);
  }

  @override
  Widget build(BuildContext context) {
    final isComputer = _selectedMode == GameMode.vsComputer;
    final isTeam = _selectedMode == GameMode.team;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: GameConstants.space24,
        vertical: GameConstants.space16,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 372),
        child: Container(
          padding: const EdgeInsets.all(GameConstants.space24 - 4),
          decoration: BoxDecoration(
            color: AppTheme.hudSurface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppTheme.queenGold.withValues(alpha: 0.72),
              width: 1.5,
            ),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ProfileAvatarBadge(
                      trophy: widget.equippedTrophy,
                      size: 40,
                      selected: true,
                    ),
                    const SizedBox(width: GameConstants.space12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Match Setup',
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Choose Computer, 2 Players, or Team (2v2)',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: GameConstants.space12 + 2),
                Row(
                  children: [
                    Expanded(
                      child: _ModeOptionCard(
                        key: const ValueKey<String>('mode_vs_computer_btn'),
                        icon: Icons.computer_rounded,
                        title: 'Computer',
                        subtitle: 'You vs CPU',
                        selected: isComputer,
                        accent: AppTheme.strikerRim,
                        onTap: () => _onModeSelected(GameMode.vsComputer),
                      ),
                    ),
                    const SizedBox(width: GameConstants.space8),
                    Expanded(
                      child: _ModeOptionCard(
                        key: const ValueKey<String>('mode_two_player_btn'),
                        icon: Icons.people_alt_rounded,
                        title: '2 Players',
                        subtitle: '1v1 Local',
                        selected: _selectedMode == GameMode.twoPlayer,
                        accent: AppTheme.queenGold,
                        onTap: () => _onModeSelected(GameMode.twoPlayer),
                      ),
                    ),
                    const SizedBox(width: GameConstants.space8),
                    Expanded(
                      child: _ModeOptionCard(
                        key: const ValueKey<String>('mode_team_btn'),
                        icon: Icons.groups_rounded,
                        title: 'Team 2v2',
                        subtitle: '2v2 Sequence',
                        selected: isTeam,
                        accent: AppTheme.validGlow,
                        onTap: () => _onModeSelected(GameMode.team),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: GameConstants.space12),
                if (isTeam) ...[
                  _TeamGroupCard(
                    title: 'Team 1 • White (Side 1)',
                    accent: AppTheme.player1Accent,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _DialogNameField(
                              fieldKey: const ValueKey<String>(
                                'setup_p1_field',
                              ),
                              label: 'Turn 1 • User',
                              controller: _p1Controller,
                              accent: AppTheme.queenGold,
                              textInputAction: TextInputAction.next,
                              onChanged: (_) => _clearValidation(),
                            ),
                          ),
                          const SizedBox(width: GameConstants.space8),
                          Expanded(
                            child: _DialogNameField(
                              fieldKey: const ValueKey<String>(
                                'setup_t1_p2_field',
                              ),
                              label: 'Turn 3 • Partner',
                              controller: _t1PartnerController,
                              accent: AppTheme.player1Accent,
                              textInputAction: TextInputAction.next,
                              onChanged: (_) => _clearValidation(),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: GameConstants.space8 + 2),
                  _TeamGroupCard(
                    title: 'Team 2 • Black (Side 2)',
                    accent: AppTheme.player2Accent,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _DialogNameField(
                              fieldKey: const ValueKey<String>(
                                'setup_t2_p1_field',
                              ),
                              label: 'Turn 2 • Player',
                              controller: _t2P1Controller,
                              accent: AppTheme.player2Accent,
                              textInputAction: TextInputAction.next,
                              onChanged: (_) => _clearValidation(),
                            ),
                          ),
                          const SizedBox(width: GameConstants.space8),
                          Expanded(
                            child: _DialogNameField(
                              fieldKey: const ValueKey<String>(
                                'setup_t2_p2_field',
                              ),
                              label: 'Turn 4 • Partner',
                              controller: _t2P2Controller,
                              accent: AppTheme.player2Accent,
                              textInputAction: TextInputAction.done,
                              onChanged: (_) => _clearValidation(),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: GameConstants.space8 + 2),
                  Container(
                    key: const ValueKey<String>('setup_team_sequence_preview'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: GameConstants.space12,
                      vertical: GameConstants.space8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundDark,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.validGlow.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Turn Sequence (1 by 1)',
                          style: TextStyle(
                            color: AppTheme.validGlow,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '1. ${_previewLabel(_p1Controller, GameConstants.defaultPlayer1Name)} → '
                          '2. ${_previewLabel(_t2P1Controller, GameConstants.defaultTeam2Player1Name)} → '
                          '3. ${_previewLabel(_t1PartnerController, GameConstants.defaultTeam1PartnerName)} → '
                          '4. ${_previewLabel(_t2P2Controller, GameConstants.defaultTeam2Player2Name)}',
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  _DialogNameField(
                    fieldKey: const ValueKey<String>('setup_p1_field'),
                    label: 'Player 1 (White • Current User)',
                    controller: _p1Controller,
                    accent: AppTheme.queenGold,
                    labelColor: AppTheme.player1Accent,
                    textInputAction:
                        isComputer ? TextInputAction.done : TextInputAction.next,
                    onChanged: (_) => _clearValidation(),
                  ),
                  const SizedBox(height: GameConstants.space12),
                  if (isComputer) ...[
                    const Text(
                      'Player 2 (Black • Computer)',
                      style: TextStyle(
                        color: AppTheme.player2Accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: GameConstants.space4 + 2),
                    Container(
                      key: const ValueKey<String>('setup_computer_card'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: GameConstants.space12,
                        vertical: GameConstants.space12,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.backgroundDark,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.strikerRim.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.computer_rounded,
                            color: AppTheme.strikerRim,
                            size: 20,
                          ),
                          const SizedBox(width: GameConstants.space8),
                          const Expanded(
                            child: Text(
                              GameConstants.computerPlayerName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppTheme.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.strikerRim.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'AUTO',
                              style: TextStyle(
                                color: AppTheme.strikerRim,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else
                    _DialogNameField(
                      fieldKey: const ValueKey<String>('setup_p2_field'),
                      label: 'Player 2 (Black • Real Player)',
                      controller: _p2Controller,
                      accent: AppTheme.player2Accent,
                      labelColor: AppTheme.player2Accent,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => _clearValidation(),
                    ),
                ],
                if (_validationError != null) ...[
                  const SizedBox(height: GameConstants.space12),
                  Container(
                    key: const ValueKey<String>('setup_validation_error'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: GameConstants.space12,
                      vertical: GameConstants.space8,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.foulRed.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppTheme.foulRed.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Text(
                      _validationError!,
                      style: const TextStyle(
                        color: AppTheme.foulRed,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: GameConstants.space16),
                MenuButton(
                  key: const ValueKey<String>('setup_play_direct_btn'),
                  label: 'Play Match',
                  icon: Icons.play_arrow_rounded,
                  isPrimary: true,
                  height: GameConstants.menuSmallButtonHeightDp,
                  onPressed: _validateAndConfirm,
                ),
                const SizedBox(height: GameConstants.space8),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TeamGroupCard extends StatelessWidget {
  const _TeamGroupCard({
    required this.title,
    required this.accent,
    required this.children,
  });

  final String title;
  final Color accent;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(GameConstants.space12),
      decoration: BoxDecoration(
        color: AppTheme.backgroundDark.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: TextStyle(
              color: accent,
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: GameConstants.space8),
          ...children,
        ],
      ),
    );
  }
}

class _DialogNameField extends StatelessWidget {
  const _DialogNameField({
    required this.fieldKey,
    required this.label,
    required this.controller,
    required this.accent,
    required this.textInputAction,
    required this.onChanged,
    this.labelColor,
  });

  final Key fieldKey;
  final String label;
  final TextEditingController controller;
  final Color accent;
  final Color? labelColor;
  final TextInputAction textInputAction;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: labelColor ?? AppTheme.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: GameConstants.space4),
        TextField(
          key: fieldKey,
          controller: controller,
          maxLength: GameConstants.maxPlayerNameLength,
          textInputAction: textInputAction,
          onChanged: onChanged,
          style: const TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w700,
          ),
          decoration: InputDecoration(
            isDense: true,
            counterText: '',
            filled: true,
            fillColor: AppTheme.backgroundDark,
            suffixIcon: Icon(
              Icons.edit_rounded,
              color: accent,
              size: 18,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }
}

class _ModeOptionCard extends StatelessWidget {
  const _ModeOptionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? accent.withValues(alpha: 0.16)
          : AppTheme.backgroundDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? accent : AppTheme.hudBorder,
          width: selected ? 1.6 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: GameConstants.space4 + 2,
            vertical: GameConstants.space8 + 2,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: selected ? accent : AppTheme.textSecondary,
                size: 20,
              ),
              const SizedBox(height: GameConstants.space4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  style: TextStyle(
                    color: selected
                        ? AppTheme.textPrimary
                        : AppTheme.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  subtitle,
                  maxLines: 1,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedCarromLogo extends StatelessWidget {
  const _AnimatedCarromLogo({
    required this.animation,
    required this.logoSize,
    required this.titleSize,
  });

  final Animation<double> animation;
  final double logoSize;
  final double titleSize;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = Curves.easeInOutSine.transform(animation.value);
        final scale = 1.0 + t * 0.032;
        final glowAlpha = 0.22 + t * 0.16;
        return Transform.scale(
          scale: scale,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: logoSize,
                height: logoSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.backgroundDark,
                  border: Border.all(color: AppTheme.queenGold, width: 2.4),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.queenGold.withValues(alpha: glowAlpha),
                      blurRadius: 24,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    GameConstants.appLogoAsset,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => const Center(
                      child: Icon(
                        Icons.adjust_rounded,
                        color: AppTheme.queenRed,
                        size: 40,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: GameConstants.space12),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: ShaderMask(
                  shaderCallback: (rect) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      AppTheme.logoCreamHighlight,
                      AppTheme.queenGold,
                      AppTheme.logoAmberDeep,
                    ],
                  ).createShader(rect),
                  child: Text(
                    'CARROM',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: titleSize,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 5.5,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: GameConstants.space4 + 1),
              const Text(
                '2-PLAYER ONE-DEVICE DUEL',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.8,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DriftingCarromBackdropPainter extends CustomPainter {
  _DriftingCarromBackdropPainter({required this.progress});

  final double progress;

  static final Paint _boardLinePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6
    ..color = AppTheme.boardEdgeWood.withValues(alpha: 0.10);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.44);
    final boardSide = math.min(size.width, size.height) * 0.88;

    final boardRect = Rect.fromCenter(
      center: center,
      width: boardSide,
      height: boardSide,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(boardRect, const Radius.circular(24)),
      _boardLinePaint,
    );
    canvas.drawCircle(center, boardSide * 0.21, _boardLinePaint);
    canvas.drawCircle(center, boardSide * 0.055, _boardLinePaint);

    final angle = progress * 2 * math.pi;
    final discs = [
      (
        x: 0.14 + 0.04 * math.sin(angle),
        y: 0.24 + 0.03 * math.cos(angle),
        r: 14.0,
        color: AppTheme.player1Accent,
      ),
      (
        x: 0.86 + 0.03 * math.cos(angle * 0.8),
        y: 0.34 + 0.04 * math.sin(angle),
        r: 16.0,
        color: AppTheme.queenRed,
      ),
      (
        x: 0.18 + 0.05 * math.cos(angle + 1.2),
        y: 0.86 + 0.03 * math.sin(angle + 0.5),
        r: 15.0,
        color: AppTheme.player2Accent,
      ),
    ];

    for (final d in discs) {
      final pos = Offset(size.width * d.x, size.height * d.y);
      canvas.drawCircle(
        pos,
        d.r,
        Paint()..color = d.color.withValues(alpha: 0.11),
      );
      canvas.drawCircle(
        pos,
        d.r * 0.68,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = d.color.withValues(alpha: 0.19),
      );
    }
  }

  @override
  bool shouldRepaint(_DriftingCarromBackdropPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
