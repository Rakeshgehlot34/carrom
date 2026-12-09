import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/ui/leaderboard_screen.dart';
import 'package:carrom_game/ui/widgets/profile_avatar_badge.dart';

/// Dedicated user profile screen displaying Player 1 identity, career winnings,
/// unlockable profile icons/frames/board themes/striker skins, saved names,
/// head-to-head records, and recent match history.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _namesExpanded = false;
  bool _showAllHistory = false;

  void _showToast(String message, {int durationMs = 1200}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: Duration(milliseconds: durationMs),
        ),
      );
  }

  Future<void> _confirmResetStats(
    GameSettings settings,
    SettingsNotifier notifier,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppTheme.hudSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.hudBorder),
        ),
        title: const Text(
          'Reset Career Winnings?',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: const Text(
          'This resets wins, match history, head-to-head records, skill milestones, and unlocked cosmetics back to defaults.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.foulRed,
              foregroundColor: AppTheme.textPrimary,
            ),
            child: const Text('Reset Stats'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      if (settings.vibrationEnabled) {
        HapticFeedback.mediumImpact();
      }
      notifier.resetProfileStats();
      _showToast('Profile winnings reset to Starter', durationMs: 1400);
    }
  }

  Future<void> _editNameField({
    required GameSettings settings,
    required String dialogTitle,
    required String fieldLabel,
    required String initialValue,
    required ValueChanged<String> onSave,
  }) async {
    if (settings.vibrationEnabled) {
      HapticFeedback.selectionClick();
    }
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _EditUserNameDialog(
        title: dialogTitle,
        fieldLabel: fieldLabel,
        initialName: initialValue,
      ),
    );

    if (saved != null) {
      if (settings.vibrationEnabled) {
        HapticFeedback.lightImpact();
      }
      onSave(saved);
    }
  }

  Future<void> _showTrophyInspection(
    ProfileTrophy trophy,
    GameSettings settings,
    SettingsNotifier notifier,
  ) async {
    if (settings.vibrationEnabled) {
      HapticFeedback.selectionClick();
    }
    final totalWins = settings.totalWins;
    final unlocked = trophy.isUnlocked(totalWins);
    final isEquipped = settings.equippedProfileIcon.id == trophy.id;
    final remaining = trophy.winsRemaining(totalWins);

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppTheme.hudSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: isEquipped
                ? settings.equippedProfileFrame.borderColor
                : (unlocked ? trophy.accentColor : AppTheme.hudBorder),
          ),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ProfileAvatarBadge(
                trophy: trophy,
                frame: settings.equippedProfileFrame,
                size: 84,
                locked: !unlocked,
                selected: isEquipped,
                borderWidth: 2.5,
              ),
              const SizedBox(height: GameConstants.space12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: trophy.accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: trophy.accentColor.withValues(alpha: 0.55),
                  ),
                ),
                child: Text(
                  trophy.stageLabel,
                  style: TextStyle(
                    color: unlocked ? trophy.accentColor : AppTheme.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: GameConstants.space8),
              Text(
                trophy.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: GameConstants.space4),
              Text(
                trophy.description,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: GameConstants.space16),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: trophy.progressToward(totalWins),
                  minHeight: 7,
                  backgroundColor: AppTheme.backgroundDark,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    unlocked ? AppTheme.validGlow : AppTheme.queenGold,
                  ),
                ),
              ),
              const SizedBox(height: GameConstants.space8),
              Text(
                unlocked
                    ? (trophy.winsRequired == 0
                        ? 'Starter icon • Always unlocked'
                        : 'Unlocked (${trophy.winsRequired}W milestone)')
                    : '$totalWins/${trophy.winsRequired} wins • $remaining more win${remaining == 1 ? '' : 's'} to unlock',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: unlocked ? AppTheme.validGlow : AppTheme.queenGold,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text(
              'Close',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          if (unlocked && !isEquipped)
            FilledButton.icon(
              key: ValueKey<String>('profile_inspect_equip_${trophy.id}'),
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                if (notifier.selectProfileIcon(trophy.id)) {
                  if (settings.vibrationEnabled) {
                    HapticFeedback.lightImpact();
                  }
                  _showToast('Profile icon set to ${trophy.title}');
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.queenGold,
                foregroundColor: AppTheme.primaryButtonText,
              ),
              icon: const Icon(Icons.check_circle_rounded, size: 18),
              label: const Text(
                'Equip Icon',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    final unlocked = ProfileTrophies.unlockedCount(settings.totalWins);
    final catalogTotal = ProfileTrophies.catalog.length;

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppTheme.backgroundGlow,
              AppTheme.backgroundDark,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  GameConstants.space12,
                  GameConstants.space8 + 2,
                  GameConstants.space16,
                  GameConstants.space4 + 2,
                ),
                child: Row(
                  children: [
                    Semantics(
                      button: true,
                      label: 'Back',
                      child: IconButton(
                        key: const ValueKey<String>('profile_back_btn'),
                        tooltip: 'Back',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: AppTheme.textPrimary,
                          size: GameConstants.menuIconSizeDp,
                        ),
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'User Profile',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: GameConstants.space8 + 2,
                        vertical: GameConstants.space4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.queenGold.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.queenGold.withValues(alpha: 0.65),
                        ),
                      ),
                      child: Text(
                        '$unlocked/$catalogTotal Trophies',
                        style: const TextStyle(
                          color: AppTheme.queenGold,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(
                        GameConstants.space16,
                        GameConstants.space16,
                        GameConstants.space16,
                        GameConstants.space24,
                      ),
                      children: [
                        _UserProfileTrophyCard(
                          settings: settings,
                          onSelectIcon: (trophy) {
                            final selected =
                                notifier.selectProfileIcon(trophy.id);
                            if (settings.vibrationEnabled) {
                              if (selected) {
                                HapticFeedback.lightImpact();
                              } else {
                                HapticFeedback.selectionClick();
                              }
                            }
                            _showToast(
                              selected
                                  ? 'Profile icon set to ${trophy.title}'
                                  : 'Win ${trophy.winsRequired} matches to unlock ${trophy.title}',
                              durationMs: selected ? 1200 : 1400,
                            );
                          },
                          onInspectIcon: (trophy) => _showTrophyInspection(
                            trophy,
                            settings,
                            notifier,
                          ),
                          onResetStats: () =>
                              _confirmResetStats(settings, notifier),
                          onEditName: () => _editNameField(
                            settings: settings,
                            dialogTitle: 'Edit Current User (Player 1)',
                            fieldLabel: 'User Name (Player 1)',
                            initialValue: settings.player1Name,
                            onSave: notifier.setPlayer1Name,
                          ),
                        ),
                        const SizedBox(height: GameConstants.space16),
                        _CosmeticsCustomizationCard(
                          settings: settings,
                          onSelectFrame: (frame) {
                            final ok = notifier.selectProfileFrame(frame.id);
                            if (settings.vibrationEnabled) {
                              HapticFeedback.selectionClick();
                            }
                            _showToast(
                              ok
                                  ? 'Avatar frame set to ${frame.title}'
                                  : 'Win ${frame.winsRequired} matches to unlock ${frame.title}',
                            );
                          },
                          onSelectBoardTheme: (theme) {
                            final ok = notifier.selectBoardTheme(theme.id);
                            if (settings.vibrationEnabled) {
                              HapticFeedback.selectionClick();
                            }
                            _showToast(
                              ok
                                  ? 'Board theme set to ${theme.title}'
                                  : 'Win ${theme.winsRequired} matches to unlock ${theme.title}',
                            );
                          },
                          onSelectStrikerSkin: (skin) {
                            final ok = notifier.selectStrikerSkin(skin.id);
                            if (settings.vibrationEnabled) {
                              HapticFeedback.selectionClick();
                            }
                            _showToast(
                              ok
                                  ? 'Striker skin set to ${skin.title}'
                                  : 'Win ${skin.winsRequired} matches to unlock ${skin.title}',
                            );
                          },
                        ),
                        const SizedBox(height: GameConstants.space16),
                        _SavedNamesCard(
                          settings: settings,
                          expanded: _namesExpanded,
                          onToggleExpand: () =>
                              setState(() => _namesExpanded = !_namesExpanded),
                          onEditP1: () => _editNameField(
                            settings: settings,
                            dialogTitle: 'Edit Current User (Player 1)',
                            fieldLabel: 'Player 1 Name',
                            initialValue: settings.player1Name,
                            onSave: notifier.setPlayer1Name,
                          ),
                          onEditP2: () => _editNameField(
                            settings: settings,
                            dialogTitle: 'Edit 2P Rival (Player 2)',
                            fieldLabel: 'Player 2 Name',
                            initialValue: settings.player2Name,
                            onSave: notifier.setPlayer2Name,
                          ),
                          onEditTeam1Partner: () => _editNameField(
                            settings: settings,
                            dialogTitle: 'Edit Team 1 Partner',
                            fieldLabel: 'Team 1 Partner Name',
                            initialValue: settings.team1PartnerName,
                            onSave: notifier.setTeam1PartnerName,
                          ),
                          onEditTeam2P1: () => _editNameField(
                            settings: settings,
                            dialogTitle: 'Edit Team 2 Captain',
                            fieldLabel: 'Team 2 Captain Name',
                            initialValue: settings.team2Player1Name,
                            onSave: notifier.setTeam2Player1Name,
                          ),
                          onEditTeam2P2: () => _editNameField(
                            settings: settings,
                            dialogTitle: 'Edit Team 2 Partner',
                            fieldLabel: 'Team 2 Partner Name',
                            initialValue: settings.team2Player2Name,
                            onSave: notifier.setTeam2Player2Name,
                          ),
                        ),
                        const SizedBox(height: GameConstants.space16),
                        _CareerBreakdownCard(
                          settings: settings,
                          onOpenLeaderboard: () {
                            if (settings.vibrationEnabled) {
                              HapticFeedback.lightImpact();
                            }
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const LeaderboardScreen(),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: GameConstants.space16),
                        _RecentMatchesCard(
                          entries: settings.matchHistory,
                          showAll: _showAllHistory,
                          onToggleShowAll: () =>
                              setState(() => _showAllHistory = !_showAllHistory),
                        ),
                        const SizedBox(height: GameConstants.space16),
                        Container(
                          padding: const EdgeInsets.all(GameConstants.space16),
                          decoration: BoxDecoration(
                            color: AppTheme.hudSurface,
                            borderRadius: BorderRadius.circular(
                              GameConstants.menuButtonRadiusDp,
                            ),
                            border: Border.all(color: AppTheme.hudBorder),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.badge_rounded,
                                color: AppTheme.player1Accent,
                                size: GameConstants.menuIconSizeDp,
                              ),
                              const SizedBox(width: GameConstants.space12),
                              Expanded(
                                child: Text(
                                  'Saved as Player 1 (${settings.player1Name}) and automatically prefilled when starting a match.',
                                  style: const TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 12.5,
                                    height: 1.35,
                                  ),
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
            ],
          ),
        ),
      ),
    );
  }
}

class _UserProfileTrophyCard extends StatelessWidget {
  const _UserProfileTrophyCard({
    required this.settings,
    required this.onSelectIcon,
    required this.onInspectIcon,
    required this.onResetStats,
    required this.onEditName,
  });

  final GameSettings settings;
  final ValueChanged<ProfileTrophy> onSelectIcon;
  final ValueChanged<ProfileTrophy> onInspectIcon;
  final VoidCallback onResetStats;
  final VoidCallback onEditName;

  @override
  Widget build(BuildContext context) {
    final equipped = settings.equippedProfileIcon;
    final equippedFrame = settings.equippedProfileFrame;
    final stage = settings.currentStage;
    final nextTrophy = settings.nextTrophy;
    final totalWins = settings.totalWins;

    final double progress;
    final String progressLabel;
    if (nextTrophy == null) {
      progress = 1.0;
      progressLabel = 'All trophy stages unlocked!';
    } else {
      progress = nextTrophy.progressToward(totalWins);
      final left = nextTrophy.winsRemaining(totalWins);
      progressLabel =
          '$totalWins/${nextTrophy.winsRequired} wins — $left more win${left == 1 ? '' : 's'} for ${nextTrophy.title}';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.hudSurfaceActive,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: equippedFrame.borderColor.withValues(alpha: 0.72),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProfileAvatarBadge(
                trophy: equipped,
                frame: equippedFrame,
                size: 56,
                selected: true,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        InkWell(
                          key: const ValueKey<String>('profile_edit_name_btn'),
                          onTap: onEditName,
                          borderRadius: BorderRadius.circular(8),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  settings.player1Name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.edit_rounded,
                                color: AppTheme.queenGold,
                                size: 14,
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.queenGold.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: AppTheme.queenGold.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Text(
                            stage.stageLabel,
                            style: const TextStyle(
                              color: AppTheme.queenGold,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Current User (P1) • ${equipped.title}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Semantics(
                button: true,
                label: 'Reset career stats',
                child: IconButton(
                  key: const ValueKey<String>('profile_reset_stats_btn'),
                  tooltip: 'Reset career stats',
                  onPressed: onResetStats,
                  icon: const Icon(
                    Icons.delete_sweep_outlined,
                    color: AppTheme.textSecondary,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _WinningsStatChip(
                  label: 'Total Wins',
                  value: '${settings.totalWins}',
                  accent: AppTheme.queenGold,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _WinningsStatChip(
                  label: 'Matches',
                  value: '${settings.matchesPlayed}',
                  accent: AppTheme.strikerRim,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _WinningsStatChip(
                  label: 'P1 / P2 Wins',
                  value: '${settings.player1Wins} / ${settings.player2Wins}',
                  accent: AppTheme.validGlow,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: AppTheme.backgroundDark,
              valueColor: AlwaysStoppedAnimation<Color>(
                nextTrophy == null ? AppTheme.validGlow : AppTheme.queenGold,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            progressLabel,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          const Wrap(
            spacing: 8,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Profile Icons & Trophy Unlocks',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '(Hold or ⓘ to inspect)',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              const spacing = 8.0;
              final columns = constraints.maxWidth >= 420 ? 4 : 2;
              final tileWidth =
                  (constraints.maxWidth - spacing * (columns - 1)) / columns;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  for (final trophy in ProfileTrophies.catalog)
                    _TrophyPickerTile(
                      trophy: trophy,
                      equippedFrame: equippedFrame,
                      width: tileWidth,
                      unlocked: trophy.isUnlocked(totalWins),
                      selected: equipped.id == trophy.id,
                      onTap: () => onSelectIcon(trophy),
                      onInspect: () => onInspectIcon(trophy),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CosmeticsCustomizationCard extends StatelessWidget {
  const _CosmeticsCustomizationCard({
    required this.settings,
    required this.onSelectFrame,
    required this.onSelectBoardTheme,
    required this.onSelectStrikerSkin,
  });

  final GameSettings settings;
  final ValueChanged<ProfileFrameStyle> onSelectFrame;
  final ValueChanged<BoardThemeStyle> onSelectBoardTheme;
  final ValueChanged<StrikerSkinStyle> onSelectStrikerSkin;

  @override
  Widget build(BuildContext context) {
    final totalWins = settings.totalWins;
    final equippedFrame = settings.equippedProfileFrame;
    final equippedBoard = settings.equippedBoardTheme;
    final equippedStriker = settings.equippedStrikerSkin;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.hudSurface,
        borderRadius: BorderRadius.circular(GameConstants.menuButtonRadiusDp),
        border: Border.all(color: AppTheme.hudBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.palette_rounded,
                color: AppTheme.queenGold,
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Avatar Frames, Board & Striker Styles',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Avatar Frames',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < ProfileFrames.catalog.length; i++) ...[
                  _CosmeticOptionChip(
                    key: ValueKey<String>(
                      'frame_chip_${ProfileFrames.catalog[i].id}',
                    ),
                    title: ProfileFrames.catalog[i].title,
                    winsRequired: ProfileFrames.catalog[i].winsRequired,
                    unlocked: ProfileFrames.catalog[i].isUnlocked(totalWins),
                    selected: equippedFrame.id == ProfileFrames.catalog[i].id,
                    preview: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.hudSurfaceActive,
                        border: Border.all(
                          color: ProfileFrames.catalog[i].borderColor,
                          width: 2.6,
                        ),
                      ),
                    ),
                    onTap: () => onSelectFrame(ProfileFrames.catalog[i]),
                  ),
                  if (i != ProfileFrames.catalog.length - 1)
                    const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Board Wood Themes',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < BoardThemes.catalog.length; i++) ...[
                  _CosmeticOptionChip(
                    key: ValueKey<String>(
                      'board_theme_chip_${BoardThemes.catalog[i].id}',
                    ),
                    title: BoardThemes.catalog[i].title,
                    winsRequired: BoardThemes.catalog[i].winsRequired,
                    unlocked: BoardThemes.catalog[i].isUnlocked(totalWins),
                    selected: equippedBoard.id == BoardThemes.catalog[i].id,
                    preview: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(7),
                        color: BoardThemes.catalog[i].boardCenterWood,
                        border: Border.all(
                          color: BoardThemes.catalog[i].frameMid,
                          width: 3.5,
                        ),
                      ),
                    ),
                    onTap: () => onSelectBoardTheme(BoardThemes.catalog[i]),
                  ),
                  if (i != BoardThemes.catalog.length - 1)
                    const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Striker Skins',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < StrikerSkins.catalog.length; i++) ...[
                  _CosmeticOptionChip(
                    key: ValueKey<String>(
                      'striker_skin_chip_${StrikerSkins.catalog[i].id}',
                    ),
                    title: StrikerSkins.catalog[i].title,
                    winsRequired: StrikerSkins.catalog[i].winsRequired,
                    unlocked: StrikerSkins.catalog[i].isUnlocked(totalWins),
                    selected: equippedStriker.id == StrikerSkins.catalog[i].id,
                    preview: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: StrikerSkins.catalog[i].gradientColors,
                        ),
                        border: Border.all(
                          color: StrikerSkins.catalog[i].haloColor,
                          width: 1.5,
                        ),
                      ),
                    ),
                    onTap: () => onSelectStrikerSkin(StrikerSkins.catalog[i]),
                  ),
                  if (i != StrikerSkins.catalog.length - 1)
                    const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CosmeticOptionChip extends StatelessWidget {
  const _CosmeticOptionChip({
    super.key,
    required this.title,
    required this.winsRequired,
    required this.unlocked,
    required this.selected,
    required this.preview,
    required this.onTap,
  });

  final String title;
  final int winsRequired;
  final bool unlocked;
  final bool selected;
  final Widget preview;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: unlocked ? 1.0 : 0.62,
      child: Material(
        color: selected
            ? AppTheme.queenGold.withValues(alpha: 0.14)
            : AppTheme.backgroundDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? AppTheme.queenGold : AppTheme.hudBorder,
            width: selected ? 1.4 : 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 102, maxWidth: 132),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  preview,
                  const SizedBox(height: 5),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    selected
                        ? 'Equipped'
                        : (unlocked ? 'Ready' : '${winsRequired}W'),
                    style: TextStyle(
                      color: selected
                          ? AppTheme.queenGold
                          : (unlocked
                              ? AppTheme.validGlow
                              : AppTheme.textSecondary),
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SavedNamesCard extends StatelessWidget {
  const _SavedNamesCard({
    required this.settings,
    required this.expanded,
    required this.onToggleExpand,
    required this.onEditP1,
    required this.onEditP2,
    required this.onEditTeam1Partner,
    required this.onEditTeam2P1,
    required this.onEditTeam2P2,
  });

  final GameSettings settings;
  final bool expanded;
  final VoidCallback onToggleExpand;
  final VoidCallback onEditP1;
  final VoidCallback onEditP2;
  final VoidCallback onEditTeam1Partner;
  final VoidCallback onEditTeam2P1;
  final VoidCallback onEditTeam2P2;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.hudSurface,
        borderRadius: BorderRadius.circular(GameConstants.menuButtonRadiusDp),
        border: Border.all(color: AppTheme.hudBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            key: const ValueKey<String>('profile_saved_names_toggle'),
            onTap: onToggleExpand,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const Icon(
                    Icons.group_rounded,
                    color: AppTheme.strikerRim,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Saved Player & Team Names',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${settings.player1Name} • ${settings.player2Name} • Team (2v2)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppTheme.queenGold,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            const Divider(height: 1, color: AppTheme.hudBorder),
            _EditableNameRow(
              key: const ValueKey<String>('edit_saved_name_p1'),
              roleLabel: 'Current User (Player 1)',
              name: settings.player1Name,
              onEdit: onEditP1,
            ),
            _EditableNameRow(
              key: const ValueKey<String>('edit_saved_name_p2'),
              roleLabel:
                  '2-Player Rival (${ProfileColorPresets.labelAt(settings.player2AvatarColorIndex)})',
              name: settings.player2Name,
              dotColor: ProfileColorPresets.colorAt(
                settings.player2AvatarColorIndex,
              ),
              onEdit: onEditP2,
            ),
            _EditableNameRow(
              key: const ValueKey<String>('edit_saved_name_t1_partner'),
              roleLabel: 'Team 1 Partner',
              name: settings.team1PartnerName,
              onEdit: onEditTeam1Partner,
            ),
            _EditableNameRow(
              key: const ValueKey<String>('edit_saved_name_t2_p1'),
              roleLabel: 'Team 2 Captain',
              name: settings.team2Player1Name,
              onEdit: onEditTeam2P1,
            ),
            _EditableNameRow(
              key: const ValueKey<String>('edit_saved_name_t2_p2'),
              roleLabel: 'Team 2 Partner',
              name: settings.team2Player2Name,
              onEdit: onEditTeam2P2,
              isLast: true,
            ),
          ],
        ],
      ),
    );
  }
}

class _EditableNameRow extends StatelessWidget {
  const _EditableNameRow({
    super.key,
    required this.roleLabel,
    required this.name,
    required this.onEdit,
    this.dotColor,
    this.isLast = false,
  });

  final String roleLabel;
  final String name;
  final VoidCallback onEdit;
  final Color? dotColor;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onEdit,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          border: isLast
              ? null
              : const Border(
                  bottom: BorderSide(color: AppTheme.hudBorder, width: 0.6),
                ),
        ),
        child: Row(
          children: [
            if (dotColor != null) ...[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dotColor,
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    roleLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.edit_rounded,
              color: AppTheme.queenGold,
              size: 16,
            ),
          ],
        ),
      ),
    );
  }
}

class _CareerBreakdownCard extends StatelessWidget {
  const _CareerBreakdownCard({
    required this.settings,
    required this.onOpenLeaderboard,
  });

  final GameSettings settings;
  final VoidCallback onOpenLeaderboard;

  @override
  Widget build(BuildContext context) {
    final winPct = settings.matchesPlayed <= 0
        ? 0
        : ((settings.player1Wins / settings.matchesPlayed) * 100)
            .clamp(0, 100)
            .round();
    final skills = settings.skillMilestones;
    final earnedSkills = skills.where((m) => m.isUnlocked).length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.hudSurface,
        borderRadius: BorderRadius.circular(GameConstants.menuButtonRadiusDp),
        border: Border.all(color: AppTheme.hudBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Career Stats & Mode Wins',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.strikerRim.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.strikerRim.withValues(alpha: 0.5),
                  ),
                ),
                child: Text(
                  '$earnedSkills/${skills.length} Badges',
                  style: const TextStyle(
                    color: AppTheme.strikerRim,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _WinningsStatChip(
                  label: 'P1 Win Rate',
                  value: '$winPct%',
                  accent: AppTheme.validGlow,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _WinningsStatChip(
                  label: 'Best Streak',
                  value: '${settings.bestWinStreak}W',
                  accent: AppTheme.queenGold,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _WinningsStatChip(
                  label: 'High Score',
                  value: '${settings.highestMatchScore}',
                  accent: AppTheme.player1Accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _WinningsStatChip(
                  label: 'vs Computer',
                  value:
                      '${settings.computerWins}-${settings.computerLosses} (${settings.computerWinPct}%)',
                  accent: AppTheme.strikerRim,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _WinningsStatChip(
                  label: 'Team (2v2)',
                  value:
                      '${settings.teamWins}/${settings.teamMatches} (${settings.teamWinPct}%)',
                  accent: AppTheme.validGlow,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _WinningsStatChip(
                  label: 'Queen / Clean',
                  value:
                      '${settings.queenCovers} (${settings.queenCoverRatePct}%) / ${settings.cleanWins}',
                  accent: AppTheme.queenRed,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: AppTheme.backgroundDark.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.hudBorder),
            ),
            child: Text(
              '2-Player H2H: ${settings.player1Wins}W • ${settings.player2Wins}L • ${settings.twoPlayerDraws}D (${settings.twoPlayerMatches} matches)',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Material(
            color: AppTheme.backgroundDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: AppTheme.queenGold.withValues(alpha: 0.4),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const ValueKey<String>('profile_open_leaderboard_btn'),
              onTap: onOpenLeaderboard,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.leaderboard_rounded,
                      color: AppTheme.queenGold,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'View Trophy Ladder & Skill Milestones',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: AppTheme.queenGold,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentMatchesCard extends StatelessWidget {
  const _RecentMatchesCard({
    required this.entries,
    required this.showAll,
    required this.onToggleShowAll,
  });

  final List<MatchHistoryEntry> entries;
  final bool showAll;
  final VoidCallback onToggleShowAll;

  String _formatDate(int timestampMs) {
    if (timestampMs <= 0) return 'Recent';
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final m = months[(dt.month - 1).clamp(0, 11)];
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$m ${dt.day}, $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final visibleCount =
        showAll ? entries.length : (entries.length > 3 ? 3 : entries.length);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.hudSurface,
        borderRadius: BorderRadius.circular(GameConstants.menuButtonRadiusDp),
        border: Border.all(color: AppTheme.hudBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.history_rounded,
                color: AppTheme.queenGold,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Recent Match History',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${entries.length}/${GameConstants.maxMatchHistoryEntries}',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (entries.isEmpty)
            const Text(
              'No completed matches yet. Finish a game to log scorelines, Queen covers, and clean wins.',
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12.5,
                height: 1.35,
              ),
            )
          else ...[
            for (var i = 0; i < visibleCount; i++) ...[
              _MatchHistoryRow(
                entry: entries[i],
                dateLabel: _formatDate(entries[i].timestampMs),
              ),
              if (i != visibleCount - 1) const SizedBox(height: 8),
            ],
            if (entries.length > 3) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.center,
                child: TextButton(
                  key: const ValueKey<String>('profile_history_toggle_btn'),
                  onPressed: onToggleShowAll,
                  child: Text(
                    showAll
                        ? 'Show Fewer'
                        : 'Show All (${entries.length})',
                    style: const TextStyle(
                      color: AppTheme.queenGold,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _MatchHistoryRow extends StatelessWidget {
  const _MatchHistoryRow({
    required this.entry,
    required this.dateLabel,
  });

  final MatchHistoryEntry entry;
  final String dateLabel;

  @override
  Widget build(BuildContext context) {
    final Color outcomeColor;
    final String outcomeTag;
    if (entry.isDraw) {
      outcomeColor = AppTheme.textSecondary;
      outcomeTag = 'DRAW';
    } else if (entry.player1Won) {
      outcomeColor = AppTheme.validGlow;
      outcomeTag = 'WIN';
    } else {
      outcomeColor = AppTheme.foulRed;
      outcomeTag = 'LOSS';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: AppTheme.backgroundDark.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: outcomeColor.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: BoxDecoration(
              color: outcomeColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Text(
              outcomeTag,
              style: TextStyle(
                color: outcomeColor,
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${entry.player1Name} vs ${entry.player2Name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    entry.modeLabel,
                    dateLabel,
                    if (entry.queenOwnerLabel != null)
                      'Queen: ${entry.queenOwnerLabel}',
                    if (entry.player1Won && entry.player1Clean) 'Clean',
                  ].join(' • '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${entry.player1Score}-${entry.player2Score}',
            style: TextStyle(
              color: outcomeColor,
              fontSize: 14,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _WinningsStatChip extends StatelessWidget {
  const _WinningsStatChip({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: AppTheme.backgroundDark,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppTheme.hudBorder),
      ),
      child: Column(
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: accent,
              fontSize: 14,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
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
    );
  }
}

class _TrophyPickerTile extends StatelessWidget {
  const _TrophyPickerTile({
    required this.trophy,
    required this.equippedFrame,
    required this.width,
    required this.unlocked,
    required this.selected,
    required this.onTap,
    required this.onInspect,
  });

  final ProfileTrophy trophy;
  final ProfileFrameStyle equippedFrame;
  final double width;
  final bool unlocked;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onInspect;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppTheme.queenGold.withValues(alpha: 0.14)
          : AppTheme.backgroundDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? equippedFrame.borderColor : AppTheme.hudBorder,
          width: selected ? 1.6 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey<String>('trophy_tile_${trophy.id}'),
        onTap: onTap,
        onLongPress: onInspect,
        child: SizedBox(
          width: width,
          child: Stack(
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: ProfileAvatarBadge(
                        trophy: trophy,
                        frame: selected ? equippedFrame : null,
                        size: 46,
                        locked: !unlocked,
                        selected: selected,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      trophy.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: unlocked
                            ? AppTheme.textPrimary
                            : AppTheme.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      selected
                          ? 'Equipped'
                          : (unlocked
                              ? trophy.stageLabel
                              : '${trophy.winsRequired} Win${trophy.winsRequired == 1 ? '' : 's'}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected
                            ? AppTheme.queenGold
                            : (unlocked
                                ? AppTheme.validGlow
                                : AppTheme.textSecondary),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 2,
                right: 2,
                child: InkWell(
                  key: ValueKey<String>('trophy_info_${trophy.id}'),
                  onTap: onInspect,
                  borderRadius: BorderRadius.circular(12),
                  child: const Padding(
                    padding: EdgeInsets.all(5),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 15,
                      color: AppTheme.textSecondary,
                    ),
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

class _EditUserNameDialog extends StatefulWidget {
  const _EditUserNameDialog({
    required this.title,
    required this.fieldLabel,
    required this.initialName,
  });

  final String title;
  final String fieldLabel;
  final String initialName;

  @override
  State<_EditUserNameDialog> createState() => _EditUserNameDialogState();
}

class _EditUserNameDialogState extends State<_EditUserNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.hudSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.hudBorder),
      ),
      title: Text(
        widget.title,
        style: const TextStyle(
          color: AppTheme.textPrimary,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: TextField(
        key: const ValueKey<String>('profile_edit_name_field'),
        controller: _controller,
        maxLength: GameConstants.maxPlayerNameLength,
        autofocus: true,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        style: const TextStyle(
          color: AppTheme.textPrimary,
          fontWeight: FontWeight.w700,
        ),
        decoration: InputDecoration(
          labelText: widget.fieldLabel,
          counterText: '',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Cancel',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.queenGold,
            foregroundColor: AppTheme.primaryButtonText,
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
