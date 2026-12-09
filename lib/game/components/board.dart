import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame_forge2d/flame_forge2d.dart';
import 'package:flutter/painting.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/game/carrom_game.dart';
import 'package:carrom_game/game/logic/rules.dart';

/// Renders the wooden Carrom board, outer bevelled frame, wood grain,
/// championship markings (center circles, baselines, end circles, corner
/// arrows), subtle active-player glow, and creates the 4 static cushion walls.
class Board extends BodyComponent<CarromGame> {
  Board({BoardThemeStyle? initialTheme})
      : _theme = initialTheme ?? BoardThemes.defaultTheme,
        super(priority: 0, renderBody: false);

  PlayerId _activePlayer = PlayerId.player1;
  BoardThemeStyle _theme;
  Color _player2AccentColor = AppTheme.player2Accent;
  bool _showBaselineHint = false;
  double _hintElapsed = 0.0;

  // Cached geometry & Paint objects for zero per-frame allocations.
  static const double _halfBoard = GameConstants.worldHalfBoard;
  static const double _playableHalf = GameConstants.playableHalfWorld;
  static const double _frameWidth =
      GameConstants.frameWidthRatio * GameConstants.worldBoardSize;

  late final RRect _outerFrameRRect;
  late final RRect _innerBevelRRect;
  late final RRect _surfaceRRect;
  late final RRect _surfaceShadowClipRRect;

  late final Paint _outerShadowPaint;
  late final Paint _framePaint;
  late final Paint _frameBevelPaint;
  late final Paint _surfacePaint;
  late final Paint _innerShadowPaint;
  late final Paint _grainPaint;
  late final Paint _linePaint;
  late final Paint _thinLinePaint;
  late final Paint _crimsonFillPaint;
  late final Paint _crimsonStrokePaint;
  late final Paint _goldStrokePaint;
  late final Paint _goldFillPaint;

  late final Paint _p1GlowPaint;
  late Paint _p2GlowPaint;
  late final Paint _p1BaselineTintPaint;
  late Paint _p2BaselineTintPaint;
  late final Paint _hintChevronPaint;
  late final Rect _p1GlowRect;
  late final Rect _p2GlowRect;
  late final RRect _p1BaselineRRect;
  late final RRect _p2BaselineRRect;

  late final List<Path> _grainPaths;
  late final Path _centerStarPath;
  late final List<Path> _cornerArrowPaths;
  late final List<Path> _cornerArcPaths;
  ui.Picture? _staticBoardPicture;

  void setActivePlayer(PlayerId player) {
    _activePlayer = player;
  }

  /// Toggles the first-time animated `< Slide >` onboarding chevrons.
  void setShowBaselineHint(bool show) {
    _showBaselineHint = show;
  }

  /// Updates the top baseline subtle glow color to match Player 2's chosen swatch.
  void setPlayer2AccentColor(Color color) {
    if (_player2AccentColor == color) return;
    _player2AccentColor = color;
    if (isLoaded) {
      _rebuildPlayer2GlowPaints();
    }
  }

  void _rebuildPlayer2GlowPaints() {
    _p2GlowPaint = Paint()
      ..shader = ui.Gradient.radial(
        const Offset(0, -GameConstants.baselineYOffsetWorld),
        _playableHalf * 0.90,
        [
          _player2AccentColor.withValues(alpha: 0.30),
          _player2AccentColor.withValues(alpha: 0.0),
        ],
      );
    _p2BaselineTintPaint = Paint()
      ..color = _player2AccentColor.withValues(alpha: 0.22);
  }

  /// Updates visual wood, frame, and marking paints without rebuilding physics walls.
  void applyTheme(BoardThemeStyle theme) {
    if (_theme.id == theme.id) return;
    _theme = theme;
    if (isLoaded) {
      _applyThemePaints(theme);
      _rebuildStaticPicture();
    }
  }

