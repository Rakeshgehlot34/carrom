import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' as painting;
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/game/logic/rules.dart';

/// Smoothly pulls a pocketed coin or striker from [startPosition] into
/// [pocketPosition] while shrinking and fading over [GameConstants.pocketDropAnimSeconds].
///
/// Uses pre-allocated paints with zero per-frame blurs (`MaskFilter.blur`) to
/// keep frame times flat on Android.
class PocketDropEffectComponent extends PositionComponent {
  PocketDropEffectComponent({
    required Vector2 startPosition,
    required Vector2 pocketPosition,
    required this.radius,
    required this.fillColor,
    required this.rimColor,
    this.isQueen = false,
    this.isStriker = false,
  })  : _startPosition = startPosition.clone(),
        _pocketPosition = pocketPosition.clone(),
        super(
          position: startPosition.clone(),
          anchor: Anchor.center,
          priority: 11,
        );

  final Vector2 _startPosition;
  final Vector2 _pocketPosition;
  final double radius;
  final Color fillColor;
  final Color rimColor;
  final bool isQueen;
  final bool isStriker;

  double _elapsed = 0.0;
  final Paint _fillPaint = Paint();
  final Paint _rimPaint = Paint()..style = PaintingStyle.stroke;
  final Paint _ringPaint = Paint()..style = PaintingStyle.stroke;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= GameConstants.pocketDropAnimSeconds) {
      removeFromParent();
      return;
    }
    final t = (_elapsed / GameConstants.pocketDropAnimSeconds).clamp(0.0, 1.0);
    // Ease-in-out curve for brisk suction into the pocket well.
    final eased = t * t * (3.0 - 2.0 * t);
    position.setValues(
      _startPosition.x + (_pocketPosition.x - _startPosition.x) * eased,
      _startPosition.y + (_pocketPosition.y - _startPosition.y) * eased,
    );
  }

  @override
  void render(Canvas canvas) {
    final t = (_elapsed / GameConstants.pocketDropAnimSeconds).clamp(0.0, 1.0);
    final scale = (1.0 - 0.72 * t).clamp(0.2, 1.0);
    final alpha = (1.0 - t).clamp(0.0, 1.0);
    final r = radius * scale;

    _fillPaint.color = fillColor.withValues(alpha: alpha);
    canvas.drawCircle(Offset.zero, r, _fillPaint);

    _rimPaint
      ..color = rimColor.withValues(alpha: alpha)
      ..strokeWidth = (isStriker ? 0.032 : 0.022) * scale;
    canvas.drawCircle(Offset.zero, r - _rimPaint.strokeWidth * 0.5, _rimPaint);

    if (isQueen || isStriker) {
      _ringPaint
        ..color = (isQueen ? AppTheme.queenGold : AppTheme.strikerRim)
            .withValues(alpha: alpha * 0.9)
        ..strokeWidth = 0.02 * scale;
      canvas.drawCircle(Offset.zero, r * 0.52, _ringPaint);
    }
  }

  /// Resolves visual palette colors for a pocketed [CoinType].
  static (Color fill, Color rim) paletteForCoin(CoinType type) {
    return switch (type) {
      CoinType.white => (const Color(0xFFF3E2BF), const Color(0xFF8C6B3F)),
      CoinType.black => (const Color(0xFF1F2733), AppTheme.player2Accent),
      CoinType.queen => (AppTheme.queenRed, AppTheme.queenGold),
    };
  }
}

/// Floating `+20` / `QUEEN` / `FOUL` world-space text badge rising smoothly near
/// the pocket that captured a piece.
class FloatingScorePopup extends PositionComponent {
  FloatingScorePopup({
    required Vector2 pocketPosition,
    required this.label,
    required this.color,
    this.isFlippedForTopPlayer = false,
  })  : _startPos = _nudgeInward(pocketPosition),
        super(
          position: _nudgeInward(pocketPosition),
          anchor: Anchor.center,
          priority: 15,
        ) {
    _painter = painting.TextPainter(
      text: painting.TextSpan(
        text: label,
        style: painting.TextStyle(
          color: color,
          fontSize: 18.0,
          fontWeight: painting.FontWeight.w900,
          letterSpacing: 0.4,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  static Vector2 _nudgeInward(Vector2 pocketPosition) {
    final sx = pocketPosition.x >= 0 ? -0.45 : 0.45;
    final sy = pocketPosition.y >= 0 ? -0.45 : 0.45;
    return Vector2(pocketPosition.x + sx, pocketPosition.y + sy);
  }

  final Vector2 _startPos;
  final String label;
  final Color color;
  final bool isFlippedForTopPlayer;

  late final painting.TextPainter _painter;
  final Paint _bgPaint = Paint();
  double _elapsed = 0.0;

  @override
  void update(double dt) {
    super.update(dt);
    _elapsed += dt;
    if (_elapsed >= GameConstants.floatingPopupDurationSeconds) {
      removeFromParent();
      return;
    }
    final t =
        (_elapsed / GameConstants.floatingPopupDurationSeconds).clamp(0.0, 1.0);
    final dirY = _startPos.y > 0 ? -1.0 : 1.0;
    position.setValues(_startPos.x, _startPos.y + dirY * 0.65 * t);
  }

  @override
  void render(Canvas canvas) {
    final t =
        (_elapsed / GameConstants.floatingPopupDurationSeconds).clamp(0.0, 1.0);
    final opacity = t < 0.7 ? 1.0 : ((1.0 - t) / 0.3).clamp(0.0, 1.0);

    // Draw in crisp screen-ish scale from world-unit camera (world is ~9.5m).
    const worldScale = 0.017;
    canvas.save();
    if (isFlippedForTopPlayer) {
      canvas.rotate(math.pi);
    }
    canvas.scale(worldScale, worldScale);

    final padX = 8.0;
    final padY = 4.0;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: _painter.width + padX * 2,
        height: _painter.height + padY * 2,
      ),
      const Radius.circular(8),
    );
    _bgPaint.color = const Color(0xCC120B08).withValues(alpha: opacity * 0.85);
    canvas.drawRRect(rect, _bgPaint);

    canvas.saveLayer(
      rect.outerRect,
      Paint()..color = Color.fromARGB((opacity * 255).round(), 255, 255, 255),
    );
    _painter.paint(
      canvas,
      Offset(-_painter.width * 0.5, -_painter.height * 0.5),
    );
    canvas.restore();
    canvas.restore();
  }
}
