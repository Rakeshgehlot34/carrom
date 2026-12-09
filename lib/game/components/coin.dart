import 'dart:ui' as ui;

import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/painting.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/game/carrom_game.dart';
import 'package:carrom_game/game/logic/rules.dart';

/// Carrom disc (White, Black, or Red Queen) with Forge2D circular body,
/// 3D radial shading, carved concentric rings, specular glint, and drop shadow.
class Coin extends BodyComponent<CarromGame> with ContactCallbacks {
  Coin({
    required this.coinType,
    required this.initialPosition,
  }) : super(priority: 2, renderBody: false);

  final CoinType coinType;
  final Vector2 initialPosition;

  bool isPocketed = false;

  static const double _radius = GameConstants.coinRadiusWorld;
  static const Offset _shadowOffset = Offset(0.032, 0.046);

  late final Paint _shadowPaint;
  late final Paint _discPaint;
  late final Paint _rimPaint;
  late final Paint _groovePaint;
  late final Paint _innerRingPaint;
  late final Paint _specularPaint;
  late final Rect _specularRect;

  @override
  Future<void> onLoad() async {
    _initPaints();
    await super.onLoad();
  }

  @override
  Body createBody() {
    final bodyDef = BodyDef(
      type: BodyType.dynamic,
      position: initialPosition,
      linearDamping: GameConstants.boardLinearDamping,
      angularDamping: GameConstants.pieceAngularDamping,
      sleepThreshold: GameConstants.restLinearSpeedThreshold * 0.5,
      userData: this,
    );
    final dynamicBody = world.createBody(bodyDef);

    final shapeDef = ShapeDef(
      density: GameConstants.coinDensity,
      material: SurfaceMaterial(
        restitution: GameConstants.coinRestitution,
        friction: GameConstants.pieceFriction,
      ),
      enableContactEvents: true,
      enableSensorEvents: true,
      enableHitEvents: true,
      userData: this,
    );

    dynamicBody.createShape(Circle(radius: _radius), shapeDef);
    return dynamicBody;
  }

  void _initPaints() {
    // Soft radial drop shadow (avoids slow per-frame MaskFilter.blur passes).
    _shadowPaint = Paint()
      ..shader = ui.Gradient.radial(
        _shadowOffset,
        _radius * 1.18,
        const [
          Color(0x66000000),
          Color(0x36000000),
          Color(0x00000000),
        ],
        const [0.0, 0.65, 1.0],
      );

    final List<Color> gradientColors;
    final Color rimColor;
    final Color grooveColor;
    final Color innerColor;

    switch (coinType) {
      case CoinType.white:
        gradientColors = const [
          Color(0xFFFFFDF8),
          Color(0xFFF3E2BF),
          Color(0xFFCCA974),
        ];
        rimColor = const Color(0xFF8C6B3F);
        grooveColor = const Color(0x669C7744);
        innerColor = const Color(0x44856233);
      case CoinType.black:
        gradientColors = const [
          Color(0xFF475161),
          Color(0xFF202630),
          Color(0xFF0A0D12),
        ];
        rimColor = const Color(0xFF050608);
        grooveColor = const Color(0x777E8CA0);
        innerColor = const Color(0x555F6B7E);
      case CoinType.queen:
        gradientColors = const [
          Color(0xFFFF6678),
          AppTheme.queenRed,
          AppTheme.queenRedDark,
        ];
        rimColor = AppTheme.queenGold;
        grooveColor = const Color(0xCCFFE082);
        innerColor = AppTheme.queenGold;
    }

    _discPaint = Paint()
      ..shader = ui.Gradient.radial(
        const Offset(-_radius * 0.28, -_radius * 0.28),
        _radius * 1.25,
        gradientColors,
        const [0.0, 0.62, 1.0],
      );

    _rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = coinType == CoinType.queen ? 0.028 : 0.022
      ..color = rimColor;

    _groovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.018
      ..color = grooveColor;

    _innerRingPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.016
      ..color = innerColor;

    _specularPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.022
      ..strokeCap = StrokeCap.round
      ..color = coinType == CoinType.black
          ? const Color(0x44FFFFFF)
          : const Color(0x77FFFFFF);

    _specularRect = Rect.fromCircle(
      center: Offset.zero,
      radius: _radius * 0.80,
    );
  }

  /// Moves this coin safely back onto the board (e.g. foul/uncovered Queen).
  void respawnAt(Vector2 position) {
    isPocketed = false;
    if (body.isValid) {
      body.setTransform(position, const Rot.identity());
      body.linearVelocity = Vector2.zero();
      body.angularVelocity = 0.0;
      body.isEnabled = true;
      body.isAwake = true;
    }
  }

  /// Returns the burst particle color for this coin type.
  Color get burstColor {
    switch (coinType) {
      case CoinType.white:
        return AppTheme.player1Accent;
      case CoinType.black:
        return const Color(0xFF94A3B8);
      case CoinType.queen:
        return AppTheme.queenGold;
    }
  }

  @override
  void render(Canvas canvas) {
    if (isPocketed) return;

    // 1. Soft drop shadow beneath disc.
    canvas.drawCircle(_shadowOffset, _radius * 1.18, _shadowPaint);

    // 2. 3D shaded radial body.
    canvas.drawCircle(Offset.zero, _radius, _discPaint);

    // 3. Carved decorative concentric Carrom grooves.
    canvas.drawCircle(Offset.zero, _radius * 0.68, _groovePaint);
    canvas.drawCircle(Offset.zero, _radius * 0.36, _innerRingPaint);

    // 4. Outer rim & top-left specular highlight arc.
    canvas.drawCircle(Offset.zero, _radius, _rimPaint);
    canvas.drawArc(_specularRect, 3.4, 1.35, false, _specularPaint);
  }
}
