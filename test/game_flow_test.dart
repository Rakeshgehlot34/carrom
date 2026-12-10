import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carrom_game/app.dart';
import 'package:carrom_game/core/challenges.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/game/carrom_game.dart';
import 'package:carrom_game/game/components/coin.dart';
import 'package:carrom_game/game/components/pocket.dart';
import 'package:carrom_game/game/components/pocket_drop.dart';
import 'package:carrom_game/game/components/striker.dart';
import 'package:carrom_game/game/logic/rules_engine.dart';
import 'package:carrom_game/game/logic/turn_manager.dart';
import 'package:carrom_game/ui/game_screen.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('full CarromGame loads 19 coins, aims, cancels, shoots, settles, and rematches', (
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
        child: const CarromApp(home: GameScreen()),
      ),
    );

    final game = tester
        .widget<GameWidget<CarromGame>>(find.byType(GameWidget<CarromGame>))
        .game!;
    await tester.runAsync(() => game.loaded);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(game.world.children.whereType<Coin>().length, 19);
    expect(game.world.children.whereType<Pocket>().length, 4);
    final striker = game.world.children.whereType<Striker>().single;
    expect(striker.body.position.y, closeTo(GameConstants.baselineYOffsetWorld, 0.01));

    // Slide striker along baseline and clamp beyond end circle during drag.
    game.onBoardTapUp(Vector2(1.4, GameConstants.baselineYOffsetWorld));
    expect(striker.body.position.x, closeTo(1.4, 0.01));

    game.onBoardDragStart(Vector2(1.4, GameConstants.baselineYOffsetWorld));
    game.onBoardDragUpdate(Vector2(1.8, GameConstants.baselineYOffsetWorld));
    game.onBoardDragUpdate(Vector2(4.0, GameConstants.baselineYOffsetWorld));
    game.onBoardDragEnd();
    expect(
      striker.body.position.x,
      closeTo(GameConstants.baselineHalfLengthWorld, 0.01),
    );

    // Recenter striker, pull back, then drag back to striker to cancel.
    game.onBoardTapUp(Vector2(0.0, GameConstants.baselineYOffsetWorld));
    game.onBoardDragStart(Vector2(0.0, GameConstants.baselineYOffsetWorld));
    game.onBoardDragUpdate(Vector2(0.0, GameConstants.baselineYOffsetWorld + 1.2));
    expect(container.read(turnManagerProvider).phase, TurnPhase.aiming);
    expect(container.read(turnManagerProvider).aimPower, greaterThan(0.2));

    // Drag back within cancel radius.
    game.onBoardDragUpdate(Vector2(0.0, GameConstants.baselineYOffsetWorld + 0.05));
    expect(container.read(turnManagerProvider).isCancelingAim, isTrue);
    game.onBoardDragEnd();
    expect(container.read(turnManagerProvider).phase, TurnPhase.positioning);

    // Aim & shoot into the rack.
    game.onBoardDragStart(Vector2(0.0, GameConstants.baselineYOffsetWorld));
    game.onBoardDragUpdate(Vector2(0.0, GameConstants.baselineYOffsetWorld + 1.5));
    game.onBoardDragEnd();
    expect(container.read(turnManagerProvider).phase, TurnPhase.moving);

    // Advance simulation until all bodies come to rest.
    for (var i = 0; i < 400; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (container.read(turnManagerProvider).phase == TurnPhase.positioning) {
        break;
      }
    }

    expect(container.read(turnManagerProvider).phase, TurnPhase.positioning);

    // Rematch restores all 19 coins cleanly, swapping colors and breaker to P2.
    await tester.runAsync(() => game.resetMatch(swapColorsAndBreaker: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(game.world.children.whereType<Coin>().length, 19);
    final rematchState = container.read(turnManagerProvider);
    expect(rematchState.currentPlayer, PlayerId.player2);
    expect(rematchState.player1Color, CoinType.black);
    expect(rematchState.player2Color, CoinType.white);
    expect(tester.takeException(), isNull);
  });

  testWidgets('timeout cancels mid-drag aim, resets striker, switches turn; background pauses timer', (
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

    final game = tester
        .widget<GameWidget<CarromGame>>(find.byType(GameWidget<CarromGame>))
        .game!;
    await tester.runAsync(() => game.loaded);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    final notifier = container.read(turnManagerProvider.notifier);
    final striker = game.world.children.whereType<Striker>().single;

    // Slide striker away from center and begin aiming mid-drag.
    game.onBoardTapUp(Vector2(1.5, GameConstants.baselineYOffsetWorld));
    game.onBoardDragStart(Vector2(1.5, GameConstants.baselineYOffsetWorld));
    game.onBoardDragUpdate(Vector2(1.5, GameConstants.baselineYOffsetWorld + 1.2));
    expect(container.read(turnManagerProvider).phase, TurnPhase.aiming);

    // Pause to background mid-drag and verify aim cancelled and timer paused.
    game.onAppLifecycleChanged(AppLifecycleState.paused);
    expect(notifier.timer.isRunning.value, isFalse);
    expect(container.read(turnManagerProvider).phase, TurnPhase.positioning);

    // Resume and verify timer resumes cleanly.
    game.onAppLifecycleChanged(AppLifecycleState.resumed);
    expect(notifier.timer.isRunning.value, isTrue);

    // Start aiming again and expire the 30s turn timer mid-drag.
    game.onBoardDragStart(Vector2(1.5, GameConstants.baselineYOffsetWorld));
    game.onBoardDragUpdate(Vector2(1.5, GameConstants.baselineYOffsetWorld + 1.2));
    expect(container.read(turnManagerProvider).phase, TurnPhase.aiming);

    // Pump 30 seconds in 1-second frames to hit timeout inside game.update(dt).
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(seconds: 1));
    }

    final postTimeout = container.read(turnManagerProvider);
    expect(postTimeout.currentPlayer, PlayerId.player2);
    expect(postTimeout.phase, TurnPhase.positioning);
    expect(postTimeout.aimPower, 0.0);
    expect(postTimeout.primaryBanner?.message, "Time's up! Player 2's turn");
    expect(striker.body.position.x, closeTo(0.0, 0.01));
    expect(
      striker.body.position.y,
      closeTo(-GameConstants.baselineYOffsetWorld, 0.01),
    );
    expect(notifier.timer.timeLeft.value, 30);
    expect(notifier.timer.isRunning.value, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('vsComputer mode ignores human drags and automatically executes Computer turn', (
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
        child: const CarromApp(home: GameScreen()),
      ),
    );

    final game = tester
        .widget<GameWidget<CarromGame>>(find.byType(GameWidget<CarromGame>))
        .game!;
    await tester.runAsync(() => game.loaded);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // Switch to vsComputer mode where Computer (Player 2) breaks first.
    await tester.runAsync(
      () => game.resetMatch(
        swapColorsAndBreaker: true,
        gameMode: GameMode.vsComputer,
      ),
    );
    await tester.pump();

    expect(container.read(turnManagerProvider).isComputerTurn, isTrue);

    // Human tap on Computer's baseline must be ignored cleanly.
    final initialX = game.world.children.whereType<Striker>().single.body.position.x;
    game.onBoardTapUp(Vector2(1.9, -GameConstants.baselineYOffsetWorld));
    expect(
      game.world.children.whereType<Striker>().single.body.position.x,
      closeTo(initialX, 0.01),
    );

    // Pump ~1.3s in 16ms frames -> Computer slides, aims, and shoots.
    var sawAiming = false;
    var sawMoving = false;
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final phase = container.read(turnManagerProvider).phase;
      if (phase == TurnPhase.aiming) sawAiming = true;
      if (phase == TurnPhase.moving) {
        sawMoving = true;
        break;
      }
    }

    expect(sawAiming, isTrue);
    expect(sawMoving, isTrue);

    // Finish physics rest and verify no exceptions.
    for (var i = 0; i < 400; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (container.read(turnManagerProvider).phase == TurnPhase.positioning) {
        break;
      }
    }
    expect(container.read(turnManagerProvider).phase, TurnPhase.positioning);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Pocket drop animation, floating popup & mid-match Resume snapshot work cleanly', (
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
        child: const CarromApp(home: GameScreen()),
      ),
    );

    final game = tester
        .widget<GameWidget<CarromGame>>(find.byType(GameWidget<CarromGame>))
        .game!;
    await tester.runAsync(() => game.loaded);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    // Pocket a coin programmatically -> drop animation & floating score popup spawn cleanly.
    final whiteCoin =
        game.world.children.whereType<Coin>().firstWhere((c) => c.coinType == CoinType.white);
    game.onCoinEnteredPocket(
      whiteCoin,
      Vector2(-GameConstants.pocketCenterOffsetWorld, -GameConstants.pocketCenterOffsetWorld),
    );
    await tester.pump(const Duration(milliseconds: 30));

    expect(game.world.children.whereType<PocketDropEffectComponent>(), isNotEmpty);
    expect(game.world.children.whereType<FloatingScorePopup>(), isNotEmpty);

    // Let animations complete and shoot cleanly so a mid-match snapshot is persisted.
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    final striker = game.world.children.whereType<Striker>().single;
    final downPull = striker.body.position + Vector2(0.0, 1.3);
    game.onBoardDragStart(striker.body.position.clone());
    game.onBoardDragUpdate(downPull);
    game.onBoardDragEnd();
    for (var i = 0; i < 360; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (container.read(turnManagerProvider).turnNumber >= 2 &&
          container.read(turnManagerProvider).phase == TurnPhase.positioning) {
        break;
      }
    }

    final saved = container.read(settingsProvider).savedMatch;
    expect(saved, isNotNull);
    expect(saved!.coins.length, lessThan(19));

    // Pump fresh GameScreen from resumeSavedMatch and verify custom coin count restores!
    container.read(turnManagerProvider.notifier).resumeSavedMatch(saved);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const CarromApp(home: GameScreen()),
      ),
    );
    final resumedGame = tester
        .widget<GameWidget<CarromGame>>(find.byType(GameWidget<CarromGame>))
        .game!;
    await tester.runAsync(() => resumedGame.loaded);
    await tester.pump();
    expect(
      resumedGame.world.children.whereType<Coin>().length,
      saved.coins.length,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Practice Drill loads custom coin rack, keeps Player 1 active & disables turn countdown', (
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

    final drill = CarromChallenges.catalog.first;
    container.read(turnManagerProvider.notifier).startChallenge(drill);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const CarromApp(home: GameScreen()),
      ),
    );
    final game = tester
        .widget<GameWidget<CarromGame>>(find.byType(GameWidget<CarromGame>))
        .game!;
    await tester.runAsync(() => game.loaded);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(
      game.world.children.whereType<Coin>().length,
      drill.coins.length,
    );
    expect(container.read(turnManagerProvider).isPracticeDrill, isTrue);
    expect(container.read(turnManagerProvider.notifier).timer.isRunning.value, isFalse);

    // Shoot & miss: turn remains PlayerId.player1 and shots counter increments!
    final striker = game.world.children.whereType<Striker>().single;
    game.onBoardDragStart(striker.body.position.clone());
    game.onBoardDragUpdate(striker.body.position + Vector2(0.0, 0.8));
    game.onBoardDragEnd();
    for (var i = 0; i < 360; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      if (container.read(turnManagerProvider).gameState.player1Shots >= 1 &&
          container.read(turnManagerProvider).phase == TurnPhase.positioning) {
        break;
      }
    }

    final postState = container.read(turnManagerProvider);
    expect(postState.gameState.player1Shots, 1);
    expect(postState.currentPlayer, PlayerId.player1);
    expect(tester.takeException(), isNull);

    // Toggle Practice Drill Hint on -> notifier tracks active hint; firing shot clears it cleanly.
    game.toggleDrillHint();
    expect(container.read(turnManagerProvider.notifier).drillHintVisibleNotifier.value, isTrue);

    // Striker Rail sync: setStrikerNormalizedX moves physical striker and updates notifier.
    game.setStrikerNormalizedX(0.6);
    final movedStriker = game.world.children.whereType<Striker>().single;
    expect(
      movedStriker.body.position.x,
      closeTo(0.6 * GameConstants.baselineHalfLengthWorld, 0.02),
    );
    expect(
      container.read(turnManagerProvider.notifier).strikerNormalizedXNotifier.value,
      closeTo(0.6, 0.01),
    );

    // Shoot again -> clears hint visibility automatically on shot launch.
    game.onBoardDragStart(movedStriker.body.position.clone());
    game.onBoardDragUpdate(movedStriker.body.position + Vector2(0.0, 0.9));
    game.onBoardDragEnd();
    expect(container.read(turnManagerProvider.notifier).drillHintVisibleNotifier.value, isFalse);
    expect(tester.takeException(), isNull);
  });
}
