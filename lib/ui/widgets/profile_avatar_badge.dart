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
    this.locked = false,
    this.selected = false,
    this.borderWidth = 2.0,
  });

  final ProfileTrophy trophy;
  final double size;
  final bool locked;
  final bool selected;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? AppTheme.queenGold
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
                  color: AppTheme.queenGold.withValues(alpha: 0.35),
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
        errorBuilder: (context, error, stackTrace) => _buildDefaultUserIcon(),
      );
    }
    return _buildDefaultUserIcon();
  }

  Widget _buildDefaultUserIcon() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          colors: [
            AppTheme.hudSurfaceActive,
            AppTheme.backgroundDark,
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.person_rounded,
          color: AppTheme.player1Accent,
          size: size * 0.56,
        ),
      ),
    );
  }
}