  void _applyThemePaints(BoardThemeStyle theme) {
    _framePaint.shader = ui.Gradient.linear(
      const Offset(-_halfBoard, -_halfBoard),
      const Offset(_halfBoard, _halfBoard),
      [
        theme.frameMid,
        theme.frameOuter,
        theme.frameSecondaryDark,
        theme.frameOuter,
      ],
      const [0.0, 0.35, 0.72, 1.0],
    );
    _frameBevelPaint.color = theme.frameInnerHighlight.withValues(alpha: 0.75);
    _surfacePaint.shader = ui.Gradient.radial(
      Offset.zero,
      _playableHalf * 1.35,
      [
        theme.boardCenterWood,
        theme.boardMidWood,
        theme.boardEdgeWood,
      ],
      const [0.0, 0.65, 1.0],
    );
    _grainPaint.color = theme.boardGrain;
    _linePaint.color = theme.markingPrimary;
    _thinLinePaint.color = theme.markingPrimary.withValues(alpha: 0.75);
    _crimsonFillPaint.color = theme.markingAccent;
    _crimsonStrokePaint.color = theme.markingAccent;
    _goldStrokePaint.color = theme.goldStroke;
    _goldFillPaint.color = theme.goldFill;
  }

  @override
  Future<void> onLoad() async {
    _initCachedRendering();
    await super.onLoad();
  }

  @override
  void onRemove() {
    _staticBoardPicture?.dispose();
    _staticBoardPicture = null;
    super.onRemove();
  }

  @override
  Body createBody() {
    final bodyDef = BodyDef(
      type: BodyType.static,
      position: Vector2.zero(),
      userData: this,
    );
    final staticBody = world.createBody(bodyDef);

    final wallMaterial = SurfaceMaterial(
      restitution: GameConstants.wallRestitution,
      friction: GameConstants.wallFriction,
    );

    final halfWall = _frameWidth / 2.0;
    final wallOffset = _playableHalf + halfWall;

    // Top, Bottom, Left, Right cushion walls spanning full frame length.
    final specs = [
      (
        halfW: _halfBoard,
        halfH: halfWall,
        center: Vector2(0, -wallOffset),
      ),
      (
        halfW: _halfBoard,
        halfH: halfWall,
        center: Vector2(0, wallOffset),
      ),
      (
        halfW: halfWall,
        halfH: _halfBoard,
        center: Vector2(-wallOffset, 0),
      ),
      (
        halfW: halfWall,
        halfH: _halfBoard,
        center: Vector2(wallOffset, 0),
      ),
    ];

    for (final spec in specs) {
      final shapeDef = ShapeDef(
        material: wallMaterial,
        enableContactEvents: true,
        enableHitEvents: true,
        userData: WallTag.instance,
      );
      staticBody.createShape(
        Polygon.offsetBox(
          spec.halfW,
          spec.halfH,
          center: spec.center,
        ),
        shapeDef,
      );
    }

    return staticBody;
  }

