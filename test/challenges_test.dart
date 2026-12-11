import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carrom_game/core/challenges.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';

void main() {
  group('CarromChallenges catalog & geometry validation', () {
    test('all 6 drills have unique IDs, non-overlapping coins, and valid bounds', () {
      final cornerTwin = CarromChallenges.catalog.first;
      expect(cornerTwin.starsForShots(1), 3);
      expect(cornerTwin.starsForShots(2), 2);
      expect(cornerTwin.starsForShots(3), 1);

      expect(CarromChallenges.catalog.length, 6);
      expect(CarromChallenges.maxTotalStars, 18);

      final ids = <String>{};
      const wallLimit =
          GameConstants.playableHalfWorld - GameConstants.coinRadiusWorld;
      const pocketCenter = GameConstants.pocketCenterOffsetWorld;
      const pocketClearDist =
          GameConstants.pocketRadiusWorld + GameConstants.coinRadiusWorld;
      const minCoinSep = GameConstants.coinRadiusWorld * 1.98;

      for (final drill in CarromChallenges.catalog) {
        expect(ids.add(drill.id), isTrue);
        expect(drill.maxShots, greaterThanOrEqualTo(drill.twoStarMaxShots));
        expect(
          drill.twoStarMaxShots,
          greaterThanOrEqualTo(drill.threeStarMaxShots),
        );
        expect(drill.coins, isNotEmpty);

        for (var i = 0; i < drill.coins.length; i++) {
          final c = drill.coins[i];
          expect(c.x.abs(), lessThanOrEqualTo(wallLimit));
          expect(c.y.abs(), lessThanOrEqualTo(wallLimit));

          // Keep coins outside corner pocket wells.
          for (final px in const [-pocketCenter, pocketCenter]) {
            for (final py in const [-pocketCenter, pocketCenter]) {
              final d = math.sqrt((c.x - px) * (c.x - px) + (c.y - py) * (c.y - py));
              expect(d, greaterThan(pocketClearDist));
            }
          }

          // No overlapping coins within the same drill.
          for (var j = i + 1; j < drill.coins.length; j++) {
            final other = drill.coins[j];
            final dist = math.sqrt(
              (c.x - other.x) * (c.x - other.x) +
                  (c.y - other.y) * (c.y - other.y),
            );
            expect(dist, greaterThanOrEqualTo(minCoinSep));
          }
        }
      }
    });
  });

  group('CarromChallenge evaluation & star persistence', () {
    test('evaluates 3-star, 2-star, 1-star, foul fail, and shot-limit fail', () {
      final queenDrill = CarromChallenges.catalog[1];
      expect(queenDrill.id, 'drill_queen_cover');

      // 3-star finish: Queen covered in 1 shot.
      final oneShotWin = queenDrill.buildInitialGameState().copyWith(
            player1Shots: 1,
            remainingWhite: queenDrill.initialWhiteCount - 1,
            queenStatus: QueenStatus.covered,
            queenOwner: PlayerId.player1,
          );
      final eval3 = queenDrill.evaluate(oneShotWin);
      expect(eval3.isFinished, isTrue);
      expect(eval3.isSuccess, isTrue);
      expect(eval3.starsEarned, 3);

      // 2-star finish: covered in 2 shots.
      final twoShotWin = oneShotWin.copyWith(player1Shots: 2);
      final eval2 = queenDrill.evaluate(twoShotWin);
      expect(eval2.isSuccess, isTrue);
      expect(eval2.starsEarned, 2);

      // 1-star finish: covered on final allowed shot (3).
      final threeShotWin = oneShotWin.copyWith(player1Shots: 3);
      final eval1 = queenDrill.evaluate(threeShotWin);
      expect(eval1.isSuccess, isTrue);
      expect(eval1.starsEarned, 1);

      // Immediate fail on foul.
      final foulFail = queenDrill.buildInitialGameState().copyWith(
            player1Shots: 1,
            player1Fouls: 1,
          );
      final evalFoul = queenDrill.evaluate(foulFail);
      expect(evalFoul.isFinished, isTrue);
      expect(evalFoul.isSuccess, isFalse);
      expect(evalFoul.starsEarned, 0);

      // Fail when shot limit reached without finishing goal.
      final limitFail = queenDrill.buildInitialGameState().copyWith(
            player1Shots: queenDrill.maxShots,
          );
      final evalLimit = queenDrill.evaluate(limitFail);
      expect(evalLimit.isFinished, isTrue);
      expect(evalLimit.isSuccess, isFalse);

      expect(CarromChallenges.nextAfter(queenDrill), isNotNull);
      expect(
        CarromChallenges.nextAfter(CarromChallenges.catalog.last),
        isNull,
      );
    });

    test('SettingsNotifier persists highest drill stars and survives resetToDefaults', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(settingsProvider.notifier);
      notifier.recordChallengeStars('drill_corner_twin', 2);
      expect(container.read(settingsProvider).totalChallengeStars, 2);

      // Lower star score never overwrites higher earned stars.
      notifier.recordChallengeStars('drill_corner_twin', 1);
      expect(container.read(settingsProvider).challengeStars['drill_corner_twin'], 2);

      // Higher star score updates cleanly.
      notifier.recordChallengeStars('drill_corner_twin', 3);
      expect(container.read(settingsProvider).challengeStars['drill_corner_twin'], 3);

      notifier.resetToDefaults();
      expect(container.read(settingsProvider).totalChallengeStars, 3);
    });

    test('SettingsNotifier aggregates Head-to-Head RivalRecord across 2P and vsComputer', () {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(settingsProvider.notifier);
      notifier.recordMatchResult(
        isDraw: false,
        isPlayer1Winner: true,
        gameMode: GameMode.twoPlayer,
        opponentName: 'Rohan',
      );
      notifier.recordMatchResult(
        isDraw: false,
        isPlayer2Winner: true,
        gameMode: GameMode.twoPlayer,
        opponentName: 'Rohan',
      );
      notifier.recordMatchResult(
        isDraw: false,
        isPlayer1Winner: true,
        gameMode: GameMode.vsComputer,
      );

      final rivals = container.read(settingsProvider).rivalRecords;
      expect(rivals.length, 2);
      final cpu = rivals.firstWhere(
        (r) => r.opponentName == GameConstants.computerPlayerName,
      );
      final rohan = rivals.firstWhere((r) => r.opponentName == 'Rohan');
      expect(cpu.wins, 1);
      expect(cpu.losses, 0);
      expect(rohan.wins, 1);
      expect(rohan.losses, 1);
      expect(rohan.winRatePct, 50);

      // Team 2v2 does not pollute individual 1v1 rival list.
      notifier.recordMatchResult(
        isDraw: false,
        isPlayer1Winner: true,
        gameMode: GameMode.team,
        opponentName: 'Team 2',
      );
      expect(container.read(settingsProvider).rivalRecords.length, 2);

      // resetToDefaults keeps career rivalries intact; resetProfileStats clears them.
      notifier.resetToDefaults();
      expect(container.read(settingsProvider).rivalRecords.length, 2);
      notifier.resetProfileStats();
      expect(container.read(settingsProvider).rivalRecords, isEmpty);
    });
  });
}

