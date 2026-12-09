import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/painting.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/game/carrom_game.dart';

/// The player-controlled Carrom striker.
///
/// Uses continuous collision detection (`isBullet = true`) to prevent tunneling
/// on high-power break shots, and disables physics interaction while sliding
/// along the baseline so resting coins are never accidentally nudged.
class Striker extends BodyComponent<CarromGame> with ContactCallbacks {
  Striker({
    required this.initialPosition,
    StrikerSkinStyle? initialSkin,
  })  : _skin = initialSkin ?? StrikerSkins.defaultSkin,
        super(priority: 3, renderBody: false);

  final Vector2 initialPosition;
  StrikerSkinStyle _skin;

  bool isPocketed = false;
  bool isPlacementValid = true;
  bool isInteractive = true;

  static const double _radius = GameConstants.strikerRadiusWorld;
  static const Offset _shadowOffset = Offset(0.036, 0.052);

  late final Paint _shadowPaint;
  late final Paint _bodyPaint;
  late final Paint _innerEmblemPaint;
  late final Paint _validRimPaint;
  late final Paint _invalidRimPaint;
  late final Paint _invalidFillPaint;
  late final Paint _activeHaloPaint;
  late final Paint _specularPaint;
  late final Rect _specularRect;
  late final Path _starPath;

  @override
  Future<void> onLoad() async {
    _initPaints();
    await super.onLoad();
    // Start in positioning state: physics disabled until shot release.
    setPositioningMode(true);
  }

  @override
  Body createBody() {
    final bodyDef = BodyDef(
      type: BodyType.dynamic,
      position: initialPosition,
      linearDamping: GameConstants.boardLinearDamping,
      angularDamping: GameConstants.pieceAngularDamping,
      sleepThreshold: GameConstants.restLinearSpeedThreshold * 0.5,
      isBullet: true,
      userData: this,
    );
    final dynamicBody = world.createBody(bodyDef);

    final shapeDef = ShapeDef(
      density: GameConstants.strikerDensity,
      material: SurfaceMaterial(
        restitution: GameConstants.strikerRestitution,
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

  /// Updates the striker's visual skin without resetting physics state.
  void applySkin(StrikerSkinStyle skin) {
    if (_skin.id == skin.id) return;
    _skin = skin;
    if (isLoaded) {
      _applySkinPaints(skin);
    }
  }

  void _initPaints() {
    // Soft radial drop shadow (avoids slow per-frame MaskFilter.blur passes).
    _shadowPaint = Paint()
      ..shader = ui.Gradient.radial(
        _shadowOffset,
        _radius * 1.20,
        const [
          Color(0x6E000000),
          Color(0x3A000000),
          Color(0x00000000),
        ],
        const [0.0, 0.65, 1.0],
      );

    _bodyPaint = Paint();

    _innerEmblemPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.022;

    _validRimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.030;

    _invalidRimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.042
      ..color = AppTheme.foulRed;

    _invalidFillPaint = Paint()
      ..color = AppTheme.foulRed.withValues(alpha: 0.28);

    _activeHaloPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.036;

    _applySkinPaints(_skin);

    _specularPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.024
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xBBFFFFFF);

    _specularRect = Rect.fromCircle(
      center: Offset.zero,
      radius: _radius * 0.80,
    );

    _starPath = Path();
    const outerR = _radius * 0.52;
    const innerR = _radius * 0.22;
    for (var i = 0; i < 8; i++) {
      final angle = i * (math.pi / 4);
      final r = i.isEven ? outerR : innerR;
      final px = r * math.cos(angle);
      final py = r * math.sin(angle);
      if (i == 0) {
        _starPath.moveTo(px, py);
      } else {
        _starPath.lineTo(px, py);
      }
    }
    _starPath.close();
  }

  void _applySkinPaints(StrikerSkinStyle skin) {
    _bodyPaint.shader = ui.Gradient.radial(
      const Offset(-_radius * 0.25, -_radius * 0.25),
      _radius * 1.25,
      skin.gradientColors,
      const [0.0, 0.35, 0.78, 1.0],
    );
    _innerEmblemPaint.color = skin.emblemColor;
    _validRimPaint.color = skin.rimColor;
    _activeHaloPaint.color = skin.haloColor.withValues(alpha: 0.55);
  }

  /// Toggles positioning mode (`isEnabled = false` while sliding along baseline
  /// so resting coins are undisturbed; `isEnabled = true` when shot fires).
  void setPositioningMode(bool positioning) {
    isInteractive = positioning;
    if (!body.isValid) return;
    if (positioning) {
      body.linearVelocity = Vector2.zero();
      body.angularVelocity = 0.0;
      body.isEnabled = false;
    } else {
      body.isEnabled = true;
      body.isAwake = true;
    }
  }

  /// Places the striker at [worldPos] on the active player's baseline.
  void placeAt(Vector2 worldPos, {required bool valid}) {
    isPocketed = false;
    isPlacementValid = valid;
    setPositioningMode(true);
    if (body.isValid) {
      body.setTransform(worldPos, const Rot.identity());
    }
  }

  /// Fires the striker at [velocity] in Forge2D world units (m/s).
  void shoot(Vector2 velocity) {
    isPocketed = false;
    isPlacementValid = true;
    setPositioningMode(false);
    if (body.isValid) {
      body.linearVelocity = velocity;
      body.angularVelocity = 0.0;
    }
  }

  /// Temporarily hides the striker after a pocket foul until the turn concludes.
  void hideInPocket() {
    isPocketed = true;
    isInteractive = false;
    if (body.isValid) {
      body.linearVelocity = Vector2.zero();
      body.angularVelocity = 0.0;
      body.isEnabled = false;
    }
  }

  @override
  void render(Canvas canvas) {
    if (isPocketed) return;

    // 1. Soft shadow beneath striker.
    canvas.drawCircle(_shadowOffset, _radius * 1.20, _shadowPaint);

    // 2. Subtle outer ready halo while awaiting player shot.
    if (isInteractive) {
      canvas.drawCircle(
        Offset.zero,
        _radius + 0.065,
        isPlacementValid ? _activeHaloPaint : _invalidRimPaint,
      );
    }

    // 3. Glossy acrylic body & geometric emblem.
    canvas.drawCircle(Offset.zero, _radius, _bodyPaint);
    canvas.drawPath(_starPath, _innerEmblemPaint);
    canvas.drawCircle(Offset.zero, _radius * 0.64, _innerEmblemPaint);

    // 4. Invalid baseline overlap tint.
    if (isInteractive && !isPlacementValid) {
      canvas.drawCircle(Offset.zero, _radius, _invalidFillPaint);
    }

    // 5. Crisp outer rim and specular highlight.
    canvas.drawCircle(
      Offset.zero,
      _radius,
      isPlacementValid ? _validRimPaint : _invalidRimPaint,
    );
    canvas.drawArc(_specularRect, 3.35, 1.4, false, _specularPaint);
  }
}
