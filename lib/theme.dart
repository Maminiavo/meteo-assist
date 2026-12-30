import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

class Palette {
  static const ok = Color(0xFF4CD08B);
  static const alerte = Color(0xFFFFC53D);
  static const danger = Color(0xFFFF6B5E);
  static const surface = Color(0xFF16222B);
}

/// Thème global : le fond change avec la météo et le moment de la journée.
List<Color> skyColors(int code, bool isDay) {
  if (code >= 95) return const [Color(0xFF1A1426), Color(0xFF4A3B63)]; // orage
  if (code >= 51 && code <= 82) {
    return const [Color(0xFF1B2836), Color(0xFF3B5166)]; // pluie
  }
  if (code >= 45) return const [Color(0xFF33404C), Color(0xFF65727F)]; // brouillard, neige
  if (!isDay) {
    return code <= 2
        ? const [Color(0xFF0A1330), Color(0xFF1D2F5C)] // nuit claire
        : const [Color(0xFF121A2B), Color(0xFF2A3548)]; // nuit nuageuse
  }
  if (code == 0) return const [Color(0xFF0D3B7A), Color(0xFF2E7FC9)]; // grand soleil
  if (code <= 2) return const [Color(0xFF204A78), Color(0xFF5282B3)]; // peu nuageux
  return const [Color(0xFF38495A), Color(0xFF6A7C8D)]; // couvert
}

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF2E7FC9), brightness: Brightness.dark),
    scaffoldBackgroundColor: Palette.surface,
  );
  return base.copyWith(
    bottomSheetTheme:
    const BottomSheetThemeData(backgroundColor: Palette.surface),
    textTheme: GoogleFonts.atkinsonHyperlegibleTextTheme(base.textTheme),
  );
}