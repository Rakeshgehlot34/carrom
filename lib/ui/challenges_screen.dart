import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:carrom_game/core/challenges.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/game/logic/turn_manager.dart';
import 'package:carrom_game/ui/game_screen.dart';

/// Displays all curated solo practice & trick-shot drills along with star
/// progress (`0-3` stars per drill persisted via `shared_preferences`).
class ChallengesScreen extends ConsumerWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final totalStars = settings.totalChallengeStars;
    final maxStars = CarromChallenges.maxTotalStars;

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
                  GameConstants.space8,
                ),
                child: Row(
                  children: [
                    IconButton(
                      key: const ValueKey<String>('challenges_back_btn'),
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: AppTheme.textPrimary,
                      ),
                      tooltip: 'Back',
                    ),
                    const SizedBox(width: 4),
                    const Expanded(
                      child: Text(
                        'Practice Drills',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.queenGold.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppTheme.queenGold.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: AppTheme.queenGold,
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$totalStars / $maxStars',
                            style: const TextStyle(
                              color: AppTheme.queenGold,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: CarromChallenges.catalog.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return _ChallengeSummaryBanner(
                            totalStars: totalStars,
                            maxStars: maxStars,
                          );
                        }
                        final challenge = CarromChallenges.catalog[index - 1];
                        final earned = settings.challengeStars[challenge.id] ?? 0;
                        return _ChallengeCard(
                          challenge: challenge,
                          earnedStars: earned,
                          onStart: () {
                            if (settings.vibrationEnabled) {
                              HapticFeedback.lightImpact();
                            }
                            ref
                                .read(turnManagerProvider.notifier)
                                .startChallenge(challenge);
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const GameScreen(),
                              ),
                            );
                          },
                        );
                      },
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

class _ChallengeSummaryBanner extends StatelessWidget {
  const _ChallengeSummaryBanner({
    required this.totalStars,
    required this.maxStars,
  });

  final int totalStars;
  final int maxStars;

  @override
  Widget build(BuildContext context) {
    final progress = maxStars <= 0 ? 0.0 : (totalStars / maxStars).clamp(0.0, 1.0);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.hudSurfaceActive,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.strikerRim.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Sharpen Your Shots Solo',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'No opponent, no timer — complete drills within fewer shots to earn all 3 stars.',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: AppTheme.backgroundDark,
              color: AppTheme.queenGold,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.challenge,
    required this.earnedStars,
    required this.onStart,
  });

  final CarromChallenge challenge;
  final int earnedStars;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final completed = earnedStars > 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.hudSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: completed
              ? AppTheme.queenGold.withValues(alpha: 0.65)
              : AppTheme.hudBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (completed ? AppTheme.queenGold : AppTheme.strikerRim)
                      .withValues(alpha: 0.16),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${challenge.number}',
                  style: TextStyle(
                    color:
                        completed ? AppTheme.queenGold : AppTheme.strikerRim,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      challenge.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      challenge.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 1; i <= 3; i++)
                    Icon(
                      Icons.star_rounded,
                      size: 18,
                      color: i <= earnedStars
                          ? AppTheme.queenGold
                          : AppTheme.hudBorder,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundDark,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.hudBorder),
                  ),
                  child: Text(
                    challenge.targetSummary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.player1Accent,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                key: ValueKey<String>('challenge_play_${challenge.id}'),
                onPressed: onStart,
                style: FilledButton.styleFrom(
                  backgroundColor: completed
                      ? AppTheme.hudSurfaceActive
                      : AppTheme.queenGold,
                  foregroundColor: completed
                      ? AppTheme.queenGold
                      : AppTheme.primaryButtonText,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: completed
                        ? const BorderSide(color: AppTheme.queenGold)
                        : BorderSide.none,
                  ),
                ),
                child: Text(
                  completed ? 'Replay' : 'Play',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

