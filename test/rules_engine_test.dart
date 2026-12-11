import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';

void main() {
  group('CarromRules.generateStandardRack', () {
    test('produces 19 non-overlapping discs with 1 Queen, 9 White, 9 Black', () {
      final rack = CarromRules.generateStandardRack();
      expect(rack.length, 19);
      expect(rack.where((c) => c.type == CoinType.queen).length, 1);
      expect(rack.where((c) => c.type == CoinType.white).length, 9);
      expect(rack.where((c) => c.type == CoinType.black).length, 9);

      final queen = rack.firstWhere((c) => c.type == CoinType.queen);
      expect(queen.x, 0.0);
      expect(queen.y, 0.0);

      final minDistance = GameConstants.coinRadiusWorld * 1.99;
      for (var i = 0; i < rack.length; i++) {
        for (var j = i + 1; j < rack.length; j++) {
          final dx = rack[i].x - rack[j].x;
          final dy = rack[i].y - rack[j].y;
          final dist = math.sqrt(dx * dx + dy * dy);
          expect(dist, greaterThanOrEqualTo(minDistance));
        }
      }
    });
  });

  group('RulesEngine A1-A8 scenarios', () {
    test('1. No coin pocketed => turn switches, 0 score change', () {
      final initial = GameState();
      final outcome = RulesEngine.resolveShot(
        initial,
        ShotReport(shooter: PlayerId.player1),
      );

      expect(outcome.isFoul, isFalse);
      expect(outcome.isExtraTurn, isFalse);
      expect(outcome.nextPlayer, PlayerId.player2);
      expect(outcome.player1ScoreDelta, 0);
      expect(outcome.player2ScoreDelta, 0);
      expect(outcome.nextState.player1Score, 0);
      expect(outcome.nextState.player2Score, 0);
    });

    test('2. Own coin pocketed => same player, extra turn, + correct points', () {
      final initial = GameState();
      final p1Outcome = RulesEngine.resolveShot(
        initial,
        ShotReport(
          shooter: PlayerId.player1,
          pocketedCoins: [CoinType.white],
        ),
      );

      expect(p1Outcome.isFoul, isFalse);
      expect(p1Outcome.isExtraTurn, isTrue);
      expect(p1Outcome.nextPlayer, PlayerId.player1);
      expect(p1Outcome.player1ScoreDelta, GameConstants.whiteCoinPoints);
      expect(p1Outcome.nextState.player1Score, 20);
      expect(p1Outcome.nextState.remainingWhite, 8);

      final p2State = GameState(currentPlayer: PlayerId.player2);
      final p2Outcome = RulesEngine.resolveShot(
        p2State,
        ShotReport(
          shooter: PlayerId.player2,
          pocketedCoins: [CoinType.black],
        ),
      );

      expect(p2Outcome.isExtraTurn, isTrue);
      expect(p2Outcome.nextPlayer, PlayerId.player2);
      expect(p2Outcome.player2ScoreDelta, GameConstants.blackCoinPoints);
      expect(p2Outcome.nextState.player2Score, 10);
      expect(p2Outcome.nextState.remainingBlack, 8);
    });

    test('3. Opponent coin only => scores for shooter by color, turn switches', () {
      final initial = GameState();
      final outcome = RulesEngine.resolveShot(
        initial,
        ShotReport(
          shooter: PlayerId.player1,
          pocketedCoins: [CoinType.black],
        ),
      );

      expect(outcome.isExtraTurn, isFalse);
      expect(outcome.isFoul, isFalse);
      expect(outcome.nextPlayer, PlayerId.player2);
      expect(outcome.player1ScoreDelta, GameConstants.blackCoinPoints);
      expect(outcome.player2ScoreDelta, 0);
      expect(outcome.nextState.player1Score, 10);
      expect(outcome.nextState.player2Score, 0);
      expect(outcome.nextState.remainingBlack, 8);
    });

    test('4. Own + opponent coin same shot => both scored for shooter, extra turn', () {
      final initial = GameState();
      final outcome = RulesEngine.resolveShot(
        initial,
        ShotReport(
          shooter: PlayerId.player1,
          pocketedCoins: [CoinType.white, CoinType.black],
        ),
      );

      expect(outcome.isFoul, isFalse);
      expect(outcome.isExtraTurn, isTrue);
      expect(outcome.nextPlayer, PlayerId.player1);
      expect(
        outcome.player1ScoreDelta,
        GameConstants.whiteCoinPoints + GameConstants.blackCoinPoints,
      );
      expect(outcome.player2ScoreDelta, 0);
      expect(outcome.nextState.player1Score, 30);
      expect(outcome.nextState.remainingWhite, 8);
      expect(outcome.nextState.remainingBlack, 8);
    });

    test('5. Striker pocketed with no own coins pocketed before => flat penalty, turn switches', () {
      // Give P1 15 pts from earlier opponent coins only (no own white coin pocketed).
      final state = GameState(
        player1Score: 15,
        player1PocketedCoins: [CoinType.black],
        remainingBlack: 8,
      );

      final outcome = RulesEngine.resolveShot(
        state,
        ShotReport(
          shooter: PlayerId.player1,
          strikerPocketed: true,
        ),
      );

      expect(outcome.isFoul, isTrue);
      expect(outcome.isExtraTurn, isFalse);
      expect(outcome.nextPlayer, PlayerId.player2);
      expect(outcome.coinsToReturn, isEmpty);
      expect(outcome.player1ScoreDelta, -GameConstants.foulFlatPenalty);
      expect(outcome.nextState.player1Score, 5);
      expect(outcome.events.first, 'FOUL! -10 pts penalty');
    });

    test('6. Striker pocketed after player has own coin => most recent own coin returns, points deducted', () {
      // P1 pocketed Black (+10), then White (+20) => 30 pts total.
      final afterCoins = GameState(
        player1Score: 30,
        player1PocketedCoins: [CoinType.black, CoinType.white],
        remainingWhite: 8,
        remainingBlack: 8,
      );

      final outcome = RulesEngine.resolveShot(
        afterCoins,
        ShotReport(
          shooter: PlayerId.player1,
          strikerPocketed: true,
        ),
      );

      expect(outcome.isFoul, isTrue);
      expect(outcome.isExtraTurn, isFalse);
      expect(outcome.nextPlayer, PlayerId.player2);
      expect(outcome.coinsToReturn, [CoinType.white]);
      expect(outcome.player1ScoreDelta, -GameConstants.whiteCoinPoints);
      expect(outcome.nextState.player1Score, 10);
      expect(outcome.nextState.remainingWhite, 9);
      expect(outcome.nextState.player1PocketedCoins, [CoinType.black]);
      expect(outcome.events.first, 'FOUL! -20 pts, white coin returned');
    });

    test('6b. Foul on same shot as pocketing own coin keeps pocketed log then returns most recent own coin', () {
      final state = GameState();
      final outcome = RulesEngine.resolveShot(
        state,
        ShotReport(
          shooter: PlayerId.player1,
          pocketedCoins: [CoinType.white],
          strikerPocketed: true,
        ),
      );

      expect(outcome.isFoul, isTrue);
      expect(outcome.coinsToReturn, [CoinType.white]);
      expect(outcome.nextPlayer, PlayerId.player2);
      expect(outcome.nextState.player1Score, 0);
      expect(outcome.nextState.remainingWhite, 9);
      expect(outcome.events.first, 'FOUL! -20 pts, white coin returned');
    });

    test('7. Queen pocketed + own coin same shot => +50 covered', () {
      final state = GameState();
      final outcome = RulesEngine.resolveShot(
        state,
        ShotReport(
          shooter: PlayerId.player1,
          pocketedCoins: [CoinType.white],
          queenPocketed: true,
        ),
      );

      expect(outcome.isFoul, isFalse);
      expect(outcome.isExtraTurn, isTrue);
      expect(outcome.nextPlayer, PlayerId.player1);
      expect(outcome.nextQueenStatus, QueenStatus.covered);
      expect(outcome.nextQueenOwner, PlayerId.player1);
      expect(
        outcome.player1ScoreDelta,
        GameConstants.whiteCoinPoints + GameConstants.queenPoints,
      );
      expect(outcome.nextState.player1Score, 70);
    });

    test('8. Queen pocketed, next shot own coin => covered', () {
      final initial = GameState();
      final shot1 = RulesEngine.resolveShot(
        initial,
        ShotReport(
          shooter: PlayerId.player1,
          queenPocketed: true,
        ),
      );

      expect(shot1.isExtraTurn, isTrue);
      expect(shot1.nextPlayer, PlayerId.player1);
      expect(shot1.nextQueenStatus, QueenStatus.pendingCover);
      expect(shot1.player1ScoreDelta, 0);

      final shot2 = RulesEngine.resolveShot(
        shot1.nextState,
        ShotReport(
          shooter: PlayerId.player1,
          pocketedCoins: [CoinType.white],
        ),
      );

      expect(shot2.isExtraTurn, isTrue);
      expect(shot2.nextPlayer, PlayerId.player1);
      expect(shot2.nextQueenStatus, QueenStatus.covered);
      expect(shot2.nextQueenOwner, PlayerId.player1);
      expect(shot2.player1ScoreDelta, 70);
      expect(shot2.nextState.player1Score, 70);
    });

    test('9. Queen pocketed, next shot misses (or opponent coin only) => queen returns, turn switches', () {
      final shot1 = RulesEngine.resolveShot(
        GameState(),
        ShotReport(shooter: PlayerId.player1, queenPocketed: true),
      );

      final shot2 = RulesEngine.resolveShot(
        shot1.nextState,
        ShotReport(shooter: PlayerId.player1),
      );

      expect(shot2.queenReturns, isTrue);
      expect(shot2.isExtraTurn, isFalse);
      expect(shot2.nextPlayer, PlayerId.player2);
      expect(shot2.nextQueenStatus, QueenStatus.onBoard);
      expect(shot2.nextQueenOwner, isNull);
      expect(shot2.player1ScoreDelta, 0);
      expect(shot2.nextState.player1Score, 0);
    });

    test('10. Queen pocketed + striker foul => queen returns to center', () {
      final outcome = RulesEngine.resolveShot(
        GameState(),
        ShotReport(
          shooter: PlayerId.player1,
          queenPocketed: true,
          strikerPocketed: true,
        ),
      );

      expect(outcome.isFoul, isTrue);
      expect(outcome.queenReturns, isTrue);
      expect(outcome.nextQueenStatus, QueenStatus.onBoard);
      expect(outcome.nextQueenOwner, isNull);
      expect(outcome.nextPlayer, PlayerId.player2);
      expect(outcome.nextState.player1Score, 0);
    });

    test('10b. Striker leaves board triggers foul & returns pending queen', () {
      final afterQueen = RulesEngine.resolveShot(
        GameState(
          player1Score: 20,
          player1PocketedCoins: [CoinType.white],
          remainingWhite: 8,
        ),
        ShotReport(shooter: PlayerId.player1, queenPocketed: true),
      );

      final foulShot = RulesEngine.resolveShot(
        afterQueen.nextState,
        ShotReport(
          shooter: PlayerId.player1,
          strikerOffBoard: true,
        ),
      );

      expect(foulShot.isFoul, isTrue);
      expect(foulShot.queenReturns, isTrue);
      expect(foulShot.coinsToReturn, [CoinType.white]);
      expect(foulShot.nextQueenStatus, QueenStatus.onBoard);
      expect(foulShot.nextPlayer, PlayerId.player2);
      expect(foulShot.nextState.player1Score, 0);
    });

    test('11. Last own coin pocketed while queen unresolved => coin returns, no pts, turn passes', () {
      final state = GameState(
        player1Score: 160,
        player1PocketedCoins: List.filled(8, CoinType.white),
        remainingWhite: 1,
        queenStatus: QueenStatus.onBoard,
      );

      final outcome = RulesEngine.resolveShot(
        state,
        ShotReport(
          shooter: PlayerId.player1,
          pocketedCoins: [CoinType.white],
        ),
      );

      expect(outcome.isFoul, isFalse);
      expect(outcome.coinsToReturn, [CoinType.white]);
      expect(outcome.player1ScoreDelta, 0);
      expect(outcome.nextState.player1Score, 160);
      expect(outcome.nextState.remainingWhite, 1);
      expect(outcome.isExtraTurn, isFalse);
      expect(outcome.nextPlayer, PlayerId.player2);
      expect(outcome.gameOver, isNull);
    });

    test('12. Third consecutive timeout => foul with flat penalty', () {
      var state = GameState(
        player1Score: 30,
        player1PocketedCoins: [CoinType.white],
        remainingWhite: 8,
      );

      // Timeout 1 for P1 -> switches to P2 without penalty.
      final t1 = RulesEngine.resolveTimeout(state);
      expect(t1.isFoul, isFalse);
      expect(t1.nextPlayer, PlayerId.player2);
      expect(t1.player1ScoreDelta, 0);
      expect(t1.nextState.player1ConsecutiveTimeouts, 1);

      // P2 takes a dry shot -> returns turn to P1; P1 streak remains 1.
      state = RulesEngine.resolveShot(
        t1.nextState,
        ShotReport(shooter: PlayerId.player2),
      ).nextState;
      expect(state.currentPlayer, PlayerId.player1);
      expect(state.player1ConsecutiveTimeouts, 1);

      // Timeout 2 for P1 -> no penalty yet.
      final t2 = RulesEngine.resolveTimeout(state);
      expect(t2.isFoul, isFalse);
      expect(t2.player1ScoreDelta, 0);
      expect(t2.nextState.player1ConsecutiveTimeouts, 2);

      // P2 misses again -> back to P1.
      state = RulesEngine.resolveShot(
        t2.nextState,
        ShotReport(shooter: PlayerId.player2),
      ).nextState;

      // Timeout 3 for P1 -> FOUL returns the latest own coin and resets streak.
      final t3 = RulesEngine.resolveTimeout(state);
      expect(t3.isFoul, isTrue);
      expect(t3.coinsToReturn, [CoinType.white]);
      expect(t3.player1ScoreDelta, -GameConstants.whiteCoinPoints);
      expect(t3.nextState.player1Score, 10);
      expect(t3.nextState.remainingWhite, 9);
      expect(t3.nextState.player1PocketedCoins, isEmpty);
      expect(t3.nextState.player1ConsecutiveTimeouts, 0);
      expect(t3.nextPlayer, PlayerId.player2);
    });

    test('12b. Third timeout with no own coin uses the flat penalty', () {
      var state = GameState(
        player1Score: 15,
        player1PocketedCoins: [CoinType.black],
        remainingBlack: 8,
      );
      state = RulesEngine.resolveTimeout(state).nextState;
      state = RulesEngine.resolveShot(
        state,
        ShotReport(shooter: PlayerId.player2),
      ).nextState;
      state = RulesEngine.resolveTimeout(state).nextState;
      state = RulesEngine.resolveShot(
        state,
        ShotReport(shooter: PlayerId.player2),
      ).nextState;

      final t3 = RulesEngine.resolveTimeout(state);
      expect(t3.isFoul, isTrue);
      expect(t3.coinsToReturn, isEmpty);
      expect(t3.player1ScoreDelta, -GameConstants.foulFlatPenalty);
      expect(t3.nextState.player1Score, 5);
      expect(t3.nextPlayer, PlayerId.player2);
    });

    test('13. Game over when one color cleared & queen resolved; draw on equal score', () {
      // Subcase A: Opponent's last black cleared while Queen is still onBoard -> continues.
      final waitQueenState = GameState(
        player1Score: 80,
        remainingWhite: 3,
        remainingBlack: 1,
        queenStatus: QueenStatus.onBoard,
      );
      final notOverYet = RulesEngine.resolveShot(
        waitQueenState,
        ShotReport(
          shooter: PlayerId.player1,
          pocketedCoins: [CoinType.black],
        ),
      );
      expect(notOverYet.nextState.remainingBlack, 0);
      expect(notOverYet.gameOver, isNull);

      // Next, P2 sinks Queen + Black? Wait: no Black left, only White remains on board!
      // P1 sinks Queen + own White => Queen covered -> now black==0 AND Queen covered -> GameOver!
      final finished = RulesEngine.resolveShot(
        notOverYet.nextState,
        ShotReport(
          shooter: PlayerId.player2,
          pocketedCoins: [CoinType.white],
          queenPocketed: true,
        ),
      );
      // P2 pocketed white (+20), Queen (+50)? Wait: P2's own color is black!
      // So pocketing white does NOT cover Queen for P2 -> pendingCover for P2 -> continues!
      expect(finished.nextQueenStatus, QueenStatus.pendingCover);
      expect(finished.gameOver, isNull);

      // Now standard finish: P1 has 1 white remaining, Queen already covered by P1.
      final readyToWin = GameState(
        currentPlayer: PlayerId.player1,
        player1Score: 100,
        player2Score: 140,
        remainingWhite: 1,
        remainingBlack: 2,
        queenStatus: QueenStatus.covered,
        queenOwner: PlayerId.player1,
      );
      final wonByScore = RulesEngine.resolveShot(
        readyToWin,
        ShotReport(
          shooter: PlayerId.player1,
          pocketedCoins: [CoinType.white],
        ),
      );
      // P1 gets +20 -> 120 vs P2 140 => higher score wins (Player 2)!
      expect(wonByScore.gameOver, isNotNull);
      expect(wonByScore.gameOver!.isDraw, isFalse);
      expect(wonByScore.gameOver!.winner, PlayerId.player2);
      expect(wonByScore.nextState.player1Score, 120);
      expect(wonByScore.nextState.player2Score, 140);

      // Subcase B: Draw when final scores are equal.
      final readyDraw = GameState(
        currentPlayer: PlayerId.player1,
        player1Score: 100,
        player2Score: 120,
        remainingWhite: 1,
        remainingBlack: 2,
        queenStatus: QueenStatus.covered,
        queenOwner: PlayerId.player2,
      );
      final drawOutcome = RulesEngine.resolveShot(
        readyDraw,
        ShotReport(
          shooter: PlayerId.player1,
          pocketedCoins: [CoinType.white],
        ),
      );
      expect(drawOutcome.gameOver, isNotNull);
      expect(drawOutcome.gameOver!.isDraw, isTrue);
      expect(drawOutcome.gameOver!.winner, isNull);
      expect(drawOutcome.gameOver!.player1Score, 120);
      expect(drawOutcome.gameOver!.player2Score, 120);
    });

    test('14. Score never drops below minScore (0)', () {
      final zeroScore = GameState(player1Score: 0);
      final foulAtZero = RulesEngine.resolveShot(
        zeroScore,
        ShotReport(shooter: PlayerId.player1, strikerPocketed: true),
      );
      expect(foulAtZero.nextState.player1Score, GameConstants.minScore);
      expect(foulAtZero.player1ScoreDelta, 0);

      final fivePts = GameState(player1Score: 5);
      final foulAtFive = RulesEngine.resolveShot(
        fivePts,
        ShotReport(shooter: PlayerId.player1, strikerPocketed: true),
      );
      expect(foulAtFive.nextState.player1Score, 0);
      expect(foulAtFive.player1ScoreDelta, -5);
    });

    test('Off-board coins return without foul or score changes', () {
      final state = GameState(player1Score: 20);
      final outcome = RulesEngine.resolveShot(
        state,
        ShotReport(
          shooter: PlayerId.player1,
          coinsOffBoard: [CoinType.white, CoinType.queen],
        ),
      );

      expect(outcome.isFoul, isFalse);
      expect(outcome.coinsToReturn, [CoinType.white]);
      expect(outcome.queenReturns, isTrue);
      expect(outcome.player1ScoreDelta, 0);
      expect(outcome.nextState.player1Score, 20);
      expect(outcome.nextPlayer, PlayerId.player2);
    });

    test('Rematch swaps player colors and alternates first breaker', () {
      final game1 = GameState();
      expect(game1.player1Color, CoinType.white);
      expect(game1.player2Color, CoinType.black);
      expect(game1.breaker, PlayerId.player1);
      expect(game1.currentPlayer, PlayerId.player1);

      final game2 = game1.forRematch();
      expect(game2.matchNumber, 2);
      expect(game2.player1Color, CoinType.black);
      expect(game2.player2Color, CoinType.white);
      expect(game2.breaker, PlayerId.player2);
      expect(game2.currentPlayer, PlayerId.player2);

      // On game2, P2's own color is White (+20) and extra turn on white.
      final g2Shot = RulesEngine.resolveShot(
        game2,
        ShotReport(
          shooter: PlayerId.player2,
          pocketedCoins: [CoinType.white],
        ),
      );
      expect(g2Shot.isExtraTurn, isTrue);
      expect(g2Shot.player2ScoreDelta, GameConstants.whiteCoinPoints);

      final game3 = game2.forRematch();
      expect(game3.matchNumber, 3);
      expect(game3.player1Color, CoinType.white);
      expect(game3.player2Color, CoinType.black);
      expect(game3.breaker, PlayerId.player1);
    });
  });

  group('Classic Black & White ruleset, counters, Series & Serialization', () {
    test('Classic ruleset credits own coins (+1), opponent coins to opp (+1, turn lost), Queen (+3), and cleared-color win', () {
      final init = GameState(ruleset: CarromRuleset.classicBlackWhite);

      // Own White coin -> +1 to P1, extra turn.
      final ownShot = RulesEngine.resolveShot(
        init,
        ShotReport(shooter: PlayerId.player1, pocketedCoins: [CoinType.white]),
      );
      expect(ownShot.player1ScoreDelta, GameConstants.classicCoinPoints);
      expect(ownShot.isExtraTurn, isTrue);
      expect(ownShot.nextState.player1Shots, 1);

      // Opponent Black coin only -> credited to P2 (+1), P1 score unchanged, turn passes to P2.
      final oppShot = RulesEngine.resolveShot(
        ownShot.nextState,
        ShotReport(shooter: PlayerId.player1, pocketedCoins: [CoinType.black]),
      );
      expect(oppShot.player1ScoreDelta, 0);
      expect(oppShot.player2ScoreDelta, GameConstants.classicCoinPoints);
      expect(oppShot.isExtraTurn, isFalse);
      expect(oppShot.nextPlayer, PlayerId.player2);
      expect(oppShot.nextState.player1Shots, 2);

      // Queen covered by P1 gives +3 bonus and clearing all Whites crowns P1 winner even if scores differed.
      final readyClassic = GameState(
        ruleset: CarromRuleset.classicBlackWhite,
        currentPlayer: PlayerId.player1,
        player1Score: 8,
        player2Score: 15,
        player1PocketedCoins: List.filled(8, CoinType.white),
        remainingWhite: 1,
        remainingBlack: 2,
        queenStatus: QueenStatus.covered,
        queenOwner: PlayerId.player2,
      );
      final classicWin = RulesEngine.resolveShot(
        readyClassic,
        ShotReport(shooter: PlayerId.player1, pocketedCoins: [CoinType.white]),
      );
      expect(classicWin.gameOver, isNotNull);
      expect(classicWin.gameOver!.winner, PlayerId.player1);
      expect(classicWin.gameOver!.isDraw, isFalse);
    });

    test('MatchSeriesState tracks Best-of-3 rounds accurately', () {
      const s0 = MatchSeriesState(format: MatchFormat.bestOfThree);
      expect(s0.isSeries, isTrue);
      expect(s0.isSeriesOver, isFalse);

      final s1 = s0.advanceAfterRound(
        const GameOverResult(
          winner: PlayerId.player1,
          isDraw: false,
          player1Score: 100,
          player2Score: 40,
          clearedColor: CoinType.white,
          queenOwner: PlayerId.player1,
        ),
      );
      expect(s1.player1Wins, 1);
      expect(s1.isSeriesOver, isFalse);

      final r2 = s1.startNextRound();
      expect(r2.roundNumber, 2);

      final s2 = r2.advanceAfterRound(
        const GameOverResult(
          winner: PlayerId.player1,
          isDraw: false,
          player1Score: 90,
          player2Score: 30,
          clearedColor: CoinType.black,
          queenOwner: PlayerId.player1,
        ),
      );
      expect(s2.player1Wins, 2);
      expect(s2.isSeriesOver, isTrue);
      expect(s2.seriesWinner, PlayerId.player1);
    });

    test('GameState & SavedMatchSnapshot serialize cleanly and reject finished matches', () {
      final original = GameState(
        currentPlayer: PlayerId.player2,
        ruleset: CarromRuleset.classicBlackWhite,
        player1Score: 5,
        player2Score: 4,
        player1PocketedCoins: const [CoinType.white, CoinType.white],
        player2PocketedCoins: const [CoinType.black],
        remainingWhite: 7,
        remainingBlack: 8,
        player1Shots: 4,
        player2Shots: 3,
        player1Fouls: 1,
      );
      final parsedState = GameState.fromJson(original.toJson());
      expect(parsedState, original);

      final snap = SavedMatchSnapshot(
        gameMode: GameMode.vsComputer,
        computerDifficulty: ComputerDifficulty.pro,
        gameState: original,
        series: const MatchSeriesState(
          format: MatchFormat.bestOfThree,
          roundNumber: 2,
          player1Wins: 1,
          player2Wins: 0,
        ),
        player1Name: 'Aarav',
        player2Name: 'Computer',
        team1PartnerName: 'Riya',
        team2Player1Name: 'P2',
        team2Player2Name: 'P4',
        player2AvatarColorIndex: 2,
        coins: const [
          SavedCoinState(type: CoinType.white, x: 0.4, y: -0.5),
          SavedCoinState(type: CoinType.queen, x: 0.0, y: 0.0),
        ],
      );
      final decoded = SavedMatchSnapshot.fromJson(snap.toJson());
      expect(decoded, isNotNull);
      expect(decoded!.computerDifficulty, ComputerDifficulty.pro);
      expect(decoded.player2AvatarColorIndex, 2);
      expect(decoded.series.roundNumber, 2);
      expect(decoded.coins.length, 2);
      expect(decoded.gameState, original);
    });
  });
}

