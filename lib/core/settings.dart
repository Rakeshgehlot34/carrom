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
    this.selectedProfileIconId = ProfileTrophies.defaultId,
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
  final String selectedProfileIconId;

  ProfileTrophy get equippedProfileIcon =>
      ProfileTrophies.effectiveEquipped(selectedProfileIconId, totalWins);

  ProfileTrophy get currentStage => ProfileTrophies.currentStage(totalWins);

  ProfileTrophy? get nextTrophy => ProfileTrophies.nextToUnlock(totalWins);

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
    String? selectedProfileIconId,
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
      selectedProfileIconId:
          selectedProfileIconId ?? this.selectedProfileIconId,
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
  static const _kProfileIconId = 'carrom_profile_selected_icon_id';

  SharedPreferences? _prefs;
  bool _isDisposed = false;

  @override
  GameSettings build() {
    _isDisposed = false;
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
      selectedProfileIconId: validIconId,
    );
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
      await prefs.setString(_kProfileIconId, next.selectedProfileIconId);
    } catch (_) {
      // Ignore persistence failures when platform storage is unavailable.
    }
  }

  void _update(GameSettings next) {
    if (_isDisposed) return;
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
  }) {
    if (_isDisposed) return const [];
    final previousWins = state.totalWins;
    final countsForTrophies = !isDraw &&
        (gameMode == GameMode.twoPlayer || isPlayer1Winner);
    final nextWins = countsForTrophies ? previousWins + 1 : previousWins;

    final next = state.copyWith(
      matchesPlayed: state.matchesPlayed + 1,
      totalDraws: isDraw ? state.totalDraws + 1 : state.totalDraws,
      totalWins: nextWins,
      player1Wins: isPlayer1Winner ? state.player1Wins + 1 : state.player1Wins,
      player2Wins: (gameMode == GameMode.twoPlayer && isPlayer2Winner)
          ? state.player2Wins + 1
          : state.player2Wins,
    );
    _update(next);

    return ProfileTrophies.newlyUnlockedBetween(previousWins, nextWins);
  }

  /// Resets gameplay & UI preferences to defaults while keeping career stats.
  void resetToDefaults() {
    _update(
      GameSettings(
        totalWins: state.totalWins,
        player1Wins: state.player1Wins,
        player2Wins: state.player2Wins,
        totalDraws: state.totalDraws,
        matchesPlayed: state.matchesPlayed,
        selectedProfileIconId: ProfileTrophies.defaultId,
      ),
    );
  }

  /// Clears career winnings and resets the equipped icon back to default.
  void resetProfileStats() {
    _update(
      state.copyWith(
        totalWins: 0,
        player1Wins: 0,
        player2Wins: 0,
        totalDraws: 0,
        matchesPlayed: 0,
        selectedProfileIconId: ProfileTrophies.defaultId,
      ),
    );
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, GameSettings>(SettingsNotifier.new);
