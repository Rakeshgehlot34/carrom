import 'package:flutter/material.dart';

/// Color palette and typography for the dark modern Carrom theme and warm
/// wooden board visuals.
class AppTheme {
  AppTheme._();

  // App & HUD surfaces
  static const Color backgroundDark = Color(0xFF0E1218);
  static const Color backgroundGlow = Color(0xFF1A2230);
  static const Color hudSurface = Color(0xFF18202C);
  static const Color hudSurfaceActive = Color(0xFF212D3F);
  static const Color hudBorder = Color(0xFF2D3A4E);
  static const Color textPrimary = Color(0xFFF4F6FA);
  static const Color textSecondary = Color(0xFF9AA8BC);

  // Player & piece accents
  static const Color player1Accent = Color(0xFFF3E6C8); // Ivory White
  static const Color player2Accent = Color(0xFF60A5FA); // Cool Slate/Blue rim for Black
  static const Color queenRed = Color(0xFFD92638);
  static const Color queenRedDark = Color(0xFF7D0D1A);
  static const Color queenGold = Color(0xFFF5C451);
  static const Color strikerRim = Color(0xFF38BDF8);
  static const Color validGlow = Color(0xFF4ADE80);
  static const Color foulRed = Color(0xFFEF4444);

  // Board wood & markings
  static const Color frameOuter = Color(0xFF2B170D);
  static const Color frameMid = Color(0xFF4A2817);
  static const Color frameInnerHighlight = Color(0xFF6E3E23);
  static const Color boardCenterWood = Color(0xFFF2D4A4);
  static const Color boardEdgeWood = Color(0xFFD9AE73);
  static const Color boardGrain = Color(0x18633B19);
  static const Color markingDark = Color(0xCC3C1E10);
  static const Color markingCrimson = Color(0xFFB52B2B);

  // Menu button gradients & wordmark highlights
  static const Color primaryButtonTop = Color(0xFFFAD375);
  static const Color primaryButtonBottom = Color(0xFFC89122);
  static const Color primaryButtonBorder = Color(0xFFFFE59E);
  static const Color primaryButtonText = Color(0xFF1A1207);
  static const Color primaryButtonSubtext = Color(0xFF47310B);
  static const Color secondaryButtonTop = Color(0xFF283447);
  static const Color dangerButtonTop = Color(0xFF4A1B20);
  static const Color dangerButtonBottom = Color(0xFF311216);
  static const Color logoCreamHighlight = Color(0xFFFFF4D2);
  static const Color logoAmberDeep = Color(0xFFD59B2C);

  static ThemeData get darkTheme {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: backgroundDark,
      colorScheme: const ColorScheme.dark(
        surface: hudSurface,
        primary: queenGold,
        secondary: strikerRim,
        error: foulRed,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: textPrimary,
        displayColor: textPrimary,
      ),
    );
  }
}