  void _initCachedRendering() {
    const outerRadius =
        GameConstants.frameCornerRadiusRatio * GameConstants.worldBoardSize;
    const innerRadius =
        GameConstants.innerCornerRadiusRatio * GameConstants.worldBoardSize;

    final outerRect = Rect.fromLTRB(
      -_halfBoard,
      -_halfBoard,
      _halfBoard,
      _halfBoard,
    );
    final bevelRect = Rect.fromLTRB(
      -_playableHalf - 0.10,
      -_playableHalf - 0.10,
      _playableHalf + 0.10,
      _playableHalf + 0.10,
    );
    final surfaceRect = Rect.fromLTRB(
      -_playableHalf,
      -_playableHalf,
      _playableHalf,
      _playableHalf,
    );

    _outerFrameRRect = RRect.fromRectAndRadius(
      outerRect,
      const Radius.circular(outerRadius),
    );
    _innerBevelRRect = RRect.fromRectAndRadius(
      bevelRect,
      const Radius.circular(innerRadius + 0.08),
    );
    _surfaceRRect = RRect.fromRectAndRadius(
      surfaceRect,
      const Radius.circular(innerRadius),
    );
    _surfaceShadowClipRRect = _surfaceRRect;

    _outerShadowPaint = Paint()..color = const Color(0x48000000);

    _framePaint = Paint();

    _frameBevelPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.06;

    _surfacePaint = Paint();

    _innerShadowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.14
      ..color = const Color(0x30200E05);

    _grainPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.025;

    _linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.036
      ..strokeCap = StrokeCap.round;

    _thinLinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.022
      ..strokeCap = StrokeCap.round;

    _crimsonFillPaint = Paint();

    _crimsonStrokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.026;

    _goldStrokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.024;

    _goldFillPaint = Paint();

    _applyThemePaints(_theme);

    // Active-player subtle side glow along their baseline.
    const glowHeight = 1.05;
    _p1GlowRect = Rect.fromLTWH(
      -_playableHalf * 0.84,
      GameConstants.baselineYOffsetWorld - glowHeight * 0.5,
      _playableHalf * 1.68,
      glowHeight,
    );
    _p2GlowRect = Rect.fromLTWH(
      -_playableHalf * 0.84,
      -GameConstants.baselineYOffsetWorld - glowHeight * 0.5,
      _playableHalf * 1.68,
      glowHeight,
    );

    const bandHalf =
        GameConstants.baselineBandHalfRatio * GameConstants.worldBoardSize;
    const halfLen = GameConstants.baselineHalfLengthWorld;
    _p1BaselineRRect = RRect.fromRectAndRadius(
      const Rect.fromLTRB(
        -halfLen,
        GameConstants.baselineYOffsetWorld - bandHalf,
        halfLen,
        GameConstants.baselineYOffsetWorld + bandHalf,
      ),
      const Radius.circular(bandHalf),
    );
    _p2BaselineRRect = RRect.fromRectAndRadius(
      const Rect.fromLTRB(
        -halfLen,
        -GameConstants.baselineYOffsetWorld - bandHalf,
        halfLen,
        -GameConstants.baselineYOffsetWorld + bandHalf,
      ),
      const Radius.circular(bandHalf),
    );

    _p1GlowPaint = Paint()
      ..shader = ui.Gradient.radial(
        const Offset(0, GameConstants.baselineYOffsetWorld),
        _playableHalf * 0.90,
        [
          AppTheme.strikerRim.withValues(alpha: 0.30),
          AppTheme.strikerRim.withValues(alpha: 0.0),
        ],
      );

    _p2GlowPaint = Paint()
      ..shader = ui.Gradient.radial(
        const Offset(0, -GameConstants.baselineYOffsetWorld),
        _playableHalf * 0.90,
        [
          _player2AccentColor.withValues(alpha: 0.30),
          _player2AccentColor.withValues(alpha: 0.0),
        ],
      );

    _p1BaselineTintPaint = Paint()
      ..color = AppTheme.strikerRim.withValues(alpha: 0.22);
    _rebuildPlayer2GlowPaints();

    _hintChevronPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.055
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Subtle organic wood grain lines cached once.
    _grainPaths = <Path>[];
    for (var i = -10; i <= 10; i++) {
      final y = i * 0.39;
      final wave = (i.isEven ? 0.08 : -0.07);
      final path = Path()
        ..moveTo(-_playableHalf, y)
        ..cubicTo(
          -_playableHalf * 0.35,
          y + wave,
          _playableHalf * 0.35,
          y - wave,
          _playableHalf,
          y + (wave * 0.4),
        );
      _grainPaths.add(path);
    }

    // Center 8-point rosette star inside the outer center circle.
    _centerStarPath = Path();
    const starOuter =
        GameConstants.centerOuterCircleRatio * GameConstants.worldBoardSize * 0.88;
    const starInner =
        GameConstants.centerInnerCircleRatio * GameConstants.worldBoardSize * 1.35;
    for (var i = 0; i < 16; i++) {
      final angle = i * (math.pi / 8);
      final r = i.isEven ? starOuter : starInner;
      final px = r * math.cos(angle);
      final py = r * math.sin(angle);
      if (i == 0) {
        _centerStarPath.moveTo(px, py);
      } else {
        _centerStarPath.lineTo(px, py);
      }
    }
    _centerStarPath.close();

    // Four diagonal corner arrows + decorative arcs pointing toward pockets.
    _cornerArrowPaths = <Path>[];
    _cornerArcPaths = <Path>[];
    const s = GameConstants.cornerArrowStartRatio * GameConstants.worldBoardSize;
    const e = GameConstants.cornerArrowEndRatio * GameConstants.worldBoardSize;
    const arcR =
        GameConstants.cornerArrowArcRadiusRatio * GameConstants.worldBoardSize;

    for (final sx in const [-1.0, 1.0]) {
      for (final sy in const [-1.0, 1.0]) {
        final start = Offset(sx * s, sy * s);
        final end = Offset(sx * e, sy * e);
        final dir = end - start;
        final len = dir.distance;
        final ux = dir.dx / len;
        final uy = dir.dy / len;
        // Perpendicular unit vector.
        final px = -uy;
        final py = ux;

        final shaft = Path()
          ..moveTo(start.dx, start.dy)
          ..lineTo(end.dx, end.dy)
          ..moveTo(
            end.dx - ux * 0.22 + px * 0.14,
            end.dy - uy * 0.22 + py * 0.14,
          )
          ..lineTo(end.dx, end.dy)
          ..lineTo(
            end.dx - ux * 0.22 - px * 0.14,
            end.dy - uy * 0.22 - py * 0.14,
          );
        _cornerArrowPaths.add(shaft);

        final arcCenter = Offset(sx * (e - 0.36), sy * (e - 0.36));
        final baseAngle = math.atan2(sy, sx);
        final arcPath = Path()
          ..addArc(
            Rect.fromCircle(center: arcCenter, radius: arcR),
            baseAngle - 2.15,
            4.3,
          );
        _cornerArcPaths.add(arcPath);
      }
    }

    _rebuildStaticPicture();
  }

