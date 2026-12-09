import 'package:flame/game.dart';
import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:carrom_game/app.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/game/carrom_game.dart';
import 'package:carrom_game/game/components/coin.dart';
import 'package:carrom_game/game/components/striker.dart';
import 'package:carrom_game/game/logic/pocket_physics.dart';
import 'package:carrom_game/ui/game_screen.dart';

void main() {
  group('Carrom Forge2D Physics', () {
    setUpAll(() async {
      await initializeForge2D();
    });

    test('linear damping decelerates striker to rest without tunneling', () {
      final world = CarromWorld();
      final wallBody = world.createBody(BodyDef(type: BodyType.static));
      wallBody.createShape(
        Polygon.offsetBox(
          5.0,
          0.34,
          center: Vector2(0, -GameConstants.playableHalfWorld - 0.34),
        ),
        ShapeDef(
          material: SurfaceMaterial(
            restitution: GameConstants.wallRestitution,
            friction: GameConstants.wallFriction,
          ),
        ),
      );

      final strikerBody = world.createBody(
        BodyDef(
          type: BodyType.dynamic,
          position: Vector2(0, 0),
          linearDamping: GameConstants.boardLinearDamping,
          angularDamping: GameConstants.pieceAngularDamping,
          isBullet: true,
        ),
      );
      strikerBody.createShape(
        Circle(radius: GameConstants.strikerRadiusWorld),
        ShapeDef(
          density: GameConstants.strikerDensity,
          material: SurfaceMaterial(
            restitution: GameConstants.strikerRestitution,
            friction: GameConstants.pieceFriction,
          ),
        ),
      );

      // Fire straight up at maximum speed toward the top cushion wall.
      strikerBody.linearVelocity = Vector2(0, -GameConstants.maxShotSpeed);

      var bouncedDown = false;
      for (var i = 0; i < 60 * 6; i++) {
        world.update(GameConstants.fixedTimeStep);
        // Must never tunnel past the top cushion wall.
        expect(
          strikerBody.position.y,
          greaterThanOrEqualTo(-GameConstants.playableHalfWorld),
        );
        if (strikerBody.linearVelocity.y > 0) {
          bouncedDown = true;
        }
      }

      expect(bouncedDown, isTrue);
      expect(
        strikerBody.linearVelocity.length,
        lessThan(GameConstants.restLinearSpeedThreshold),
      );

      world.physicsWorld.destroy();
    });

    test('pocket sensor detects coin entering corner pocket', () {
      final world = CarromWorld();
      var sensorEntered = false;

      const pocketPos = GameConstants.pocketCenterOffsetWorld;
      final pocketBody = world.createBody(
        BodyDef(
          type: BodyType.static,
          position: Vector2(pocketPos, pocketPos),
        ),
      );
      pocketBody.createShape(
        Circle(radius: GameConstants.pocketRadiusWorld),
        ShapeDef(isSensor: true, enableSensorEvents: true),
      );

      final coinBody = world.createBody(
        BodyDef(
          type: BodyType.dynamic,
          position: Vector2(pocketPos - 1.2, pocketPos - 1.2),
          linearDamping: GameConstants.boardLinearDamping,
        ),
      );
      coinBody.createShape(
        Circle(radius: GameConstants.coinRadiusWorld),
        ShapeDef(enableSensorEvents: true),
      );
      coinBody.linearVelocity = Vector2(6.0, 6.0);

      for (var i = 0; i < 60; i++) {
        world.physicsWorld.step(GameConstants.fixedTimeStep, subStepCount: 4);
        if (world.physicsWorld.sensorEvents.begin.isNotEmpty) {
          sensorEntered = true;
          break;
        }
      }

      expect(sensorEntered, isTrue);
      world.physicsWorld.destroy();
    });

    test('PocketPhysics rejects rim touch (< 60%) and captures at >= 60% area inside hole', () {
      const rp = GameConstants.pocketRadiusWorld;
      const rc = GameConstants.coinRadiusWorld;
      const rs = GameConstants.strikerRadiusWorld;

      // Touching the black hole rim (center on rim => ~43% coin / ~40.5% striker).
      expect(
        PocketPhysics.overlapAreaFraction(
          pieceRadius: rc,
          pocketRadius: rp,
          distance: rp,
        ),
        lessThan(0.60),
      );
      expect(
        PocketPhysics.shouldCapturePiece(
          pieceRadius: rc,
          distance: rp,
          velocityX: 1.0,
          velocityY: 1.0,
          toPocketX: 1.0,
          toPocketY: 1.0,
        ),
        isFalse,
      );
      expect(
        PocketPhysics.shouldCapturePiece(
          pieceRadius: rs,
          distance: rp,
          velocityX: 1.0,
          velocityY: 1.0,
          toPocketX: 1.0,
          toPocketY: 1.0,
        ),
        isFalse,
      );

      // Barely under 60% (coin at 0.42m, striker at 0.37m) -> must NOT capture.
      expect(
        PocketPhysics.shouldCapturePiece(
          pieceRadius: rc,
          distance: 0.42,
          velocityX: 0.5,
          velocityY: 0.5,
          toPocketX: 1.0,
          toPocketY: 1.0,
        ),
        isFalse,
      );
      expect(
        PocketPhysics.shouldCapturePiece(
          pieceRadius: rs,
          distance: 0.37,
          velocityX: 0.5,
          velocityY: 0.5,
          toPocketX: 1.0,
          toPocketY: 1.0,
        ),
        isFalse,
      );

      // >= 60% area inside black pit (coin d=0.39m, striker d=0.34m) -> MUST capture.
      expect(
        PocketPhysics.shouldCapturePiece(
          pieceRadius: rc,
          distance: 0.39,
          velocityX: 1.0,
          velocityY: 1.0,
          toPocketX: 1.0,
          toPocketY: 1.0,
        ),
        isTrue,
      );
      expect(
        PocketPhysics.shouldCapturePiece(
          pieceRadius: rs,
          distance: 0.34,
          velocityX: 1.0,
          velocityY: 1.0,
          toPocketX: 1.0,
          toPocketY: 1.0,
        ),
        isTrue,
      );

      // Fast outward rim skim (~62% moving away at >8.5 m/s) stays out,
      // while deeply centered >= 78% always drops.
      expect(
        PocketPhysics.shouldCapturePiece(
          pieceRadius: rc,
          distance: 0.39,
          velocityX: -10.0,
          velocityY: -10.0,
          toPocketX: 1.0,
          toPocketY: 1.0,
        ),
        isFalse,
      );
      expect(
        PocketPhysics.shouldCapturePiece(
          pieceRadius: rc,
          distance: 0.20,
          velocityX: -10.0,
          velocityY: -10.0,
          toPocketX: 1.0,
          toPocketY: 1.0,
        ),
        isTrue,
      );
    });

    testWidgets('live CarromGame pocket keeps rim-touching coin unpocketed and captures once >= 60% enters', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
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

      const p = GameConstants.pocketCenterOffsetWorld;
      final testCoin = game.world.children.whereType<Coin>().first;

      // Place coin touching the top-right pocket rim (~43% overlap < 60%).
      const rimDistance = GameConstants.pocketRadiusWorld;
      testCoin.body.setTransform(
        Vector2(p - rimDistance * 0.7071, -(p - rimDistance * 0.7071)),
        const Rot.identity(),
      );
      testCoin.body.linearVelocity = Vector2.zero();

      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(testCoin.isPocketed, isFalse);

      // Move coin deeper into the pit (d ≈ 0.34m -> ~71% >= 60%) -> captures!
      const deepDistance = 0.34;
      testCoin.body.setTransform(
        Vector2(p - deepDistance * 0.7071, -(p - deepDistance * 0.7071)),
        const Rot.identity(),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(testCoin.isPocketed, isTrue);

      // Also verify Striker touching rim (~40.5% < 60%) does NOT foul,
      // and captures once >= 60% inside pit (d ≈ 0.30m -> ~69%).
      final striker = game.world.children.whereType<Striker>().single;
      striker.shoot(Vector2.zero());
      striker.body.setTransform(
        Vector2(-(p - rimDistance * 0.7071), -(p - rimDistance * 0.7071)),
        const Rot.identity(),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(striker.isPocketed, isFalse);

      const strikerDeepDistance = 0.30;
      striker.body.setTransform(
        Vector2(
          -(p - strikerDeepDistance * 0.7071),
          -(p - strikerDeepDistance * 0.7071),
        ),
        const Rot.identity(),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(striker.isPocketed, isTrue);
    });
  });
}

