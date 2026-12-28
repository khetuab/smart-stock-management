import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// ─────────────────────────────────────────────────────────────────────────
/// ETHIO SADAT — CHOCOLATE, GOLD & CREAM DESIGN SYSTEM
/// Based on the new logo: dark chocolate brown, luxury gold, warm cream.
/// Variable names and public API remain unchanged.
/// ─────────────────────────────────────────────────────────────────────────

class AppTheme {
  /// Main brand color (dark chocolate).
  static const Color defaultSeed = MejlisPalette.chocolate;

  // Semantic colors
  static const Color success = Color(0xFF16A34A);
  static const Color error = Color(0xFFDC2626);
  static const Color warning = Color(0xFFEA580C);
  static const Color info = Color(0xFF0284C7);

  static ThemeData light({Color? seedColor}) {
    const primary = MejlisPalette.chocolate;
    const gold = MejlisPalette.gold;

    final scheme = ColorScheme.light(
      primary: primary,
      secondary: gold,
      tertiary: MejlisPalette.goldDark,
      surface: MejlisPalette.creamSoft,
      background: MejlisPalette.cream,
      error: error,
      onPrimary: MejlisPalette.cream,
      onSecondary: MejlisPalette.chocolate,
      onTertiary: Colors.white,
      onSurface: MejlisPalette.chocolate,
      onBackground: MejlisPalette.chocolate,
      onError: Colors.white,
      outline: MejlisPalette.mutedGold,
      surfaceContainerHighest: const Color(0xFFEFDFC4),
    );

    final textTheme = GoogleFonts.poppinsTextTheme(
      ThemeData(
        brightness: Brightness.light,
        colorScheme: scheme,
      ).textTheme,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      textTheme: textTheme,

      appBarTheme: AppBarTheme(
        backgroundColor: primary,
        foregroundColor: MejlisPalette.cream,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: GoogleFonts.marcellus(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: MejlisPalette.goldLight,
          letterSpacing: 0.4,
        ),
        iconTheme: const IconThemeData(color: MejlisPalette.goldLight),
      ),

      cardTheme: CardThemeData(
        color: MejlisPalette.creamSoft,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: MejlisPalette.mutedGold.withOpacity(0.45),
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MejlisPalette.creamSoft,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: MejlisPalette.mutedGold.withOpacity(0.5),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: MejlisPalette.mutedGold.withOpacity(0.5),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: gold,
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: error),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        labelStyle: GoogleFonts.poppins(
          color: MejlisPalette.mutedGold,
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: gold,
          foregroundColor: MejlisPalette.chocolate,
          padding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          elevation: 0,
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primary,
          padding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          side: const BorderSide(color: MejlisPalette.mutedGold),
          textStyle: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: MejlisPalette.creamSoft,
        selectedItemColor: MejlisPalette.goldDark,
        unselectedItemColor: MejlisPalette.mutedGold,
        selectedLabelStyle: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: GoogleFonts.poppins(
          fontSize: 11,
        ),
        elevation: 10,
        type: BottomNavigationBarType.fixed,
      ),

      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        side: BorderSide(
          color: MejlisPalette.mutedGold.withOpacity(0.6),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: MejlisPalette.chocolate,
        contentTextStyle: GoogleFonts.poppins(color: MejlisPalette.cream),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),

      scaffoldBackgroundColor: MejlisPalette.cream,

      dividerTheme: DividerThemeData(
        color: MejlisPalette.mutedGold.withOpacity(0.35),
        thickness: 1,
        space: 0,
      ),
    );
  }

