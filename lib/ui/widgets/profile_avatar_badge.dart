import 'package:flutter/material.dart';
import 'package:carrom_game/core/profile_trophies.dart';
import 'package:carrom_game/core/theme.dart';

/// Renders either the default user profile icon or an unlocked win-stage
/// trophy image with consistent circular framing, active glow, and lock state.
class ProfileAvatarBadge extends StatelessWidget {
  const ProfileAvatarBadge({
    super.key,
    required this.trophy,
    required this.size,
    this.frame,
    this.locked = false,
    this.selected = false,
    this.borderWidth = 2.0,
  });

  final ProfileTrophy trophy;
  final double size;
  final ProfileFrameStyle? frame;
  final bool locked;
  final bool selected;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final activeBorderColor = frame?.borderColor ?? AppTheme.queenGold;
    final activeGlowColor = frame?.glowColor ?? AppTheme.queenGold;
    final borderColor = selected
        ? activeBorderColor
        : (locked
            ? AppTheme.hudBorder
            : trophy.accentColor.withValues(alpha: 0.85));

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppTheme.backgroundDark,
        border: Border.all(
          color: borderColor,
          width: selected ? borderWidth + 0.8 : borderWidth,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: activeGlowColor.withValues(alpha: 0.35),
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ]
            : const [],
      ),
      child: ClipOval(
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildArtwork(),
            if (locked)
              Container(
                color: const Color(0x99080B10),
                alignment: Alignment.center,
                child: Icon(
                  Icons.lock_rounded,
                  color: AppTheme.textSecondary,
                  size: size * 0.40,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildArtwork() {
    final assetPath = trophy.assetPath;
    if (assetPath != null) {
      return Image.asset(
        assetPath,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _buildIconEmblem(),
      );
    }
    return _buildIconEmblem();
  }

  Widget _buildIconEmblem() {
    final isStarter = trophy.id == ProfileTrophies.defaultId;
    final iconColor =
        isStarter ? AppTheme.player1Accent : trophy.accentColor;
    final glowColor = isStarter
        ? AppTheme.hudSurfaceActive
        : trophy.accentColor.withValues(alpha: 0.28);

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [
            glowColor,
            AppTheme.backgroundDark,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          trophy.iconData ?? Icons.person_rounded,
          color: iconColor,
          size: size * 0.56,
        ),
      ),
    );
  }
}

