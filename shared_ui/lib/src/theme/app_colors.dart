import 'package:flutter/material.dart';

/// DiDa dark fintech palette.
class DidaColors {
  const DidaColors._();

  static const background = Color(0xFF0A0E17);
  static const surface = Color(0xFF151A24);
  static const surface2 = Color(0xFF1E2430);
  static const accent = Color(0xFFC8F31D);
  static const success = Color(0xFFC8F31D);
  static const error = Color(0xFFFF5C7A);
  static const warning = Color(0xFFF5B700);
  static const textPrimary = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFF8A93A3);
  static const border = Color(0xFF252C3A);
  static const onAccent = background;

  static const gradientStart = Color(0xFFD9FF57);
  static const gradientEnd = Color(0xFF9BE80B);
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [gradientStart, gradientEnd],
  );

  static const scrim = Color(0x99000000);
}
