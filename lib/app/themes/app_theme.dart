import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// ─────────────────────────────────────────────────────────────────────────
/// ETHIOSADAT MEJLIS — BLACK, WHITE & GOLD DESIGN SYSTEM
/// Deep black, clean white, and elegant golden accents.
/// Variable names and public API remain unchanged.
/// ─────────────────────────────────────────────────────────────────────────

class AppTheme {
  /// Main brand color.
  static const Color defaultSeed = Color(0xFF0D0D0D);

  // Semantic colors
  static const Color success = Color(0xFF16A34A);
  static const Color error = Color(0xFFDC2626);
  static const Color warning = Color(0xFFEA580C);
  static const Color info = Color(0xFF0284C7);

  static ThemeData light({Color? seedColor}) {
    final primary = defaultSeed;
    final gold = MejlisPalette.gold;

    final scheme = ColorScheme.light(
      primary: primary,
      secondary: gold,
      tertiary: MejlisPalette.goldDark,
      surface: const Color(0xFFFFFFFF),
      background: const Color(0xFFF8F7F3),
      error: error,
      onPrimary: Colors.white,
      onSecondary: const Color(0xFF0D0D0D),
      onTertiary: Colors.white,
      onSurface: const Color(0xFF1A1A1A),
      onBackground: const Color(0xFF1A1A1A),
      onError: Colors.white,
      surfaceContainerHighest: const Color(0xFFF0EEE6),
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
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: GoogleFonts.marcellus(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: 0.4,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),

      cardTheme: CardThemeData(
        color: const Color(0xFFFFFFFF),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: gold.withOpacity(0.3),
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF8F7F3),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: Color(0xFFE6E2D6),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: Color(0xFFE6E2D6),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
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
          color: const Color(0xFF7A7667),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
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
        backgroundColor: const Color(0xFFFFFFFF),
        selectedItemColor: MejlisPalette.goldDark,
        unselectedItemColor: const Color(0xFF9C9A92),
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
          color: gold.withOpacity(0.4),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1A1A1A),
        contentTextStyle: GoogleFonts.poppins(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),

      scaffoldBackgroundColor: const Color(0xFFF8F7F3),

      dividerTheme: const DividerThemeData(
        color: Color(0xFFE9E6DB),
        thickness: 1,
        space: 0,
      ),
    );
  }

  static ThemeData dark({Color? seedColor}) {
    final gold = MejlisPalette.goldBright;

    final scheme = ColorScheme.dark(
      primary: MejlisPalette.gold,
      secondary: gold,
      tertiary: MejlisPalette.goldLight,
      surface: const Color(0xFF161616),
      background: const Color(0xFF080808),
      error: error,
      onPrimary: const Color(0xFF0D0D0D),
      onSecondary: const Color(0xFF0D0D0D),
      onTertiary: const Color(0xFF0D0D0D),
      onSurface: const Color(0xFFF5F3EC),
      onBackground: const Color(0xFFF5F3EC),
      onError: Colors.white,
      surfaceContainerHighest: const Color(0xFF242424),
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
        backgroundColor: const Color(0xFF0F0F0F),
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: GoogleFonts.marcellus(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: 0.4,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),

      cardTheme: CardThemeData(
        color: const Color(0xFF161616),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: gold.withOpacity(0.25),
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF0F0F0F),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: Color(0xFF2E2E2E),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: Color(0xFF2E2E2E),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: scheme.primary,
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
          color: const Color(0xFFA8A596),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: const Color(0xFF0D0D0D),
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
          foregroundColor: scheme.primary,
          padding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 14,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          side: BorderSide(
            color: scheme.primary.withOpacity(0.5),
          ),
          textStyle: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),

      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: const Color(0xFF0F0F0F),
        selectedItemColor: scheme.primary,
        unselectedItemColor: const Color(0xFF7D7A6E),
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
          color: gold.withOpacity(0.35),
        ),
      ),

      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF242424),
        contentTextStyle: GoogleFonts.poppins(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),

      scaffoldBackgroundColor: const Color(0xFF080808),

      dividerTheme: const DividerThemeData(
        color: Color(0xFF2E2E2E),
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
/// MejlisPalette — black, white and gold design language.
/// Existing variable names are preserved.
/// ─────────────────────────────────────────────────────────────────────────

class MejlisPalette {
  MejlisPalette._();

  // Main color family (blacks, whites)
  static const Color emerald = Color(0xFF1C1C1C);
  static const Color emeraldDeep = Color(0xFF0D0D0D);
  static const Color emeraldNight = Color(0xFF080808);
  static const Color ivory = Color(0xFFFFFFFF);
  static const Color sand = Color(0xFFF8F7F3);

  // Golden accents
  static const Color gold = Color(0xFFC9A227);
  static const Color goldLight = Color(0xFFE6CC7A);
  static const Color goldBright = Color(0xFFE0B83C);
  static const Color goldDark = Color(0xFF9A7B12);

  /// Signature golden gradient.
  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFE6CC7A),
      Color(0xFFC9A227),
      Color(0xFF9A7B12),
    ],
    stops: [0.0, 0.55, 1.0],
  );

  /// Black header gradient.
  static const LinearGradient emeraldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF2B2B2B),
      Color(0xFF1C1C1C),
      Color(0xFF0D0D0D),
    ],
    stops: [0.0, 0.5, 1.0],
  );

  /// Dark-mode friendly golden gradient.
  static const LinearGradient goldGradientDark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFF2DE9B),
      Color(0xFFE0B83C),
      Color(0xFFB8941F),
    ],
    stops: [0.0, 0.55, 1.0],
  );
}