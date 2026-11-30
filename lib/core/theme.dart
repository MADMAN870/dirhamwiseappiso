import 'package:material_ui/material_ui.dart';

class AppColors {
  static const primary = Color(0xFF246BFD);
  static const primaryDark = Color(0xFF1D5EDB);
  static const sidebar = Color(0xFF0B1F33);
  static const sidebarCard = Color(0xFF122C47);
  static const sidebarBorder = Color(0xFF234461);
  static const brand = Color(0xFF2F7CF6);
  static const background = Color(0xFFF4F7FB);
  static const surface = Colors.white;
  static const text = Color(0xFF172B4D);
  static const title = Color(0xFF132A46);
  static const section = Color(0xFF19324F);
  static const muted = Color(0xFF718096);
  static const border = Color(0xFFE5EBF3);
  static const positive = Color(0xFF159B82);
  static const negative = Color(0xFFDF5D4E);
  static const income = Color(0xFF18A999);
  static const expense = Color(0xFFEF6C5B);
  static const balanceAccent = Color(0xFFF0A34A);
  static const danger = Color(0xFFD95445);
  static const dangerSoft = Color(0xFFFFF0EE);
  static const secondarySoft = Color(0xFFEDF3FB);
  static const secondaryText = Color(0xFF2057B8);
  static const calendarCell = Color(0xFFF8FAFD);
  static const calendarBorder = Color(0xFFEDF1F6);
  static const calendarSelected = Color(0xFFE7F0FF);
  static const heroStart = Color(0xFF123A67);
  static const heroEnd = Color(0xFF1E5B9F);
  static const heroNegative = Color(0xFFFFD3CE);
}

class AppTheme {
  static ThemeData get data {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primary,
      onPrimary: Colors.white,
      primaryContainer: AppColors.calendarSelected,
      onPrimaryContainer: AppColors.sidebarCard,
      secondary: AppColors.income,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFE6F7F4),
      onSecondaryContainer: Color(0xFF0E5B52),
      tertiary: AppColors.balanceAccent,
      onTertiary: Color(0xFF4A3408),
      error: AppColors.danger,
      onError: Colors.white,
      errorContainer: AppColors.dangerSoft,
      onErrorContainer: AppColors.danger,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.muted,
      outline: AppColors.border,
      outlineVariant: AppColors.calendarBorder,
      shadow: Color(0x1A172B4D),
      scrim: Color(0x660B1F33),
      inverseSurface: AppColors.sidebar,
      onInverseSurface: Colors.white,
      inversePrimary: Color(0xFF9DC1FF),
      surfaceTint: AppColors.primary,
      surfaceContainerHighest: AppColors.background,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.title,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: 0,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.secondarySoft,
          foregroundColor: AppColors.secondaryText,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          side: BorderSide.none,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.calendarCell,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: AppColors.calendarBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: AppColors.calendarBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        labelStyle: const TextStyle(color: AppColors.muted, fontSize: 13),
        hintStyle: const TextStyle(color: AppColors.muted, fontSize: 13),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.sidebar,
        selectedItemColor: Colors.white,
        unselectedItemColor: Color(0xFF9FB2C6),
        selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        unselectedLabelStyle: TextStyle(fontSize: 11),
        type: BottomNavigationBarType.fixed,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.sidebar,
        contentTextStyle: TextStyle(color: Colors.white),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
    );
  }
}

class AppTextStyles {
  static const pageTitle = TextStyle(
    color: AppColors.title,
    fontSize: 27,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
  );
  static const subtitle = TextStyle(
    color: AppColors.muted,
    fontSize: 13,
  );
  static const sectionTitle = TextStyle(
    color: AppColors.section,
    fontSize: 15,
    fontWeight: FontWeight.w800,
  );
  static const caption = TextStyle(
    color: AppColors.muted,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 1,
  );
  static const money = TextStyle(
    color: AppColors.title,
    fontSize: 20,
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
