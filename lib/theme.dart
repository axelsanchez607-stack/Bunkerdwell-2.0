import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Paleta "Búnker Premium"
class BunkerColors {
  static const black = Color(0xFF111111);
  static const gold = Color(0xFFC9A96A);
  static const cream = Color(0xFFF7F3EC);
  static const stone = Color(0xFF6B6B6B);
  static const card = Color(0xFFFFFFFF);
}

ThemeData bunkerTheme() {
  final base = ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: BunkerColors.cream,
    colorScheme: const ColorScheme.light(
      primary: BunkerColors.gold,
      onPrimary: BunkerColors.black,
      secondary: BunkerColors.black,
      onSecondary: BunkerColors.cream,
      surface: BunkerColors.cream,
      onSurface: BunkerColors.black,
    ),
  );
  return base.copyWith(
    textTheme: GoogleFonts.manropeTextTheme(base.textTheme).copyWith(
      displayLarge: GoogleFonts.cormorantGaramond(
          fontSize: 40, fontWeight: FontWeight.w600, color: BunkerColors.black),
      headlineMedium: GoogleFonts.cormorantGaramond(
          fontSize: 30, fontWeight: FontWeight.w600, color: BunkerColors.black),
      headlineSmall: GoogleFonts.cormorantGaramond(
          fontSize: 24, fontWeight: FontWeight.w600, color: BunkerColors.black),
      titleLarge: GoogleFonts.cormorantGaramond(
          fontSize: 22, fontWeight: FontWeight.w600, color: BunkerColors.black),
      bodyMedium: GoogleFonts.manrope(color: BunkerColors.black),
      bodySmall: GoogleFonts.manrope(color: BunkerColors.stone),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: BunkerColors.black,
      foregroundColor: BunkerColors.cream,
      elevation: 0,
      centerTitle: false,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: BunkerColors.gold,
        foregroundColor: BunkerColors.black,
        textStyle: GoogleFonts.manrope(
            fontWeight: FontWeight.w700, letterSpacing: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      labelStyle: const TextStyle(color: BunkerColors.stone),
    ),
    chipTheme: base.chipTheme.copyWith(
      selectedColor: BunkerColors.gold,
      backgroundColor: Colors.white,
      labelStyle: GoogleFonts.manrope(fontWeight: FontWeight.w600),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: BunkerColors.black,
      indicatorColor: BunkerColors.gold,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => GoogleFonts.manrope(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: s.contains(WidgetState.selected)
              ? BunkerColors.gold
              : BunkerColors.cream,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? BunkerColors.black
              : BunkerColors.cream,
        ),
      ),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: BunkerColors.gold,
      thumbColor: BunkerColors.black,
      inactiveTrackColor: Color(0xFFE3DCCB),
    ),
  );
}
