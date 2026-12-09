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

      // Timeout 3 for P1 -> Foul (-10 flat penalty).
      outcome = notifier.handleTurnTimeout();
      expect(outcome.isFoul, isTrue);
      expect(container.read(player1ScoreProvider), 10);
      expect(container.read(currentPlayerProvider), PlayerId.player2);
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
    });
  });
}
