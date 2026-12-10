import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/game/logic/rules.dart';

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
    this.iconData,
  });

  final String id;
  final int stageNumber;
  final String title;
  final String stageLabel;
  final String description;
  final int winsRequired;
  final Color accentColor;

  /// Flutter asset path for trophy artwork, or `null` to render [iconData].
  final String? assetPath;

  /// Vector emblem fallback rendered inside [ProfileAvatarBadge] when
  /// [assetPath] is `null` or fails to load.
  final IconData? iconData;

  bool isUnlocked(int totalWins) => totalWins >= winsRequired;

  int winsRemaining(int totalWins) =>
      isUnlocked(totalWins) ? 0 : (winsRequired - totalWins);

  /// Normalized progress `[0.0, 1.0]` toward unlocking this stage.
  double progressToward(int totalWins) => winsRequired <= 0
      ? 1.0
      : (totalWins / winsRequired).clamp(0.0, 1.0);
}

/// Supplementary gameplay-skill or mode milestone displayed alongside win stages.
@immutable
class SkillMilestone {
  const SkillMilestone({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.accentColor,
    required this.currentValue,
    required this.targetValue,
    this.unitSuffix = '',
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color accentColor;
  final int currentValue;
  final int targetValue;
  final String unitSuffix;

  bool get isUnlocked => currentValue >= targetValue;

  int get clampedValue => math.min(currentValue, targetValue);

  double get progress =>
      targetValue <= 0 ? 1.0 : (clampedValue / targetValue).clamp(0.0, 1.0);

  String get progressLabel => isUnlocked
      ? 'Earned'
      : '$clampedValue/$targetValue${unitSuffix.isEmpty ? '' : ' $unitSuffix'}';
}

/// Extensible registry of user profile icons, win stages, and skill milestones.
class ProfileTrophies {
  ProfileTrophies._();

  static const String defaultId = 'default_user';

  /// Ordered progression catalog (Starter + bespoke trophy art + veteran tiers).
  static const List<ProfileTrophy> catalog = [
    ProfileTrophy(
      id: defaultId,
      stageNumber: 0,
      title: 'User Icon',
      stageLabel: 'Starter',
      description: 'Default player profile icon',
      winsRequired: GameConstants.defaultProfileWinsRequired,
      accentColor: AppTheme.textSecondary,
      iconData: Icons.person_rounded,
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
    ProfileTrophy(
      id: 'trophy_veteran_striker',
      stageNumber: 5,
      title: 'Veteran Striker',
      stageLabel: 'Stage 5',
      description: 'Silver & cyan striker commendation badge',
      winsRequired: GameConstants.trophyStage5WinsRequired,
      accentColor: AppTheme.strikerRim,
      iconData: Icons.military_tech_rounded,
    ),
    ProfileTrophy(
      id: 'trophy_master_champion',
      stageNumber: 6,
      title: 'Master Champion',
      stageLabel: 'Stage 6',
      description: 'Elite sapphire championship rosette',
      winsRequired: GameConstants.trophyStage6WinsRequired,
      accentColor: AppTheme.player2Accent,
      iconData: Icons.workspace_premium_rounded,
    ),
    ProfileTrophy(
      id: 'trophy_carrom_legend',
      stageNumber: 7,
      title: 'Carrom Legend',
      stageLabel: 'Stage 7',
      description: 'Century-club golden Carrom crown',
      winsRequired: GameConstants.trophyStage7WinsRequired,
      accentColor: AppTheme.queenGold,
      iconData: Icons.emoji_events_rounded,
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

  /// Builds supplementary gameplay-skill and mode milestones from saved career stats.
  static List<SkillMilestone> skillMilestones({
    required int queenCovers,
    required int computerWins,
    required int teamWins,
    required int cleanWins,
    required int bestWinStreak,
  }) {
    return [
      SkillMilestone(
        id: 'queen_collector',
        title: 'Queen Collector',
        description: 'Cover the red Queen while winning a match',
        icon: Icons.workspace_premium_rounded,
        accentColor: AppTheme.queenRed,
        currentValue: queenCovers,
        targetValue: GameConstants.queenCoversMilestoneTarget,
      ),
      SkillMilestone(
        id: 'computer_slayer',
        title: 'Computer Slayer',
        description: 'Defeat Computer in vs Computer mode',
        icon: Icons.memory_rounded,
        accentColor: AppTheme.strikerRim,
        currentValue: computerWins,
        targetValue: GameConstants.computerWinsMilestoneTarget,
      ),
      SkillMilestone(
        id: 'team_captain',
        title: 'Team Captain',
        description: 'Lead Team 1 to victory in Team (2v2) mode',
        icon: Icons.groups_rounded,
        accentColor: AppTheme.validGlow,
        currentValue: teamWins,
        targetValue: GameConstants.teamWinsMilestoneTarget,
      ),
      SkillMilestone(
        id: 'clean_sweep',
        title: 'Clean Sweep',
        description: 'Win matches without committing any foul',
        icon: Icons.verified_rounded,
        accentColor: AppTheme.player1Accent,
        currentValue: cleanWins,
        targetValue: GameConstants.cleanWinsMilestoneTarget,
      ),
      SkillMilestone(
        id: 'unstoppable_streak',
        title: 'Hot Streak',
        description: 'Build a consecutive win streak',
        icon: Icons.local_fire_department_rounded,
        accentColor: AppTheme.queenGold,
        currentValue: bestWinStreak,
        targetValue: GameConstants.winStreakMilestoneTarget,
        unitSuffix: 'streak',
      ),
    ];
  }
}

/// Unlockable avatar border & glow customization paired with trophy badges.
@immutable
class ProfileFrameStyle {
  const ProfileFrameStyle({
    required this.id,
    required this.title,
    required this.winsRequired,
    required this.borderColor,
    required this.glowColor,
  });

  final String id;
  final String title;
  final int winsRequired;
  final Color borderColor;
  final Color glowColor;

  bool isUnlocked(int totalWins) => totalWins >= winsRequired;
}

class ProfileFrames {
  ProfileFrames._();

  static const String defaultId = 'frame_classic_gold';

  static const List<ProfileFrameStyle> catalog = [
    ProfileFrameStyle(
      id: defaultId,
      title: 'Classic Gold',
      winsRequired: 0,
      borderColor: AppTheme.queenGold,
      glowColor: AppTheme.queenGold,
    ),
    ProfileFrameStyle(
      id: 'frame_striker_cyan',
      title: 'Striker Cyan',
      winsRequired: GameConstants.trophyStage1WinsRequired,
      borderColor: AppTheme.strikerRim,
      glowColor: AppTheme.strikerRim,
    ),
    ProfileFrameStyle(
      id: 'frame_victory_emerald',
      title: 'Victory Emerald',
      winsRequired: GameConstants.trophyStage2WinsRequired,
      borderColor: AppTheme.validGlow,
      glowColor: AppTheme.validGlow,
    ),
    ProfileFrameStyle(
      id: 'frame_queen_crimson',
      title: 'Queen Crimson',
      winsRequired: GameConstants.trophyStage3WinsRequired,
      borderColor: AppTheme.queenRed,
      glowColor: AppTheme.queenRed,
    ),
    ProfileFrameStyle(
      id: 'frame_royal_sapphire',
      title: 'Royal Sapphire',
      winsRequired: GameConstants.trophyStage4WinsRequired,
      borderColor: AppTheme.player2Accent,
      glowColor: AppTheme.player2Accent,
    ),
  ];

  static ProfileFrameStyle get defaultFrame => catalog.first;

  static ProfileFrameStyle byId(String id) {
    for (final frame in catalog) {
      if (frame.id == id) return frame;
    }
    return defaultFrame;
  }

  static ProfileFrameStyle effectiveEquipped(String id, int totalWins) {
    final chosen = byId(id);
    return chosen.isUnlocked(totalWins) ? chosen : defaultFrame;
  }
}

/// Visual board palette unlocked via career win milestones.
@immutable
class BoardThemeStyle {
  const BoardThemeStyle({
    required this.id,
    required this.title,
    required this.winsRequired,
    required this.frameOuter,
    required this.frameMid,
    required this.frameSecondaryDark,
    required this.frameInnerHighlight,
    required this.boardCenterWood,
    required this.boardMidWood,
    required this.boardEdgeWood,
    required this.boardGrain,
    required this.markingPrimary,
    required this.markingAccent,
    required this.goldStroke,
    required this.goldFill,
  });

  final String id;
  final String title;
  final int winsRequired;
  final Color frameOuter;
  final Color frameMid;
  final Color frameSecondaryDark;
  final Color frameInnerHighlight;
  final Color boardCenterWood;
  final Color boardMidWood;
  final Color boardEdgeWood;
  final Color boardGrain;
  final Color markingPrimary;
  final Color markingAccent;
  final Color goldStroke;
  final Color goldFill;

  bool isUnlocked(int totalWins) => totalWins >= winsRequired;
}

class BoardThemes {
  BoardThemes._();

  static const String defaultId = 'board_classic_birch';

  static const List<BoardThemeStyle> catalog = [
    BoardThemeStyle(
      id: defaultId,
      title: 'Classic Birch',
      winsRequired: 0,
      frameOuter: AppTheme.frameOuter,
      frameMid: AppTheme.frameMid,
      frameSecondaryDark: Color(0xFF3E2012),
      frameInnerHighlight: AppTheme.frameInnerHighlight,
      boardCenterWood: AppTheme.boardCenterWood,
      boardMidWood: Color(0xFFE7C28C),
      boardEdgeWood: AppTheme.boardEdgeWood,
      boardGrain: AppTheme.boardGrain,
      markingPrimary: AppTheme.markingDark,
      markingAccent: AppTheme.markingCrimson,
      goldStroke: Color(0xFFC88A2E),
      goldFill: Color(0xFFE4AA4B),
    ),
    BoardThemeStyle(
      id: 'board_walnut_match',
      title: 'Walnut Match',
      winsRequired: GameConstants.trophyStage2WinsRequired,
      frameOuter: Color(0xFF1F120A),
      frameMid: Color(0xFF3D2415),
      frameSecondaryDark: Color(0xFF2E1A0F),
      frameInnerHighlight: Color(0xFF5D3A24),
      boardCenterWood: Color(0xFFECD0A6),
      boardMidWood: Color(0xFFDFB882),
      boardEdgeWood: Color(0xFFC99B5E),
      boardGrain: Color(0x18543112),
      markingPrimary: Color(0xCC2C150B),
      markingAccent: Color(0xFF9F1D24),
      goldStroke: Color(0xFFD69934),
      goldFill: Color(0xFFEDC062),
    ),
    BoardThemeStyle(
      id: 'board_royal_mahogany',
      title: 'Royal Mahogany',
      winsRequired: GameConstants.trophyStage3WinsRequired,
      frameOuter: Color(0xFF2E0B10),
      frameMid: Color(0xFF5A1822),
      frameSecondaryDark: Color(0xFF431119),
      frameInnerHighlight: Color(0xFF832A38),
      boardCenterWood: Color(0xFFF6DFBD),
      boardMidWood: Color(0xFFEAC899),
      boardEdgeWood: Color(0xFFD5A66E),
      boardGrain: Color(0x165F2A1A),
      markingPrimary: Color(0xCC3A1216),
      markingAccent: Color(0xFFBA1C2C),
      goldStroke: Color(0xFFD99A2B),
      goldFill: Color(0xFFF5C451),
    ),
    BoardThemeStyle(
      id: 'board_midnight_ebony',
      title: 'Midnight Ebony',
      winsRequired: GameConstants.trophyStage4WinsRequired,
      frameOuter: Color(0xFF0D1420),
      frameMid: Color(0xFF1D2A3D),
      frameSecondaryDark: Color(0xFF131D2B),
      frameInnerHighlight: Color(0xFF344966),
      boardCenterWood: Color(0xFFEADCC6),
      boardMidWood: Color(0xFFDCC7A8),
      boardEdgeWood: Color(0xFFC4AB88),
      boardGrain: Color(0x15222C3A),
      markingPrimary: Color(0xCC1B2433),
      markingAccent: Color(0xFFC8263A),
      goldStroke: Color(0xFFDEA238),
      goldFill: Color(0xFFF6C963),
    ),
  ];

  static BoardThemeStyle get defaultTheme => catalog.first;

  static BoardThemeStyle byId(String id) {
    for (final theme in catalog) {
      if (theme.id == id) return theme;
    }
    return defaultTheme;
  }

  static BoardThemeStyle effectiveEquipped(String id, int totalWins) {
    final chosen = byId(id);
    return chosen.isUnlocked(totalWins) ? chosen : defaultTheme;
  }
}

/// Visual striker surface skin unlocked via career win milestones.
@immutable
class StrikerSkinStyle {
  const StrikerSkinStyle({
    required this.id,
    required this.title,
    required this.winsRequired,
    required this.gradientColors,
    required this.emblemColor,
    required this.rimColor,
    required this.haloColor,
  });

  final String id;
  final String title;
  final int winsRequired;
  final List<Color> gradientColors;
  final Color emblemColor;
  final Color rimColor;
  final Color haloColor;

  bool isUnlocked(int totalWins) => totalWins >= winsRequired;
}

class StrikerSkins {
  StrikerSkins._();

  static const String defaultId = 'striker_tournament_sky';

  static const List<StrikerSkinStyle> catalog = [
    StrikerSkinStyle(
      id: defaultId,
      title: 'Tournament Sky',
      winsRequired: 0,
      gradientColors: [
        Color(0xFFFFFFFF),
        Color(0xFFE0F2FE),
        Color(0xFF38BDF8),
        Color(0xFF0C4A6E),
      ],
      emblemColor: Color(0xAA075985),
      rimColor: Color(0xFF0F172A),
      haloColor: AppTheme.strikerRim,
    ),
    StrikerSkinStyle(
      id: 'striker_ivory_gold',
      title: 'Ivory Gold',
      winsRequired: GameConstants.trophyStage1WinsRequired,
      gradientColors: [
        Color(0xFFFFFFFF),
        Color(0xFFFFF4D2),
        Color(0xFFF5C451),
        Color(0xFF8A5A10),
      ],
      emblemColor: Color(0xBB7A4B08),
      rimColor: Color(0xFF332005),
      haloColor: AppTheme.queenGold,
    ),
    StrikerSkinStyle(
      id: 'striker_queen_crimson',
      title: 'Queen Crimson',
      winsRequired: GameConstants.trophyStage3WinsRequired,
      gradientColors: [
        Color(0xFFFFF1F2),
        Color(0xFFFECDD3),
        Color(0xFFD92638),
        Color(0xFF6B0B17),
      ],
      emblemColor: Color(0xBB7D0D1A),
      rimColor: Color(0xFF28050A),
      haloColor: AppTheme.queenRed,
    ),
    StrikerSkinStyle(
      id: 'striker_emerald_pulse',
      title: 'Emerald Pulse',
      winsRequired: GameConstants.trophyStage4WinsRequired,
      gradientColors: [
        Color(0xFFF0FDF4),
        Color(0xFFBBF7D0),
        Color(0xFF22C55E),
        Color(0xFF14532D),
      ],
      emblemColor: Color(0xBB166534),
      rimColor: Color(0xFF052E16),
      haloColor: AppTheme.validGlow,
    ),
    StrikerSkinStyle(
      id: 'striker_platinum_legend',
      title: 'Platinum Prism',
      winsRequired: GameConstants.trophyStage5WinsRequired,
      gradientColors: [
        Color(0xFFFFFFFF),
        Color(0xFFE2E8F0),
        Color(0xFF818CF8),
        Color(0xFF312E81),
      ],
      emblemColor: Color(0xBB3730A3),
      rimColor: Color(0xFF1E1B4B),
      haloColor: AppTheme.player2Accent,
    ),
  ];

  static StrikerSkinStyle get defaultSkin => catalog.first;

  static StrikerSkinStyle byId(String id) {
    for (final skin in catalog) {
      if (skin.id == id) return skin;
    }
    return defaultSkin;
  }

  static StrikerSkinStyle effectiveEquipped(String id, int totalWins) {
    final chosen = byId(id);
    return chosen.isUnlocked(totalWins) ? chosen : defaultSkin;
  }
}

/// Persisted snapshot of one completed local match for Profile Match History.
@immutable
class MatchHistoryEntry {
  const MatchHistoryEntry({
    required this.timestampMs,
    required this.gameMode,
    required this.player1Name,
    required this.player2Name,
    required this.player1Score,
    required this.player2Score,
    required this.winnerLabel,
    required this.isDraw,
    required this.player1Won,
    this.queenOwnerLabel,
    this.player1Clean = false,
  });

  final int timestampMs;
  final GameMode gameMode;
  final String player1Name;
  final String player2Name;
  final int player1Score;
  final int player2Score;
  final String winnerLabel;
  final bool isDraw;
  final bool player1Won;
  final String? queenOwnerLabel;
  final bool player1Clean;

  String get modeLabel {
    switch (gameMode) {
      case GameMode.twoPlayer:
        return '2 Players';
      case GameMode.vsComputer:
        return 'vs Computer';
      case GameMode.team:
        return 'Team 2v2';
    }
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        't': timestampMs,
        'm': gameMode.name,
        'p1': player1Name,
        'p2': player2Name,
        's1': player1Score,
        's2': player2Score,
        'w': winnerLabel,
        'd': isDraw,
        'w1': player1Won,
        if (queenOwnerLabel != null) 'q': queenOwnerLabel,
        'c': player1Clean,
      };

  static MatchHistoryEntry? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    try {
      final modeName = raw['m'] as String? ?? GameMode.twoPlayer.name;
      final mode = GameMode.values.firstWhere(
        (e) => e.name == modeName,
        orElse: () => GameMode.twoPlayer,
      );
      return MatchHistoryEntry(
        timestampMs: (raw['t'] as num?)?.toInt() ?? 0,
        gameMode: mode,
        player1Name: (raw['p1'] as String?) ?? GameConstants.defaultPlayer1Name,
        player2Name: (raw['p2'] as String?) ?? GameConstants.defaultPlayer2Name,
        player1Score: (raw['s1'] as num?)?.toInt() ?? 0,
        player2Score: (raw['s2'] as num?)?.toInt() ?? 0,
        winnerLabel: (raw['w'] as String?) ?? 'Draw',
        isDraw: (raw['d'] as bool?) ?? false,
        player1Won: (raw['w1'] as bool?) ?? false,
        queenOwnerLabel: raw['q'] as String?,
        player1Clean: (raw['c'] as bool?) ?? false,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Selectable accent colors for Player 2 / Opponent Team badges.
class ProfileColorPresets {
  ProfileColorPresets._();

  static const List<Color> swatches = [
    AppTheme.player2Accent,
    Color(0xFFAB47BC),
    Color(0xFFEF5350),
    Color(0xFFFFA726),
    Color(0xFF26A69A),
  ];

  static const List<String> labels = [
    'Cyan',
    'Purple',
    'Ruby',
    'Amber',
    'Teal',
  ];

  static Color colorAt(int index) =>
      swatches[index.clamp(0, swatches.length - 1)];

  static String labelAt(int index) =>
      labels[index.clamp(0, labels.length - 1)];
}

/// Persistent head-to-head match summary against a specific opponent.
@immutable
class RivalRecord {
  const RivalRecord({
    required this.opponentName,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.lastPlayedMs,
  });

  final String opponentName;
  final int wins;
  final int losses;
  final int draws;
  final int lastPlayedMs;

  int get totalMatches => wins + losses + draws;

  int get winRatePct => totalMatches <= 0
      ? 0
      : ((wins / totalMatches) * 100).clamp(0, 100).round();

  Map<String, dynamic> toJson() => <String, dynamic>{
        'n': opponentName,
        'w': wins,
        'l': losses,
        'd': draws,
        't': lastPlayedMs,
      };

  static RivalRecord? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    try {
      final name = (raw['n'] as String?)?.trim() ?? '';
      if (name.isEmpty) return null;
      return RivalRecord(
        opponentName: name,
        wins: math.max(0, (raw['w'] as num?)?.toInt() ?? 0),
        losses: math.max(0, (raw['l'] as num?)?.toInt() ?? 0),
        draws: math.max(0, (raw['d'] as num?)?.toInt() ?? 0),
        lastPlayedMs: math.max(0, (raw['t'] as num?)?.toInt() ?? 0),
      );
    } catch (_) {
      return null;
    }
  }
}

