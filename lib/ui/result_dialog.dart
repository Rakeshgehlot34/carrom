import 'package:flutter/material.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';
import 'package:carrom_game/game/logic/turn_manager.dart';
import 'package:carrom_game/ui/widgets/profile_avatar_badge.dart';

/// Modal result overlay shown when all coins of one color are pocketed AND
/// the Queen is resolved.
class ResultDialog extends StatelessWidget {
  const ResultDialog({
    super.key,
    required this.matchState,
    required this.onRematch,
    required this.onHome,
    this.player1Name = GameConstants.defaultPlayer1Name,
    this.player2Name = GameConstants.defaultPlayer2Name,
  });

  final GameMatchState matchState;
  final VoidCallback onRematch;
  final VoidCallback onHome;
  final String player1Name;
  final String player2Name;

  @override
  Widget build(BuildContext context) {
    final game = matchState.gameState;
    final over = game.gameOver;
    final isDraw = over?.isDraw ?? false;
    final winner = over?.winner;

    final clearedColor = over?.clearedColor ??
        (game.remainingWhite == 0 ? CoinType.white : CoinType.black);
    final clearedReason =
        'All ${clearedColor.displayLabel} coins pocketed & Queen resolved';

    final String headline;
    if (isDraw) {
      headline = "It's a Draw!";
    } else if (winner == PlayerId.player1) {
      headline = '$player1Name Wins!';
    } else if (winner == PlayerId.player2) {
      headline = '$player2Name Wins!';
    } else {
      headline = 'Match Complete';
    }

    final p1ColorLabel = game.player1Color.displayLabel;
    final p2ColorLabel = game.player2Color.displayLabel;

    final String queenSummary;
    if (game.queenStatus == QueenStatus.covered && game.queenOwner != null) {
      final holderName =
          game.queenOwner == PlayerId.player1 ? player1Name : player2Name;
      queenSummary = 'Queen: $holderName (+${GameConstants.queenPoints})';
    } else {
      queenSummary = 'Queen: Unclaimed';
    }

    return ColoredBox(
      color: const Color(0xAA070A0F),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 356),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Material(
              color: AppTheme.hudSurface,
              elevation: 16,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: AppTheme.queenGold, width: 1.5),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.queenGold.withValues(alpha: 0.16),
                        border: Border.all(
                          color: AppTheme.queenGold,
                          width: 1.5,
                        ),
                      ),
                      child: Icon(
                        isDraw
                            ? Icons.balance_rounded
                            : Icons.emoji_events_rounded,
                        color: AppTheme.queenGold,
                        size: 30,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      headline,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      clearedReason,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      queenSummary,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppTheme.queenGold,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (matchState.newlyUnlockedTrophies.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.queenGold.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppTheme.queenGold.withValues(alpha: 0.7),
                          ),
                        ),
                        child: Row(
                          children: [
                            ProfileAvatarBadge(
                              trophy: matchState.newlyUnlockedTrophies.last,
                              size: 36,
                              selected: true,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'TROPHY UNLOCKED!',
                                    style: TextStyle(
                                      color: AppTheme.queenGold,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  Text(
                                    '${matchState.newlyUnlockedTrophies.last.title} — Equip in Profile or Leaderboard',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppTheme.textPrimary,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _ScoreSummaryRow(
                      label: '$player1Name ($p1ColorLabel)',
                      coins:
                          'Pocketed: ${game.totalPocketedBy(PlayerId.player1)} • ${game.clearedOwnCount(PlayerId.player1)}/9',
                      hasQueen: game.queenStatus == QueenStatus.covered &&
                          game.queenOwner == PlayerId.player1,
                      points: game.player1Score,
                      isWinner: winner == PlayerId.player1 || isDraw,
                    ),
                    const SizedBox(height: 8),
                    _ScoreSummaryRow(
                      label: '$player2Name ($p2ColorLabel)',
                      coins:
                          'Pocketed: ${game.totalPocketedBy(PlayerId.player2)} • ${game.clearedOwnCount(PlayerId.player2)}/9',
                      hasQueen: game.queenStatus == QueenStatus.covered &&
                          game.queenOwner == PlayerId.player2,
                      points: game.player2Score,
                      isWinner: winner == PlayerId.player2 || isDraw,
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: onHome,
                            icon: const Icon(Icons.home_rounded, size: 18),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.textPrimary,
                              side: const BorderSide(color: AppTheme.hudBorder),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            label: const Text(
                              'Home',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: onRematch,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.queenGold,
                              foregroundColor: const Color(0xFF14181F),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Rematch',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14.5,
                                  ),
                                ),
                                Text(
                                  'Swap colors',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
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

class _ScoreSummaryRow extends StatelessWidget {
  const _ScoreSummaryRow({
    required this.label,
    required this.coins,
    required this.hasQueen,
    required this.points,
    required this.isWinner,
  });

  final String label;
  final String coins;
  final bool hasQueen;
  final int points;
  final bool isWinner;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isWinner ? AppTheme.hudSurfaceActive : AppTheme.backgroundDark,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isWinner
              ? AppTheme.queenGold.withValues(alpha: 0.75)
              : AppTheme.hudBorder,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  hasQueen
                      ? '$coins • Queen +${GameConstants.queenPoints}'
                      : coins,
                  style: const TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '$points pts',
            style: TextStyle(
              color: isWinner ? AppTheme.queenGold : AppTheme.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
