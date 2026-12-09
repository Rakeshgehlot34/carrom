import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/game/logic/rules.dart';

/// Immutable user preferences, saved local player names, career winnings, and
/// equipped profile icon.
class GameSettings {
  const GameSettings({
    this.soundEnabled = GameConstants.defaultSoundEnabled,
    this.vibrationEnabled = GameConstants.defaultVibrationEnabled,
    this.timerEnabled = GameConstants.defaultTimerEnabled,
    this.showAimGuide = GameConstants.defaultShowAimGuide,
    this.shotSensitivity = GameConstants.defaultShotSensitivity,
    this.player1Name = GameConstants.defaultPlayer1Name,
    this.player2Name = GameConstants.defaultPlayer2Name,
    this.team1PartnerName = GameConstants.defaultTeam1PartnerName,
    this.team2Player1Name = GameConstants.defaultTeam2Player1Name,
    this.team2Player2Name = GameConstants.defaultTeam2Player2Name,
    this.preferredGameMode = GameMode.twoPlayer,
    this.totalWins = 0,
    this.player1Wins = 0,
    this.player2Wins = 0,
    this.totalDraws = 0,
    this.matchesPlayed = 0,
    this.computerWins = 0,
    this.teamWins = 0,
    this.queenCovers = 0,
    this.cleanWins = 0,
    this.currentWinStreak = 0,
    this.bestWinStreak = 0,
    this.computerMatches = 0,
    this.computerLosses = 0,
    this.twoPlayerMatches = 0,
    this.twoPlayerDraws = 0,
    this.teamMatches = 0,
    this.highestMatchScore = 0,
    this.selectedProfileIconId = ProfileTrophies.defaultId,
    this.selectedProfileFrameId = ProfileFrames.defaultId,
    this.selectedBoardThemeId = BoardThemes.defaultId,
    this.selectedStrikerSkinId = StrikerSkins.defaultId,
    this.matchHistory = const [],
  });

  final bool soundEnabled;
  final bool vibrationEnabled;
  final bool timerEnabled;
  final bool showAimGuide;
  final double shotSensitivity;
  final String player1Name;
  final String player2Name;
  final String team1PartnerName;
  final String team2Player1Name;
  final String team2Player2Name;
  final GameMode preferredGameMode;

  // Persistent career profile stats & trophy selection.
  final int totalWins;
  final int player1Wins;
  final int player2Wins;
  final int totalDraws;
  final int matchesPlayed;
  final int computerWins;
  final int teamWins;
  final int queenCovers;
  final int cleanWins;
  final int currentWinStreak;
  final int bestWinStreak;
  final int computerMatches;
  final int computerLosses;
  final int twoPlayerMatches;
  final int twoPlayerDraws;
  final int teamMatches;
  final int highestMatchScore;
  final String selectedProfileIconId;
  final String selectedProfileFrameId;
  final String selectedBoardThemeId;
  final String selectedStrikerSkinId;
  final List<MatchHistoryEntry> matchHistory;

  ProfileTrophy get equippedProfileIcon =>
      ProfileTrophies.effectiveEquipped(selectedProfileIconId, totalWins);

  ProfileFrameStyle get equippedProfileFrame =>
      ProfileFrames.effectiveEquipped(selectedProfileFrameId, totalWins);

  BoardThemeStyle get equippedBoardTheme =>
      BoardThemes.effectiveEquipped(selectedBoardThemeId, totalWins);

  StrikerSkinStyle get equippedStrikerSkin =>
      StrikerSkins.effectiveEquipped(selectedStrikerSkinId, totalWins);

  ProfileTrophy get currentStage => ProfileTrophies.currentStage(totalWins);

  ProfileTrophy? get nextTrophy => ProfileTrophies.nextToUnlock(totalWins);

  int get queenCoverRatePct => totalWins <= 0
      ? 0
      : ((queenCovers / totalWins) * 100).clamp(0, 100).round();

  int get computerWinPct => computerMatches <= 0
      ? 0
      : ((computerWins / computerMatches) * 100).clamp(0, 100).round();

  int get teamWinPct => teamMatches <= 0
      ? 0
      : ((teamWins / teamMatches) * 100).clamp(0, 100).round();

