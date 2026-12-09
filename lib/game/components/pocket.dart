import 'dart:ui' as ui;

import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/painting.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/game/carrom_game.dart';
import 'package:carrom_game/game/components/coin.dart';
import 'package:carrom_game/game/components/striker.dart';
import 'package:carrom_game/game/logic/pocket_physics.dart';

/// Corner pocket rendered with recessed depth and backed by a Forge2D sensor
/// that captures coins and the striker once >= 60% of the piece enters the hole.
class Pocket extends BodyComponent<CarromGame> with ContactCallbacks {
  Pocket({required Vector2 position})
      : _initialPosition = position,
        super(priority: 1, renderBody: false);

  final Vector2 _initialPosition;
  final Set<BodyComponent<CarromGame>> _overlappingPieces = {};

  static const double _radius = GameConstants.pocketRadiusWorld;

  late final Paint _outerBevelPaint;
  late final Paint _holePaint;
  late final Paint _innerRimShadowPaint;
  late final Paint _innerHighlightPaint;

  Vector2 get pocketPosition => _initialPosition;

  @override
  Future<void> onLoad() async {
    _outerBevelPaint = Paint()
      ..color = const Color(0xFF3E2212);

    _holePaint = Paint()
      ..shader = ui.Gradient.radial(
        const Offset(_radius * 0.14, _radius * 0.14),
        _radius * 1.15,
        const [
          Color(0xFF040507),
          Color(0xFF0D1016),
          Color(0xFF1D222D),
        ],
        const [0.0, 0.72, 1.0],
      );

    _innerRimShadowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.055
      ..color = const Color(0xAA000000);

    _innerHighlightPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.025
      ..color = const Color(0x33F3D29D);

    await super.onLoad();
  }

  @override
  Body createBody() {
    final bodyDef = BodyDef(
      type: BodyType.static,
      position: _initialPosition,
      userData: this,
    );
    final staticBody = world.createBody(bodyDef);

    final sensorDef = ShapeDef(
      isSensor: true,
      enableSensorEvents: true,
      userData: this,
    );
    staticBody.createShape(Circle(radius: _radius), sensorDef);
    return staticBody;
  }

  @override
  void beginContact(Object other, Contact contact) {
    if (other is Coin && !other.isPocketed) {
      _overlappingPieces.add(other);
      _tryCapture(other);
    } else if (other is Striker && !other.isPocketed) {
      _overlappingPieces.add(other);
      _tryCapture(other);
    }
  }

  @override
  void endContact(Object other, Contact contact) {
    if (other is BodyComponent<CarromGame>) {
      _overlappingPieces.remove(other);
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_overlappingPieces.isEmpty) return;

    // Copy to avoid concurrent modification when a captured coin is removed.
    final candidates = _overlappingPieces.toList(growable: false);
    for (final piece in candidates) {
      _tryCapture(piece);
    }
  }

  void _tryCapture(BodyComponent<CarromGame> piece) {
    if (!piece.isMounted || !piece.body.isValid) {
      _overlappingPieces.remove(piece);
      return;
    }

    final toPocket = _initialPosition - piece.body.position;
    final distance = toPocket.length;
    final vel = piece.body.linearVelocity;
    final double pieceRadius;
    if (piece is Coin) {
      pieceRadius = GameConstants.coinRadiusWorld;
    } else if (piece is Striker) {
      pieceRadius = GameConstants.strikerRadiusWorld;
    } else {
      return;
    }

    if (!PocketPhysics.shouldCapturePiece(
      pieceRadius: pieceRadius,
      distance: distance,
      velocityX: vel.x,
      velocityY: vel.y,
      toPocketX: toPocket.x,
      toPocketY: toPocket.y,
    )) {
      return;
    }

    _overlappingPieces.remove(piece);
    if (piece is Coin && !piece.isPocketed) {
      game.onCoinEnteredPocket(piece, _initialPosition);
    } else if (piece is Striker && !piece.isPocketed) {
      game.onStrikerEnteredPocket(piece, _initialPosition);
    }
  }

  @override
  void render(Canvas canvas) {
    // Wood lip bevel.
    canvas.drawCircle(Offset.zero, _radius + 0.035, _outerBevelPaint);
    // Deep recessed pocket pit.
    canvas.drawCircle(Offset.zero, _radius, _holePaint);
    // Inner lip shadow & subtle bottom-right rim highlight.
    canvas.drawCircle(Offset.zero, _radius - 0.02, _innerRimShadowPaint);
    canvas.drawArc(
      const Rect.fromLTRB(-_radius, -_radius, _radius, _radius),
      0.2,
      2.4,
      false,
      _innerHighlightPaint,
    );
  }
}

