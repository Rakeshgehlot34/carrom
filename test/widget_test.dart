import 'dart:convert';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carrom_game/app.dart';
import 'package:carrom_game/core/challenges.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/layout.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/game/carrom_game.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';
import 'package:carrom_game/game/logic/turn_manager.dart';
import 'package:carrom_game/ui/challenges_screen.dart';
import 'package:carrom_game/ui/game_screen.dart';
import 'package:carrom_game/ui/home_screen.dart';
import 'package:carrom_game/ui/hud.dart';
import 'package:carrom_game/ui/leaderboard_screen.dart';
import 'package:carrom_game/ui/pause_menu.dart';
import 'package:carrom_game/ui/profile_screen.dart';
import 'package:carrom_game/ui/result_dialog.dart';
import 'package:carrom_game/ui/rules_screen.dart';
import 'package:carrom_game/ui/settings_screen.dart';

void main() {
  const testSizes = <Size>[
    Size(360, 640),
    Size(360, 800),
    Size(393, 873),
    Size(412, 915),
    Size(600, 1024),
  ];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Home, Rules, Leaderboard, and Settings screens responsiveness', () {
    for (final size in testSizes) {
      for (final scale in <double>[1.0, 1.3]) {
        testWidgets(
          'HomeScreen renders without overflow at ${size.width.toInt()}x${size.height.toInt()} (scale ${scale}x)',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
              tester.platformDispatcher.clearTextScaleFactorTestValue();
            });

            await tester.pumpWidget(const ProviderScope(child: CarromApp()));
            await tester.pump(const Duration(milliseconds: 50));

            expect(tester.takeException(), isNull);
            expect(find.text('CARROM'), findsOneWidget);
            expect(find.text('Start Game'), findsOneWidget);
            expect(find.text('Leaderboard'), findsOneWidget);
            expect(
              find.byKey(const ValueKey<String>('home_profile_btn')),
              findsOneWidget,
            );
            expect(
              find.byKey(const ValueKey<String>('home_settings_btn')),
              findsNothing,
            );
            final exitBtnFinder = find.byKey(
              const ValueKey<String>('home_exit_btn'),
            );
            expect(exitBtnFinder, findsOneWidget);
            expect(tester.widget<IconButton>(exitBtnFinder).style?.side, isNull);
            expect(
              find.text(
                '${GameConstants.appVersionLabel} • Rules inside Settings',
              ),
              findsOneWidget,
            );
            // Rules, Settings, and Exit are not cluttering the lower menu stack.
            expect(find.text('How to Play / Rules'), findsNothing);
            expect(find.text('Settings'), findsNothing);
            expect(find.text('Exit'), findsNothing);
          },
        );
      }
    }

    testWidgets('LeaderboardScreen renders without overflow on 360x640 at 1.3x scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        tester.platformDispatcher.clearTextScaleFactorTestValue();
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CarromApp(home: LeaderboardScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('Leaderboard'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('leaderboard_back_btn')),
        findsOneWidget,
      );
      expect(find.text('Back'), findsNothing);
      expect(find.text('Trophy Stage Milestones'), findsOneWidget);
      expect(
        find.text('Starter • 0/1 wins (1 more for Striker Emblem)'),
        findsOneWidget,
      );

      // Filter chips work cleanly without overflow.
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('milestone_filter_unlocked')),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('milestone_filter_unlocked')),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Starter • User Icon'), findsOneWidget);
      expect(find.text('Stage 1 • Striker Emblem'), findsNothing);

      await tester.tap(
        find.byKey(const ValueKey<String>('milestone_filter_locked')),
      );
      await tester.pump();
      expect(find.text('Stage 1 • Striker Emblem'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('milestone_filter_all')),
      );
      await tester.pump();

      // Record 1 win with Queen cover & clean sweep, then preview/equip Stage 1.
      container.read(settingsProvider.notifier).recordMatchResult(
            isDraw: false,
            isPlayer1Winner: true,
            winnerCoveredQueen: true,
            winnerCleanSweep: true,
          );
      await tester.pump();

      expect(
        find.text('Stage 1 • 1/3 wins (2 more for Break Master)'),
        findsOneWidget,
      );

      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('milestone_row_trophy_minimal_emblem')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('milestone_row_trophy_minimal_emblem')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('preview_equip_trophy_minimal_emblem')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('preview_equip_trophy_minimal_emblem')),
      );
      await tester.pump();
      expect(
        container.read(settingsProvider).equippedProfileIcon.id,
        'trophy_minimal_emblem',
      );
      expect(find.text('Equipped'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pumpAndSettle();

      // Quick 1-tap Equip button on unlocked Starter row switches equipped icon.
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('milestone_equip_${ProfileTrophies.defaultId}')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('milestone_equip_${ProfileTrophies.defaultId}')),
      );
      await tester.pump();
      expect(
        container.read(settingsProvider).equippedProfileIcon.id,
        ProfileTrophies.defaultId,
      );
      await tester.pump(const Duration(milliseconds: 1400));
      await tester.pumpAndSettle();

      // Skill & Mode Milestones card renders cleanly on scroll.
      await tester.scrollUntilVisible(
        find.text('Skill & Mode Milestones'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Queen Collector'), findsOneWidget);
      expect(find.text('Computer Slayer'), findsOneWidget);
      expect(find.text('Team Captain'), findsOneWidget);
      expect(find.text('Clean Sweep'), findsOneWidget);
      expect(find.text('Hot Streak'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('RulesScreen displays dynamic points on 360x640 without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const ProviderScope(child: CarromApp(home: RulesScreen())),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('How to Play Carrom'), findsOneWidget);
      expect(find.text('Back'), findsOneWidget);
      expect(find.text('Start Game'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('+${GameConstants.whiteCoinPoints}'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('+${GameConstants.whiteCoinPoints}'), findsOneWidget);
      expect(find.text('+${GameConstants.blackCoinPoints}'), findsOneWidget);
      expect(find.text('+${GameConstants.queenPoints}'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'ProfileScreen updates user name, trophy selection, and renders cleanly on 360x640 at 1.3x scale',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        final container = ProviderContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const CarromApp(home: ProfileScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('User Profile'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('profile_back_btn')),
          findsOneWidget,
        );
        expect(find.text('Back'), findsNothing);
        expect(find.text('Profile Icons & Trophy Unlocks'), findsOneWidget);
        expect(
          container.read(settingsProvider).equippedProfileIcon.id,
          ProfileTrophies.defaultId,
        );

        // Stage 1 stays locked at 0 wins.
        await tester.tap(
          find.byKey(
            const ValueKey<String>('trophy_tile_trophy_minimal_emblem'),
          ),
        );
        await tester.pump();
        expect(
          container.read(settingsProvider).equippedProfileIcon.id,
          ProfileTrophies.defaultId,
        );
        // Complete entrance (250ms), duration timer (1400ms), and exit settle.
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 1450));
        await tester.pumpAndSettle();

        // Record 1 win and equip newly unlocked trophy in UI.
        container
            .read(settingsProvider.notifier)
            .recordMatchResult(isDraw: false, isPlayer1Winner: true);
        await tester.pump();
        await tester.tap(
          find.byKey(
            const ValueKey<String>('trophy_tile_trophy_minimal_emblem'),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          container.read(settingsProvider).equippedProfileIcon.id,
          'trophy_minimal_emblem',
        );
        expect(find.text('Profile icon set to Striker Emblem'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 1300));
        await tester.pumpAndSettle();

        // Edit Current User name.
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('profile_edit_name_btn')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('profile_edit_name_btn')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey<String>('profile_edit_name_field')),
          'Kabir',
        );
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(container.read(settingsProvider).player1Name, 'Kabir');

        // Inspect Stage 1 artwork modal via info icon without altering equip behavior.
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('trophy_info_trophy_minimal_emblem')),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('trophy_info_trophy_minimal_emblem')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Striker Emblem'), findsAtLeastNWidgets(1));
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        // Equip unlocked Stage 1 frame & striker skin; locked 3W board theme stays Classic.
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('frame_chip_frame_striker_cyan')),
          140,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('frame_chip_frame_striker_cyan')),
        );
        await tester.pump();
        expect(
          container.read(settingsProvider).equippedProfileFrame.id,
          'frame_striker_cyan',
        );
        await tester.pump(const Duration(milliseconds: 1400));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('striker_skin_chip_striker_ivory_gold')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('striker_skin_chip_striker_ivory_gold')),
        );
        await tester.pump();
        expect(
          container.read(settingsProvider).equippedStrikerSkin.id,
          'striker_ivory_gold',
        );
        await tester.pump(const Duration(milliseconds: 1400));
        await tester.pumpAndSettle();

        // Expand Saved Player & Team Names and edit 2-Player Rival (Player 2).
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('profile_saved_names_toggle')),
          140,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('profile_saved_names_toggle')),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey<String>('edit_saved_name_p2')),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('edit_saved_name_p2')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey<String>('profile_edit_name_field')),
          'Neha',
        );
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        expect(container.read(settingsProvider).player2Name, 'Neha');

        // Verify Career Stats & Recent Match History render cleanly at 360x640 @ 1.3x.
        container.read(settingsProvider.notifier).recordMatchResult(
              isDraw: false,
              isPlayer1Winner: true,
              player1Score: 140,
              winnerCoveredQueen: true,
              winnerCleanSweep: true,
              historyEntry: const MatchHistoryEntry(
                timestampMs: 1733740000000,
                gameMode: GameMode.twoPlayer,
                player1Name: 'Kabir',
                player2Name: 'Neha',
                player1Score: 140,
                player2Score: 30,
                winnerLabel: 'Kabir',
                isDraw: false,
                player1Won: true,
                queenOwnerLabel: 'Kabir',
                player1Clean: true,
              ),
            );
        await tester.pump();

        await tester.scrollUntilVisible(
          find.text('Career Stats & Mode Wins'),
          140,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Career Stats & Mode Wins'), findsOneWidget);
        expect(find.text('High Score'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('profile_open_leaderboard_btn')),
          findsOneWidget,
        );

        await tester.scrollUntilVisible(
          find.text('Recent Match History'),
          140,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Recent Match History'), findsOneWidget);
        expect(find.text('Kabir vs Neha'), findsOneWidget);
        expect(find.text('140-30'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SettingsScreen displays User Profile link, toggles sound, navigates to Rules, and preserves profile on reset',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = ProviderContainer();
        addTearDown(container.dispose);
        final notifier = container.read(settingsProvider.notifier);
        notifier.recordMatchResult(isDraw: false, isPlayer1Winner: true);
        notifier.selectProfileIcon('trophy_minimal_emblem');
        notifier.setPlayer1Name('Aarav');

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const CarromApp(home: SettingsScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Settings & Rules'), findsOneWidget);
        expect(find.byKey(const ValueKey<String>('settings_profile_card')), findsOneWidget);
        expect(find.text('Profile Icons & Trophy Unlocks'), findsNothing);
        expect(container.read(settingsProvider).soundEnabled, isTrue);

        // Open User Profile directly from Settings card.
        await tester.tap(find.byKey(const ValueKey<String>('settings_profile_card')));
        await tester.pumpAndSettle();
        expect(find.byType(ProfileScreen), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey<String>('profile_back_btn')));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsScreen), findsOneWidget);

        await tester.tap(find.text('Sound Effects'));
        await tester.pump();
        expect(container.read(settingsProvider).soundEnabled, isFalse);

        await tester.scrollUntilVisible(
          find.text('How to Play / Rules'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('How to Play / Rules'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('How to Play / Rules'));
        await tester.pumpAndSettle();
        expect(find.byType(RulesScreen), findsOneWidget);

        await tester.tap(find.text('Back'));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsScreen), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Reset to Defaults'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('Reset to Defaults'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Reset to Defaults'));
        await tester.pump();
        expect(container.read(settingsProvider).soundEnabled, isTrue);
        expect(container.read(settingsProvider).player1Name, 'Aarav');
        expect(
          container.read(settingsProvider).equippedProfileIcon.id,
          'trophy_minimal_emblem',
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'HomeScreen profile popover opens separate Profile & Settings pages, leaderboard, and player setup',
      (tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final container = ProviderContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const CarromApp(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        // 1. Open Profile popover -> verify User Profile & Trophies and All Settings & Rules.
        await tester.tap(
          find.byKey(const ValueKey<String>('home_profile_btn')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.byKey(const ValueKey<String>('popover_sound_toggle')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('popover_vibration_toggle')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('popover_profile_settings')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('popover_all_settings')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('popover_sound_toggle')),
        );
        await tester.pump();
        expect(container.read(settingsProvider).soundEnabled, isFalse);

        await tester.tap(
          find.byKey(const ValueKey<String>('popover_sound_toggle')),
        );
        await tester.pump();
        expect(container.read(settingsProvider).soundEnabled, isTrue);

        // Open dedicated User Profile & Trophies screen from popover.
        await tester.tap(
          find.byKey(const ValueKey<String>('popover_profile_settings')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(ProfileScreen), findsOneWidget);
        expect(find.byType(SettingsScreen), findsNothing);

        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(HomeScreen), findsOneWidget);

        // Reopen popover -> open All Settings & Rules.
        await tester.tap(
          find.byKey(const ValueKey<String>('home_profile_btn')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        await tester.tap(
          find.byKey(const ValueKey<String>('popover_all_settings')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(SettingsScreen), findsOneWidget);
        expect(find.byType(ProfileScreen), findsNothing);

        await tester.scrollUntilVisible(
          find.text('How to Play / Rules'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text('How to Play / Rules'));
        await tester.pump();
        await tester.tap(find.text('How to Play / Rules'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(RulesScreen), findsOneWidget);

        await tester.tap(find.text('Back'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(SettingsScreen), findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(HomeScreen), findsOneWidget);

        // 3. Open Leaderboard -> return Home.
        await tester.tap(
          find.byKey(const ValueKey<String>('home_leaderboard_btn')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(LeaderboardScreen), findsOneWidget);

        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(HomeScreen), findsOneWidget);

        // 4. Tap Start Game -> prefilled Player Setup dialog -> change P1 -> launch GameScreen.
        await tester.tap(find.text('Start Game'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        final p1Field = find.byKey(const ValueKey<String>('setup_p1_field'));
        final p2Field = find.byKey(const ValueKey<String>('setup_p2_field'));
        expect(p1Field, findsOneWidget);
        expect(p2Field, findsOneWidget);

        await tester.enterText(p1Field, 'Aarav');
        await tester.pump();

        await tester.tap(
          find.byKey(const ValueKey<String>('setup_play_direct_btn')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 900));

        expect(find.byType(GameScreen), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(GameScreen),
            matching: find.text('Aarav'),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Start Game dialog switches between 2 Players and Computer (P1 real vs P2 Computer) cleanly on 360x640 at 1.3x scale',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        final container = ProviderContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const CarromApp(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        await tester.tap(find.text('Start Game'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(
          find.byKey(const ValueKey<String>('mode_vs_computer_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('mode_two_player_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('setup_p2_field')),
          findsOneWidget,
        );

        // Select Computer mode: P1 remains real & editable; P2 switches to Computer.
        await tester.tap(
          find.byKey(const ValueKey<String>('mode_vs_computer_btn')),
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey<String>('setup_p1_field')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('setup_p2_field')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('setup_computer_card')),
          findsOneWidget,
        );

        // Switching back to 2 Players restores editable P2 field.
        await tester.tap(
          find.byKey(const ValueKey<String>('mode_two_player_btn')),
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey<String>('setup_p2_field')),
          findsOneWidget,
        );

        // Choose Computer and launch match.
        await tester.tap(
          find.byKey(const ValueKey<String>('mode_vs_computer_btn')),
        );
        await tester.pump();
        await tester.enterText(
          find.byKey(const ValueKey<String>('setup_p1_field')),
          'Rohan',
        );
        await tester.pump();

        await tester.tap(
          find.byKey(const ValueKey<String>('setup_play_direct_btn')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 900));

        expect(find.byType(GameScreen), findsOneWidget);
        expect(container.read(gameModeProvider), GameMode.vsComputer);
        expect(find.text('Rohan'), findsOneWidget);
        expect(find.text('Computer'), findsOneWidget);

        // Top Computer HUD must NOT be rotated 180° in single-user Computer mode.
        final topHudFinder = find.byWidgetPredicate(
          (w) => w is PlayerHudBar && w.player == PlayerId.player2,
        );
        expect(topHudFinder, findsOneWidget);
        final transforms = tester.widgetList<Transform>(
          find.ancestor(of: topHudFinder, matching: find.byType(Transform)),
        );
        for (final t in transforms) {
          expect(t.transform.storage[0], greaterThan(0.0));
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Team 2v2 setup validates empty & duplicate player names cleanly at 360x640 @ 1.3x and launches Team GameScreen',
      (tester) async {
        tester.view.physicalSize = const Size(360, 640);
        tester.view.devicePixelRatio = 1.0;
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.platformDispatcher.clearTextScaleFactorTestValue();
        });

        final container = ProviderContainer();
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const CarromApp(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        await tester.tap(find.text('Start Game'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        expect(
          find.byKey(const ValueKey<String>('mode_vs_computer_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('mode_two_player_btn')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('mode_team_btn')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const ValueKey<String>('mode_team_btn')));
        await tester.pump();

        expect(
          find.byKey(const ValueKey<String>('setup_team_sequence_preview')),
          findsOneWidget,
        );

        // Validation: empty field shows error and blocks launch.
        await tester.enterText(
          find.byKey(const ValueKey<String>('setup_t1_p2_field')),
          '   ',
        );
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('setup_play_direct_btn')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('setup_play_direct_btn')),
        );
        await tester.pump();
        expect(
          find.byKey(const ValueKey<String>('setup_validation_error')),
          findsOneWidget,
        );
        expect(find.byType(GameScreen), findsNothing);

        // Validation: duplicate name across teams blocks launch.
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('setup_p1_field')),
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('setup_p1_field')),
          'Aarav',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('setup_t1_p2_field')),
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('setup_t1_p2_field')),
          'Kabir',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('setup_t2_p1_field')),
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('setup_t2_p1_field')),
          'aarav',
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('setup_play_direct_btn')),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const ValueKey<String>('setup_play_direct_btn')),
        );
        await tester.pump();
        expect(
          find.text('All 4 team player names must be unique.'),
          findsOneWidget,
        );
        expect(find.byType(GameScreen), findsNothing);

        // Fix duplicate name -> passes validation and launches Team GameScreen cleanly.
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('setup_t2_p1_field')),
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('setup_t2_p1_field')),
          'Neha',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('setup_t2_p2_field')),
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('setup_t2_p2_field')),
          'Mira',
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('setup_play_direct_btn')),
        );
        await tester.pump();
        await tester.tap(
          find.byKey(const ValueKey<String>('setup_play_direct_btn')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 900));

        expect(find.byType(GameScreen), findsOneWidget);
        expect(container.read(gameModeProvider), GameMode.team);
        expect(find.text('Aarav'), findsOneWidget);
        expect(find.text('T1'), findsOneWidget);
        expect(find.text('Neha'), findsOneWidget);
        expect(find.text('T2'), findsOneWidget);
        expect(find.text('Next: Mira'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Responsive GameScreen layout and Pause Menu across device sizes', () {
    for (final size in testSizes) {
      testWidgets(
        'renders square board, HUDs, and Pause button without overflow at ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 16);
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
            tester.view.resetViewPadding();
          });

          await tester.pumpWidget(
            const ProviderScope(child: CarromApp(home: GameScreen())),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));

          expect(tester.takeException(), isNull);

          final gameFinder = find.byType(GameWidget<CarromGame>);
          expect(gameFinder, findsOneWidget);
          final boardRect = tester.getRect(gameFinder);
          expect(boardRect.width, closeTo(boardRect.height, 0.01));
          expect(boardRect.left, greaterThanOrEqualTo(-0.01));
          expect(boardRect.top, greaterThanOrEqualTo(-0.01));
          expect(boardRect.right, lessThanOrEqualTo(size.width + 0.01));
          expect(boardRect.bottom, lessThanOrEqualTo(size.height + 0.01));

          final hudFinder = find.byType(PlayerHudBar);
          expect(hudFinder, findsNWidgets(2));
          expect(find.text('P1'), findsOneWidget);
          expect(find.text('P2'), findsOneWidget);
          expect(find.text('YOUR TURN'), findsOneWidget);
          final pauseBtn = find.byKey(const ValueKey<String>('pause_button'));
          expect(pauseBtn, findsOneWidget);
          expect(tester.getRect(pauseBtn).overlaps(boardRect), isFalse);

          for (var i = 0; i < 2; i++) {
            final hudRect = tester.getRect(hudFinder.at(i));
            expect(hudRect.overlaps(boardRect), isFalse);
            expect(hudRect.overlaps(tester.getRect(pauseBtn)), isFalse);
          }
        },
      );
    }

    testWidgets('recomputes layout on resize without restarting the game', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const ProviderScope(child: CarromApp(home: GameScreen())),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final initialGame = tester
          .widget<GameWidget<CarromGame>>(find.byType(GameWidget<CarromGame>))
          .game;
      final initialRect = tester.getRect(find.byType(GameWidget<CarromGame>));

      tester.view.physicalSize = const Size(600, 1024);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      final resizedWidget = tester.widget<GameWidget<CarromGame>>(
        find.byType(GameWidget<CarromGame>),
      );
      final resizedRect = tester.getRect(find.byType(GameWidget<CarromGame>));
      expect(identical(resizedWidget.game, initialGame), isTrue);
      expect(resizedRect.width, greaterThan(initialRect.width));
      expect(resizedRect.width, closeTo(resizedRect.height, 0.01));
    });

    testWidgets('Pause menu pauses physics & timer, Rules returns to pause, Home confirms quit', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CarromApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Start Game'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(
        find.byKey(const ValueKey<String>('setup_play_direct_btn')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));

      final game = tester
          .widget<GameWidget<CarromGame>>(find.byType(GameWidget<CarromGame>))
          .game!;
      await tester.runAsync(() => game.loaded);
      await tester.pump();

      final notifier = container.read(turnManagerProvider.notifier);
      expect(notifier.timer.isRunning.value, isTrue);

      // Tap corner Pause button -> pauses physics and timer.
      await tester.tap(find.byKey(const ValueKey<String>('pause_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(PauseMenuDialog), findsOneWidget);
      expect(game.world.isPaused, isTrue);
      expect(container.read(isPausedProvider), isTrue);
      expect(notifier.timer.isRunning.value, isFalse);

      // Open Rules from Pause Menu -> Back returns to Pause Menu.
      await tester.tap(find.text('Rules'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.byType(RulesScreen), findsOneWidget);

      await tester.tap(find.text('Back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.byType(PauseMenuDialog), findsOneWidget);

      // Resume -> closes Pause Menu and resumes timer + physics.
      await tester.tap(find.text('Resume'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(PauseMenuDialog), findsNothing);
      expect(game.world.isPaused, isFalse);
      expect(notifier.timer.isRunning.value, isTrue);

      // System back during active game opens PauseMenu instead of exiting.
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(PauseMenuDialog), findsOneWidget);
      expect(game.world.isPaused, isTrue);

      // Home -> shows confirmation dialog "Quit current game?" -> Quit.
      await tester.tap(find.text('Home'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Quit current game?'), findsOneWidget);
      await tester.tap(find.text('Quit'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows ResultDialog on game over and Rematch swaps colors', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CarromApp(home: GameScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final notifier = container.read(turnManagerProvider.notifier);
      // Cover Queen + clear all 9 white coins.
      notifier.beginShot();
      notifier.applyShotReport(
        ShotReport(
          shooter: PlayerId.player1,
          pocketedCoins: [CoinType.white],
          queenPocketed: true,
        ),
      );
      for (var i = 0; i < 8; i++) {
        notifier.beginShot();
        notifier.applyShotReport(
          ShotReport(
            shooter: PlayerId.player1,
            pocketedCoins: [CoinType.white],
          ),
        );
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(ResultDialog), findsOneWidget);
      expect(find.text('Player 1 Wins!'), findsOneWidget);
      expect(find.text('Rematch'), findsOneWidget);
      expect(find.text('Home'), findsOneWidget);

      await tester.tap(find.text('Rematch'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(ResultDialog), findsNothing);
      final afterRematch = container.read(turnManagerProvider);
      expect(afterRematch.player1Score, 0);
      expect(afterRematch.player1Color, CoinType.black);
      expect(afterRematch.player2Color, CoinType.white);
      expect(afterRematch.currentPlayer, PlayerId.player2);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows Queen status chips, critical timer pulse, and 1.2s fading banner', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CarromApp(home: GameScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final notifier = container.read(turnManagerProvider.notifier);
      notifier.startTurnTimer();
      await tester.pump();
      expect(find.text('30'), findsOneWidget);

      // Pocket Queen -> needs cover on P1 panel.
      notifier.beginShot();
      notifier.applyShotReport(
        ShotReport(shooter: PlayerId.player1, queenPocketed: true),
      );
      await tester.pump();
      expect(find.text('needs cover'), findsOneWidget);

      // Cover Queen -> covered on P1 panel and +70 score.
      notifier.beginShot();
      notifier.applyShotReport(
        ShotReport(shooter: PlayerId.player1, pocketedCoins: [CoinType.white]),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('covered'), findsOneWidget);
      expect(find.text('70'), findsOneWidget);
      expect(find.text('P1: 70'), findsOneWidget);

      // Advance timer into the critical <5s range one second at a time.
      // A single frame cannot consume more than one second of the shot clock.
      for (var i = 0; i < 26; i++) {
        notifier.timer.tick(1);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('4'), findsOneWidget);

      // Turn change shows banner for 1.2s and fades out completely after 1.3s.
      notifier.beginShot();
      notifier.applyShotReport(ShotReport(shooter: PlayerId.player1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text("Player 2's turn"), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1000));
      expect(find.text("Player 2's turn"), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('BoardLayoutMetrics math', () {
    test('enforces square board formula on all test resolutions', () {
      for (final size in testSizes) {
        final metrics = BoardLayoutMetrics.fromConstraints(
          BoxConstraints.tight(size),
        );
        final expected =
            (metrics.availableWidth < metrics.availableHeight - metrics.hudHeight
                    ? metrics.availableWidth
                    : metrics.availableHeight - metrics.hudHeight) *
                0.96;
        expect(metrics.boardSize, closeTo(expected, 0.001));
        expect(
          metrics.boardSize + metrics.hudHeight,
          lessThanOrEqualTo(metrics.availableHeight),
        );
      }
    });
  });

  group('Phase 1-4 UI features responsiveness & integration', () {
    testWidgets('HomeScreen opens Practice Drills (single top Back button) & Settings shows Edge Aim toggle on 360x640 @ 1.3x', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 640),
              textScaler: TextScaler.linear(1.3),
            ),
            child: const CarromApp(home: HomeScreen()),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey<String>('home_challenges_btn')), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('home_challenges_btn')),
      );
      await tester.tap(find.byKey(const ValueKey<String>('home_challenges_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(ChallengesScreen), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('challenges_back_btn')), findsOneWidget);
      // Verify single top-left Back button only (no duplicate bottom Back CTA).
      expect(find.text('Back'), findsNothing);
      expect(find.text(CarromChallenges.catalog.first.title), findsOneWidget);

      await tester.tap(
        find.byKey(
          ValueKey<String>('challenge_play_${CarromChallenges.catalog.first.id}'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(GameScreen), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('challenge_header_bar')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Verify SettingsScreen displays and toggles Bottom-Edge Aim Assist cleanly at 360x640 @ 1.3x.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 640),
              textScaler: TextScaler.linear(1.3),
            ),
            child: const CarromApp(
              key: ValueKey<String>('settings_screen_app'),
              home: SettingsScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(container.read(settingsProvider).compactEdgeAimAssist, isTrue);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey<String>('settings_edge_aim_switch')),
        200.0,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('settings_edge_aim_switch')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey<String>('settings_edge_aim_switch')),
          matching: find.byType(Switch),
        ),
      );
      await tester.pump();
      expect(container.read(settingsProvider).compactEdgeAimAssist, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('HomeScreen Resume Match card launches saved snapshot & Setup dialog switches Ruleset, Best-of-3, CPU difficulty & P2 color', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final snapshot = SavedMatchSnapshot(
        gameMode: GameMode.twoPlayer,
        computerDifficulty: ComputerDifficulty.medium,
        gameState: GameState(player1Score: 40, player2Score: 10),
        series: const MatchSeriesState(),
        player1Name: 'Aarav',
        player2Name: 'Rohan',
        team1PartnerName: 'P3',
        team2Player1Name: 'P2',
        team2Player2Name: 'P4',
        player2AvatarColorIndex: 2,
        coins: const [SavedCoinState(type: CoinType.white, x: 0.2, y: -0.2)],
      );
      SharedPreferences.setMockInitialValues({
        'carrom_saved_match_snapshot': jsonEncode(snapshot.toJson()),
      });
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CarromApp(home: HomeScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const ValueKey<String>('home_resume_match_card')), findsOneWidget);
      expect(find.textContaining('40–10'), findsOneWidget);

      // Discard resume card -> disappears cleanly.
      await tester.tap(find.byKey(const ValueKey<String>('home_discard_resume_btn')));
      await tester.pump();
      expect(find.byKey(const ValueKey<String>('home_resume_match_card')), findsNothing);

      // Open Match Setup and configure Classic + Best-of-3 + Ruby color + Pro CPU.
      await tester.tap(find.byKey(const ValueKey<String>('home_start_game_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      await tester.tap(find.byKey(const ValueKey<String>('mode_vs_computer_btn')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('cpu_diff_pro')));
      await tester.tap(find.byKey(const ValueKey<String>('setup_ruleset_classic')));
      await tester.tap(find.byKey(const ValueKey<String>('setup_format_bo3')));
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('setup_p2_color_2')),
      );
      await tester.tap(find.byKey(const ValueKey<String>('setup_p2_color_2')));
      await tester.tap(find.byKey(const ValueKey<String>('setup_play_direct_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(GameScreen), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('game_series_pill')), findsOneWidget);
      expect(container.read(computerDifficultyProvider), ComputerDifficulty.pro);
      expect(container.read(rulesetProvider), CarromRuleset.classicBlackWhite);
      expect(container.read(matchSeriesProvider).isSeries, isTrue);

      // Pocket own coin + verify pocketed coin tray appears cleanly in HUD without overflow.
      final notifier = container.read(turnManagerProvider.notifier);
      notifier.beginShot();
      notifier.applyShotReport(
        ShotReport(shooter: PlayerId.player1, pocketedCoins: [CoinType.white]),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey<String>('hud_pocketed_tray')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Best-of-3 ResultDialog shows Series banner, Next Round & Shots/Fouls breakdown', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(turnManagerProvider.notifier).resetMatch(
            matchFormat: MatchFormat.bestOfThree,
            ruleset: CarromRuleset.freestylePoints,
          );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CarromApp(home: GameScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Simulate final winning shot for P1 in Round 1.
      final notifier = container.read(turnManagerProvider.notifier);
      notifier.beginShot();
      notifier.applyShotReport(
        ShotReport(
          shooter: PlayerId.player1,
          queenPocketed: true,
          pocketedCoins: List.filled(9, CoinType.white),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(ResultDialog), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('result_series_banner')), findsOneWidget);
      expect(find.text('Next Round'), findsOneWidget);
      expect(find.textContaining('Shots: 1'), findsWidgets);

      // Tap Next Round -> transitions to Round 2/3 with swapped colors & breaker!
      await tester.tap(find.byKey(const ValueKey<String>('result_primary_btn')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final r2State = container.read(turnManagerProvider);
      expect(r2State.series.roundNumber, 2);
      expect(r2State.series.player1Wins, 1);
      expect(r2State.player1Color, CoinType.black);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tapping Resume Saved Match restores state & launches GameScreen cleanly', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final snapshot = SavedMatchSnapshot(
        gameMode: GameMode.vsComputer,
        computerDifficulty: ComputerDifficulty.easy,
        gameState: GameState(player1Score: 60, player2Score: 20),
        series: const MatchSeriesState(format: MatchFormat.bestOfThree, roundNumber: 2, player1Wins: 1),
        player1Name: 'Aarav',
        player2Name: 'Computer',
        team1PartnerName: 'P3',
        team2Player1Name: 'P2',
        team2Player2Name: 'P4',
        player2AvatarColorIndex: 1,
        coins: const [
          SavedCoinState(type: CoinType.white, x: 0.4, y: -0.4),
          SavedCoinState(type: CoinType.queen, x: 0.0, y: 0.0),
        ],
      );
      SharedPreferences.setMockInitialValues({
        'carrom_saved_match_snapshot': jsonEncode(snapshot.toJson()),
      });
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CarromApp(home: HomeScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byKey(const ValueKey<String>('home_resume_match_card')), findsOneWidget);
      await tester.tap(find.text('Resume Saved Match'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(GameScreen), findsOneWidget);
      expect(container.read(turnManagerProvider).player1Score, 60);
      expect(container.read(computerDifficultyProvider), ComputerDifficulty.easy);
      expect(find.byKey(const ValueKey<String>('striker_position_rail')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Practice Drill Hint button & Leaderboard Rivalries card render without overflow on 360x640 @ 1.3x', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final container = ProviderContainer();
      addTearDown(container.dispose);

      container.read(settingsProvider.notifier).recordMatchResult(
            isDraw: false,
            isPlayer1Winner: true,
            gameMode: GameMode.twoPlayer,
            opponentName: 'Rohan',
          );

      // 1. Leaderboard displays Head-to-Head Rivalries cleanly.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 640),
              textScaler: TextScaler.linear(1.3),
            ),
            child: const CarromApp(home: LeaderboardScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('leaderboard_rivalries_card')), findsOneWidget);
      expect(find.text('vs Rohan'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 2. GameScreen in Drill mode shows Hint button and Striker Rail without overflow.
      container
          .read(turnManagerProvider.notifier)
          .startChallenge(CarromChallenges.catalog.first);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 640),
              textScaler: TextScaler.linear(1.3),
            ),
            child: const CarromApp(
              key: ValueKey<String>('drill_hint_test_app'),
              home: GameScreen(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byKey(const ValueKey<String>('challenge_hint_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey<String>('striker_position_rail')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('challenge_hint_btn')));
      await tester.pump();
      expect(
        container.read(turnManagerProvider.notifier).drillHintVisibleNotifier.value,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
