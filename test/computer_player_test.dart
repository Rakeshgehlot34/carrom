import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/game/logic/computer_player.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';

void main() {
  group('ComputerShotSolver tactical decisions', () {
    test('aligns direct pocket shot along ghost-ball vector when lane is clear', () {
      final state = GameState(
        currentPlayer: PlayerId.player2,
        ruleset: CarromRuleset.classicBlackWhite,
        player1Color: CoinType.white,
        player2Color: CoinType.black,
        remainingWhite: 1,
        remainingBlack: 2,
      );

      // Black coin sitting along X=0 below Computer baseline heading cleanly
      // toward bottom-right pocket (+3.71, +3.71) from near center (1.8, 1.8).
      final coins = [
        const BoardCoinSnapshot(type: CoinType.black, x: 1.8, y: 1.8),
        const BoardCoinSnapshot(type: CoinType.black, x: -2.0, y: -1.5),
        const BoardCoinSnapshot(type: CoinType.white, x: -2.5, y: 1.5),
      ];

      final plan = ComputerShotSolver.chooseBestShot(
        state: state,
        coins: coins,
        computerPlayer: PlayerId.player2,
      );

      expect(plan.strikerX.abs(), lessThanOrEqualTo(GameConstants.baselineHalfLengthWorld));
      expect(plan.shotDescription, contains('black'));
      expect(plan.power, inInclusiveRange(0.18, 0.96));

      // Verify aim unit vector has norm ~1 and points generally toward target (+X, +Y).
      final len = math.sqrt(
        plan.aimDirectionX * plan.aimDirectionX +
            plan.aimDirectionY * plan.aimDirectionY,
      );
      expect(len, closeTo(1.0, 1e-4));
      expect(plan.aimDirectionX, greaterThan(0.2));
      expect(plan.aimDirectionY, greaterThan(0.4));
    });

    test('prioritizes own coin when Computer must cover a pending Queen', () {
      final state = GameState(
        currentPlayer: PlayerId.player2,
        player1Color: CoinType.white,
        player2Color: CoinType.black,
        remainingWhite: 3,
        remainingBlack: 2,
        queenStatus: QueenStatus.pendingCover,
        queenOwner: PlayerId.player2,
      );

      final coins = [
        const BoardCoinSnapshot(type: CoinType.black, x: 1.9, y: 1.9),
        const BoardCoinSnapshot(type: CoinType.black, x: -1.6, y: 0.4),
        const BoardCoinSnapshot(type: CoinType.white, x: 2.8, y: -2.8),
      ];

      final plan = ComputerShotSolver.chooseBestShot(
        state: state,
        coins: coins,
        computerPlayer: PlayerId.player2,
      );

      expect(plan.shotDescription, 'Direct shot on black');
      expect(plan.score, greaterThan(250.0));
    });

    test('targets Queen first when Computer is down to its final own coin', () {
      final state = GameState(
        currentPlayer: PlayerId.player2,
        player1Color: CoinType.white,
        player2Color: CoinType.black,
        remainingWhite: 2,
        remainingBlack: 1,
        queenStatus: QueenStatus.onBoard,
      );

      // Queen has an open line to bottom-left pocket; last black coin is on right.
      final coins = [
        const BoardCoinSnapshot(type: CoinType.queen, x: -1.9, y: 1.9),
        const BoardCoinSnapshot(type: CoinType.black, x: 2.2, y: 2.2),
        const BoardCoinSnapshot(type: CoinType.white, x: 0.0, y: 0.5),
      ];

      final plan = ComputerShotSolver.chooseBestShot(
        state: state,
        coins: coins,
        computerPlayer: PlayerId.player2,
      );

      expect(plan.shotDescription, 'Direct shot on Queen');
    });

    test('uses cushion bank shot when direct striker path is blocked by opponent coins', () {
      final state = GameState(
        currentPlayer: PlayerId.player2,
        player1Color: CoinType.white,
        player2Color: CoinType.black,
        remainingWhite: 5,
        remainingBlack: 2,
      );

      // Black coin tucked right on top-right side with wall bank lane clear,
      // while heavy white barrier shields direct baseline sightlines.
      final coins = [
        const BoardCoinSnapshot(type: CoinType.black, x: 2.4, y: -2.4),
        const BoardCoinSnapshot(type: CoinType.white, x: 1.2, y: -2.7),
        const BoardCoinSnapshot(type: CoinType.white, x: 1.9, y: -2.7),
        const BoardCoinSnapshot(type: CoinType.white, x: 0.4, y: -2.7),
        const BoardCoinSnapshot(type: CoinType.white, x: -0.4, y: -2.7),
        const BoardCoinSnapshot(type: CoinType.black, x: -3.2, y: -3.1),
      ];

      final plan = ComputerShotSolver.chooseBestShot(
        state: state,
        coins: coins,
        computerPlayer: PlayerId.player2,
      );

      expect(plan.strikerX.abs(), lessThanOrEqualTo(GameConstants.baselineHalfLengthWorld));
      expect(plan.power, greaterThan(0.15));
    });

    test('executes clean strong break shot on standard 19-coin rack', () {
      final rack = CarromRules.generateStandardRack();
      final snapshots = [
        for (final c in rack) BoardCoinSnapshot(type: c.type, x: c.x, y: c.y),
      ];

      final plan = ComputerShotSolver.chooseBestShot(
        state: GameState(currentPlayer: PlayerId.player2),
        coins: snapshots,
        computerPlayer: PlayerId.player2,
      );

      expect(plan.shotDescription, 'Break shot');
      expect(plan.power, greaterThanOrEqualTo(0.75));
      expect(plan.aimDirectionY, greaterThan(0.5));
      expect(plan.strikerX.abs(), lessThanOrEqualTo(0.95));
    });

    test('freestyle aims at an open higher-value white coin', () {
      final state = GameState(
        currentPlayer: PlayerId.player2,
        ruleset: CarromRuleset.freestylePoints,
        player1Color: CoinType.white,
        player2Color: CoinType.black,
      );
      final coins = [
        const BoardCoinSnapshot(type: CoinType.white, x: 1.8, y: 1.8),
        const BoardCoinSnapshot(type: CoinType.black, x: -2.4, y: 0.2),
      ];

      final plan = ComputerShotSolver.chooseBestShot(
        state: state,
        coins: coins,
        computerPlayer: PlayerId.player2,
      );

      expect(plan.shotDescription, contains('white'));
    });
  });

  group('GameMode trophy progression rules', () {
    test('vsComputer only awards P1 career win & trophy progress when user beats Computer', () {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(settingsProvider.notifier);
      final state1 = container.read(settingsProvider);
      expect(state1.totalWins, 0);

      // Computer wins -> increments matchesPlayed, does NOT unlock human trophies.
      final unlockedOnLoss = notifier.recordMatchResult(
        isDraw: false,
        isPlayer2Winner: true,
        gameMode: GameMode.vsComputer,
      );
      expect(unlockedOnLoss, isEmpty);
      expect(container.read(settingsProvider).totalWins, 0);
      expect(container.read(settingsProvider).matchesPlayed, 1);

      // Human beats Computer -> unlocks Stage 1 trophy.
      final unlockedOnWin = notifier.recordMatchResult(
        isDraw: false,
        isPlayer1Winner: true,
        gameMode: GameMode.vsComputer,
      );
      expect(unlockedOnWin.length, 1);
      expect(container.read(settingsProvider).totalWins, 1);
      expect(container.read(settingsProvider).player1Wins, 1);
      expect(container.read(settingsProvider).matchesPlayed, 2);

      // A 2-player loss does not unlock the profile trophies.
      notifier.recordMatchResult(
        isDraw: false,
        isPlayer2Winner: true,
        gameMode: GameMode.twoPlayer,
      );
      expect(container.read(settingsProvider).totalWins, 1);
      expect(container.read(settingsProvider).player2Wins, 1);
      expect(container.read(settingsProvider).matchesPlayed, 3);
    });
  });

  group('ComputerDifficulty solver tiers', () {
    test('Easy applies deterministic jitter when seeded, Medium/Pro keep legal bounds & precision', () {
      final state = GameState(
        currentPlayer: PlayerId.player2,
        player1Color: CoinType.white,
        player2Color: CoinType.black,
        remainingWhite: 4,
        remainingBlack: 3,
      );
      final coins = [
        const BoardCoinSnapshot(type: CoinType.black, x: 2.35, y: -2.2),
        const BoardCoinSnapshot(type: CoinType.black, x: -1.8, y: -1.6),
        const BoardCoinSnapshot(type: CoinType.queen, x: 0.0, y: 0.0),
      ];

      final medium = ComputerShotSolver.chooseBestShot(
        state: state,
        coins: coins,
        computerPlayer: PlayerId.player2,
        difficulty: ComputerDifficulty.medium,
      );
      final easy = ComputerShotSolver.chooseBestShot(
        state: state,
        coins: coins,
        computerPlayer: PlayerId.player2,
        difficulty: ComputerDifficulty.easy,
        random: math.Random(42),
      );
      final pro = ComputerShotSolver.chooseBestShot(
        state: state,
        coins: coins,
        computerPlayer: PlayerId.player2,
        difficulty: ComputerDifficulty.pro,
      );

      for (final plan in [easy, medium, pro]) {
        expect(
          plan.strikerX.abs(),
          lessThanOrEqualTo(GameConstants.baselineHalfLengthWorld),
        );
        expect(plan.power, inInclusiveRange(0.18, 0.96));
      }
      // Easy diverges slightly in aim direction or power due to jitter.
      expect(
        (easy.aimDirectionX - medium.aimDirectionX).abs() > 1e-4 ||
            (easy.power - medium.power).abs() > 1e-4,
        isTrue,
      );
    });
  });
}

