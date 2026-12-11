import 'package:flutter/material.dart';

import '../../core/theme_controller.dart';

/// Token warna semantik Panel Admin yang selaras dengan Storefront SOLEA
/// (Forest Green #2D5F4F + Sand #F7F5F0) dan mendukung Light & Dark Mode.
@immutable
class AdminPalette extends ThemeExtension<AdminPalette> {
  final Color outerBg;
  final Color bg;
  final Color card;
  final Color sidebar;
  final Color ink;
  final Color muted;
  final Color line;
  final Color accent;
  final Color onAccent;
  final Color accentLight;
  final Color accentSoft;
  final Color accentMedium;
  final Color green;
  final Color greenBg;
  final Color red;
  final Color redBg;

  const AdminPalette({
    required this.outerBg,
    required this.bg,
    required this.card,
    required this.sidebar,
    required this.ink,
    required this.muted,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.accentLight,
    required this.accentSoft,
    required this.accentMedium,
    required this.green,
    required this.greenBg,
    required this.red,
    required this.redBg,
  });

  // Light Mode: Forest Green (#2D5F4F) + Sand (#F7F5F0)
  static const light = AdminPalette(
    outerBg: Color(0xFFECE8DF),
    bg: Color(0xFFF7F5F0),
    card: Color(0xFFFFFFFF),
    sidebar: Color(0xFFF0EDE5),
    ink: Color(0xFF1C2421),
    muted: Color(0xFF6B7773),
    line: Color(0xFFE2DDD3),
    accent: Color(0xFF2D5F4F),
    onAccent: Color(0xFFFFFFFF),
    accentLight: Color(0xFF5D9482),
    accentSoft: Color(0xFFE7F0EC),
    accentMedium: Color(0xFFD2E4DD),
    green: Color(0xFF1B6B4A),
    greenBg: Color(0xFFDDF3E8),
    red: Color(0xFFB42318),
    redBg: Color(0xFFFEE4E2),
  );

  // Dark Mode: Deep Forest Slate (#111715) + Sage Green (#52A388)
  static const dark = AdminPalette(
    outerBg: Color(0xFF0C110F),
    bg: Color(0xFF111715),
    card: Color(0xFF19221F),
    sidebar: Color(0xFF141C19),
    ink: Color(0xFFE8ECEA),
    muted: Color(0xFF93A19C),
    line: Color(0xFF2A3733),
    accent: Color(0xFF52A388),
    onAccent: Color(0xFF0B1F18),
    accentLight: Color(0xFF83C2AD),
    accentSoft: Color(0xFF1B2E28),
    accentMedium: Color(0xFF243F36),
    green: Color(0xFF6CE0B0),
    greenBg: Color(0xFF17382B),
    red: Color(0xFFF97066),
    redBg: Color(0xFF3E1C1A),
  );

  @override
  AdminPalette copyWith({
    Color? outerBg,
    Color? bg,
    Color? card,
    Color? sidebar,
    Color? ink,
    Color? muted,
    Color? line,
    Color? accent,
    Color? onAccent,
    Color? accentLight,
    Color? accentSoft,
    Color? accentMedium,
    Color? green,
    Color? greenBg,
    Color? red,
    Color? redBg,
  }) {
    return AdminPalette(
      outerBg: outerBg ?? this.outerBg,
      bg: bg ?? this.bg,
      card: card ?? this.card,
      sidebar: sidebar ?? this.sidebar,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      line: line ?? this.line,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentLight: accentLight ?? this.accentLight,
      accentSoft: accentSoft ?? this.accentSoft,
      accentMedium: accentMedium ?? this.accentMedium,
      green: green ?? this.green,
      greenBg: greenBg ?? this.greenBg,
      red: red ?? this.red,
      redBg: redBg ?? this.redBg,
    );
  }