  List<SkillMilestone> get skillMilestones => ProfileTrophies.skillMilestones(
        queenCovers: queenCovers,
        computerWins: computerWins,
        teamWins: teamWins,
        cleanWins: cleanWins,
        bestWinStreak: bestWinStreak,
      );

  /// Trims whitespace, clamps to [GameConstants.maxPlayerNameLength], and
  /// falls back to [fallback] if the trimmed string is empty.
  static String sanitizePlayerName(String raw, String fallback) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return fallback;
    if (trimmed.length <= GameConstants.maxPlayerNameLength) {
      return trimmed;
    }
    return trimmed.substring(0, GameConstants.maxPlayerNameLength).trimRight();
  }

  GameSettings copyWith({
    bool? soundEnabled,
    bool? vibrationEnabled,
    bool? timerEnabled,
    bool? showAimGuide,
    double? shotSensitivity,
    String? player1Name,
    String? player2Name,
    String? team1PartnerName,
    String? team2Player1Name,
    String? team2Player2Name,
    GameMode? preferredGameMode,
    int? totalWins,
    int? player1Wins,
    int? player2Wins,
    int? totalDraws,
    int? matchesPlayed,
    int? computerWins,
    int? teamWins,
    int? queenCovers,
    int? cleanWins,
    int? currentWinStreak,
    int? bestWinStreak,
    int? computerMatches,
    int? computerLosses,
    int? twoPlayerMatches,
    int? twoPlayerDraws,
    int? teamMatches,
    int? highestMatchScore,
    String? selectedProfileIconId,
    String? selectedProfileFrameId,
    String? selectedBoardThemeId,
    String? selectedStrikerSkinId,
    List<MatchHistoryEntry>? matchHistory,
  }) {
    return GameSettings(
      soundEnabled: soundEnabled ?? this.soundEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      timerEnabled: timerEnabled ?? this.timerEnabled,
      showAimGuide: showAimGuide ?? this.showAimGuide,
      shotSensitivity: (shotSensitivity ?? this.shotSensitivity).clamp(
        GameConstants.minShotSensitivity,
        GameConstants.maxShotSensitivity,
      ),
      player1Name: player1Name ?? this.player1Name,
      player2Name: player2Name ?? this.player2Name,
      team1PartnerName: team1PartnerName ?? this.team1PartnerName,
      team2Player1Name: team2Player1Name ?? this.team2Player1Name,
      team2Player2Name: team2Player2Name ?? this.team2Player2Name,
      preferredGameMode: preferredGameMode ?? this.preferredGameMode,
      totalWins: math.max(0, totalWins ?? this.totalWins),
      player1Wins: math.max(0, player1Wins ?? this.player1Wins),
      player2Wins: math.max(0, player2Wins ?? this.player2Wins),
      totalDraws: math.max(0, totalDraws ?? this.totalDraws),
      matchesPlayed: math.max(0, matchesPlayed ?? this.matchesPlayed),
      computerWins: math.max(0, computerWins ?? this.computerWins),
      teamWins: math.max(0, teamWins ?? this.teamWins),
      queenCovers: math.max(0, queenCovers ?? this.queenCovers),
      cleanWins: math.max(0, cleanWins ?? this.cleanWins),
      currentWinStreak: math.max(0, currentWinStreak ?? this.currentWinStreak),
      bestWinStreak: math.max(0, bestWinStreak ?? this.bestWinStreak),
      computerMatches: math.max(0, computerMatches ?? this.computerMatches),
      computerLosses: math.max(0, computerLosses ?? this.computerLosses),
      twoPlayerMatches: math.max(0, twoPlayerMatches ?? this.twoPlayerMatches),
      twoPlayerDraws: math.max(0, twoPlayerDraws ?? this.twoPlayerDraws),
      teamMatches: math.max(0, teamMatches ?? this.teamMatches),
      highestMatchScore: math.max(0, highestMatchScore ?? this.highestMatchScore),
      selectedProfileIconId:
          selectedProfileIconId ?? this.selectedProfileIconId,
      selectedProfileFrameId:
          selectedProfileFrameId ?? this.selectedProfileFrameId,
      selectedBoardThemeId:
          selectedBoardThemeId ?? this.selectedBoardThemeId,
      selectedStrikerSkinId:
          selectedStrikerSkinId ?? this.selectedStrikerSkinId,
      matchHistory: List.unmodifiable(matchHistory ?? this.matchHistory),
    );
  }
}

