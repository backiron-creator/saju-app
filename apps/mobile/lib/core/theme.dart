import 'package:material_ui/material_ui.dart';

/// 네이비·골드 기본 테마(계획서). 로고·최종 색은 2차 디자인에서 정한다.
class AppColors {
  static const navy = Color(0xFF1B2640);
  static const navyLight = Color(0xFF2C3A5C);
  static const gold = Color(0xFFC9A24B);
  static const goldSoft = Color(0xFFF6EBD0);
  static const paper = Color(0xFFFAF8F3);
  static const high = Color(0xFF2E7D4F);
  static const mid = Color(0xFF8A6D1E);
  static const low = Color(0xFFB0453A);
}

Color gradeColor(String grade) => switch (grade) {
      '상' => AppColors.high,
      '하' => AppColors.low,
      _ => AppColors.mid,
    };

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.navy,
    primary: AppColors.navy,
    secondary: AppColors.gold,
    surface: AppColors.paper,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.paper,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.paper,
      foregroundColor: AppColors.navy,
      centerTitle: true,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.navy,
        minimumSize: const Size.fromHeight(48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE8E2D4)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? AppColors.goldSoft : Colors.white),
        foregroundColor: const WidgetStatePropertyAll(AppColors.navy),
      ),
    ),
    chipTheme: const ChipThemeData(selectedColor: AppColors.goldSoft, backgroundColor: Colors.white),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: AppColors.goldSoft,
    ),
  );
}
