import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/ui/widgets/menu_button.dart';
import 'package:carrom_game/ui/widgets/profile_avatar_badge.dart';

/// Dedicated user profile screen displaying Player 1 identity, career
/// winnings, progression milestones, and selectable profile trophy icons.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _confirmResetStats(
    BuildContext context,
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
          'This resets wins, match counts, and unlocked trophy selections back to the default User Icon.',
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

    if (confirmed == true && context.mounted) {
      notifier.resetProfileStats();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Profile winnings reset to Starter'),
            duration: Duration(milliseconds: 1400),
          ),
        );
    }
  }

  Future<void> _editUserName(
    BuildContext context,
    String currentName,
    SettingsNotifier notifier,
  ) async {
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => _EditUserNameDialog(initialName: currentName),
    );

    if (saved != null) {
      notifier.setPlayer1Name(saved);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                        80,
                      ),
                      children: [
                        _UserProfileTrophyCard(
                          settings: settings,
                          onSelectIcon: (trophy) {
                            if (notifier.selectProfileIcon(trophy.id)) {
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Profile icon set to ${trophy.title}',
                                    ),
                                    duration: const Duration(milliseconds: 1200),
                                  ),
                                );
                            } else {
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Win ${trophy.winsRequired} matches to unlock ${trophy.title}',
                                    ),
                                    duration: const Duration(milliseconds: 1400),
                                  ),
                                );
                            }
                          },
                          onResetStats: () => _confirmResetStats(
                            context,
                            notifier,
                          ),
                          onEditName: () => _editUserName(
                            context,
                            settings.player1Name,
                            notifier,
                          ),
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
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  GameConstants.space24,
                  GameConstants.space8,
                  GameConstants.space24,
                  GameConstants.space16,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: MenuButton(
                    label: 'Back',
                    icon: Icons.arrow_back_rounded,
                    height: GameConstants.menuSmallButtonHeightDp,
                    onPressed: () => Navigator.of(context).pop(),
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
    required this.onResetStats,
    required this.onEditName,
  });

  final GameSettings settings;
  final ValueChanged<ProfileTrophy> onSelectIcon;
  final VoidCallback onResetStats;
  final VoidCallback onEditName;

  @override
  Widget build(BuildContext context) {
    final equipped = settings.equippedProfileIcon;
    final stage = settings.currentStage;
    final nextTrophy = settings.nextTrophy;
    final totalWins = settings.totalWins;

    final double progress;
    final String progressLabel;
    if (nextTrophy == null) {
      progress = 1.0;
      progressLabel = 'All trophy stages unlocked!';
    } else {
      final needed = nextTrophy.winsRequired;
      progress = needed <= 0 ? 1.0 : (totalWins / needed).clamp(0.0, 1.0);
      final left = nextTrophy.winsRemaining(totalWins);
      progressLabel =
          '$totalWins/$needed wins — $left more win${left == 1 ? '' : 's'} for ${nextTrophy.title}';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.hudSurfaceActive,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppTheme.queenGold.withValues(alpha: 0.65),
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
              IconButton(
                tooltip: 'Reset career stats',
                onPressed: onResetStats,
                icon: const Icon(
                  Icons.delete_sweep_outlined,
                  color: AppTheme.textSecondary,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Winnings stats strip.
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
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppTheme.queenGold,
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
          const Text(
            'Profile Icons & Trophy Unlocks',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final trophy in ProfileTrophies.catalog)
                _TrophyPickerTile(
                  trophy: trophy,
                  unlocked: trophy.isUnlocked(totalWins),
                  selected: equipped.id == trophy.id,
                  onTap: () => onSelectIcon(trophy),
                ),
            ],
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
              fontSize: 15,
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
    required this.unlocked,
    required this.selected,
    required this.onTap,
  });

  final ProfileTrophy trophy;
  final bool unlocked;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppTheme.queenGold.withValues(alpha: 0.14)
          : AppTheme.backgroundDark,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? AppTheme.queenGold : AppTheme.hudBorder,
          width: selected ? 1.6 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey<String>('trophy_tile_${trophy.id}'),
        onTap: onTap,
        child: SizedBox(
          width: 90,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ProfileAvatarBadge(
                  trophy: trophy,
                  size: 46,
                  locked: !unlocked,
                  selected: selected,
                ),
                const SizedBox(height: 6),
                Text(
                  trophy.title,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: unlocked
                        ? AppTheme.textPrimary
                        : AppTheme.textSecondary,
                    fontSize: 11,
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
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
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

class _EditUserNameDialog extends StatefulWidget {
  const _EditUserNameDialog({required this.initialName});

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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppTheme.hudSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppTheme.hudBorder),
      ),
      title: const Text(
        'Edit Current User (Player 1)',
        style: TextStyle(
          color: AppTheme.textPrimary,
          fontWeight: FontWeight.w800,
        ),
      ),
      content: TextField(
        key: const ValueKey<String>('profile_edit_name_field'),
        controller: _controller,
        maxLength: GameConstants.maxPlayerNameLength,
        autofocus: true,
        style: const TextStyle(
          color: AppTheme.textPrimary,
          fontWeight: FontWeight.w700,
        ),
        decoration: const InputDecoration(
          labelText: 'User Name (Player 1)',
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
          onPressed: () => Navigator.of(context).pop(_controller.text),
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

