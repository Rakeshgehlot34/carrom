import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carrom_game/app.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/game/carrom_game.dart';
import 'package:carrom_game/game/components/coin.dart';
import 'package:carrom_game/game/components/pocket.dart';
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
}