/// Optional preloaded [SharedPreferences] instance injected in `main.dart`.
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

/// Persistent Riverpod notifier managing [GameSettings] and user trophy profile
/// via `shared_preferences`.
class SettingsNotifier extends Notifier<GameSettings> {
  static const _kSound = 'carrom_sound_enabled';
  static const _kVibration = 'carrom_vibration_enabled';
  static const _kTimer = 'carrom_timer_enabled';
  static const _kAimGuide = 'carrom_show_aim_guide';
  static const _kSensitivity = 'carrom_shot_sensitivity';
  static const _kP1Name = 'carrom_player1_name';
  static const _kP2Name = 'carrom_player2_name';
  static const _kTeam1Partner = 'carrom_team1_partner_name';
  static const _kTeam2P1 = 'carrom_team2_p1_name';
  static const _kTeam2P2 = 'carrom_team2_p2_name';
  static const _kGameMode = 'carrom_preferred_game_mode';
  static const _kTotalWins = 'carrom_profile_total_wins';
  static const _kP1Wins = 'carrom_profile_p1_wins';
  static const _kP2Wins = 'carrom_profile_p2_wins';
  static const _kTotalDraws = 'carrom_profile_total_draws';
  static const _kMatchesPlayed = 'carrom_profile_matches_played';
  static const _kComputerWins = 'carrom_profile_computer_wins';
  static const _kTeamWins = 'carrom_profile_team_wins';
  static const _kQueenCovers = 'carrom_profile_queen_covers';
  static const _kCleanWins = 'carrom_profile_clean_wins';
  static const _kCurrentStreak = 'carrom_profile_current_streak';
  static const _kBestStreak = 'carrom_profile_best_streak';
  static const _kComputerMatches = 'carrom_profile_computer_matches';
  static const _kComputerLosses = 'carrom_profile_computer_losses';
  static const _kTwoPlayerMatches = 'carrom_profile_two_player_matches';
  static const _kTwoPlayerDraws = 'carrom_profile_two_player_draws';
  static const _kTeamMatches = 'carrom_profile_team_matches';
  static const _kHighestScore = 'carrom_profile_highest_score';
  static const _kProfileIconId = 'carrom_profile_selected_icon_id';
  static const _kProfileFrameId = 'carrom_profile_selected_frame_id';
  static const _kBoardThemeId = 'carrom_profile_selected_board_theme_id';
  static const _kStrikerSkinId = 'carrom_profile_selected_striker_skin_id';
  static const _kMatchHistory = 'carrom_profile_match_history';

  SharedPreferences? _prefs;
  bool _isDisposed = false;
  bool _hasLocalMutation = false;

  @override
  GameSettings build() {
    _isDisposed = false;
    _hasLocalMutation = false;
    ref.onDispose(() {
      _isDisposed = true;
    });

    _prefs = ref.read(sharedPreferencesProvider);
    if (_prefs != null) {
      return _readFromPrefs(_prefs!);
    }

    _loadAsync();
    return const GameSettings();
  }

  GameSettings get currentSettings => state;

