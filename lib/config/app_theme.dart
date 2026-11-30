import 'package:flutter/material.dart';

/// Identidad visual "Vice City": neón rosa/magenta, cyan tropical y azul
/// profundo, con acentos coral sobre superficies oscuras.
///
/// Todos los colores viven aquí para evitar valores sueltos en las pantallas.
abstract final class AppColors {
  // --- Marca ---------------------------------------------------------
  static const Color neonPink = Color(0xFFFF2E93);
  static const Color magenta = Color(0xFFC2186B);
  static const Color neonCyan = Color(0xFF22E6FF);
  static const Color turquoise = Color(0xFF19D3C5);
  static const Color coral = Color(0xFFFF7A59);

  // --- Fondos y superficies ------------------------------------------
  static const Color deepBlue = Color(0xFF0A0E27);
  static const Color nightBlue = Color(0xFF141A3A);
  static const Color surfaceHigh = Color(0xFF1D2550);
  static const Color outline = Color(0xFF3A4270);

  // --- Texto ----------------------------------------------------------
  static const Color warmWhite = Color(0xFFFFF4EC);
  static const Color lavender = Color(0xFFC7C9E8);

  // --- Semánticos -----------------------------------------------------
  static const Color success = Color(0xFF37E39B);
  static const Color error = Color(0xFFFF6B7A);

  // --- Alias de compatibilidad ---------------------------------------
  static const Color primary = neonPink;
  static const Color secondary = neonCyan;
  static const Color muted = lavender;
  static const Color background = deepBlue;
  static const Color surface = nightBlue;

  /// Degradado de fondo global (Miami nocturno).
  static const LinearGradient backdrop = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[deepBlue, Color(0xFF1A1140), Color(0xFF07182B)],
    stops: <double>[0.0, 0.55, 1.0],
  );

  /// Degradado de marca para acentos y bordes.
  static const LinearGradient brand = LinearGradient(
    colors: <Color>[neonPink, coral, neonCyan],
  );
}

/// Tema global de la aplicación.
ThemeData viceCityTheme() {
  final ColorScheme scheme = ColorScheme.fromSeed(
    seedColor: AppColors.neonPink,
    brightness: Brightness.dark,
  ).copyWith(
    primary: AppColors.neonPink,
    onPrimary: const Color(0xFF2A0018),
    primaryContainer: const Color(0xFF5C0B36),
    onPrimaryContainer: AppColors.warmWhite,
    secondary: AppColors.neonCyan,
    onSecondary: const Color(0xFF002630),
    secondaryContainer: const Color(0xFF07414D),
    onSecondaryContainer: AppColors.warmWhite,
    tertiary: AppColors.coral,
    onTertiary: const Color(0xFF2B0A03),
    error: AppColors.error,
    surface: AppColors.nightBlue,
    onSurface: AppColors.warmWhite,
    surfaceContainerHighest: AppColors.surfaceHigh,
    onSurfaceVariant: AppColors.lavender,
    outline: AppColors.outline,
    outlineVariant: const Color(0xFF262C52),
  );

  final ThemeData base = ThemeData(useMaterial3: true, colorScheme: scheme);

  return base.copyWith(
    scaffoldBackgroundColor: AppColors.deepBlue,
    splashColor: AppColors.neonPink.withValues(alpha: 0.10),
    highlightColor: AppColors.neonCyan.withValues(alpha: 0.06),

    // --- AppBar -------------------------------------------------------
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.deepBlue,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.warmWhite,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      iconTheme: IconThemeData(color: AppColors.neonCyan),
      titleTextStyle: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        color: AppColors.warmWhite,
      ),
    ),

    // --- Campos de texto ---------------------------------------------
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.nightBlue,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: const TextStyle(color: AppColors.lavender),
      floatingLabelStyle: const TextStyle(color: AppColors.neonCyan),
      hintStyle: TextStyle(
        color: AppColors.lavender.withValues(alpha: 0.55),
      ),
      prefixIconColor: AppColors.neonCyan,
      suffixIconColor: AppColors.neonCyan,
      errorStyle: const TextStyle(color: AppColors.error),
      border: _inputBorder(AppColors.outline),
      enabledBorder: _inputBorder(AppColors.outline),
      disabledBorder: _inputBorder(AppColors.outline.withValues(alpha: 0.4)),
      focusedBorder: _inputBorder(AppColors.neonPink, width: 1.6),
      errorBorder: _inputBorder(AppColors.error),
      focusedErrorBorder: _inputBorder(AppColors.error, width: 1.6),
    ),

    // --- Botones ------------------------------------------------------
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.neonPink,
        foregroundColor: Colors.white,
        disabledBackgroundColor: AppColors.magenta.withValues(alpha: 0.35),
        disabledForegroundColor: Colors.white70,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.neonCyan,
        side: const BorderSide(color: AppColors.neonCyan, width: 1.4),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.neonCyan,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.neonPink,
      foregroundColor: Colors.white,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(18)),
      ),
    ),

    // --- Chips / filtros ---------------------------------------------
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.nightBlue,
      selectedColor: AppColors.neonPink.withValues(alpha: 0.22),
      disabledColor: AppColors.nightBlue.withValues(alpha: 0.6),
      labelStyle: const TextStyle(
        color: AppColors.warmWhite,
        fontWeight: FontWeight.w600,
      ),
      secondaryLabelStyle: const TextStyle(
        color: AppColors.warmWhite,
        fontWeight: FontWeight.w700,
      ),
      checkmarkColor: AppColors.neonPink,
      side: const BorderSide(color: AppColors.outline),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    ),

    // --- Contenedores -------------------------------------------------
    cardTheme: CardThemeData(
      color: AppColors.nightBlue,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: AppColors.neonPink.withValues(alpha: 0.18)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.nightBlue,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.outline),
      ),
      titleTextStyle: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: AppColors.warmWhite,
      ),
      contentTextStyle: const TextStyle(
        fontSize: 14,
        color: AppColors.lavender,
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.nightBlue,
      modalBackgroundColor: AppColors.nightBlue,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: AppColors.outline,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.surfaceHigh,
      contentTextStyle: const TextStyle(color: AppColors.warmWhite),
      actionTextColor: AppColors.neonCyan,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dividerTheme: const DividerThemeData(
      color: Color(0xFF262C52),
      thickness: 1,
      space: 24,
    ),
    listTileTheme: const ListTileThemeData(
      iconColor: AppColors.neonCyan,
      textColor: AppColors.warmWhite,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.neonPink,
      linearTrackColor: AppColors.outline,
      circularTrackColor: Color(0x33FFFFFF),
    ),

    // --- Segmented buttons -------------------------------------------
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? Colors.white
              : AppColors.lavender,
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) => states.contains(WidgetState.selected)
              ? AppColors.neonPink
              : Colors.transparent,
        ),
        side: const WidgetStatePropertyAll(
          BorderSide(color: AppColors.outline),
        ),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    ),

    // --- Selección de texto -------------------------------------------
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: AppColors.neonCyan,
      selectionColor: AppColors.neonPink.withValues(alpha: 0.30),
      selectionHandleColor: AppColors.neonCyan,
    ),
  );
}

OutlineInputBorder _inputBorder(Color color, {double width = 1}) {
  return OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: color, width: width),
  );
}
