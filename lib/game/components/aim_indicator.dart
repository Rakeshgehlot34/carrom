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
  bool _hasDeflection = false;
  bool _isBankBounce = false;
  final Vector2 _deflectStart = Vector2.zero();
  final Vector2 _deflectDir = Vector2(0, -1);
  bool _showDrillHint = false;
  final Vector2 _hintStart = Vector2.zero();
  final Vector2 _hintDir = Vector2(0, -1);
  Rect _meterRect = Rect.zero;

  late final Paint _dotPaint;
  late final Paint _tetherPaint;
  late final Paint _handlePaint;
  late final Paint _handleStrokePaint;
  late final Paint _powerBgPaint;
  late final Paint _powerArcPaint;
  late final Paint _cancelRingPaint;
  late final Paint _ghostRingPaint;
  late final Paint _deflectDotPaint;
  late final Paint _hintPaint;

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
    _deflectDotPaint = Paint()..color = AppTheme.queenGold.withValues(alpha: 0.72);
    _hintPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.036
      ..strokeCap = StrokeCap.round
      ..color = AppTheme.strikerRim.withValues(alpha: 0.72);
    await super.onLoad();
  }

  /// Displays or hides a static blueprint drill-hint trajectory on the board.
  void setDrillHint({
    required bool visible,
    Vector2? startPos,
    Vector2? aimDir,
  }) {
    _showDrillHint = visible;
    if (visible && startPos != null && aimDir != null) {
      _hintStart.setFrom(startPos);
      _hintDir.setFrom(aimDir);
    }
  }

  void updateAim({
    required Vector2 strikerPos,
    required Vector2 pullPos,
    required Vector2 aimDir,
    required double normalizedPower,
    required bool isCanceling,
    required double maxAimLineLength,
    bool showAimLine = true,
    bool hasDeflection = false,
    bool isBankBounce = false,
    Vector2? deflectStart,
    Vector2? deflectDir,
  }) {
    _visible = true;
    _strikerPos.setFrom(strikerPos);
    _pullPos.setFrom(pullPos);
    _aimDir.setFrom(aimDir);
    _power = normalizedPower;
    _isCanceling = isCanceling;
    _showAimLine = showAimLine;
    _rayLength = maxAimLineLength;
    _hasDeflection = hasDeflection;
    _isBankBounce = isBankBounce;
    if (deflectStart != null) _deflectStart.setFrom(deflectStart);
    if (deflectDir != null) _deflectDir.setFrom(deflectDir);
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
    if (_showDrillHint) {
      _renderDrillHint(canvas);
    }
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

      // 5. Ghost striker impact ring + secondary deflection/cushion bounce preview.
      if (_rayLength > GameConstants.strikerRadiusWorld * 0.4 &&
          _rayLength < 6.5) {
        final hitCenter = Offset(
          _strikerPos.x + _aimDir.x * _rayLength,
          _strikerPos.y + _aimDir.y * _rayLength,
        );
        canvas.drawCircle(
          hitCenter,
          GameConstants.strikerRadiusWorld * 0.85,
          _ghostRingPaint,
        );

        if (_hasDeflection && _power > 0.08) {
          _deflectDotPaint.color = (_isBankBounce
                  ? AppTheme.strikerRim
                  : AppTheme.queenGold)
              .withValues(alpha: 0.72);
          final previewLen = _isBankBounce ? 1.15 : 0.95;
          var dStep = _isBankBounce ? 0.22 : GameConstants.coinRadiusWorld + 0.14;
          while (dStep < previewLen) {
            final t = dStep / previewLen;
            final px = _deflectStart.x + _deflectDir.x * dStep;
            final py = _deflectStart.y + _deflectDir.y * dStep;
            canvas.drawCircle(
              Offset(px, py),
              0.042 * (1.0 - t * 0.35),
              _deflectDotPaint,
            );
            dStep += 0.22;
          }
        }
      }
    }
  }

  void _renderDrillHint(Canvas canvas) {
    canvas.drawCircle(
      Offset(_hintStart.x, _hintStart.y),
      GameConstants.strikerRadiusWorld * 1.05,
      _hintPaint,
    );
    var d = GameConstants.strikerRadiusWorld + 0.15;
    while (d < 3.4) {
      final segEnd = math.min(d + 0.16, 3.4);
      canvas.drawLine(
        Offset(_hintStart.x + _hintDir.x * d, _hintStart.y + _hintDir.y * d),
        Offset(
          _hintStart.x + _hintDir.x * segEnd,
          _hintStart.y + _hintDir.y * segEnd,
        ),
        _hintPaint,
      );
      d += 0.32;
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