  static ThemeData dark({Color? seedColor}) {
    const gold = MejlisPalette.gold;

    final scheme = ColorScheme.dark(
      primary: gold,
      secondary: MejlisPalette.goldLight,
      tertiary: MejlisPalette.goldLight,
      surface: MejlisPalette.chocolateSurface,
      background: MejlisPalette.chocolate,
      error: error,
      onPrimary: MejlisPalette.chocolate,
      onSecondary: MejlisPalette.chocolate,
      onTertiary: MejlisPalette.chocolate,
      onSurface: MejlisPalette.cream,
      onBackground: MejlisPalette.cream,
      onError: Colors.white,
      outline: MejlisPalette.mutedGold,
      surfaceContainerHighest: const Color(0xFF4A2613),
    );

    final textTheme = GoogleFonts.poppinsTextTheme(
      ThemeData(
        brightness: Brightness.dark,
        colorScheme: scheme,
      ).textTheme,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      textTheme: textTheme,

      appBarTheme: AppBarTheme(
        backgroundColor: MejlisPalette.chocolateSurface,
        foregroundColor: MejlisPalette.cream,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: GoogleFonts.marcellus(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: MejlisPalette.goldLight,
          letterSpacing: 0.4,
        ),
        iconTheme: const IconThemeData(color: MejlisPalette.goldLight),
      ),

      cardTheme: CardThemeData(
        color: MejlisPalette.chocolateSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: MejlisPalette.mutedGold.withOpacity(0.5),
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: MejlisPalette.chocolateSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: MejlisPalette.mutedGold.withOpacity(0.5),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: MejlisPalette.mutedGold.withOpacity(0.5),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: gold,
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: error),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        labelStyle: GoogleFonts.poppins(
          color: MejlisPalette.mutedGold,
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: gold,
          foregroundColor: MejlisPalette.chocolate,
          padding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
          elevation: 0,
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: gold,
          padding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          side: BorderSide(
            color: gold.withOpacity(0.6),
          ),
          textStyle: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: MejlisPalette.chocolateSurface,
        selectedItemColor: gold,
        unselectedItemColor: MejlisPalette.mutedGold,
        selectedLabelStyle: GoogleFonts.poppins(
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: GoogleFonts.poppins(
          fontSize: 11,
        ),
        elevation: 10,
        type: BottomNavigationBarType.fixed,
      ),

      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        side: BorderSide(
          color: MejlisPalette.mutedGold.withOpacity(0.6),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF4A2613),
        contentTextStyle: GoogleFonts.poppins(color: MejlisPalette.cream),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),

      scaffoldBackgroundColor: MejlisPalette.chocolate,

      dividerTheme: DividerThemeData(
        color: MejlisPalette.mutedGold.withOpacity(0.35),
        thickness: 1,
        space: 0,
      ),
    );
  }

  static Color colorFromHex(String hexString) {
    final buffer = StringBuffer();

    if (hexString.length == 6 || hexString.length == 7) {
      buffer.write('FF');
      buffer.write(hexString.replaceAll('#', ''));
    }

    return Color(int.parse(buffer.toString(), radix: 16));
  }

  static String colorToHex(Color color) {
    return '#${color.value.toRadixString(16).substring(2).toUpperCase()}';
  }
}

/// ─────────────────────────────────────────────────────────────────────────
/// MejlisPalette — chocolate, gold and cream design language.
/// Existing variable names are preserved (they now map to the new palette),
/// so every screen that already uses them picks up the new look.
/// ─────────────────────────────────────────────────────────────────────────

class MejlisPalette {
  MejlisPalette._();

  // ── New logo palette ───────────────────────────────────────────────────
  static const Color chocolate = Color(0xFF240E04);        // primary background
  static const Color chocolateSurface = Color(0xFF35190B); // cards, nav, surfaces
  static const Color gold = Color(0xFFD6A84F);             // buttons, icons, highlights
  static const Color goldLight = Color(0xFFF3D27A);        // premium accents, headings
  static const Color cream = Color(0xFFF7EBD8);            // light text & backgrounds
  static const Color mutedGold = Color(0xFFA98242);        // borders, secondary details

  // Extra helper shades derived from the palette
  static const Color creamSoft = Color(0xFFFBF3E4);        // light-mode card surface
  static const Color goldBright = Color(0xFFE6B95A);
  static const Color goldDark = Color(0xFF8A6A2C);         // readable gold on cream

  // ── Legacy names (kept so existing code keeps working) ─────────────────
  static const Color emerald = chocolateSurface;
  static const Color emeraldDeep = chocolate;
  static const Color emeraldNight = Color(0xFF1A0A03);
  static const Color ivory = cream;
  static const Color sand = cream;

  /// Signature golden gradient.
  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFF3D27A),
      Color(0xFFD6A84F),
      Color(0xFFA98242),
    ],
    stops: [0.0, 0.55, 1.0],
  );

  /// Chocolate header gradient.
  static const LinearGradient emeraldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF4A2613),
      Color(0xFF35190B),
      Color(0xFF240E04),
    ],
    stops: [0.0, 0.5, 1.0],
  );

  /// Dark-mode friendly golden gradient.
  static const LinearGradient goldGradientDark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFF3D27A),
      Color(0xFFD6A84F),
      Color(0xFFB88E3E),
    ],
    stops: [0.0, 0.55, 1.0],
  );
}
