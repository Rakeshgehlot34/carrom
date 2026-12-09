import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/theme.dart';

/// Renders the slingshot aim feedback: dotted forward trajectory line,
/// pull-back tether + handle, circular power meter arc, and cancel zone ring.
class AimIndicator extends Component {
  AimIndicator() : super(priority: 10);

  bool _visible = false;
  bool _isCanceling = false;
  bool _showAimLine = true;
  double _power = 0.0; // Normalized 0.0 - 1.0 (nonlinear shot strength)
  final Vector2 _strikerPos = Vector2.zero();
  final Vector2 _pullPos = Vector2.zero();
  final Vector2 _aimDir = Vector2(0, -1);
  double _rayLength = 0.0;
  Rect _meterRect = Rect.zero;

  late final Paint _dotPaint;
  late final Paint _tetherPaint;
  late final Paint _handlePaint;
  late final Paint _handleStrokePaint;
  late final Paint _powerBgPaint;
  late final Paint _powerArcPaint;
  late final Paint _cancelRingPaint;
  late final Paint _ghostRingPaint;

  @override
  Future<void> onLoad() async {
    _dotPaint = Paint()..color = AppTheme.textPrimary;
    _tetherPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.04
      ..strokeCap = StrokeCap.round
      ..color = AppTheme.textSecondary.withValues(alpha: 0.7);
    _handlePaint = Paint()..color = AppTheme.strikerRim.withValues(alpha: 0.35);
    _handleStrokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.032
      ..color = AppTheme.strikerRim;
    _powerBgPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.065
      ..color = const Color(0x44FFFFFF);
    _powerArcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.065
      ..strokeCap = StrokeCap.round
      ..color = AppTheme.validGlow;
    _cancelRingPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.04
      ..color = AppTheme.foulRed;
    _ghostRingPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.025
      ..color = const Color(0x88FFFFFF);
    await super.onLoad();
  }

  void updateAim({
    required Vector2 strikerPos,
    required Vector2 pullPos,
    required Vector2 aimDir,
    required double normalizedPower,
    required bool isCanceling,
    required double maxAimLineLength,
    bool showAimLine = true,
  }) {
    _visible = true;
    _strikerPos.setFrom(strikerPos);
    _pullPos.setFrom(pullPos);
    _aimDir.setFrom(aimDir);
    _power = normalizedPower;
    _isCanceling = isCanceling;
    _showAimLine = showAimLine;
    _rayLength = maxAimLineLength;
    const meterRadius = GameConstants.strikerRadiusWorld + 0.16;
    _meterRect = Rect.fromCircle(
      center: Offset(_strikerPos.x, _strikerPos.y),
      radius: meterRadius,
    );
  }

  void hide() {
    _visible = false;
    _power = 0.0;
    _isCanceling = false;
  }

  @override
  void render(Canvas canvas) {
    if (!_visible) return;

    final center = Offset(_strikerPos.x, _strikerPos.y);
    final pullOffset = Offset(_pullPos.x, _pullPos.y);

    // 1. Cancel-zone ring around the striker.
    if (_isCanceling) {
      canvas.drawCircle(
        center,
        GameConstants.cancelAimRadiusWorld * 1.15,
        _cancelRingPaint,
      );
      canvas.drawCircle(
        center,
        GameConstants.strikerRadiusWorld + 0.14,
        _powerBgPaint,
      );
      return;
    }

    // 2. Power meter arc around the striker (green -> amber -> crimson).
    final color = _powerColor(_power);
    _powerArcPaint.color = color;
    _dotPaint.color = color.withValues(alpha: 0.92);
    _handleStrokePaint.color = color;
    _handlePaint.color = color.withValues(alpha: 0.25);

    const meterRadius = GameConstants.strikerRadiusWorld + 0.16;
    canvas.drawCircle(center, meterRadius, _powerBgPaint);
    if (_power > 0.01) {
      canvas.drawArc(
        _meterRect,
        -math.pi / 2,
        2 * math.pi * _power,
        false,
        _powerArcPaint,
      );
    }

    // 3. Slingshot tether & pull thumb indicator.
    canvas.drawLine(center, pullOffset, _tetherPaint);
    canvas.drawCircle(pullOffset, 0.18, _handlePaint);
    canvas.drawCircle(pullOffset, 0.18, _handleStrokePaint);

    // 4. Dotted aim line forward from the striker (optional via Settings).
    if (_showAimLine) {
      final lineLength = (0.85 + _power * 3.6).clamp(0.4, _rayLength);
      const dotStep = 0.28;
      final startOffset = GameConstants.strikerRadiusWorld + 0.18;
      var d = startOffset;
      while (d < lineLength) {
        final t = (d - startOffset) / math.max(0.01, lineLength - startOffset);
        final dotRadius = 0.055 * (1.0 - t * 0.45);
        final dx = _strikerPos.x + _aimDir.x * d;
        final dy = _strikerPos.y + _aimDir.y * d;
        canvas.drawCircle(Offset(dx, dy), dotRadius, _dotPaint);
        d += dotStep;
      }

      // 5. Ghost target circle at end of ray if hitting a coin/wall closely.
      if (_rayLength < 4.5 &&
          _rayLength > GameConstants.strikerRadiusWorld + 0.3) {
        final hitCenter = Offset(
          _strikerPos.x + _aimDir.x * _rayLength,
          _strikerPos.y + _aimDir.y * _rayLength,
        );
        canvas.drawCircle(
          hitCenter,
          GameConstants.strikerRadiusWorld * 0.65,
          _ghostRingPaint,
        );
      }
    }
  }

  Color _powerColor(double power) {
    if (power < 0.5) {
      return Color.lerp(AppTheme.validGlow, AppTheme.queenGold, power * 2.0)!;
    }
    return Color.lerp(
      AppTheme.queenGold,
      AppTheme.foulRed,
      (power - 0.5) * 2.0,
    )!;
  }
}
