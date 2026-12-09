import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';
import 'package:carrom_game/game/logic/turn_manager.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Team (2v2) sequence & RulesEngine', () {
    test('alternates players 1-by-1 across teams (A1 -> B1 -> A2 -> B2 -> A1) while preserving extra turns', () {
      var state = GameState();
      expect(state.currentPlayer, PlayerId.player1);
      expect(state.player1MemberIndex, 0);
      expect(state.player2MemberIndex, 0);

      // Turn 1: A1 misses -> B1 shoots next, Team 1 queues A2 (index 1).
      final o1 = RulesEngine.resolveShot(
        state,
        ShotReport(shooter: PlayerId.player1),
        player1Name: 'A1',
        player2Name: 'B1',
        isTeamMode: true,
        team1PartnerName: 'A2',
        team2PartnerName: 'B2',
      );
      state = o1.nextState;
      expect(state.currentPlayer, PlayerId.player2);
      expect(state.player1MemberIndex, 1);
      expect(state.player2MemberIndex, 0);
      expect(o1.events, contains("B1's turn"));

      // Turn 2a: B1 pockets Black -> extra turn stays with B1 (member 0).
      final o2a = RulesEngine.resolveShot(
        state,
        ShotReport(shooter: PlayerId.player2, pocketedCoins: [CoinType.black]),
        player1Name: 'A1',
        player2Name: 'B1',
        isTeamMode: true,
        team1PartnerName: 'A2',
        team2PartnerName: 'B2',
      );
      state = o2a.nextState;
      expect(o2a.isExtraTurn, isTrue);
      expect(state.currentPlayer, PlayerId.player2);
      expect(state.player2MemberIndex, 0);

      // Turn 2b: B1 misses -> A2 shoots next, Team 2 queues B2 (index 1).
      final o2b = RulesEngine.resolveShot(
        state,
        ShotReport(shooter: PlayerId.player2),
        player1Name: 'A1',
        player2Name: 'B1',
        isTeamMode: true,
        team1PartnerName: 'A2',
        team2PartnerName: 'B2',
      );
      state = o2b.nextState;
      expect(state.currentPlayer, PlayerId.player1);
      expect(state.player1MemberIndex, 1);
      expect(state.player2MemberIndex, 1);
      expect(o2b.events, contains("A2's turn"));

      // Turn 3: A2 fouls -> B2 shoots next, Team 1 queues A1 (index 0).
      final o3 = RulesEngine.resolveShot(
        state,
        ShotReport(shooter: PlayerId.player1, strikerPocketed: true),
        player1Name: 'A1',
        player2Name: 'B1',
        isTeamMode: true,
        team1PartnerName: 'A2',
        team2PartnerName: 'B2',
      );
      state = o3.nextState;
      expect(o3.isFoul, isTrue);
      expect(state.currentPlayer, PlayerId.player2);
      expect(state.player1MemberIndex, 0);
      expect(state.player2MemberIndex, 1);
      expect(o3.events, contains("B2's turn"));

      // Turn 4: B2 times out -> cycles cleanly back to A1 (Team 2 queues B1).
      final o4 = RulesEngine.resolveTimeout(
        state,
        player1Name: 'A1',
        player2Name: 'B1',
        isTeamMode: true,
        team1PartnerName: 'A2',
        team2PartnerName: 'B2',
      );
      state = o4.nextState;
      expect(state.currentPlayer, PlayerId.player1);
      expect(state.player1MemberIndex, 0);
      expect(state.player2MemberIndex, 0);
      expect(o4.events, contains("Time's up! A1's turn"));

      // Rematch resets seat order to 0 and swaps breaker to Team 2 B1.
      final rematch = state.forRematch();
      expect(rematch.currentPlayer, PlayerId.player2);
      expect(rematch.breaker, PlayerId.player2);
      expect(rematch.player1MemberIndex, 0);
      expect(rematch.player2MemberIndex, 0);
    });
  });

  group('Team (2v2) TurnManager & Settings persistence', () {
    test('persists all 4 team names, preferred team mode, and career trophy rules', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final settingsNotifier = container.read(settingsProvider.notifier);
      settingsNotifier.setPreferredGameMode(GameMode.team);
      settingsNotifier.setPlayer1Name('Aarav');
      settingsNotifier.setTeam1PartnerName('Kabir');
      settingsNotifier.setTeam2Player1Name('Neha');
      settingsNotifier.setTeam2Player2Name('Mira');

      final s = container.read(settingsProvider);
      expect(s.preferredGameMode, GameMode.team);
      expect(s.player1Name, 'Aarav');
      expect(s.team1PartnerName, 'Kabir');
      expect(s.team2Player1Name, 'Neha');
      expect(s.team2Player2Name, 'Mira');

      // Team 2 winning does not unlock Player 1 win trophies.
      final onT2Win = settingsNotifier.recordMatchResult(
        isDraw: false,
        isPlayer2Winner: true,
        gameMode: GameMode.team,
      );
      expect(onT2Win, isEmpty);
      expect(container.read(settingsProvider).totalWins, 0);

      // Team 1 winning increments P1 career wins & unlocks Stage 1 trophy.
      final onT1Win = settingsNotifier.recordMatchResult(
        isDraw: false,
        isPlayer1Winner: true,
        gameMode: GameMode.team,
      );
      expect(onT1Win.length, 1);
      expect(container.read(settingsProvider).totalWins, 1);

      final turnNotifier = container.read(turnManagerProvider.notifier);
      turnNotifier.resetMatch(gameMode: GameMode.team);
      expect(container.read(turnManagerProvider).isTeamMode, isTrue);
      expect(
        container.read(turnManagerProvider).primaryBanner?.message,
        contains('Team 1 • Aarav breaks'),
      );

      turnNotifier.beginShot();
      turnNotifier.applyShotReport(ShotReport(shooter: PlayerId.player1));
      expect(
        container.read(turnManagerProvider).primaryBanner?.message,
        "Neha's turn",
      );

      turnNotifier.beginShot();
      turnNotifier.applyShotReport(ShotReport(shooter: PlayerId.player2));
      expect(
        container.read(turnManagerProvider).primaryBanner?.message,
        "Kabir's turn",
      );

      turnNotifier.beginShot();
      turnNotifier.applyShotReport(ShotReport(shooter: PlayerId.player1));
      expect(
        container.read(turnManagerProvider).primaryBanner?.message,
        "Mira's turn",
      );
    });
  });
}

