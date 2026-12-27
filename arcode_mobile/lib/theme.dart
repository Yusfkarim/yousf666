import 'package:flutter/material.dart';

/// Arcode's palette, mirrored from the desktop renderer's colour tokens.
class ArcodePalette {
  const ArcodePalette({
    required this.id,
    required this.label,
    required this.labelKu,
    required this.brightness,
    required this.base,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.text,
    required this.textWeak,
    required this.accent,
    required this.userBubble,
    required this.codeBg,
  });

  final String id;
  final String label;
  final String labelKu;
  final Brightness brightness;
  final Color base;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color text;
  final Color textWeak;
  final Color accent;
  final Color userBubble;
  final Color codeBg;

  bool get isDark => brightness == Brightness.dark;

  Color get colorError => const Color(0xFFFF6B6B);

  Color get onAccent => isDark ? Colors.black : Colors.white;
}

const List<ArcodePalette> arcodePalettes = <ArcodePalette>[
  ArcodePalette(
    id: 'arcode-dark',
    label: 'Arcode dark',
    labelKu: 'تاریکی ئارکۆد',
    brightness: Brightness.dark,
    base: Color(0xFF101010),
    surface: Color(0xFF161616),
    surfaceAlt: Color(0xFF1D1D1D),
    border: Color(0xFF2A2A2A),
    text: Color(0xEFFFFFFF),
    textWeak: Color(0xFF9A9A9A),
    accent: Color(0xFF60A5FA),
    userBubble: Color(0xFF1B2A3F),
    codeBg: Color(0xFF0B0B0B),
  ),
  ArcodePalette(
    id: 'arcode-light',
    label: 'Arcode light',
    labelKu: 'ڕووناکی ئارکۆد',
    brightness: Brightness.light,
    base: Color(0xFFF8F8F8),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF1F1F1),
    border: Color(0xFFE3E3E3),
    text: Color(0xFF171717),
    textWeak: Color(0xFF6B6B6B),
    accent: Color(0xFF2563EB),
    userBubble: Color(0xFFE8F0FE),
    codeBg: Color(0xFFF3F3F3),
  ),
  ArcodePalette(
    id: 'midnight',
    label: 'Midnight',
    labelKu: 'شەوانە',
    brightness: Brightness.dark,
    base: Color(0xFF0B1020),
    surface: Color(0xFF121A31),
    surfaceAlt: Color(0xFF18213C),
    border: Color(0xFF26304E),
    text: Color(0xFFE6EBF5),
    textWeak: Color(0xFF93A0BD),
    accent: Color(0xFF7AA2FF),
    userBubble: Color(0xFF1B2842),
    codeBg: Color(0xFF080C18),
  ),
  ArcodePalette(
    id: 'forest',
    label: 'Forest',
    labelKu: 'دارستان',
    brightness: Brightness.dark,
    base: Color(0xFF0D1512),
    surface: Color(0xFF13201B),
    surfaceAlt: Color(0xFF172A23),
    border: Color(0xFF234136),
    text: Color(0xFFE7F2EC),
    textWeak: Color(0xFF8FAEA1),
    accent: Color(0xFF34D399),
    userBubble: Color(0xFF14332A),
    codeBg: Color(0xFF0A1210),
  ),
  ArcodePalette(
    id: 'rose',
    label: 'Rosé',
    labelKu: 'گۆڵابی',
    brightness: Brightness.dark,
    base: Color(0xFF170D12),
    surface: Color(0xFF23131A),
    surfaceAlt: Color(0xFF2C1820),
    border: Color(0xFF42262F),
    text: Color(0xFFF7E9EE),
    textWeak: Color(0xFFB3929E),
    accent: Color(0xFFFB7185),
    userBubble: Color(0xFF341A24),
    codeBg: Color(0xFF120A0E),
  ),
  ArcodePalette(
    id: 'amoled',
    label: 'AMOLED',
    labelKu: 'ڕەسی ڕەش',
    brightness: Brightness.dark,
    base: Color(0xFF000000),
    surface: Color(0xFF0A0A0A),
    surfaceAlt: Color(0xFF121212),
    border: Color(0xFF222222),
    text: Color(0xFFF2F2F2),
    textWeak: Color(0xFF8A8A8A),
    accent: Color(0xFF60A5FA),
    userBubble: Color(0xFF11203A),
    codeBg: Color(0xFF050505),
  ),
];

ArcodePalette paletteFor(String id) {
  for (final ArcodePalette palette in arcodePalettes) {
    if (palette.id == id) return palette;
  }
  return arcodePalettes.first;
}

/// Exposes the active [ArcodePalette] through the theme.
class ArcodeTheme extends ThemeExtension<ArcodeTheme> {
  const ArcodeTheme({required this.palette});

  final ArcodePalette palette;

  @override
  ArcodeTheme copyWith({ArcodePalette? palette}) =>
      ArcodeTheme(palette: palette ?? this.palette);

  @override
  ArcodeTheme lerp(ThemeExtension<ArcodeTheme>? other, double t) {
    if (other is! ArcodeTheme) return this;
    return t < 0.5 ? this : other;
  }
}

extension ArcodeThemeContext on BuildContext {
  ArcodePalette get palette =>
      Theme.of(this).extension<ArcodeTheme>()?.palette ?? arcodePalettes.first;
}

ThemeData buildArcodeTheme(String themeId) {
  final ArcodePalette p = paletteFor(themeId);
  final ColorScheme scheme = ColorScheme(
    brightness: p.brightness,
    primary: p.accent,
    onPrimary: p.isDark ? Colors.black : Colors.white,
    secondary: p.accent,
    onSecondary: p.isDark ? Colors.black : Colors.white,
    error: const Color(0xFFFF6B6B),
    onError: Colors.white,
    surface: p.surface,
    onSurface: p.text,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.base,
    canvasColor: p.surface,
    fontFamily: 'Vazirmatn',
    extensions: <ThemeExtension<dynamic>>[ArcodeTheme(palette: p)],
    appBarTheme: AppBarTheme(
      backgroundColor: p.base,
      surfaceTintColor: Colors.transparent,
      foregroundColor: p.text,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'Vazirmatn',
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: p.text,
      ),
    ),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surfaceAlt,
      hintStyle: TextStyle(color: p.textWeak, fontSize: 14),
      labelStyle: TextStyle(color: p.textWeak, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: p.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: p.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: p.accent, width: 1.4),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.surfaceAlt,
      selectedColor: p.accent.withOpacity(0.18),
      side: BorderSide(color: p.border),
      labelStyle: TextStyle(color: p.text, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: p.surfaceAlt,
      contentTextStyle: TextStyle(color: p.text, fontFamily: 'Vazirmatn'),
      behavior: SnackBarBehavior.floating,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    textTheme: TextTheme(
      bodyMedium: TextStyle(fontFamily: 'Vazirmatn', color: p.text, fontSize: 15),
      bodySmall: TextStyle(fontFamily: 'Vazirmatn', color: p.textWeak, fontSize: 13),
      titleMedium: TextStyle(
        fontFamily: 'Vazirmatn',
        color: p.text,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: p.accent),
  );
}
