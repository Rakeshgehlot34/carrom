import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carrom_game/app.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/layout.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/game/carrom_game.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';
import 'package:carrom_game/game/logic/turn_manager.dart';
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

      await tester.pumpWidget(
        const ProviderScope(child: CarromApp(home: LeaderboardScreen())),
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(tester.takeException(), isNull);
      expect(find.text('Leaderboard'), findsOneWidget);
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
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SettingsScreen toggles sound, navigates to Rules, and resets defaults',
      (tester) async {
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
            child: const CarromApp(home: SettingsScreen()),
          ),
        );
        await tester.pump(const Duration(milliseconds: 50));

        expect(find.text('Settings & Rules'), findsOneWidget);
        expect(find.text('Profile Icons & Trophy Unlocks'), findsNothing);
        expect(container.read(settingsProvider).soundEnabled, isTrue);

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

        // 1. Open Profile popover -> toggle Sound, confirm Profile option hidden, open Settings & Rules.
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
          findsNothing,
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

      // Advance timer into critical <5s range and verify countdown display.
      notifier.timer.tick(26.5);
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
}
