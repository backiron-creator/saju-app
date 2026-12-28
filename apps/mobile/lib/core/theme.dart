import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

/// 앱 색. 2026-12 디자인 "새벽 파스텔"(복숭아·라벤더 + 보라 포인트).
///
/// 예전 이름(navy, gold, goldSoft …)은 그대로 두고 새 색을 담았다.
/// 그래서 화면 코드가 `AppColors.navy` 를 써도 자동으로 새 색이 된다.
/// - navy  = 글자·아이콘에 쓰는 진한 보라 먹색
/// - gold  = 포인트 색(보라)
/// - goldSoft = 옅은 라벤더(선택 표시, 칩 바탕)
class AppColors {
  // 기본 글자·배경
  static const ink = Color(0xFF2B2540);
  static const muted = Color(0xFF8B84A3);
  static const paper = Color(0xFFFBF8FF);
  static const surface = Colors.white;
  static const line = Color(0xFFEEE9F7);
  static const track = Color(0xFFEFEAF8);

  // 포인트
  static const accent = Color(0xFF7C5CE0);
  static const accentDeep = Color(0xFF5B3FC4);
  static const accentSoft = Color(0xFFEEE8FF);
  static const peach = Color(0xFFFFE3D6);
  static const pink = Color(0xFFF4D9F5);
  static const lavender = Color(0xFFDCD6FF);

  // 예전 이름(화면 코드 호환)
  static const navy = ink;
  static const navyLight = Color(0xFF4A3F78);
  static const gold = accent;
  static const goldSoft = accentSoft;

  /// 진한 보라 바탕 위 강조 글자
  static const onDeepAccent = Color(0xFFFFE3D6);

  // 등급 색
  static const high = Color(0xFF2F9E6B);
  static const mid = Color(0xFF8A6AE0);
  static const low = Color(0xFFD9534F);

  /// 오늘의 운세 같은 큰 카드 바탕
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [peach, pink, lavender],
  );

  /// 진한 카드 바탕(AI 상담 등)
  static const deepGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF6A4DDB), Color(0xFF9B6FE8)],
  );

  /// 카드 아래 은은한 그림자
  static const softShadow = [BoxShadow(color: Color(0x1A7C5CE0), blurRadius: 16, offset: Offset(0, 4))];
}

const appFont = 'Pretendard';

Color gradeColor(String grade) => switch (grade) {
  '상' => AppColors.high,
  '하' => AppColors.low,
  _ => AppColors.mid,
};

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.accent,
    primary: AppColors.accent,
    onPrimary: Colors.white,
    secondary: AppColors.accent,
    surface: AppColors.paper,
    onSurface: AppColors.ink,
    surfaceContainerHighest: AppColors.accentSoft,
    outline: AppColors.line,
  );
  final base = ThemeData(colorScheme: scheme, fontFamily: appFont);
  final round = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.paper,
    textTheme: base.textTheme.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
    dividerTheme: const DividerThemeData(color: AppColors.line, thickness: 1, space: 1),
    // 화면을 옮길 때 새 화면이 옆에서 밀려 들어오게(안드로이드 기본은 거의 티가 안 남)
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
      TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
    }),
    // 머리띠를 흰색 + 아래 선으로 두어 본문(옅은 라벤더)과 구분
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: Border(bottom: BorderSide(color: AppColors.line)),
      foregroundColor: AppColors.ink,
      centerTitle: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(fontFamily: appFont, fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.ink),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.track,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontFamily: appFont, fontSize: 16, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.accentDeep,
        backgroundColor: Colors.white,
        side: const BorderSide(color: AppColors.lavender),
        minimumSize: const Size.fromHeight(50),
        shape: round,
        textStyle: const TextStyle(fontFamily: appFont, fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accentDeep,
        textStyle: const TextStyle(fontFamily: appFont, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.accent, width: 1.6),
      ),
      labelStyle: const TextStyle(color: AppColors.muted),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 3,
      shadowColor: const Color(0x337C5CE0),
      surfaceTintColor: Colors.transparent,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.line),
      ),
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: AppColors.accent,
      titleTextStyle: TextStyle(fontFamily: appFont, fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.ink),
      subtitleTextStyle: TextStyle(fontFamily: appFont, fontSize: 13, color: AppColors.muted, height: 1.35),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.accent : Colors.white,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.ink,
        ),
        iconColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? Colors.white : AppColors.ink,
        ),
        side: const WidgetStatePropertyAll(BorderSide(color: AppColors.lavender)),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontFamily: appFont, fontWeight: FontWeight.w600)),
      ),
    ),
    chipTheme: ChipThemeData(
      selectedColor: AppColors.accent,
      backgroundColor: AppColors.accentSoft,
      checkmarkColor: Colors.white,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      labelStyle: const TextStyle(fontFamily: appFont, fontWeight: FontWeight.w600, color: AppColors.ink),
      secondaryLabelStyle: const TextStyle(fontFamily: appFont, fontWeight: FontWeight.w600, color: Colors.white),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: AppColors.accentDeep,
      unselectedLabelColor: AppColors.muted,
      indicatorColor: AppColors.accent,
      dividerColor: AppColors.line,
      labelStyle: TextStyle(fontFamily: appFont, fontWeight: FontWeight.w700, fontSize: 15),
      unselectedLabelStyle: TextStyle(fontFamily: appFont, fontWeight: FontWeight.w500, fontSize: 15),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shadowColor: const Color(0x337C5CE0),
      elevation: 8,
      height: 68,
      indicatorColor: AppColors.accentSoft,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? AppColors.accent : AppColors.muted),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontFamily: appFont,
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? AppColors.accent : AppColors.muted,
        ),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.accent),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? AppColors.accent : AppColors.track,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
  );
}
