import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/ui/widgets/menu_button.dart';

/// Scrollable card-based "How to Play" rules reference generated dynamically
/// from [GameConstants] so displayed values always match the engine.
class RulesScreen extends StatelessWidget {
  const RulesScreen({
    super.key,
    this.onStartGame,
    this.fromPauseMenu = false,
  });

  final VoidCallback? onStartGame;
  final bool fromPauseMenu;

  @override
  Widget build(BuildContext context) {
    final timerSecs = GameConstants.turnTimeSeconds.round();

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
                padding: const EdgeInsets.fromLTRB(12, 10, 16, 6),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'How to Play Carrom',
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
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
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.queenGold.withValues(alpha: 0.6),
                        ),
                      ),
                      child: const Text(
                        'RULES',
                        style: TextStyle(
                          color: AppTheme.queenGold,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      children: [
                        const _RuleSectionCard(
                          icon: Icons.flag_rounded,
                          accentColor: AppTheme.queenGold,
                          title: 'Goal',
                          bullets: [
                            'Sink your assigned color coins while scoring the highest points.',
                            'Pocket and cover the red Queen for a huge bonus.',
                            'Match finishes when all coins of one color are cleared AND the Queen is resolved.',
                          ],
                        ),
                        const _RuleSectionCard(
                          icon: Icons.grid_view_rounded,
                          accentColor: AppTheme.player1Accent,
                          title: 'Setup & Colors',
                          bullets: [
                            'Player 1 (bottom) starts Match 1 playing White (${GameConstants.totalWhiteCoins} coins) and breaks first.',
                            'Player 2 (top, rotated HUD) starts playing Black (${GameConstants.totalBlackCoins} coins).',
                            'Every Rematch swaps player colors and alternates who breaks first.',
                            'If the striker spawn spot overlaps a coin, it nudges to the nearest free spot on your baseline.',
                          ],
                        ),
                        const _RuleSectionCard(
                          icon: Icons.touch_app_rounded,
                          accentColor: AppTheme.strikerRim,
                          title: 'Controls',
                          bullets: [
                            'Tap or drag along your baseline to position the striker.',
                            'Grab the striker and pull backward to aim and charge shot power (bottom-edge assist helps on compact screens).',
                            'Pull further back for stronger break shots (release inside the red cancel circle to abort).',
                          ],
                        ),
                        const _PointsTableCard(),
                        const _RuleSectionCard(
                          icon: Icons.tune_rounded,
                          accentColor: AppTheme.player2Accent,
                          title: 'Rulesets, Formats & CPU Levels',
                          bullets: [
                            'Freestyle Points (default): White = ${GameConstants.whiteCoinPoints}, Black = ${GameConstants.blackCoinPoints}, Queen = ${GameConstants.queenPoints}. Every sunk coin adds points to the shooter.',
                            'Classic Black & White: P1 plays White & P2 plays Black (+${GameConstants.classicCoinPoints}/coin, +${GameConstants.classicQueenPoints} Queen). First to clear all assigned coins with Queen resolved wins.',
                            'Formats: Play Single Match or Best-of-3 Series (first to ${GameConstants.bestOfThreeRoundsToWin} wins takes the trophy).',
                            'CPU Difficulty (vs Computer): Easy (relaxed aim), Medium (balanced), or Pro (bank-shot precision).',
                          ],
                        ),
                        const _RuleSectionCard(
                          icon: Icons.sync_rounded,
                          accentColor: AppTheme.validGlow,
                          title: 'Turn Rules',
                          bullets: [
                            'Keep your turn (extra shot) only when you sink at least one OWN-color coin or cover the Queen without fouling.',
                            'Any coin you sink — even your opponent’s color — adds its points to YOUR score.',
                            'If you miss or sink only opponent coins, your turn passes to the other player.',
                            'Sinking both your own and an opponent coin scores both and grants an extra turn.',
                          ],
                        ),
                        const _RuleSectionCard(
                          icon: Icons.workspace_premium_rounded,
                          accentColor: AppTheme.queenRed,
                          title: 'Queen & Cover Rule',
                          bullets: [
                            'Pocketing the Queen sets status to "needs cover" (0 pts yet) and gives 1 extra shot.',
                            'Cover by pocketing an OWN coin on the same shot or the very next shot (+${GameConstants.queenPoints} pts).',
                            'Failing to cover, or fouling while pending, returns the Queen to center.',
                            'Last-coin rule: sinking your last own coin while Queen is unresolved returns that coin with 0 pts and ends your turn.',
                          ],
                        ),
                        const _VisualExamplesCard(),
                        const _RuleSectionCard(
                          icon: Icons.warning_amber_rounded,
                          accentColor: AppTheme.foulRed,
                          title: 'Fouls & Penalties',
                          bullets: [
                            'Fouls happen if the striker enters a pocket, leaves the board, or you hit ${GameConstants.timeoutFoulAfter} timeouts in a row.',
                            'Turn ends immediately; coins sunk on the shot still score.',
                            'Your most recently pocketed OWN coin returns to center and loses its points (-${GameConstants.whiteCoinPoints} white / -${GameConstants.blackCoinPoints} black).',
                            'If you have no pocketed own coin, a flat -${GameConstants.foulFlatPenalty} pts penalty applies (score never below ${GameConstants.minScore}).',
                          ],
                        ),
                        const _RuleSectionCard(
                          icon: Icons.center_focus_strong_rounded,
                          accentColor: AppTheme.boardEdgeWood,
                          title: 'Returning Coins & Off-Board',
                          bullets: [
                            'A coin jumping off the board is NOT a foul and awards/deducts 0 points.',
                            'Returned coins and returned Queen spawn at the board center (zero velocity).',
                            'If the center spot is occupied, the nearest free non-overlapping spot along a spiral is chosen.',
                          ],
                        ),
                        _RuleSectionCard(
                          icon: Icons.timer_rounded,
                          accentColor: const Color(0xFFFB923C),
                          title: 'Timer ($timerSecs s)',
                          bullets: [
                            'Each shot has a $timerSecs-second turn clock (can be toggled in Settings).',
                            'Running out of time switches turns with no score penalty — plus returns a pending Queen.',
                            'Reaching ${GameConstants.timeoutFoulAfter} consecutive timeouts counts as a foul (-${GameConstants.foulFlatPenalty} pts).',
                          ],
                        ),
                        const _RuleSectionCard(
                          icon: Icons.emoji_events_rounded,
                          accentColor: AppTheme.queenGold,
                          title: 'Game End & Winner',
                          bullets: [
                            'Game ends only when ALL coins of either color are cleared AND the Queen is covered.',
                            'Freestyle: higher final score wins; identical scores end in a Draw.',
                            'Classic Black & White: whoever owns the cleared coin color wins the board.',
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Row(
                    children: [
                      Expanded(
                        child: MenuButton(
                          label: 'Back',
                          icon: Icons.arrow_back_rounded,
                          height: 48,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      if (!fromPauseMenu) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: MenuButton(
                            label: 'Start Game',
                            icon: Icons.play_arrow_rounded,
                            isPrimary: true,
                            height: 48,
                            onPressed: onStartGame ??
                                () => Navigator.of(context).pop(),
                          ),
                        ),
                      ],
                    ],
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

class _RuleSectionCard extends StatelessWidget {
  const _RuleSectionCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.bullets,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final List<String> bullets;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.hudSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.hudBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: accentColor, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final line in bullets)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accentColor.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      line,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13.5,
                        height: 1.35,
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

class _PointsTableCard extends StatelessWidget {
  const _PointsTableCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.hudSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.queenGold.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.scoreboard_rounded, color: AppTheme.queenGold, size: 20),
              SizedBox(width: 8),
              Text(
                'Points Table',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              Expanded(
                child: _CoinPointsChip(
                  label: 'White',
                  points: '+${GameConstants.whiteCoinPoints}',
                  fill: Color(0xFFF3E2BF),
                  rim: Color(0xFF8C6B3F),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _CoinPointsChip(
                  label: 'Black',
                  points: '+${GameConstants.blackCoinPoints}',
                  fill: Color(0xFF1F2733),
                  rim: AppTheme.player2Accent,
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: _CoinPointsChip(
                  label: 'Queen',
                  points: '+${GameConstants.queenPoints}',
                  fill: AppTheme.queenRed,
                  rim: AppTheme.queenGold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Flat foul penalty (when no own coin to return): -${GameConstants.foulFlatPenalty} pts • Min score: ${GameConstants.minScore}',
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _CoinPointsChip extends StatelessWidget {
  const _CoinPointsChip({
    required this.label,
    required this.points,
    required this.fill,
    required this.rim,
  });

  final String label;
  final String points;
  final Color fill;
  final Color rim;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: AppTheme.backgroundDark,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.hudBorder),
      ),
      child: Column(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: fill,
              border: Border.all(color: rim, width: 2.0),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            points,
            style: const TextStyle(
              color: AppTheme.queenGold,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _VisualExamplesCard extends StatelessWidget {
  const _VisualExamplesCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.hudSurfaceActive,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.hudBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.visibility_rounded, color: AppTheme.strikerRim, size: 19),
              SizedBox(width: 8),
              Text(
                'Quick Visual Examples',
                style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 112,
            width: double.infinity,
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundDark,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.queenGold.withValues(alpha: 0.4),
                      ),
                    ),
                    padding: const EdgeInsets.all(8),
                    child: const CustomPaint(
                      painter: _QueenCoverDiagramPainter(),
                      child: SizedBox.expand(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppTheme.backgroundDark,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.foulRed.withValues(alpha: 0.45),
                      ),
                    ),
                    padding: const EdgeInsets.all(8),
                    child: const CustomPaint(
                      painter: _FoulReturnDiagramPainter(),
                      child: SizedBox.expand(),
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

class _QueenCoverDiagramPainter extends CustomPainter {
  const _QueenCoverDiagramPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final pocketPos = Offset(size.width * 0.25, size.height * 0.36);
    canvas.drawCircle(pocketPos, 15, Paint()..color = const Color(0xFF06080B));
    canvas.drawCircle(
      pocketPos,
      15,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = AppTheme.boardEdgeWood,
    );

    // Red Queen coin + White cover coin beside pocket.
    final qPos = Offset(size.width * 0.24, size.height * 0.36);
    final wPos = Offset(size.width * 0.62, size.height * 0.36);
    canvas.drawCircle(qPos, 9, Paint()..color = AppTheme.queenRed);
    canvas.drawCircle(wPos, 9, Paint()..color = AppTheme.player1Accent);

    // Arrow from white coin to pocket.
    final arrowPaint = Paint()
      ..color = AppTheme.validGlow
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(wPos.dx - 11, wPos.dy),
      Offset(pocketPos.dx + 18, pocketPos.dy),
      arrowPaint,
    );
    canvas.drawLine(
      Offset(pocketPos.dx + 18, pocketPos.dy),
      Offset(pocketPos.dx + 24, pocketPos.dy - 4),
      arrowPaint,
    );
    canvas.drawLine(
      Offset(pocketPos.dx + 18, pocketPos.dy),
      Offset(pocketPos.dx + 24, pocketPos.dy + 4),
      arrowPaint,
    );

    final tp = TextPainter(
      text: const TextSpan(
        text: 'Queen + Own Coin\n+${GameConstants.queenPoints} Covered!',
        style: TextStyle(
          color: AppTheme.textPrimary,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          height: 1.25,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width);
    tp.paint(canvas, Offset((size.width - tp.width) / 2, size.height * 0.64));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _FoulReturnDiagramPainter extends CustomPainter {
  const _FoulReturnDiagramPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final pocketPos = Offset(size.width * 0.25, size.height * 0.36);
    final centerPos = Offset(size.width * 0.72, size.height * 0.36);

    canvas.drawCircle(pocketPos, 15, Paint()..color = const Color(0xFF06080B));
    canvas.drawCircle(
      pocketPos,
      10,
      Paint()
        ..color = AppTheme.strikerRim.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    // Red X over striker foul.
    final xPaint = Paint()
      ..color = AppTheme.foulRed
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      pocketPos + const Offset(-6, -6),
      pocketPos + const Offset(6, 6),
      xPaint,
    );
    canvas.drawLine(
      pocketPos + const Offset(6, -6),
      pocketPos + const Offset(-6, 6),
      xPaint,
    );

    // Center return target circle & coin.
    canvas.drawCircle(
      centerPos,
      13,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = AppTheme.boardEdgeWood.withValues(alpha: 0.6),
    );
    canvas.drawCircle(centerPos, 8.5, Paint()..color = AppTheme.player1Accent);

    // Return arc arrow.
    final path = Path()
      ..moveTo(pocketPos.dx + 16, pocketPos.dy - 2)
      ..quadraticBezierTo(
        size.width * 0.48,
        size.height * 0.14,
        centerPos.dx - 13,
        centerPos.dy - 3,
      );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = AppTheme.foulRed,
    );

    final tp = TextPainter(
      text: TextSpan(
        text: 'Striker Foul\n1 Own Coin Back (-${GameConstants.whiteCoinPoints})',
        style: TextStyle(
          color: AppTheme.textPrimary,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          height: math.max(1.2, 1.25),
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width);
    tp.paint(canvas, Offset((size.width - tp.width) / 2, size.height * 0.64));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

