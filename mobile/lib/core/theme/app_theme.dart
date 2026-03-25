import 'package:flutter/material.dart';

class AppTheme {
  static const Color ink = Color(0xFF101828);
  static const Color slate = Color(0xFF344054);
  static const Color emerald = Color(0xFF008A73);
  static const Color mint = Color(0xFFCCF5EB);
  static const Color coral = Color(0xFFE26D5A);

  static ThemeData build() {
    final textTheme = Typography.material2021().black.apply(
      bodyColor: ink,
      displayColor: ink,
      fontFamilyFallback: const <String>[
        'Noto Sans CJK KR',
        'Noto Sans KR',
        'NanumGothic',
        'Malgun Gothic',
        'Apple SD Gothic Neo',
        'Arial Unicode MS',
        'sans-serif',
      ],
    );

    final scheme = ColorScheme.fromSeed(
      seedColor: emerald,
      brightness: Brightness.light,
      primary: emerald,
      secondary: coral,
      surface: Colors.white,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: const Color(0xFFF3F7F6),
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFD0D5DD)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFD0D5DD)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: emerald, width: 1.4),
        ),
      ),
    );
  }
}
