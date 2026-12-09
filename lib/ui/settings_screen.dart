import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/game/logic/turn_manager.dart';
import 'package:carrom_game/ui/game_screen.dart';
import 'package:carrom_game/ui/profile_screen.dart';
import 'package:carrom_game/ui/rules_screen.dart';
import 'package:carrom_game/ui/widgets/menu_button.dart';
import 'package:carrom_game/ui/widgets/profile_avatar_badge.dart';

/// Persisted audio, haptics, timer, gameplay sensitivity, and Rules settings.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);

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
                        'Settings & Rules',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 20,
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
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
                      children: [
                        _ProfileEntryCard(
                          settings: settings,
                          onTap: () {
                            if (settings.vibrationEnabled) {
                              HapticFeedback.lightImpact();
                            }
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const ProfileScreen(),
                              ),
                            );
                          },
                        ),
                        _SettingSwitchCard(
                          icon: Icons.volume_up_rounded,
                          title: 'Sound Effects',
                          subtitle: 'Board strikes, pocket drops, and victory cues',
                          value: settings.soundEnabled,
                          onChanged: notifier.setSoundEnabled,
                        ),
                        _SettingSwitchCard(
                          icon: Icons.vibration_rounded,
                          title: 'Vibration & Haptics',
                          subtitle: 'Tactile feedback on shots, fouls, and countdown',
                          value: settings.vibrationEnabled,
                          onChanged: notifier.setVibrationEnabled,
                        ),
                        _SettingSwitchCard(
                          icon: Icons.timer_rounded,
                          title: 'Turn Timer (${GameConstants.turnTimeSeconds.round()}s)',
                          subtitle: 'Enforce per-shot clock and ${GameConstants.timeoutFoulAfter}-timeout foul rule',
                          value: settings.timerEnabled,
                          onChanged: notifier.setTimerEnabled,
                        ),
                        _SettingSwitchCard(
                          icon: Icons.timeline_rounded,
                          title: 'Show Aim Guide Line',
                          subtitle: 'Display forward dotted trajectory & target ring',
                          value: settings.showAimGuide,
                          onChanged: notifier.setShowAimGuide,
                        ),
                        _SettingSwitchCard(
                          key: const ValueKey<String>(
                            'settings_edge_aim_switch',
                          ),
                          icon: Icons.touch_app_rounded,
                          title: 'Bottom-Edge Aim Assist',
                          subtitle:
                              'Boost pull comfort near the bottom edge & show live power rail',
                          value: settings.compactEdgeAimAssist,
                          onChanged: notifier.setCompactEdgeAimAssist,
                        ),
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(16),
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
                                  const Icon(
                                    Icons.speed_rounded,
                                    color: AppTheme.queenGold,
                                    size: 22,
                                  ),
                                  const SizedBox(width: 10),
                                  const Expanded(
                                    child: Text(
                                      'Shot Power Sensitivity',
                                      style: TextStyle(
                                        color: AppTheme.textPrimary,
                                        fontSize: 15.5,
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
                                      color: AppTheme.backgroundDark,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: AppTheme.queenGold
                                            .withValues(alpha: 0.5),
                                      ),
                                    ),
                                    child: Text(
                                      '${settings.shotSensitivity.toStringAsFixed(2)}x',
                                      style: const TextStyle(
                                        color: AppTheme.queenGold,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Adjust how far you pull back to reach maximum striker power.',
                                style: TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 12.5,
                                ),
                              ),
                              SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  activeTrackColor: AppTheme.queenGold,
                                  inactiveTrackColor: AppTheme.hudBorder,
                                  thumbColor: AppTheme.queenGold,
                                ),
                                child: Slider(
                                  value: settings.shotSensitivity,
                                  min: GameConstants.minShotSensitivity,
                                  max: GameConstants.maxShotSensitivity,
                                  divisions: 10,
                                  onChanged: notifier.setShotSensitivity,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Material(
                            color: AppTheme.hudSurface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: AppTheme.queenGold.withValues(alpha: 0.45),
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: ListTile(
                              leading: const Icon(
                                Icons.menu_book_rounded,
                                color: AppTheme.queenGold,
                                size: GameConstants.menuIconSizeDp,
                              ),
                              title: const Text(
                                'How to Play / Rules',
                                style: TextStyle(
                                  color: AppTheme.textPrimary,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              subtitle: const Text(
                                'Points table, Queen cover, fouls & 30s timer',
                                style: TextStyle(
                                  color: AppTheme.textSecondary,
                                  fontSize: 12.5,
                                ),
                              ),
                              trailing: const Icon(
                                Icons.chevron_right_rounded,
                                color: AppTheme.queenGold,
                              ),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => RulesScreen(
                                      onStartGame: () {
                                        ref
                                            .read(turnManagerProvider.notifier)
                                            .resetMatch(
                                              swapColorsAndBreaker: false,
                                              gameMode: ref
                                                  .read(settingsProvider)
                                                  .preferredGameMode,
                                            );
                                        Navigator.of(context).pushReplacement(
                                          MaterialPageRoute<void>(
                                            builder: (_) => const GameScreen(),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        MenuButton(
                          label: 'Reset to Defaults',
                          icon: Icons.restart_alt_rounded,
                          isDanger: true,
                          height: 50,
                          onPressed: () {
                            notifier.resetToDefaults();
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                const SnackBar(
                                  content: Text('Settings reset to defaults'),
                                  duration: Duration(milliseconds: 1400),
                                ),
                              );
                          },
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

class _ProfileEntryCard extends StatelessWidget {
  const _ProfileEntryCard({
    required this.settings,
    required this.onTap,
  });

  final GameSettings settings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unlocked = ProfileTrophies.unlockedCount(settings.totalWins);
    final total = ProfileTrophies.catalog.length;
    final stage = settings.currentStage;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: AppTheme.hudSurfaceActive,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: AppTheme.queenGold.withValues(alpha: 0.55),
            width: 1.2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey<String>('settings_profile_card'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                ProfileAvatarBadge(
                  trophy: settings.equippedProfileIcon,
                  frame: settings.equippedProfileFrame,
                  size: 46,
                  selected: true,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'User Profile',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppTheme.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${settings.player1Name} • ${stage.stageLabel} • $unlocked/$total Trophies',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.queenGold,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.queenGold,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingSwitchCard extends StatelessWidget {
  const _SettingSwitchCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppTheme.hudSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppTheme.hudBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: SwitchListTile(
          value: value,
          onChanged: onChanged,
          activeThumbColor: AppTheme.queenGold,
          activeTrackColor: AppTheme.queenGold.withValues(alpha: 0.35),
          secondary: Icon(
            icon,
            color: value ? AppTheme.queenGold : AppTheme.textSecondary,
          ),
          title: Text(
            title,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12.5,
            ),
          ),
        ),
      ),
    );
  }
}
