import 'package:material_ui/material_ui.dart';

/// Design tokens from the spec.
class BColors extends ThemeExtension<BColors> {
  const BColors({
    required this.bg,
    required this.surface,
    required this.ink,
    required this.inkMuted,
    required this.line,
    required this.primary,
    required this.onPrimary,
    required this.correct,
    required this.wrong,
    required this.flag,
    required this.hero,
    required this.onHero,
    required this.onHeroMuted,
  });

  static const light = BColors(
    bg: Color(0xFFF3F6F6),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF14161A),
    inkMuted: Color(0xFF5B6468),
    line: Color(0xFFDDE2E2),
    primary: Color(0xFF0B5D63),
    onPrimary: Color(0xFFFFFFFF),
    correct: Color(0xFF1F7A45),
    wrong: Color(0xFFB3261E),
    flag: Color(0xFF8F5300),
    hero: Color(0xFF0B5D63),
    onHero: Color(0xFFFFFFFF),
    onHeroMuted: Color(0xFFCDE4E5),
  );

  static const dark = BColors(
    bg: Color(0xFF0F1416),
    surface: Color(0xFF182024),
    ink: Color(0xFFE8ECEC),
    inkMuted: Color(0xFF9AA5A8),
    line: Color(0xFF2A3539),
    primary: Color(0xFF5CC8CF),
    onPrimary: Color(0xFF0F1416),
    correct: Color(0xFF5BD08A),
    wrong: Color(0xFFFF8A80),
    flag: Color(0xFFFFB74D),
    hero: Color(0xFF12444A),
    onHero: Color(0xFFF1F6F6),
    onHeroMuted: Color(0xFFB9D3D5),
  );

  final Color bg,
      surface,
      ink,
      inkMuted,
      line,
      primary,
      onPrimary,
      correct,
      wrong,
      flag,
      hero,
      onHero,
      onHeroMuted;

  /// Light wash of [c] over a card, for selected and marked states.
  Color tint(Color c) => Color.alphaBlend(c.withValues(alpha: .09), surface);

  @override
  BColors copyWith() => this;

  @override
  BColors lerp(BColors? other, double t) => t < .5 ? this : other ?? this;
}

extension ThemeX on BuildContext {
  BColors get c => Theme.of(this).extension<BColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
  bool get wide => MediaQuery.sizeOf(this).width >= 900;
  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);
}

const tabular = [FontFeature.tabularFigures()];
const monoFamily = [
  'ui-monospace',
  'SF Mono',
  'Menlo',
  'Roboto Mono',
  'monospace',
];

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? BColors.light : BColors.dark;
  TextStyle style(
    double size, [
    FontWeight w = FontWeight.w400,
    double h = 1.45,
  ]) => TextStyle(
    letterSpacing: 0,
    fontSize: size,
    fontWeight: w,
    height: h,
    color: c.ink,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  const minSize = Size(64, 48);
  const buttonText = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );
  return ThemeData(
    brightness: brightness,
    scaffoldBackgroundColor: c.bg,
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: c.primary,
      onPrimary: c.onPrimary,
      secondary: c.primary,
      onSecondary: c.onPrimary,
      error: c.wrong,
      onError: c.bg,
      surface: c.bg,
      onSurface: c.ink,
      onSurfaceVariant: c.inkMuted,
      outline: c.line,
      outlineVariant: c.line,
      surfaceContainerHighest: c.surface,
      surfaceContainer: c.surface,
      surfaceContainerLow: c.surface,
      surfaceContainerHigh: c.surface,
      secondaryContainer: c.tint(c.primary),
      onSecondaryContainer: c.primary,
      surfaceTint: Colors.transparent,
    ),
    splashFactory: InkSparkle.splashFactory,
    extensions: [c],
    textTheme: TextTheme(
      displaySmall: style(40, FontWeight.w700, 1.1),
      headlineSmall: style(24, FontWeight.w700, 1.25),
      titleLarge: style(20, FontWeight.w700, 1.3),
      titleMedium: style(17, FontWeight.w600, 1.35),
      titleSmall: style(15, FontWeight.w600, 1.35),
      bodyLarge: style(17),
      bodyMedium: style(16),
      bodySmall: style(14).copyWith(color: c.inkMuted),
      labelLarge: style(16, FontWeight.w600, 1.2),
      labelMedium: style(14, FontWeight.w500, 1.3),
      labelSmall: style(13, FontWeight.w500, 1.3),
    ),
    dividerTheme: DividerThemeData(color: c.line, space: 1, thickness: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: style(18, FontWeight.w600, 1.3),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: minSize,
        shape: shape,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: minSize,
        shape: shape,
        textStyle: buttonText,
        side: BorderSide(color: c.inkMuted.withValues(alpha: .6)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: minSize,
        shape: shape,
        textStyle: buttonText.copyWith(fontSize: 15),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      indicatorColor: c.tint(c.primary),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => style(13, FontWeight.w600, 1.2).copyWith(
          color: s.contains(WidgetState.selected) ? c.primary : c.inkMuted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? c.primary : c.inkMuted,
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.surface,
      selectedColor: c.tint(c.primary),
      side: BorderSide(color: c.line),
      labelStyle: style(15, FontWeight.w500, 1.2),
      checkmarkColor: c.primary,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      shape: shape,
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c.inkMuted.withValues(alpha: .6)),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.bg,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.bg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.ink,
      contentTextStyle: style(15).copyWith(color: c.bg),
    ),
  );
}
