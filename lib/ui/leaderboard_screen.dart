import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/ui/widgets/profile_avatar_badge.dart';

enum _MilestoneFilter { all, unlocked, locked }

/// Displays local standings, interactive Trophy Stage Milestones ladder, and
/// supplementary Skill & Mode Milestones.
class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  _MilestoneFilter _filter = _MilestoneFilter.all;

  void _equipTrophy(
    ProfileTrophy trophy,
    GameSettings settings,
    SettingsNotifier notifier,
  ) {
    if (settings.vibrationEnabled) {
      HapticFeedback.lightImpact();
    }

    final ok = notifier.selectProfileIcon(trophy.id);
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Equipped ${trophy.title} as profile icon'
                : 'Win ${trophy.winsRequired} matches to unlock ${trophy.title}',
          ),
          duration: const Duration(milliseconds: 1300),
        ),
      );
  }

  Future<void> _showTrophyPreview(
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
                ? AppTheme.queenGold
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
                size: 84,
                locked: !unlocked,
                selected: isEquipped,
                borderWidth: 2.5,
              ),
              const SizedBox(height: GameConstants.space12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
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
                        : 'Unlocked (${trophy.winsRequired}W milestone reached)')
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
              key: ValueKey<String>('preview_equip_${trophy.id}'),
              onPressed: () {
                Navigator.of(dialogCtx).pop();
                _equipTrophy(trophy, settings, notifier);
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
            )
          else if (isEquipped)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Text(
                'Equipped',
                style: TextStyle(
                  color: AppTheme.queenGold,
                  fontWeight: FontWeight.w800,
                ),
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
    final totalWins = settings.totalWins;
    final unlockedCount = ProfileTrophies.unlockedCount(totalWins);
    final catalogTotal = ProfileTrophies.catalog.length;
    final currentStage = settings.currentStage;
    final nextTrophy = settings.nextTrophy;
    final equipped = settings.equippedProfileIcon;
    final skills = settings.skillMilestones;

    final filteredTrophies = switch (_filter) {
      _MilestoneFilter.all => ProfileTrophies.catalog,
      _MilestoneFilter.unlocked => [
          for (final t in ProfileTrophies.catalog)
            if (t.isUnlocked(totalWins)) t,
        ],
      _MilestoneFilter.locked => [
          for (final t in ProfileTrophies.catalog)
            if (!t.isUnlocked(totalWins)) t,
        ],
    };

    final standings = <_PlayerStanding>[
      _PlayerStanding(
        name: settings.player1Name,
        role: 'Current User • Profile',
        wins: settings.player1Wins,
        matchesPlayed: settings.matchesPlayed,
        isCurrentUser: true,
        trophy: equipped,
        frame: settings.equippedProfileFrame,
        accent: AppTheme.player1Accent,
        stageLabel: '${currentStage.stageLabel} • ${currentStage.title}',
        bestStreak: settings.bestWinStreak,
      ),
      _PlayerStanding(
        name: settings.player2Name,
        role: 'Local Rival',
        wins: settings.player2Wins,
        matchesPlayed: settings.matchesPlayed,
        isCurrentUser: false,
        trophy: ProfileTrophies.defaultTrophy,
        accent: ProfileColorPresets.colorAt(settings.player2AvatarColorIndex),
      ),
    ]..sort((a, b) => b.wins.compareTo(a.wins));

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
                      label: 'Back to Home',
                      child: IconButton(
                        key: const ValueKey<String>('leaderboard_back_btn'),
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
                        'Leaderboard',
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
                        '$unlockedCount/$catalogTotal Trophies',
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
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(
                        GameConstants.space16,
                        GameConstants.space16,
                        GameConstants.space16,
                        GameConstants.space24,
                      ),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _SummaryMetricTile(
                                label: 'Matches',
                                value: '${settings.matchesPlayed}',
                                color: AppTheme.strikerRim,
                              ),
                            ),
                            const SizedBox(width: GameConstants.space8),
                            Expanded(
                              child: _SummaryMetricTile(
                                label: 'Total Wins',
                                value: '$totalWins',
                                color: AppTheme.queenGold,
                              ),
                            ),
                            const SizedBox(width: GameConstants.space8),
                            Expanded(
                              child: _SummaryMetricTile(
                                label: 'Draws',
                                value: '${settings.totalDraws}',
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: GameConstants.space16),
                        for (var i = 0; i < standings.length; i++) ...[
                          _RankCard(rank: i + 1, standing: standings[i]),
                          const SizedBox(height: GameConstants.space12),
                        ],
                        if (settings.rivalRecords.isNotEmpty) ...[
                          _HeadToHeadRivalriesCard(
                            records: settings.rivalRecords,
                            p2Accent: ProfileColorPresets.colorAt(
                              settings.player2AvatarColorIndex,
                            ),
                          ),
                          const SizedBox(height: GameConstants.space12),
                        ],
                        const SizedBox(height: GameConstants.space4),
                        _TrophyMilestonesCard(
                          totalWins: totalWins,
                          currentStage: currentStage,
                          nextTrophy: nextTrophy,
                          equipped: equipped,
                          unlockedCount: unlockedCount,
                          catalogTotal: catalogTotal,
                          filter: _filter,
                          filteredTrophies: filteredTrophies,
                          onFilterChanged: (next) {
                            if (settings.vibrationEnabled) {
                              HapticFeedback.selectionClick();
                            }
                            setState(() => _filter = next);
                          },
                          onTapTrophy: (trophy) =>
                              _showTrophyPreview(trophy, settings, notifier),
                          onQuickEquip: (trophy) =>
                              _equipTrophy(trophy, settings, notifier),
                        ),
                        const SizedBox(height: GameConstants.space16),
                        _SkillMilestonesCard(milestones: skills),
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

class _HeadToHeadRivalriesCard extends StatelessWidget {
  const _HeadToHeadRivalriesCard({
    required this.records,
    required this.p2Accent,
  });

  final List<RivalRecord> records;
  final Color p2Accent;

  @override
  Widget build(BuildContext context) {
    final visible = records.take(4).toList();
    return Container(
      key: const ValueKey<String>('leaderboard_rivalries_card'),
      padding: const EdgeInsets.all(GameConstants.space16),
      decoration: BoxDecoration(
        color: AppTheme.hudSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.hudBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.sports_mma_rounded, color: AppTheme.queenGold, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Head-to-Head Rivalries',
                  maxLines: 1,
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
          const SizedBox(height: 10),
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0) const Divider(height: 14, color: AppTheme.hudBorder),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: visible[i].opponentName ==
                            GameConstants.computerPlayerName
                        ? AppTheme.strikerRim
                        : p2Accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'vs ${visible[i].opponentName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '${visible[i].wins}W–${visible[i].losses}L'
                  '${visible[i].draws > 0 ? '–${visible[i].draws}D' : ''}',
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.queenGold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${visible[i].winRatePct}%',
                    style: const TextStyle(
                      color: AppTheme.queenGold,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _TrophyMilestonesCard extends StatelessWidget {
  const _TrophyMilestonesCard({
    required this.totalWins,
    required this.currentStage,
    required this.nextTrophy,
    required this.equipped,
    required this.unlockedCount,
    required this.catalogTotal,
    required this.filter,
    required this.filteredTrophies,
    required this.onFilterChanged,
    required this.onTapTrophy,
    required this.onQuickEquip,
  });

  final int totalWins;
  final ProfileTrophy currentStage;
  final ProfileTrophy? nextTrophy;
  final ProfileTrophy equipped;
  final int unlockedCount;
  final int catalogTotal;
  final _MilestoneFilter filter;
  final List<ProfileTrophy> filteredTrophies;
  final ValueChanged<_MilestoneFilter> onFilterChanged;
  final ValueChanged<ProfileTrophy> onTapTrophy;
  final ValueChanged<ProfileTrophy> onQuickEquip;

  @override
  Widget build(BuildContext context) {
    final maxStageNumber = catalogTotal - 1;
    final progressValue =
        nextTrophy == null ? 1.0 : nextTrophy!.progressToward(totalWins);
    final String progressSummary;
    if (nextTrophy == null) {
      progressSummary =
          '${currentStage.stageLabel} • All $catalogTotal stages unlocked!';
    } else {
      final left = nextTrophy!.winsRemaining(totalWins);
      progressSummary =
          '${currentStage.stageLabel} • $totalWins/${nextTrophy!.winsRequired} wins ($left more for ${nextTrophy!.title})';
    }

    final lockedCount = catalogTotal - unlockedCount;

    return Container(
      padding: const EdgeInsets.all(GameConstants.space16),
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
                  'Trophy Stage Milestones',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: GameConstants.space8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: currentStage.accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: currentStage.accentColor.withValues(alpha: 0.55),
                  ),
                ),
                child: Text(
                  nextTrophy == null
                      ? 'Max Stage'
                      : 'Stage ${currentStage.stageNumber}/$maxStageNumber',
                  style: TextStyle(
                    color: currentStage.stageNumber == 0
                        ? AppTheme.textSecondary
                        : currentStage.accentColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: GameConstants.space8),
          Text(
            progressSummary,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progressValue,
              minHeight: 7,
              backgroundColor: AppTheme.backgroundDark,
              valueColor: AlwaysStoppedAnimation<Color>(
                nextTrophy == null ? AppTheme.validGlow : AppTheme.queenGold,
              ),
            ),
          ),
          const SizedBox(height: GameConstants.space12),
          Row(
            children: [
              Expanded(
                child: _FilterChipButton(
                  key: const ValueKey<String>('milestone_filter_all'),
                  label: 'All ($catalogTotal)',
                  selected: filter == _MilestoneFilter.all,
                  onTap: () => onFilterChanged(_MilestoneFilter.all),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _FilterChipButton(
                  key: const ValueKey<String>('milestone_filter_unlocked'),
                  label: 'Unlocked ($unlockedCount)',
                  selected: filter == _MilestoneFilter.unlocked,
                  onTap: () => onFilterChanged(_MilestoneFilter.unlocked),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _FilterChipButton(
                  key: const ValueKey<String>('milestone_filter_locked'),
                  label: 'Next ($lockedCount)',
                  selected: filter == _MilestoneFilter.locked,
                  onTap: () => onFilterChanged(_MilestoneFilter.locked),
                ),
              ),
            ],
          ),
          const SizedBox(height: GameConstants.space12),
          if (filteredTrophies.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(GameConstants.space12),
              decoration: BoxDecoration(
                color: AppTheme.backgroundDark.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.validGlow.withValues(alpha: 0.4),
                ),
              ),
              child: const Text(
                'Every win stage is unlocked! Tap any stage in "All" to swap your profile icon.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.validGlow,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            )
          else
            for (var i = 0; i < filteredTrophies.length; i++)
              _MilestoneTimelineRow(
                trophy: filteredTrophies[i],
                totalWins: totalWins,
                isEquipped: equipped.id == filteredTrophies[i].id,
                isNextTarget: nextTrophy?.id == filteredTrophies[i].id,
                isFirst: i == 0,
                isLast: i == filteredTrophies.length - 1,
                previousUnlocked:
                    i > 0 && filteredTrophies[i - 1].isUnlocked(totalWins),
                onTap: () => onTapTrophy(filteredTrophies[i]),
                onQuickEquip: () => onQuickEquip(filteredTrophies[i]),
              ),
        ],
      ),
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTheme.hudSurfaceActive : AppTheme.backgroundDark,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppTheme.queenGold : AppTheme.hudBorder,
            ),
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: TextStyle(
                color: selected ? AppTheme.queenGold : AppTheme.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MilestoneTimelineRow extends StatelessWidget {
  const _MilestoneTimelineRow({
    required this.trophy,
    required this.totalWins,
    required this.isEquipped,
    required this.isNextTarget,
    required this.isFirst,
    required this.isLast,
    required this.previousUnlocked,
    required this.onTap,
    required this.onQuickEquip,
  });

  final ProfileTrophy trophy;
  final int totalWins;
  final bool isEquipped;
  final bool isNextTarget;
  final bool isFirst;
  final bool isLast;
  final bool previousUnlocked;
  final VoidCallback onTap;
  final VoidCallback onQuickEquip;

  @override
  Widget build(BuildContext context) {
    final unlocked = trophy.isUnlocked(totalWins);
    final remaining = trophy.winsRemaining(totalWins);

    final Color cardBg;
    final Color cardBorder;
    if (isEquipped) {
      cardBg = AppTheme.hudSurfaceActive;
      cardBorder = AppTheme.queenGold;
    } else if (isNextTarget) {
      cardBg = AppTheme.hudSurfaceActive.withValues(alpha: 0.65);
      cardBorder = AppTheme.queenGold.withValues(alpha: 0.55);
    } else if (unlocked) {
      cardBg = AppTheme.backgroundDark.withValues(alpha: 0.52);
      cardBorder = trophy.accentColor.withValues(alpha: 0.42);
    } else {
      cardBg = AppTheme.backgroundDark.withValues(alpha: 0.3);
      cardBorder = AppTheme.hudBorder;
    }

    final topConnectorColor =
        (previousUnlocked && unlocked) ? AppTheme.validGlow : AppTheme.hudBorder;
    final bottomConnectorColor =
        unlocked ? AppTheme.validGlow : AppTheme.hudBorder;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Expanded(
                  child: isFirst
                      ? const SizedBox.shrink()
                      : Center(
                          child: Container(
                            width: 2.5,
                            color: topConnectorColor,
                          ),
                        ),
                ),
                ProfileAvatarBadge(
                  trophy: trophy,
                  size: 36,
                  locked: !unlocked,
                  selected: isEquipped,
                ),
                Expanded(
                  child: isLast
                      ? const SizedBox.shrink()
                      : Center(
                          child: Container(
                            width: 2.5,
                            color: bottomConnectorColor,
                          ),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : GameConstants.space8),
              child: Opacity(
                opacity: (unlocked || isNextTarget) ? 1.0 : 0.62,
                child: Material(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    key: ValueKey<String>('milestone_row_${trophy.id}'),
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: cardBorder,
                          width: isEquipped ? 1.4 : 1.0,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${trophy.stageLabel} • ${trophy.title}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: unlocked || isNextTarget
                                        ? AppTheme.textPrimary
                                        : AppTheme.textSecondary,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              _buildStatusPill(unlocked, remaining),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            trophy.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 11.5,
                            ),
                          ),
                          if (isNextTarget) ...[
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: trophy.progressToward(totalWins),
                                      minHeight: 5,
                                      backgroundColor: AppTheme.backgroundDark,
                                      valueColor: const AlwaysStoppedAnimation<Color>(
                                        AppTheme.queenGold,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '$totalWins/${trophy.winsRequired}W',
                                  style: const TextStyle(
                                    color: AppTheme.queenGold,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusPill(bool unlocked, int remaining) {
    if (isEquipped) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppTheme.queenGold.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.queenGold),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle_rounded,
              color: AppTheme.queenGold,
              size: 12,
            ),
            SizedBox(width: 3),
            Text(
              'Equipped',
              style: TextStyle(
                color: AppTheme.queenGold,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }

    if (unlocked) {
      return InkWell(
        key: ValueKey<String>('milestone_equip_${trophy.id}'),
        onTap: onQuickEquip,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.validGlow.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: AppTheme.validGlow.withValues(alpha: 0.65),
            ),
          ),
          child: const Text(
            'Equip',
            style: TextStyle(
              color: AppTheme.validGlow,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      );
    }

    if (isNextTarget) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppTheme.queenGold.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: AppTheme.queenGold.withValues(alpha: 0.65),
          ),
        ),
        child: Text(
          '${remaining}W left',
          style: const TextStyle(
            color: AppTheme.queenGold,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppTheme.hudSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.hudBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.lock_rounded,
            color: AppTheme.textSecondary,
            size: 11,
          ),
          const SizedBox(width: 3),
          Text(
            '${trophy.winsRequired}W',
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _SkillMilestonesCard extends StatelessWidget {
  const _SkillMilestonesCard({required this.milestones});

  final List<SkillMilestone> milestones;

  @override
  Widget build(BuildContext context) {
    final earnedCount = milestones.where((m) => m.isUnlocked).length;

    return Container(
      padding: const EdgeInsets.all(GameConstants.space16),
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
                  'Skill & Mode Milestones',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: GameConstants.space8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.strikerRim.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.strikerRim.withValues(alpha: 0.55),
                  ),
                ),
                child: Text(
                  '$earnedCount/${milestones.length} Earned',
                  style: const TextStyle(
                    color: AppTheme.strikerRim,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: GameConstants.space12),
          for (var i = 0; i < milestones.length; i++) ...[
            _SkillMilestoneRow(milestone: milestones[i]),
            if (i != milestones.length - 1)
              const SizedBox(height: GameConstants.space8),
          ],
        ],
      ),
    );
  }
}

class _SkillMilestoneRow extends StatelessWidget {
  const _SkillMilestoneRow({required this.milestone});

  final SkillMilestone milestone;

  @override
  Widget build(BuildContext context) {
    final unlocked = milestone.isUnlocked;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: AppTheme.backgroundDark.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: unlocked
              ? milestone.accentColor.withValues(alpha: 0.65)
              : AppTheme.hudBorder,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: milestone.accentColor.withValues(
                alpha: unlocked ? 0.22 : 0.10,
              ),
              border: Border.all(
                color: milestone.accentColor.withValues(
                  alpha: unlocked ? 0.85 : 0.35,
                ),
              ),
            ),
            alignment: Alignment.center,
            child: Icon(
              milestone.icon,
              color: unlocked ? milestone.accentColor : AppTheme.textSecondary,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        milestone.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: unlocked
                              ? AppTheme.textPrimary
                              : AppTheme.textSecondary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      milestone.progressLabel,
                      style: TextStyle(
                        color: unlocked
                            ? AppTheme.validGlow
                            : milestone.accentColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  milestone.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: milestone.progress,
                    minHeight: 4.5,
                    backgroundColor: AppTheme.hudSurface,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      unlocked ? AppTheme.validGlow : milestone.accentColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayerStanding {
  const _PlayerStanding({
    required this.name,
    required this.role,
    required this.wins,
    required this.matchesPlayed,
    required this.isCurrentUser,
    required this.trophy,
    this.frame,
    required this.accent,
    this.stageLabel,
    this.bestStreak = 0,
  });

  final String name;
  final String role;
  final int wins;
  final int matchesPlayed;
  final bool isCurrentUser;
  final ProfileTrophy trophy;
  final ProfileFrameStyle? frame;
  final Color accent;
  final String? stageLabel;
  final int bestStreak;
}

class _SummaryMetricTile extends StatelessWidget {
  const _SummaryMetricTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: GameConstants.space8,
        vertical: GameConstants.space12,
      ),
      decoration: BoxDecoration(
        color: AppTheme.hudSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.hudBorder),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: GameConstants.space4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _RankCard extends StatelessWidget {
  const _RankCard({
    required this.rank,
    required this.standing,
  });

  final int rank;
  final _PlayerStanding standing;

  @override
  Widget build(BuildContext context) {
    final winRatio = standing.matchesPlayed <= 0
        ? 0.0
        : (standing.wins / standing.matchesPlayed).clamp(0.0, 1.0);
    final winPct = (winRatio * 100).round();

    return Container(
      padding: const EdgeInsets.all(GameConstants.space16),
      decoration: BoxDecoration(
        color: standing.isCurrentUser
            ? AppTheme.hudSurfaceActive
            : AppTheme.hudSurface,
        borderRadius: BorderRadius.circular(GameConstants.menuButtonRadiusDp),
        border: Border.all(
          color: rank == 1
              ? AppTheme.queenGold.withValues(alpha: 0.72)
              : AppTheme.hudBorder,
          width: rank == 1 ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: (rank == 1 ? AppTheme.queenGold : standing.accent)
                  .withValues(alpha: 0.16),
            ),
            alignment: Alignment.center,
            child: Text(
              '#$rank',
              style: TextStyle(
                color: rank == 1 ? AppTheme.queenGold : standing.accent,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: GameConstants.space12),
          ProfileAvatarBadge(
            trophy: standing.trophy,
            frame: standing.frame,
            size: 46,
            selected: standing.isCurrentUser,
          ),
          const SizedBox(width: GameConstants.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  standing.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${standing.role} • $winPct% win rate',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12,
                  ),
                ),
                if (standing.stageLabel != null) ...[
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.queenGold.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppTheme.queenGold.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          standing.stageLabel!,
                          style: const TextStyle(
                            color: AppTheme.queenGold,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (standing.bestStreak > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.strikerRim.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: AppTheme.strikerRim.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            '${standing.bestStreak}W streak',
                            style: const TextStyle(
                              color: AppTheme.strikerRim,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: GameConstants.space8),
          Text(
            '${standing.wins}W',
            style: TextStyle(
              color: rank == 1 ? AppTheme.queenGold : AppTheme.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
