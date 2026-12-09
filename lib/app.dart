import 'package:flutter/material.dart';
import 'package:carrom_game/core/theme.dart';
import 'package:carrom_game/ui/home_screen.dart';

/// Root Material application configured for 2-player local Carrom.
class CarromApp extends StatelessWidget {
  const CarromApp({
    super.key,
    this.home,
  });

  /// Optional override allowing widget tests to mount a specific screen directly.
  final Widget? home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Carrom',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: home ?? const HomeScreen(),
    );
  }
}
