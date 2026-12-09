import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:carrom_game/core/constants.dart';

/// Immutable responsive geometry computed from the safe available screen space.
///
/// Guarantees a strictly square board centered between top and bottom HUDs
/// with zero overflow on phones and tablets across all aspect ratios.
@immutable
class BoardLayoutMetrics {
  const BoardLayoutMetrics({
    required this.availableWidth,
    required this.availableHeight,
    required this.hudHeight,
    required this.playerHudHeight,
    required this.verticalGap,
    required this.boardSize,
  });

  /// Computes responsive board and HUD dimensions from SafeArea constraints.
  ///
  /// First reserves safe panel headroom so the square board fits cleanly, then
  /// allocates each HUD panel height from the leftover vertical space around the
  /// square board while leaving room for the `1.05x` active panel scale.
  factory BoardLayoutMetrics.fromConstraints(BoxConstraints constraints) {
    final width = math.max(120.0, constraints.maxWidth);
    final height = math.max(200.0, constraints.maxHeight);

    final minBarHeight = (height * 0.135).clamp(76.0, 108.0);
    final verticalGap = (height * 0.014).clamp(8.0, 16.0);
    final reservedHudHeight = math.min(
      height * 0.44,
      minBarHeight * 2 + verticalGap * 2,
    );

    // Square board sized from available region outside HUD budget.
    final boardAvailable = math.max(
      120.0,
      math.min(width, height - reservedHudHeight),
    );
    final boardSize = boardAvailable * 0.96;

    // Derive panel height directly from the leftover space around the board,
    // leaving clearance for active panel 1.05x scale + gaps so panels never
    // overlap the board or overflow SafeArea.
    final leftoverHeight = math.max(0.0, height - boardSize);
    final maxSafePanelHeight = math.max(
      44.0,
      (leftoverHeight - verticalGap * 2.4) / (2.0 * GameConstants.activePanelScale),
    );
    final preferredPanelHeight = (leftoverHeight * 0.42).clamp(68.0, 114.0);
    final playerHudHeight = math.min(maxSafePanelHeight, preferredPanelHeight);
    final hudHeight = playerHudHeight * 2 + verticalGap * 2;

    return BoardLayoutMetrics(
      availableWidth: width,
      availableHeight: height,
      hudHeight: hudHeight,
      playerHudHeight: playerHudHeight,
      verticalGap: verticalGap,
      boardSize: boardSize,
    );
  }

  final double availableWidth;
  final double availableHeight;
  final double hudHeight;
  final double playerHudHeight;
  final double verticalGap;
  final double boardSize;

  /// Horizontal margin ratio around each HUD panel so `1.05x` scale never clips.
  double get hudHorizontalMargin =>
      (availableWidth * 0.036).clamp(12.0, 28.0);

  /// Width-driven font scale helpers keeping every HUD text at >= 14sp.
  double scaledText(double widthRatio, {double min = GameConstants.minHudTextSize, double? max}) {
    final raw = availableWidth * widthRatio;
    final floored = math.max(min, raw);
    return max == null ? floored : math.min(floored, max);
  }

  double get titleFontSize => scaledText(0.041, max: 21.0);
  double get bodyFontSize => scaledText(0.036, max: 18.0);
  double get badgeFontSize => scaledText(0.035, max: 17.0);
  double get scoreFontSize => scaledText(0.062, min: 20.0, max: 32.0);
  double get timerFontSize => scaledText(0.044, min: 15.0, max: 22.0);

  /// Circular avatar / countdown ring diameter scaled to panel height & width.
  double get avatarRingSize => math.min(
        playerHudHeight * 0.72,
        (availableWidth * 0.135).clamp(44.0, 66.0),
      );

  /// Pixel equivalents of key board ratios.
  double get coinRadiusPx => GameConstants.coinRadiusRatio * boardSize;
  double get strikerRadiusPx => GameConstants.strikerRadiusRatio * boardSize;
  double get pocketRadiusPx => GameConstants.pocketRadiusRatio * boardSize;
  double get frameWidthPx => GameConstants.frameWidthRatio * boardSize;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BoardLayoutMetrics &&
          availableWidth == other.availableWidth &&
          availableHeight == other.availableHeight &&
          boardSize == other.boardSize &&
          hudHeight == other.hudHeight;

  @override
  int get hashCode =>
      Object.hash(availableWidth, availableHeight, boardSize, hudHeight);
}
