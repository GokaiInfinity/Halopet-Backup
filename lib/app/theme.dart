import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const primary = Color(0xFF2F80ED);
  static const primaryDark = Color(0xFF1B5FC1);
  static const secondary = Color(0xFF56CCF2);
  static const success = Color(0xFF27AE60);
  static const warning = Color(0xFFF2C94C);
  static const danger = Color(0xFFEB5757);
  static const background = Color(0xFFF7F9FC);
  static const text = Color(0xFF24324A);
  static const muted = Color(0xFF7B879C);
}

class AppTheme {
  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      secondary: AppColors.secondary,
      surface: Colors.white,
      error: AppColors.danger,
    );
    final baseTextTheme = ThemeData.light().textTheme;
    final chewyTextTheme = GoogleFonts.chewyTextTheme(baseTextTheme);

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      fontFamily: GoogleFonts.chewy().fontFamily,
      textTheme: chewyTextTheme,
      primaryTextTheme: chewyTextTheme,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.text,
        elevation: 0,
        titleTextStyle: GoogleFonts.chewy(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: AppColors.text,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        labelStyle: GoogleFonts.chewy(fontSize: 16, color: const Color(0xFF0F2646)),
        floatingLabelStyle: GoogleFonts.chewy(fontSize: 16, color: const Color(0xFF0F2646)),
        hintStyle: GoogleFonts.chewy(fontSize: 14, color: AppColors.muted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFE5EAF2)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFE5EAF2)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: GoogleFonts.chewy(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: GoogleFonts.chewy(fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          textStyle: GoogleFonts.chewy(fontSize: 14),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFDCEBFF),
        labelTextStyle: WidgetStateProperty.all(
          GoogleFonts.chewy(fontSize: 12),
        ),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        selectedLabelStyle: GoogleFonts.chewy(fontSize: 12),
        unselectedLabelStyle: GoogleFonts.chewy(fontSize: 12),
      ),
      tabBarTheme: TabBarTheme(
        labelStyle: GoogleFonts.chewy(fontSize: 14, fontWeight: FontWeight.bold),
        unselectedLabelStyle: GoogleFonts.chewy(fontSize: 14),
      ),
      dialogTheme: DialogTheme(
        titleTextStyle: GoogleFonts.chewy(fontSize: 18, color: AppColors.text, fontWeight: FontWeight.bold),
        contentTextStyle: GoogleFonts.chewy(fontSize: 14, color: AppColors.text),
      ),
      snackBarTheme: SnackBarThemeData(
        contentTextStyle: GoogleFonts.chewy(fontSize: 14, color: Colors.white),
      ),
      listTileTheme: ListTileThemeData(
        titleTextStyle: GoogleFonts.chewy(fontSize: 16, color: AppColors.text, fontWeight: FontWeight.bold),
        subtitleTextStyle: GoogleFonts.chewy(fontSize: 13, color: AppColors.muted),
      ),
    );
  }
}