  Future<void> _loadAsync() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_isDisposed) return;
      _prefs = prefs;
      if (_hasLocalMutation) return;
      state = _readFromPrefs(prefs);
    } catch (_) {
      // Safe fallback in headless tests without platform channels.
    }
  }

  GameSettings _readFromPrefs(SharedPreferences prefs) {
    final sensitivity = (prefs.getDouble(_kSensitivity) ??
            GameConstants.defaultShotSensitivity)
        .clamp(
      GameConstants.minShotSensitivity,
      GameConstants.maxShotSensitivity,
    );

    final totalWins = math.max(0, prefs.getInt(_kTotalWins) ?? 0);
    final rawIconId =
        prefs.getString(_kProfileIconId) ?? ProfileTrophies.defaultId;
    final validIconId =
        ProfileTrophies.effectiveEquipped(rawIconId, totalWins).id;
    final rawFrameId =
        prefs.getString(_kProfileFrameId) ?? ProfileFrames.defaultId;
    final validFrameId =
        ProfileFrames.effectiveEquipped(rawFrameId, totalWins).id;
    final rawBoardId =
        prefs.getString(_kBoardThemeId) ?? BoardThemes.defaultId;
    final validBoardId =
        BoardThemes.effectiveEquipped(rawBoardId, totalWins).id;
    final rawStrikerId =
        prefs.getString(_kStrikerSkinId) ?? StrikerSkins.defaultId;
    final validStrikerId =
        StrikerSkins.effectiveEquipped(rawStrikerId, totalWins).id;

    final rawHistory = prefs.getString(_kMatchHistory);
    final history = _decodeHistory(rawHistory);

    return GameSettings(
      soundEnabled: prefs.getBool(_kSound) ?? GameConstants.defaultSoundEnabled,
      vibrationEnabled:
          prefs.getBool(_kVibration) ?? GameConstants.defaultVibrationEnabled,
      timerEnabled: prefs.getBool(_kTimer) ?? GameConstants.defaultTimerEnabled,
      showAimGuide:
          prefs.getBool(_kAimGuide) ?? GameConstants.defaultShowAimGuide,
      shotSensitivity: sensitivity,
      player1Name: GameSettings.sanitizePlayerName(
        prefs.getString(_kP1Name) ?? '',
        GameConstants.defaultPlayer1Name,
      ),
      player2Name: GameSettings.sanitizePlayerName(
        prefs.getString(_kP2Name) ?? '',
        GameConstants.defaultPlayer2Name,
      ),
      team1PartnerName: GameSettings.sanitizePlayerName(
        prefs.getString(_kTeam1Partner) ?? '',
        GameConstants.defaultTeam1PartnerName,
      ),
      team2Player1Name: GameSettings.sanitizePlayerName(
        prefs.getString(_kTeam2P1) ?? '',
        GameConstants.defaultTeam2Player1Name,
      ),
      team2Player2Name: GameSettings.sanitizePlayerName(
        prefs.getString(_kTeam2P2) ?? '',
        GameConstants.defaultTeam2Player2Name,
      ),
      preferredGameMode: _parseGameMode(prefs.getString(_kGameMode)),
      totalWins: totalWins,
      player1Wins: math.max(0, prefs.getInt(_kP1Wins) ?? 0),
      player2Wins: math.max(0, prefs.getInt(_kP2Wins) ?? 0),
      totalDraws: math.max(0, prefs.getInt(_kTotalDraws) ?? 0),
      matchesPlayed: math.max(0, prefs.getInt(_kMatchesPlayed) ?? 0),
      computerWins: math.max(0, prefs.getInt(_kComputerWins) ?? 0),
      teamWins: math.max(0, prefs.getInt(_kTeamWins) ?? 0),
      queenCovers: math.max(0, prefs.getInt(_kQueenCovers) ?? 0),
      cleanWins: math.max(0, prefs.getInt(_kCleanWins) ?? 0),
      currentWinStreak: math.max(0, prefs.getInt(_kCurrentStreak) ?? 0),
      bestWinStreak: math.max(0, prefs.getInt(_kBestStreak) ?? 0),
      computerMatches: math.max(0, prefs.getInt(_kComputerMatches) ?? 0),
      computerLosses: math.max(0, prefs.getInt(_kComputerLosses) ?? 0),
      twoPlayerMatches: math.max(0, prefs.getInt(_kTwoPlayerMatches) ?? 0),
      twoPlayerDraws: math.max(0, prefs.getInt(_kTwoPlayerDraws) ?? 0),
      teamMatches: math.max(0, prefs.getInt(_kTeamMatches) ?? 0),
      highestMatchScore: math.max(0, prefs.getInt(_kHighestScore) ?? 0),
      selectedProfileIconId: validIconId,
      selectedProfileFrameId: validFrameId,
      selectedBoardThemeId: validBoardId,
      selectedStrikerSkinId: validStrikerId,
      matchHistory: history,
    );
  }

  List<MatchHistoryEntry> _decodeHistory(String? rawJson) {
    if (rawJson == null || rawJson.isEmpty) return const [];
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! List) return const [];
      final entries = <MatchHistoryEntry>[];
      for (final item in decoded) {
        final entry = MatchHistoryEntry.fromJson(item);
        if (entry != null) {
          entries.add(entry);
        }
        if (entries.length >= GameConstants.maxMatchHistoryEntries) break;
      }
      return List.unmodifiable(entries);
    } catch (_) {
      return const [];
    }
  }

  Future<void> _persist(GameSettings next) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      if (_isDisposed) return;
      _prefs = prefs;
      await prefs.setBool(_kSound, next.soundEnabled);
      await prefs.setBool(_kVibration, next.vibrationEnabled);
      await prefs.setBool(_kTimer, next.timerEnabled);
      await prefs.setBool(_kAimGuide, next.showAimGuide);
      await prefs.setDouble(_kSensitivity, next.shotSensitivity);
      await prefs.setString(_kP1Name, next.player1Name);
      await prefs.setString(_kP2Name, next.player2Name);
      await prefs.setString(_kTeam1Partner, next.team1PartnerName);
      await prefs.setString(_kTeam2P1, next.team2Player1Name);
      await prefs.setString(_kTeam2P2, next.team2Player2Name);
      await prefs.setString(_kGameMode, next.preferredGameMode.name);
      await prefs.setInt(_kTotalWins, next.totalWins);
      await prefs.setInt(_kP1Wins, next.player1Wins);
      await prefs.setInt(_kP2Wins, next.player2Wins);
      await prefs.setInt(_kTotalDraws, next.totalDraws);
      await prefs.setInt(_kMatchesPlayed, next.matchesPlayed);
      await prefs.setInt(_kComputerWins, next.computerWins);
      await prefs.setInt(_kTeamWins, next.teamWins);
      await prefs.setInt(_kQueenCovers, next.queenCovers);
      await prefs.setInt(_kCleanWins, next.cleanWins);
      await prefs.setInt(_kCurrentStreak, next.currentWinStreak);
      await prefs.setInt(_kBestStreak, next.bestWinStreak);
      await prefs.setInt(_kComputerMatches, next.computerMatches);
      await prefs.setInt(_kComputerLosses, next.computerLosses);
      await prefs.setInt(_kTwoPlayerMatches, next.twoPlayerMatches);
      await prefs.setInt(_kTwoPlayerDraws, next.twoPlayerDraws);
      await prefs.setInt(_kTeamMatches, next.teamMatches);
      await prefs.setInt(_kHighestScore, next.highestMatchScore);
      await prefs.setString(_kProfileIconId, next.selectedProfileIconId);
      await prefs.setString(_kProfileFrameId, next.selectedProfileFrameId);
      await prefs.setString(_kBoardThemeId, next.selectedBoardThemeId);
      await prefs.setString(_kStrikerSkinId, next.selectedStrikerSkinId);
      await prefs.setString(
        _kMatchHistory,
        jsonEncode([for (final e in next.matchHistory) e.toJson()]),
      );
    } catch (_) {
      // Ignore persistence failures when platform storage is unavailable.
    }
  }

  void _update(GameSettings next) {
    if (_isDisposed) return;
    _hasLocalMutation = true;
    state = next;
    _persist(next);
  }

  void setSoundEnabled(bool value) =>
      _update(state.copyWith(soundEnabled: value));

  void setVibrationEnabled(bool value) =>
      _update(state.copyWith(vibrationEnabled: value));

  void setTimerEnabled(bool value) =>
      _update(state.copyWith(timerEnabled: value));

  void setShowAimGuide(bool value) =>
      _update(state.copyWith(showAimGuide: value));

  void setShotSensitivity(double value) =>
      _update(state.copyWith(shotSensitivity: value));

  void setPlayer1Name(String raw) {
    final cleaned = GameSettings.sanitizePlayerName(
      raw,
      GameConstants.defaultPlayer1Name,
    );
    _update(state.copyWith(player1Name: cleaned));
  }

  void setPlayer2Name(String raw) {
    final cleaned = GameSettings.sanitizePlayerName(
      raw,
      GameConstants.defaultPlayer2Name,
    );
    _update(state.copyWith(player2Name: cleaned));
  }

  GameMode _parseGameMode(String? raw) {
    for (final mode in GameMode.values) {
      if (mode.name == raw) return mode;
    }
    return GameMode.twoPlayer;
  }

  void setTeam1PartnerName(String raw) {
    final cleaned = GameSettings.sanitizePlayerName(
      raw,
      GameConstants.defaultTeam1PartnerName,
    );
    _update(state.copyWith(team1PartnerName: cleaned));
  }

  void setTeam2Player1Name(String raw) {
    final cleaned = GameSettings.sanitizePlayerName(
      raw,
      GameConstants.defaultTeam2Player1Name,
    );
    _update(state.copyWith(team2Player1Name: cleaned));
  }

  void setTeam2Player2Name(String raw) {
    final cleaned = GameSettings.sanitizePlayerName(
      raw,
      GameConstants.defaultTeam2Player2Name,
    );
    _update(state.copyWith(team2Player2Name: cleaned));
  }

  void setPreferredGameMode(GameMode mode) =>
      _update(state.copyWith(preferredGameMode: mode));

  /// Equips [iconId] if it is unlocked for the user's current [totalWins].
  bool selectProfileIcon(String iconId) {
    if (_isDisposed) return false;
    final trophy = ProfileTrophies.byId(iconId);
    if (!trophy.isUnlocked(state.totalWins)) {
      return false;
    }
    _update(state.copyWith(selectedProfileIconId: trophy.id));
    return true;
  }

  /// Equips [frameId] if unlocked for the user's current [totalWins].
  bool selectProfileFrame(String frameId) {
    if (_isDisposed) return false;
    final frame = ProfileFrames.byId(frameId);
    if (!frame.isUnlocked(state.totalWins)) {
      return false;
    }
    _update(state.copyWith(selectedProfileFrameId: frame.id));
    return true;
  }

  /// Equips [themeId] if unlocked for the user's current [totalWins].
  bool selectBoardTheme(String themeId) {
    if (_isDisposed) return false;
    final theme = BoardThemes.byId(themeId);
    if (!theme.isUnlocked(state.totalWins)) {
      return false;
    }
    _update(state.copyWith(selectedBoardThemeId: theme.id));
    return true;
  }

  /// Equips [skinId] if unlocked for the user's current [totalWins].
  bool selectStrikerSkin(String skinId) {
    if (_isDisposed) return false;
    final skin = StrikerSkins.byId(skinId);
    if (!skin.isUnlocked(state.totalWins)) {
      return false;
    }
    _update(state.copyWith(selectedStrikerSkinId: skin.id));
    return true;
  }

  /// Records a completed match result and returns any trophies newly unlocked.
  ///
  /// In [GameMode.vsComputer], only Player 1 (the real user) defeating Computer
  /// advances [totalWins] and trophy unlocks; a Computer victory still logs
  /// [matchesPlayed].
  List<ProfileTrophy> recordMatchResult({
    required bool isDraw,
    bool isPlayer1Winner = false,
    bool isPlayer2Winner = false,
    GameMode gameMode = GameMode.twoPlayer,
    bool winnerCoveredQueen = false,
    bool winnerCleanSweep = false,
    int? player1Score,
    MatchHistoryEntry? historyEntry,
  }) {
    if (_isDisposed) return const [];
    final previousWins = state.totalWins;
    final countsForTrophies = !isDraw &&
        (gameMode == GameMode.twoPlayer || isPlayer1Winner);
    final nextWins = countsForTrophies ? previousWins + 1 : previousWins;

    final nextComputerWins =
        (!isDraw && gameMode == GameMode.vsComputer && isPlayer1Winner)
            ? state.computerWins + 1
            : state.computerWins;
    final nextComputerMatches = gameMode == GameMode.vsComputer
        ? state.computerMatches + 1
        : state.computerMatches;
    final nextComputerLosses =
        (!isDraw && gameMode == GameMode.vsComputer && isPlayer2Winner)
            ? state.computerLosses + 1
            : state.computerLosses;

    final nextTwoPlayerMatches = gameMode == GameMode.twoPlayer
        ? state.twoPlayerMatches + 1
        : state.twoPlayerMatches;
    final nextTwoPlayerDraws = (isDraw && gameMode == GameMode.twoPlayer)
        ? state.twoPlayerDraws + 1
        : state.twoPlayerDraws;

    final nextTeamWins =
        (!isDraw && gameMode == GameMode.team && isPlayer1Winner)
            ? state.teamWins + 1
            : state.teamWins;
    final nextTeamMatches =
        gameMode == GameMode.team ? state.teamMatches + 1 : state.teamMatches;

    final nextQueenCovers = (countsForTrophies && winnerCoveredQueen)
        ? state.queenCovers + 1
        : state.queenCovers;
    final nextCleanWins = (countsForTrophies && winnerCleanSweep)
        ? state.cleanWins + 1
        : state.cleanWins;
    final nextStreak = (!isDraw && isPlayer1Winner)
        ? state.currentWinStreak + 1
        : 0;
    final nextBestStreak = math.max(state.bestWinStreak, nextStreak);
    final nextHighScore =
        math.max(state.highestMatchScore, player1Score ?? 0);

    final nextHistory = historyEntry == null
        ? state.matchHistory
        : List<MatchHistoryEntry>.unmodifiable([
            historyEntry,
            ...state.matchHistory,
          ].take(GameConstants.maxMatchHistoryEntries));

    final next = state.copyWith(
      matchesPlayed: state.matchesPlayed + 1,
      totalDraws: isDraw ? state.totalDraws + 1 : state.totalDraws,
      totalWins: nextWins,
      player1Wins: isPlayer1Winner ? state.player1Wins + 1 : state.player1Wins,
      player2Wins: (gameMode == GameMode.twoPlayer && isPlayer2Winner)
          ? state.player2Wins + 1
          : state.player2Wins,
      computerWins: nextComputerWins,
      teamWins: nextTeamWins,
      queenCovers: nextQueenCovers,
      cleanWins: nextCleanWins,
      currentWinStreak: nextStreak,
      bestWinStreak: nextBestStreak,
      computerMatches: nextComputerMatches,
      computerLosses: nextComputerLosses,
      twoPlayerMatches: nextTwoPlayerMatches,
      twoPlayerDraws: nextTwoPlayerDraws,
      teamMatches: nextTeamMatches,
      highestMatchScore: nextHighScore,
      matchHistory: nextHistory,
    );
    _update(next);

    return ProfileTrophies.newlyUnlockedBetween(previousWins, nextWins);
  }

  /// Resets gameplay & UI preferences to defaults while keeping career profile & stats.
  void resetToDefaults() {
    _update(
      GameSettings(
        player1Name: state.player1Name,
        totalWins: state.totalWins,
        player1Wins: state.player1Wins,
        player2Wins: state.player2Wins,
        totalDraws: state.totalDraws,
        matchesPlayed: state.matchesPlayed,
        computerWins: state.computerWins,
        teamWins: state.teamWins,
        queenCovers: state.queenCovers,
        cleanWins: state.cleanWins,
        currentWinStreak: state.currentWinStreak,
        bestWinStreak: state.bestWinStreak,
        computerMatches: state.computerMatches,
        computerLosses: state.computerLosses,
        twoPlayerMatches: state.twoPlayerMatches,
        twoPlayerDraws: state.twoPlayerDraws,
        teamMatches: state.teamMatches,
        highestMatchScore: state.highestMatchScore,
        selectedProfileIconId: state.selectedProfileIconId,
        selectedProfileFrameId: state.selectedProfileFrameId,
        selectedBoardThemeId: state.selectedBoardThemeId,
        selectedStrikerSkinId: state.selectedStrikerSkinId,
        matchHistory: state.matchHistory,
      ),
    );
  }

  /// Clears career winnings and resets cosmetics back to defaults.
  void resetProfileStats() {
    _update(
      state.copyWith(
        totalWins: 0,
        player1Wins: 0,
        player2Wins: 0,
        totalDraws: 0,
        matchesPlayed: 0,
        computerWins: 0,
        teamWins: 0,
        queenCovers: 0,
        cleanWins: 0,
        currentWinStreak: 0,
        bestWinStreak: 0,
        computerMatches: 0,
        computerLosses: 0,
        twoPlayerMatches: 0,
        twoPlayerDraws: 0,
        teamMatches: 0,
        highestMatchScore: 0,
        selectedProfileIconId: ProfileTrophies.defaultId,
        selectedProfileFrameId: ProfileFrames.defaultId,
        selectedBoardThemeId: BoardThemes.defaultId,
        selectedStrikerSkinId: StrikerSkins.defaultId,
        matchHistory: const [],
      ),
    );
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, GameSettings>(SettingsNotifier.new);
