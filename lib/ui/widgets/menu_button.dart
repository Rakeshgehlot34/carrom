import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:carrom_game/core/constants.dart';
import 'package:carrom_game/core/settings.dart';
import 'package:carrom_game/core/theme.dart';

/// Rounded glossy menu button with 0.96 press scale (100ms), 24dp aligned icon,
/// minimum 48dp touch height, semantic label, and optional light haptic.
class MenuButton extends ConsumerStatefulWidget {
  const MenuButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.subtitle,
    this.trailingBadge,
    this.semanticLabel,
    this.isPrimary = false,
    this.isDanger = false,
    this.height = GameConstants.menuSecondaryButtonHeightDp,
  });

  final String label;
  final String? subtitle;
  final String? trailingBadge;
  final String? semanticLabel;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool isPrimary;
  final bool isDanger;
  final double height;

  @override
  ConsumerState<MenuButton> createState() => _MenuButtonState();
}

class _MenuButtonState extends ConsumerState<MenuButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!mounted || _pressed == value) return;
    setState(() => _pressed = value);
  }

  void _handleTap() {
    if (widget.onPressed == null) return;
    if (ref.read(settingsProvider).vibrationEnabled) {
      HapticFeedback.lightImpact();
    }
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final List<Color> gradientColors;
    final Color borderColor;
    final Color textColor;
    final Color iconColor;

    if (widget.isPrimary) {
      gradientColors = const [
        AppTheme.primaryButtonTop,
        AppTheme.queenGold,
        AppTheme.primaryButtonBottom,
      ];
      borderColor = AppTheme.primaryButtonBorder;
      textColor = AppTheme.primaryButtonText;
      iconColor = AppTheme.primaryButtonText;
    } else if (widget.isDanger) {
      gradientColors = const [
        AppTheme.dangerButtonTop,
        AppTheme.dangerButtonBottom,
      ];
      borderColor = AppTheme.foulRed.withValues(alpha: 0.65);
      textColor = AppTheme.textPrimary;
      iconColor = AppTheme.foulRed;
    } else {
      gradientColors = const [
        AppTheme.secondaryButtonTop,
        AppTheme.hudSurface,
      ];
      borderColor = AppTheme.frameInnerHighlight.withValues(alpha: 0.85);
      textColor = AppTheme.textPrimary;
      iconColor = AppTheme.queenGold;
    }

    final effectiveMinHeight =
        math.max(GameConstants.minTouchTargetDp, widget.height);
    final radius = BorderRadius.circular(GameConstants.menuButtonRadiusDp);

    return Semantics(
      button: true,
      enabled: widget.onPressed != null,
      label: widget.semanticLabel ?? widget.label,
      child: AnimatedScale(
        scale: _pressed ? GameConstants.menuPressScale : 1.0,
        duration: const Duration(
          milliseconds: GameConstants.menuPressDurationMs,
        ),
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          elevation: widget.isPrimary ? 8 : 3,
          shadowColor: Colors.black.withValues(alpha: 0.45),
          child: InkWell(
            borderRadius: radius,
            onTapDown: (_) => _setPressed(true),
            onTapCancel: () => _setPressed(false),
            onTapUp: (_) => _setPressed(false),
            onTap: _handleTap,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: gradientColors,
                ),
                border: Border.all(color: borderColor, width: 1.4),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: effectiveMinHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: GameConstants.space16 + GameConstants.space4,
                    vertical: GameConstants.space8 + 2,
                  ),
                  child: Row(
                    children: [
                      if (widget.icon != null) ...[
                        Icon(
                          widget.icon,
                          color: iconColor,
                          size: GameConstants.menuIconSizeDp,
                        ),
                        const SizedBox(width: GameConstants.space12 + 2),
                      ],
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: textColor,
                                fontSize: widget.isPrimary ? 16.5 : 15.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
                                height: 1.18,
                              ),
                            ),
                            if (widget.subtitle != null)
                              Text(
                                widget.subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: widget.isPrimary
                                      ? AppTheme.primaryButtonSubtext
                                      : AppTheme.textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (widget.trailingBadge != null) ...[
                        const SizedBox(width: GameConstants.space8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: GameConstants.space8 + 1,
                            vertical: GameConstants.space4,
                          ),
                          decoration: BoxDecoration(
                            color: widget.isPrimary
                                ? Colors.white.withValues(alpha: 0.32)
                                : AppTheme.backgroundDark.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            widget.trailingBadge!,
                            style: TextStyle(
                              color: widget.isPrimary
                                  ? AppTheme.primaryButtonSubtext
                                  : AppTheme.queenGold,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
