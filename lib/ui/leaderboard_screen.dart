import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/ui/widgets/menu_button.dart';
import 'package:carrom_game/ui/widgets/profile_avatar_badge.dart';

/// Displays local pass-and-play standings between Player 1 (current user) and
/// Player 2 alongside trophy unlock milestones.
class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final totalWins = settings.totalWins;
    final unlocked = ProfileTrophies.unlockedCount(totalWins);
    final catalogTotal = ProfileTrophies.catalog.length;

    final standings = <_PlayerStanding>[
      _PlayerStanding(
        name: settings.player1Name,
        role: 'Current User • Profile',
        wins: settings.player1Wins,
        matchesPlayed: settings.matchesPlayed,
        isCurrentUser: true,
        trophy: settings.equippedProfileIcon,
        accent: AppTheme.player1Accent,
      ),
      _PlayerStanding(
        name: settings.player2Name,
        role: 'Local Rival',
        wins: settings.player2Wins,
        matchesPlayed: settings.matchesPlayed,
        isCurrentUser: false,
        trophy: ProfileTrophies.defaultTrophy,
        accent: AppTheme.player2Accent,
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
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: ListView(
                      padding: const EdgeInsets.all(GameConstants.space16),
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
                                value: '${settings.totalWins}',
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
                        const SizedBox(height: GameConstants.space4),
                        Container(
                          padding: const EdgeInsets.all(GameConstants.space16),
                          decoration: BoxDecoration(
                            color: AppTheme.hudSurface,
                            borderRadius: BorderRadius.circular(
                              GameConstants.menuButtonRadiusDp,
                            ),
                            border: Border.all(color: AppTheme.hudBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Trophy Stage Milestones',
                                style: TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: GameConstants.space12),
                              for (final trophy in ProfileTrophies.catalog)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: GameConstants.space8,
                                  ),
                                  child: _MilestoneRow(
                                    trophy: trophy,
                                    totalWins: totalWins,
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
                  constraints: const BoxConstraints(maxWidth: 540),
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

class _PlayerStanding {
  const _PlayerStanding({
    required this.name,
    required this.role,
    required this.wins,
    required this.matchesPlayed,
    required this.isCurrentUser,
    required this.trophy,
    required this.accent,
  });

  final String name;
  final String role;
  final int wins;
  final int matchesPlayed;
  final bool isCurrentUser;
  final ProfileTrophy trophy;
  final Color accent;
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

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({
    required this.trophy,
    required this.totalWins,
  });

  final ProfileTrophy trophy;
  final int totalWins;

  @override
  Widget build(BuildContext context) {
    final unlocked = trophy.isUnlocked(totalWins);
    return Row(
      children: [
        ProfileAvatarBadge(
          trophy: trophy,
          size: 36,
          locked: !unlocked,
          selected: unlocked,
        ),
        const SizedBox(width: GameConstants.space12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${trophy.stageLabel} • ${trophy.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color:
                      unlocked ? AppTheme.textPrimary : AppTheme.textSecondary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                trophy.description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 11.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: GameConstants.space8),
        Text(
          unlocked ? 'Unlocked' : '${trophy.winsRequired}W',
          style: TextStyle(
            color: unlocked ? AppTheme.validGlow : AppTheme.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