  @override
  AdminPalette lerp(ThemeExtension<AdminPalette>? other, double t) {
    if (other is! AdminPalette) return this;
    return AdminPalette(
      outerBg: Color.lerp(outerBg, other.outerBg, t)!,
      bg: Color.lerp(bg, other.bg, t)!,
      card: Color.lerp(card, other.card, t)!,
      sidebar: Color.lerp(sidebar, other.sidebar, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      line: Color.lerp(line, other.line, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentLight: Color.lerp(accentLight, other.accentLight, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentMedium: Color.lerp(accentMedium, other.accentMedium, t)!,
      green: Color.lerp(green, other.green, t)!,
      greenBg: Color.lerp(greenBg, other.greenBg, t)!,
      red: Color.lerp(red, other.red, t)!,
      redBg: Color.lerp(redBg, other.redBg, t)!,
    );
  }
}

/// Alias konstanta warna yang sudah dipetakan ke palet Forest Green + Sand.
/// Menjaga kompatibilitas penuh dengan file `part` (chat_moderation/*.dart)
/// dan halaman admin lainnya.
class AdminColors {
  AdminColors._();

  static const Color beige = Color(0xFFECE8DF);
  static const Color bg = Color(0xFFF7F5F0);
  static const Color card = Color(0xFFFFFFFF);
  static const Color sidebar = Color(0xFFF0EDE5);
  static const Color ink = Color(0xFF1C2421);
  static const Color muted = Color(0xFF6B7773);
  static const Color line = Color(0xFFE2DDD3);

  static const Color orange = Color(0xFF2D5F4F);
  static const Color orangeLight = Color(0xFF5D9482);
  static const Color peach = Color(0xFFD2E4DD);
  static const Color peachSoft = Color(0xFFE7F0EC);

  static const Color green = Color(0xFF1B6B4A);
  static const Color greenBg = Color(0xFFDDF3E8);
  static const Color red = Color(0xFFB42318);
  static const Color redBg = Color(0xFFFEE4E2);
  static const Color blue = Color(0xFF1D4ED8);
  static const Color blueBg = Color(0xFFDBEAFE);
}

class AdminTheme {
  AdminTheme._();

  static const Color forestGreen = Color(0xFF2D5F4F);
  static const Color sandBackground = Color(0xFFF7F5F0);
  static const Color sageGreenDark = Color(0xFF52A388);
  static const Color darkBackground = Color(0xFF111715);

  /// Mengambil palet warna aktif (Light/Dark) dari BuildContext.
  static AdminPalette of(BuildContext context) {
    final ext = Theme.of(context).extension<AdminPalette>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark
        ? AdminPalette.dark
        : AdminPalette.light;
  }

  /// Membungkus subtree Panel Admin agar langsung bereaksi saat ThemeController berubah.
  static Widget wrap(BuildContext context, Widget child) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.instance,
      builder: (context, mode, _) {
        final platformDark =
            MediaQuery.platformBrightnessOf(context) == Brightness.dark;
        final isDark = mode == ThemeMode.dark ||
            (mode == ThemeMode.system && platformDark);
        final p = isDark ? AdminPalette.dark : AdminPalette.light;
        return Theme(
          data: isDark ? dark : light,
          child: DefaultTextStyle.merge(
            style: TextStyle(color: p.ink),
            child: child,
          ),
        );
      },
    );
  }

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final p = isDark ? AdminPalette.dark : AdminPalette.light;

    final colorScheme = ColorScheme.fromSeed(
      seedColor: forestGreen,
      brightness: brightness,
      primary: p.accent,
      onPrimary: p.onAccent,
      secondary: p.accentLight,
      onSecondary: p.onAccent,
      surface: p.bg,
      onSurface: p.ink,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.bg,
      dividerColor: p.line,
      dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
      cardTheme: CardThemeData(
        color: p.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.line),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.bg,
        foregroundColor: p.ink,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.line),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: p.line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.card,
        hintStyle: TextStyle(color: p.muted, fontSize: 13.5),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: p.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: p.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: p.accent, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: p.onAccent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      extensions: [p],
    );
  }
}