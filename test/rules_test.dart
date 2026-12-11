import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';
import 'package:carrom_game/game/logic/score_manager.dart';
import 'package:carrom_game/game/logic/turn_manager.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ScoreManager points table & bounds', () {
    test('uses GameConstants points and clamps to minScore', () {
      expect(ScoreManager.pointsForCoin(CoinType.white), GameConstants.whiteCoinPoints);
      expect(ScoreManager.pointsForCoin(CoinType.black), GameConstants.blackCoinPoints);
      expect(ScoreManager.pointsForCoin(CoinType.queen), GameConstants.queenPoints);

      expect(ScoreManager.sumCoinPoints([CoinType.white, CoinType.black]), 30);
      expect(ScoreManager.deductPenalty(5, 10), GameConstants.minScore);
      expect(ScoreManager.applyDelta(10, -25), GameConstants.minScore);
      expect(ScoreManager.applyDelta(20, 50), 70);
    });
  });

  group('TurnManager + TurnTimer integration', () {
    test('applies shot outcomes, gameStateNotifier sync, and Rematch color/breaker swap', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(turnManagerProvider.notifier);
      expect(notifier.currentState.currentPlayer, PlayerId.player1);
      expect(notifier.currentState.player1Color, CoinType.white);
      expect(notifier.currentState.player2Color, CoinType.black);
      expect(notifier.gameStateNotifier.value.player1Score, 0);

      // Clear Queen + all 9 White coins cleanly.
      notifier.beginShot();
      notifier.applyShotReport(
        ShotReport(
          shooter: PlayerId.player1,
          pocketedCoins: [CoinType.white],
          queenPocketed: true,
        ),
      );
      expect(notifier.currentState.player1Score, 70);
      expect(notifier.currentState.queenStatus, QueenStatus.covered);

      for (var i = 0; i < 8; i++) {
        notifier.beginShot();
        notifier.applyShotReport(
          ShotReport(
            shooter: PlayerId.player1,
            pocketedCoins: [CoinType.white],
          ),
        );
      }

      final finished = container.read(turnManagerProvider);
      expect(finished.isGameOver, isTrue);
      expect(finished.winner, PlayerId.player1);
      expect(finished.player1Score, 9 * 20 + 50);
      expect(notifier.timer.isRunning.value, isFalse);

      // Rematch swaps colors and alternates breaker to Player 2.
      notifier.resetMatch(swapColorsAndBreaker: true);
      final rematch = container.read(turnManagerProvider);
      expect(rematch.isGameOver, isFalse);
      expect(rematch.breaker, PlayerId.player2);
      expect(rematch.currentPlayer, PlayerId.player2);
      expect(rematch.player1Color, CoinType.black);
      expect(rematch.player2Color, CoinType.white);
      expect(rematch.player1Score, 0);
      expect(rematch.player2Score, 0);
      expect(notifier.timer.timeLeft.value, 30);
      expect(notifier.timer.isRunning.value, isTrue);
    });

    test('TurnTimer notifies only on whole-second changes and handles 3rd timeout foul', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(turnManagerProvider.notifier);
      notifier.startTurnTimer();

      var notifications = 0;
      notifier.timer.timeLeft.addListener(() {
        notifications++;
      });

      notifier.timer.tick(0.4);
      expect(notifier.timer.timeLeft.value, 30);
      expect(notifications, 0);

      notifier.timer.tick(0.7);
      expect(notifier.timer.timeLeft.value, 29);
      expect(notifications, 1);

      // Give P1 some points first via P1 pocketing an opponent coin, no — give P1 score 20 via white? Wait:
      // Let's take 1 valid shot for P1 first (+20), then have P1 hit 3 consecutive timeouts.
      notifier.beginShot();
      notifier.applyShotReport(
        ShotReport(shooter: PlayerId.player1, pocketedCoins: [CoinType.white]),
      );
      expect(container.read(player1ScoreProvider), 20);

      // Timeout 1 for P1 -> switches to P2, no penalty.
      var outcome = notifier.handleTurnTimeout();
      expect(outcome.isFoul, isFalse);
      expect(container.read(player1ScoreProvider), 20);
      expect(container.read(currentPlayerProvider), PlayerId.player2);

      // P2 shoots dry -> back to P1.
      notifier.beginShot();
      notifier.applyShotReport(ShotReport(shooter: PlayerId.player2));
      expect(container.read(currentPlayerProvider), PlayerId.player1);

      // Timeout 2 for P1 -> no penalty.
      outcome = notifier.handleTurnTimeout();
      expect(outcome.isFoul, isFalse);
      expect(container.read(player1ScoreProvider), 20);

      // P2 shoots dry -> back to P1.
      notifier.beginShot();
      notifier.applyShotReport(ShotReport(shooter: PlayerId.player2));

      // Timeout 3 for P1 -> Foul returns the pocketed white (-20).
      outcome = notifier.handleTurnTimeout();
      expect(outcome.isFoul, isTrue);
      expect(outcome.coinsToReturn, [CoinType.white]);
      expect(container.read(player1ScoreProvider), 0);
      expect(container.read(currentPlayerProvider), PlayerId.player2);
    });

    test('a long frame cannot skip more than one second of the shot clock', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final timer = container.read(turnManagerProvider.notifier).timer;
      timer.resetAndStart();
      timer.tick(8);
      expect(timer.timeLeft.value, 29);
    });

    test('restart keeps the Best-of-3 score and the current round setup', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(turnManagerProvider.notifier);
      notifier.resetMatch(matchFormat: MatchFormat.bestOfThree);
      notifier.beginShot();
      notifier.applyShotReport(
        ShotReport(
          shooter: PlayerId.player1,
          queenPocketed: true,
          pocketedCoins: List.filled(9, CoinType.white),
        ),
      );
      expect(container.read(settingsProvider).totalWins, 0);
      expect(container.read(matchSeriesProvider).player1Wins, 1);

      notifier.resetMatch(swapColorsAndBreaker: true, advanceSeriesRound: true);
      notifier.beginShot();
      notifier.applyShotReport(
        ShotReport(shooter: PlayerId.player2, pocketedCoins: [CoinType.black]),
      );
      notifier.resetMatch(restartCurrentRound: true);

      final restarted = container.read(turnManagerProvider);
      expect(restarted.series.player1Wins, 1);
      expect(restarted.series.roundNumber, 2);
      expect(restarted.player1Score, 0);
      expect(restarted.player2Score, 0);
      expect(restarted.player1Color, CoinType.black);
      expect(restarted.currentPlayer, PlayerId.player2);
      expect(restarted.gameState.ruleset, CarromRuleset.freestylePoints);
    });

    test('a finished Best-of-3 series records a single career win', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(turnManagerProvider.notifier);
      notifier.resetMatch(matchFormat: MatchFormat.bestOfThree);
      notifier.beginShot();
      notifier.applyShotReport(
        ShotReport(
          shooter: PlayerId.player1,
          queenPocketed: true,
          pocketedCoins: List.filled(9, CoinType.white),
        ),
      );
      notifier.resetMatch(swapColorsAndBreaker: true, advanceSeriesRound: true);
      notifier.beginShot();
      notifier.applyShotReport(
        ShotReport(
          shooter: PlayerId.player1,
          queenPocketed: true,
          pocketedCoins: List.filled(9, CoinType.black),
        ),
      );

      final settings = container.read(settingsProvider);
      expect(container.read(matchSeriesProvider).isSeriesOver, isTrue);
      expect(settings.totalWins, 1);
      expect(settings.matchesPlayed, 1);
    });
  });

  group('ProfileTrophies progression & settings integration', () {
    test('defaults to Starter User Icon and unlocks trophies at win milestones', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      var settings = container.read(settingsProvider);
      expect(settings.totalWins, 0);
      expect(settings.equippedProfileIcon.id, ProfileTrophies.defaultId);

      // Cannot equip locked Stage 1 before winning.
      final settingsNotifier = container.read(settingsProvider.notifier);
      expect(settingsNotifier.selectProfileIcon('trophy_minimal_emblem'), isFalse);
      expect(
        container.read(settingsProvider).equippedProfileIcon.id,
        ProfileTrophies.defaultId,
      );

      // Simulate winning a match through TurnManager.
      final turnNotifier = container.read(turnManagerProvider.notifier);
      turnNotifier.beginShot();
      turnNotifier.applyShotReport(
        ShotReport(
          shooter: PlayerId.player1,
          pocketedCoins: [CoinType.white],
          queenPocketed: true,
        ),
      );
      for (var i = 0; i < 8; i++) {
        turnNotifier.beginShot();
        turnNotifier.applyShotReport(
          ShotReport(
            shooter: PlayerId.player1,
            pocketedCoins: [CoinType.white],
          ),
        );
      }

      settings = container.read(settingsProvider);
      expect(settings.totalWins, 1);
      expect(settings.player1Wins, 1);
      expect(settings.matchesPlayed, 1);
      expect(
        container.read(turnManagerProvider).newlyUnlockedTrophies.map((t) => t.id),
        contains('trophy_minimal_emblem'),
      );

      // Now Stage 1 trophy can be selected!
      expect(settingsNotifier.selectProfileIcon('trophy_minimal_emblem'), isTrue);
      expect(
        container.read(settingsProvider).equippedProfileIcon.id,
        'trophy_minimal_emblem',
      );
      expect(settings.queenCovers, 1);
      expect(settings.cleanWins, 1);
      expect(settings.currentWinStreak, 1);
      expect(settings.bestWinStreak, 1);
    });

    test('tracks extended win stages (25/50/100W) and Skill & Mode Milestones', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(settingsProvider.notifier);

      // 3 clean wins in vsComputer with Queen covered -> Computer Slayer, Queen Collector, Clean Sweep, Hot Streak.
      for (var i = 0; i < GameConstants.computerWinsMilestoneTarget; i++) {
        notifier.recordMatchResult(
          isDraw: false,
          isPlayer1Winner: true,
          gameMode: GameMode.vsComputer,
          winnerCoveredQueen: true,
          winnerCleanSweep: true,
        );
      }

      var s = container.read(settingsProvider);
      expect(s.computerWins, 3);
      expect(s.queenCovers, 3);
      expect(s.cleanWins, 3);
      expect(s.currentWinStreak, 3);
      expect(s.bestWinStreak, 3);
      expect(
        s.skillMilestones.where((m) => m.id != 'team_captain').every((m) => m.isUnlocked),
        isTrue,
      );

      // Draw breaks currentWinStreak while preserving bestWinStreak.
      notifier.recordMatchResult(isDraw: true);
      s = container.read(settingsProvider);
      expect(s.currentWinStreak, 0);
      expect(s.bestWinStreak, 3);

      // Extended win milestones 25W / 50W / 100W.
      for (var i = s.totalWins; i < GameConstants.trophyStage7WinsRequired; i++) {
        notifier.recordMatchResult(
          isDraw: false,
          isPlayer1Winner: true,
          gameMode: GameMode.team,
        );
      }
      s = container.read(settingsProvider);
      expect(s.teamWins, greaterThanOrEqualTo(3));
      expect(s.currentStage.id, 'trophy_carrom_legend');
      expect(s.nextTrophy, isNull);
      expect(
        ProfileTrophies.unlockedCount(s.totalWins),
        ProfileTrophies.catalog.length,
      );
      expect(notifier.selectProfileIcon('trophy_veteran_striker'), isTrue);
      expect(notifier.selectProfileIcon('trophy_carrom_legend'), isTrue);
    });

    test('persists cosmetics unlock gating, H2H records, high score, and capped match history', () async {
      final prefs = await SharedPreferences.getInstance();
      final c1 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c1.dispose);
      final n1 = c1.read(settingsProvider.notifier);

      // Locked cosmetics cannot be equipped at 0 wins.
      expect(n1.selectProfileFrame('frame_striker_cyan'), isFalse);
      expect(n1.selectBoardTheme('board_walnut_match'), isFalse);
      expect(n1.selectStrikerSkin('striker_ivory_gold'), isFalse);

      // Record 12 matches -> caps matchHistory at 10, tracks H2H & high score.
      for (var i = 1; i <= 12; i++) {
        n1.recordMatchResult(
          isDraw: false,
          isPlayer1Winner: true,
          gameMode: i.isEven ? GameMode.vsComputer : GameMode.twoPlayer,
          winnerCoveredQueen: true,
          winnerCleanSweep: true,
          player1Score: 50 + i * 10,
          historyEntry: MatchHistoryEntry(
            timestampMs: 1700000000000 + i * 1000,
            gameMode: i.isEven ? GameMode.vsComputer : GameMode.twoPlayer,
            player1Name: 'Player 1',
            player2Name: i.isEven ? 'Computer' : 'Player 2',
            player1Score: 50 + i * 10,
            player2Score: 20,
            winnerLabel: 'Player 1',
            isDraw: false,
            player1Won: true,
            queenOwnerLabel: 'Player 1',
            player1Clean: true,
          ),
        );
      }

      // 12 wins unlocks Stage 4 frame, board theme, and striker skin.
      expect(n1.selectProfileFrame('frame_royal_sapphire'), isTrue);
      expect(n1.selectBoardTheme('board_midnight_ebony'), isTrue);
      expect(n1.selectStrikerSkin('striker_emerald_pulse'), isTrue);

      final s1 = c1.read(settingsProvider);
      expect(s1.highestMatchScore, 170);
      expect(s1.computerMatches, 6);
      expect(s1.twoPlayerMatches, 6);
      expect(s1.matchHistory.length, GameConstants.maxMatchHistoryEntries);
      expect(s1.matchHistory.first.player1Score, 170);

      // Pump microtasks so async prefs persistence finishes cleanly.
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final c2 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c2.dispose);
      final s2 = c2.read(settingsProvider);
      expect(s2.equippedProfileFrame.id, 'frame_royal_sapphire');
      expect(s2.equippedBoardTheme.id, 'board_midnight_ebony');
      expect(s2.equippedStrikerSkin.id, 'striker_emerald_pulse');
      expect(s2.highestMatchScore, 170);
      expect(s2.matchHistory.length, GameConstants.maxMatchHistoryEntries);
    });
  });
}
