import 'package:material_ui/material_ui.dart';

/// Design tokens. Warm paper and soft ink for long reading, blue for actions,
/// pale blue for the next step, green and red only for right and wrong.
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
    required this.accent,
    required this.onAccent,
    required this.chapters,
  });

  static const light = BColors(
    bg: Color(0xFFFBF8F2),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF2A2E3B),
    inkMuted: Color(0xFF5C6272),
    line: Color(0xFFE8E3D8),
    primary: Color(0xFF2A64C5),
    onPrimary: Color(0xFFFFFFFF),
    correct: Color(0xFF1C7A4C),
    wrong: Color(0xFFB93A34),
    flag: Color(0xFF96570A),
    hero: Color(0xFFE4EEFD),
    onHero: Color(0xFF22304D),
    onHeroMuted: Color(0xFF4A5874),
    accent: Color(0xFFFFD257),
    onAccent: Color(0xFF2A2E3B),
    chapters: [
      Color(0xFF2B5FD0),
      Color(0xFF7A3FCB),
      Color(0xFF08736F),
      Color(0xFFB8246C),
      Color(0xFFA84600),
      Color(0xFF42701A),
    ],
  );

  static const dark = BColors(
    bg: Color(0xFF0E1122),
    surface: Color(0xFF181C33),
    ink: Color(0xFFECEEFA),
    inkMuted: Color(0xFFA6ACCB),
    line: Color(0xFF2D3354),
    primary: Color(0xFFA6B0FF),
    onPrimary: Color(0xFF11163A),
    correct: Color(0xFF5FD596),
    wrong: Color(0xFFFF9393),
    flag: Color(0xFFFFBE5C),
    hero: Color(0xFF2A3480),
    onHero: Color(0xFFFFFFFF),
    onHeroMuted: Color(0xFFCDD2F7),
    accent: Color(0xFFFFC83D),
    onAccent: Color(0xFF161A33),
    chapters: [
      Color(0xFF8FB2FF),
      Color(0xFFC9A8FF),
      Color(0xFF5FD3CC),
      Color(0xFFFF9FC6),
      Color(0xFFFFB27E),
      Color(0xFFA9D880),
    ],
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

  /// Highlighter yellow. Marks things, never used for text.
  final Color accent, onAccent;

  /// One colour per chapter. Always shown with the chapter's number or name,
  /// and never where green and red mean right and wrong.
  final List<Color> chapters;
  Color chapter(int id) => chapters[(id - 1) % chapters.length];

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
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  const minSize = Size(64, 50);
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
      displaySmall: style(40, FontWeight.w800, 1.1),
      headlineSmall: style(26, FontWeight.w800, 1.2),
      titleLarge: style(20, FontWeight.w700, 1.3),
      titleMedium: style(18, FontWeight.w700, 1.3),
      titleSmall: style(15, FontWeight.w600, 1.35),
      bodyLarge: style(17, FontWeight.w400, 1.55),
      bodyMedium: style(16, FontWeight.w400, 1.55),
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
      side: WidgetStateBorderSide.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? BorderSide(color: c.primary, width: 1.5)
            : BorderSide(color: c.line),
      ),
      labelStyle: style(15, FontWeight.w500, 1.2),
      checkmarkColor: c.primary,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      shape: shape,
    ),
    // The default outline is too faint on paper to see a switch that is off.
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.onPrimary : c.inkMuted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? c.primary.withValues(
                alpha: s.contains(WidgetState.disabled) ? .6 : 1,
              )
            : c.surface,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.primary : c.inkMuted,
      ),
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