  void _rebuildStaticPicture() {
    _staticBoardPicture?.dispose();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // 1. Frame shadow + outer hardwood frame + bevel.
    canvas.drawRRect(_outerFrameRRect, _outerShadowPaint);
    canvas.drawRRect(_outerFrameRRect, _framePaint);
    canvas.drawRRect(_innerBevelRRect, _frameBevelPaint);

    // 2. Playing surface, subtle wood grain, and inner markings.
    canvas.save();
    canvas.clipRRect(_surfaceShadowClipRRect);
    canvas.drawRRect(_surfaceRRect, _surfacePaint);
    for (final path in _grainPaths) {
      canvas.drawPath(path, _grainPaint);
    }

    const innerR =
        GameConstants.centerInnerCircleRatio * GameConstants.worldBoardSize;
    const outerR =
        GameConstants.centerOuterCircleRatio * GameConstants.worldBoardSize;

    canvas.drawCircle(Offset.zero, outerR, _linePaint);
    canvas.drawCircle(Offset.zero, outerR - 0.10, _thinLinePaint);
    canvas.drawPath(_centerStarPath, _thinLinePaint);
    canvas.drawCircle(Offset.zero, innerR, _crimsonFillPaint);
    canvas.drawCircle(Offset.zero, innerR, _goldStrokePaint);
    canvas.drawCircle(Offset.zero, innerR * 0.45, _goldFillPaint);

    _drawBaseline(canvas, y: GameConstants.baselineYOffsetWorld, horizontal: true);
    _drawBaseline(canvas, y: -GameConstants.baselineYOffsetWorld, horizontal: true);
    _drawBaseline(canvas, y: GameConstants.baselineYOffsetWorld, horizontal: false);
    _drawBaseline(canvas, y: -GameConstants.baselineYOffsetWorld, horizontal: false);

    for (final path in _cornerArrowPaths) {
      canvas.drawPath(path, _thinLinePaint);
    }
    for (final arc in _cornerArcPaths) {
      canvas.drawPath(arc, _crimsonStrokePaint);
    }

    canvas.drawRRect(_surfaceRRect, _innerShadowPaint);
    canvas.restore();

    _staticBoardPicture = recorder.endRecording();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_showBaselineHint) {
      _hintElapsed += dt;
    }
  }

  @override
  void render(Canvas canvas) {
    final cached = _staticBoardPicture;
    if (cached != null) {
      canvas.drawPicture(cached);
    }

    // Active player baseline glow & subtle baseline band tint drawn dynamically.
    canvas.save();
    canvas.clipRRect(_surfaceShadowClipRRect);
    if (_activePlayer == PlayerId.player1) {
      canvas.drawRect(_p1GlowRect, _p1GlowPaint);
      canvas.drawRRect(_p1BaselineRRect, _p1BaselineTintPaint);
    } else {
      canvas.drawRect(_p2GlowRect, _p2GlowPaint);
      canvas.drawRRect(_p2BaselineRRect, _p2BaselineTintPaint);
    }
    if (_showBaselineHint) {
      _renderBaselineHintChevrons(canvas);
    }
    canvas.restore();
  }

  void _renderBaselineHintChevrons(Canvas canvas) {
    final wave = math.sin(_hintElapsed * 3.8);
    final shift = wave * 0.09;
    final alpha = 0.42 + 0.40 * (0.5 + 0.5 * wave);
    final y = _activePlayer == PlayerId.player1
        ? GameConstants.baselineYOffsetWorld
        : -GameConstants.baselineYOffsetWorld;
    _hintChevronPaint.color = AppTheme.strikerRim.withValues(alpha: alpha);

    // Left '<' chevron.
    final lx = -1.25 - shift;
    canvas.drawLine(
      Offset(lx + 0.16, y - 0.14),
      Offset(lx, y),
      _hintChevronPaint,
    );
    canvas.drawLine(
      Offset(lx, y),
      Offset(lx + 0.16, y + 0.14),
      _hintChevronPaint,
    );

    // Right '>' chevron.
    final rx = 1.25 + shift;
    canvas.drawLine(
      Offset(rx - 0.16, y - 0.14),
      Offset(rx, y),
      _hintChevronPaint,
    );
    canvas.drawLine(
      Offset(rx, y),
      Offset(rx - 0.16, y + 0.14),
      _hintChevronPaint,
    );
  }

  void _drawBaseline(
    Canvas canvas, {
    required double y,
    required bool horizontal,
  }) {
    const halfLen = GameConstants.baselineHalfLengthWorld;
    const bandHalf =
        GameConstants.baselineBandHalfRatio * GameConstants.worldBoardSize;
    const endRadius =
        GameConstants.baselineEndCircleRatio * GameConstants.worldBoardSize;

    if (horizontal) {
      canvas.drawLine(
        Offset(-halfLen, y - bandHalf),
        Offset(halfLen, y - bandHalf),
        _linePaint,
      );
      canvas.drawLine(
        Offset(-halfLen, y + bandHalf),
        Offset(halfLen, y + bandHalf),
        _thinLinePaint,
      );
      _drawEndCircle(canvas, Offset(-halfLen, y), endRadius);
      _drawEndCircle(canvas, Offset(halfLen, y), endRadius);
    } else {
      canvas.drawLine(
        Offset(y - bandHalf, -halfLen),
        Offset(y - bandHalf, halfLen),
        _thinLinePaint,
      );
      canvas.drawLine(
        Offset(y + bandHalf, -halfLen),
        Offset(y + bandHalf, halfLen),
        _thinLinePaint,
      );
      _drawEndCircle(canvas, Offset(y, -halfLen), endRadius);
      _drawEndCircle(canvas, Offset(y, halfLen), endRadius);
    }
  }

  void _drawEndCircle(Canvas canvas, Offset center, double radius) {
    canvas.drawCircle(center, radius, _crimsonFillPaint);
    canvas.drawCircle(center, radius, _linePaint);
    canvas.drawCircle(center, radius * 0.42, _goldFillPaint);
  }
}

/// Marker userData attached to wall shapes to distinguish cushion hits.
class WallTag {
  const WallTag._();
  static const WallTag instance = WallTag._();
}
