import 'package:flutter/material.dart';

class AppColors {
  static const navy = Color(0xFF1F2A44);
  static const primary = Color(0xFF3B5BDB);
  static const background = Color(0xFFF4F6FA);
  static const danger = Color(0xFFC92A2A);
  static const dangerDark = Color(0xFFB02424);
  static const muted = Color(0xFF5B6478);
  static const sidebarText = Color(0xFFC9D1E6);
  static const border = Color(0xFFE6E9F2);
}

ThemeData buildTheme() {
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Segoe UI',
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary),
    scaffoldBackgroundColor: AppColors.background,
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: Colors.white),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      isDense: true,
    ),
    dataTableTheme: const DataTableThemeData(
      headingRowColor: WidgetStatePropertyAll(Color(0xFFEEF1F8)),
    ),
  );
}
