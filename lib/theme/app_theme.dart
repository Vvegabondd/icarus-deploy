import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // Light Pastels
  static const Color primaryPastel = Color(0xFFE3F2FD); // Light Blue
  static const Color secondaryPastel = Color(0xFFF1F8E9); // Light Green
  static const Color accentPastel = Color(0xFFFFF9C4); // Light Yellow
  
  // Darker Borders & Text for high contrast
  static const Color darkBorder = Color(0xFF1E3A8A); // Dark Blueish
  static const Color textDark = Color(0xFF111827); // Almost Black

  static ThemeData get lightTheme {
    return ThemeData(
      primaryColor: primaryPastel,
      scaffoldBackgroundColor: const Color(0xFFFAFAFA),
      textTheme: GoogleFonts.interTextTheme().copyWith(
        displayLarge: GoogleFonts.inter(fontSize: 32, fontWeight: FontWeight.bold, color: textDark),
        displayMedium: GoogleFonts.inter(fontSize: 28, fontWeight: FontWeight.bold, color: textDark),
        bodyLarge: GoogleFonts.inter(fontSize: 20, color: textDark),
        bodyMedium: GoogleFonts.inter(fontSize: 18, color: textDark),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryPastel,
          foregroundColor: textDark,
          textStyle: GoogleFonts.inter(fontSize: 22, fontWeight: FontWeight.bold),
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 32),
          side: const BorderSide(color: darkBorder, width: 3), // Darker borders for contrast
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 6,
          shadowColor: darkBorder.withOpacity(0.5),
        ).copyWith(
          // Ensure extremely visible ripples for interaction feedback
          overlayColor: MaterialStateProperty.resolveWith<Color?>(
            (Set<MaterialState> states) {
              if (states.contains(MaterialState.pressed)) {
                return darkBorder.withOpacity(0.3); // High contrast splash
              }
              return null;
            },
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        labelStyle: GoogleFonts.inter(fontSize: 20, color: textDark.withOpacity(0.8)),
        contentPadding: const EdgeInsets.symmetric(vertical: 20, horizontal: 24),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: darkBorder, width: 2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: darkBorder, width: 4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 3),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: primaryPastel,
        foregroundColor: textDark,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.bold, color: textDark),
        shape: const Border(bottom: BorderSide(color: darkBorder, width: 2)),
      ),
    );
  }
}
