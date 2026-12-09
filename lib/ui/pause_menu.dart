import 'package:flutter/material.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/ui/rules_screen.dart';
import 'package:carrom_game/ui/widgets/menu_button.dart';

/// In-game pause dialog overlay offering Resume, Restart, Rules (returning to
/// pause menu), and Home (with confirmation).
class PauseMenuDialog extends StatelessWidget {
  const PauseMenuDialog({
    super.key,
    required this.onResume,
    required this.onRestart,
    required this.onQuitToHome,
  });

  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onQuitToHome;

  Future<void> _confirmQuit(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.hudSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.hudBorder),
        ),
        title: const Text(
          'Quit current game?',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: const Text(
          'Your current match progress will be lost.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.foulRed,
              foregroundColor: AppTheme.textPrimary,
            ),
            child: const Text('Quit'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      onQuitToHome();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          decoration: BoxDecoration(
            color: AppTheme.hudSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: AppTheme.queenGold.withValues(alpha: 0.75),
              width: 1.6,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.6),
                blurRadius: 24,
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.pause_circle_filled_rounded,
                  color: AppTheme.queenGold,
                  size: 40,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Game Paused',
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Physics and turn timer are paused',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 18),
                MenuButton(
                  label: 'Resume',
                  icon: Icons.play_arrow_rounded,
                  isPrimary: true,
                  height: 50,
                  onPressed: onResume,
                ),
                const SizedBox(height: 10),
                MenuButton(
                  label: 'Restart',
                  icon: Icons.refresh_rounded,
                  height: 48,
                  onPressed: onRestart,
                ),
                const SizedBox(height: 10),
                MenuButton(
                  label: 'Rules',
                  icon: Icons.menu_book_rounded,
                  height: 48,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const RulesScreen(fromPauseMenu: true),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
                MenuButton(
                  label: 'Home',
                  icon: Icons.home_rounded,
                  isDanger: true,
                  height: 48,
                  onPressed: () => _confirmQuit(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

