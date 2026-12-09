import 'package:flutter/material.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/theme.dart';

/// Describes a selectable user profile avatar or unlockable win-stage trophy.
///
/// New images and progression tiers can be added by appending entries to
/// [ProfileTrophies.catalog] and placing their image files under
/// `assets/images/trophies/`.
@immutable
class ProfileTrophy {
  const ProfileTrophy({
    required this.id,
    required this.stageNumber,
    required this.title,
    required this.stageLabel,
    required this.description,
    required this.winsRequired,
    required this.accentColor,
    this.assetPath,
  });

  final String id;
  final int stageNumber;
  final String title;
  final String stageLabel;
  final String description;
  final int winsRequired;
  final Color accentColor;

  /// Flutter asset path for trophy artwork, or `null` for the built-in default
  /// user profile icon.
  final String? assetPath;

  bool isUnlocked(int totalWins) => totalWins >= winsRequired;

  int winsRemaining(int totalWins) =>
      isUnlocked(totalWins) ? 0 : (winsRequired - totalWins);
}

/// Extensible registry of user profile icons and game-level trophy unlocks.
class ProfileTrophies {
  ProfileTrophies._();

  static const String defaultId = 'default_user';

  /// Ordered progression catalog (default starter icon + Logos 2–5 trophies).
  static const List<ProfileTrophy> catalog = [
    ProfileTrophy(
      id: defaultId,
      stageNumber: 0,
      title: 'User Icon',
      stageLabel: 'Starter',
      description: 'Default player profile icon',
      winsRequired: GameConstants.defaultProfileWinsRequired,
      accentColor: AppTheme.textSecondary,
    ),
    ProfileTrophy(
      id: 'trophy_minimal_emblem',
      stageNumber: 1,
      title: 'Striker Emblem',
      stageLabel: 'Stage 1',
      description: 'Minimalist geometric emblem trophy',
      winsRequired: GameConstants.trophyStage1WinsRequired,
      accentColor: AppTheme.strikerRim,
      assetPath: 'assets/images/trophies/trophy_1_minimal_emblem.png',
    ),
    ProfileTrophy(
      id: 'trophy_birch_break',
      stageNumber: 2,
      title: 'Break Master',
      stageLabel: 'Stage 2',
      description: 'Tournament birch break-shot trophy',
      winsRequired: GameConstants.trophyStage2WinsRequired,
      accentColor: AppTheme.boardEdgeWood,
      assetPath: 'assets/images/trophies/trophy_2_birch_break.png',
    ),
    ProfileTrophy(
      id: 'trophy_royal_shield',
      stageNumber: 3,
      title: 'Royal Queen Shield',
      stageLabel: 'Stage 3',
      description: 'Championship gold & crown shield trophy',
      winsRequired: GameConstants.trophyStage3WinsRequired,
      accentColor: AppTheme.queenGold,
      assetPath: 'assets/images/trophies/trophy_3_royal_shield.png',
    ),
    ProfileTrophy(
      id: 'trophy_neon_esport',
      stageNumber: 4,
      title: 'Grandmaster Crest',
      stageLabel: 'Stage 4',
      description: 'Dual gold-cyan grandmaster trophy',
      winsRequired: GameConstants.trophyStage4WinsRequired,
      accentColor: AppTheme.queenRed,
      assetPath: 'assets/images/trophies/trophy_4_neon_esport.png',
    ),
  ];

  static ProfileTrophy get defaultTrophy => catalog.first;

  /// Looks up a trophy by [id], falling back safely to [defaultTrophy].
  static ProfileTrophy byId(String id) {
    for (final trophy in catalog) {
      if (trophy.id == id) return trophy;
    }
    return defaultTrophy;
  }

  /// Resolves the active profile icon, enforcing lock checks against [totalWins].
  static ProfileTrophy effectiveEquipped(String selectedId, int totalWins) {
    final chosen = byId(selectedId);
    return chosen.isUnlocked(totalWins) ? chosen : defaultTrophy;
  }

  /// Highest trophy stage currently reached by [totalWins].
  static ProfileTrophy currentStage(int totalWins) {
    var best = defaultTrophy;
    for (final trophy in catalog) {
      if (trophy.isUnlocked(totalWins)) {
        best = trophy;
      }
    }
    return best;
  }

  /// Next trophy waiting to be unlocked, or `null` if all stages are unlocked.
  static ProfileTrophy? nextToUnlock(int totalWins) {
    for (final trophy in catalog) {
      if (!trophy.isUnlocked(totalWins)) {
        return trophy;
      }
    }
    return null;
  }

  /// Total count of icons currently unlocked at [totalWins].
  static int unlockedCount(int totalWins) {
    var count = 0;
    for (final trophy in catalog) {
      if (trophy.isUnlocked(totalWins)) count++;
    }
    return count;
  }

  /// Returns trophies newly unlocked when wins advance from [before] to [after].
  static List<ProfileTrophy> newlyUnlockedBetween(int before, int after) {
    if (after <= before) return const [];
    return [
      for (final trophy in catalog)
        if (!trophy.isUnlocked(before) && trophy.isUnlocked(after)) trophy,
    ];
  }
}

