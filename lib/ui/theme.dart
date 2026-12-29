import 'package:material_ui/material_ui.dart';

/// How the app looks. Both have the same lessons, games and progress.
enum AppStyle {
  /// A road of lessons, solid cards and the agent.
  map,

  /// Large text, thin lines and one thing to do next.
  calm,
}

/// Design tokens, one set for each style in light and dark. Green and red
/// only mean right and wrong.
class BColors extends ThemeExtension<BColors> {
  const BColors({
    this.style = AppStyle.map,
    required this.bg,
    required this.surface,
    required this.raised,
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
    required this.heroAction,
    required this.onHeroAction,
    required this.accent,
    required this.onAccent,
    required this.chapters,
  });

  static BColors of(AppStyle style, Brightness b) => switch ((style, b)) {
    (AppStyle.map, Brightness.light) => light,
    (AppStyle.map, Brightness.dark) => dark,
    (AppStyle.calm, Brightness.light) => calmLight,
    (AppStyle.calm, Brightness.dark) => calmDark,
  };

  static const _chapters = [
    Color(0xFF4353E8),
    Color(0xFF7C34C4),
    Color(0xFF0B6F6A),
    Color(0xFFC01F5C),
    Color(0xFFA34407),
    Color(0xFF4D690E),
  ];
  static const _chaptersDark = [
    Color(0xFFA3AEFF),
    Color(0xFFCFADFF),
    Color(0xFF5FD8D0),
    Color(0xFFFFA3C4),
    Color(0xFFFFB27E),
    Color(0xFFB2D86A),
  ];

  /// Solid cards with white text, the same in light and dark.
  static const fills = [
    Color(0xFF4353E8),
    Color(0xFF8B3FD9),
    Color(0xFF0B7A75),
    Color(0xFFD42468),
    Color(0xFFB84D08),
    Color(0xFF55740F),
  ];
  static Color fill(int chapter) => fills[(chapter - 1) % fills.length];

  static const light = BColors(
    bg: Color(0xFFEEF7FF),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFFFFFFF),
    ink: Color(0xFF1C2454),
    inkMuted: Color(0xFF4C5683),
    line: Color(0xFFD8DFF1),
    primary: Color(0xFF4353E8),
    onPrimary: Color(0xFFFFFFFF),
    correct: Color(0xFF0F6E3F),
    wrong: Color(0xFFB3283A),
    flag: Color(0xFF8F5208),
    hero: Color(0xFF4353E8),
    onHero: Color(0xFFFFFFFF),
    onHeroMuted: Color(0xFFEDEFFF),
    heroAction: Color(0xFFFFCB3D),
    onHeroAction: Color(0xFF3B2900),
    accent: Color(0xFFFFCB3D),
    onAccent: Color(0xFF1C2454),
    chapters: _chapters,
  );

  static const dark = BColors(
    bg: Color(0xFF161E47),
    surface: Color(0xFF212C5E),
    raised: Color(0xFF212C5E),
    ink: Color(0xFFF3F5FF),
    inkMuted: Color(0xFFB9C2EC),
    line: Color(0xFF33407A),
    primary: Color(0xFF9CA8FF),
    onPrimary: Color(0xFF0D1233),
    correct: Color(0xFF5BE09B),
    wrong: Color(0xFFFFA3A8),
    flag: Color(0xFFFFC865),
    hero: Color(0xFF7382FF),
    onHero: Color(0xFF0D1233),
    onHeroMuted: Color(0xFF0D1233),
    heroAction: Color(0xFFFFCB3D),
    onHeroAction: Color(0xFF3B2900),
    accent: Color(0xFFFFCB3D),
    onAccent: Color(0xFF1C2454),
    chapters: _chaptersDark,
  );

  static const calmLight = BColors(
    style: AppStyle.calm,
    bg: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFFFFFFF),
    ink: Color(0xFF111113),
    inkMuted: Color(0xFF606064),
    line: Color(0xFFE0E0DE),
    primary: Color(0xFF2F3BE0),
    onPrimary: Color(0xFFFFFFFF),
    correct: Color(0xFF116B41),
    wrong: Color(0xFFB02A2A),
    flag: Color(0xFF8A5106),
    hero: Color(0xFFFFFFFF),
    onHero: Color(0xFF111113),
    onHeroMuted: Color(0xFF606064),
    heroAction: Color(0xFF2F3BE0),
    onHeroAction: Color(0xFFFFFFFF),
    accent: Color(0xFF2F3BE0),
    onAccent: Color(0xFFFFFFFF),
    chapters: _chapters,
  );

  static const calmDark = BColors(
    style: AppStyle.calm,
    bg: Color(0xFF0C0C0D),
    surface: Color(0xFF0C0C0D),
    raised: Color(0xFF1C1C1F),
    ink: Color(0xFFF4F4F2),
    inkMuted: Color(0xFFA8A8A5),
    line: Color(0xFF2B2B2E),
    primary: Color(0xFF9AA6FF),
    onPrimary: Color(0xFF0C0C0D),
    correct: Color(0xFF6BD79C),
    wrong: Color(0xFFFF9C97),
    flag: Color(0xFFFFC062),
    hero: Color(0xFF0C0C0D),
    onHero: Color(0xFFF4F4F2),
    onHeroMuted: Color(0xFFA8A8A5),
    heroAction: Color(0xFF9AA6FF),
    onHeroAction: Color(0xFF0C0C0D),
    accent: Color(0xFF9AA6FF),
    onAccent: Color(0xFF0C0C0D),
    chapters: _chaptersDark,
  );

  final AppStyle style;
  final Color bg,
      surface,
      /// Dialogs, sheets and menus.
      raised,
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
      onHeroMuted,
      heroAction,
      onHeroAction;

  /// Marks things such as stars and the open tab, never used for text.
  final Color accent, onAccent;

  /// One colour per chapter. Always shown with the chapter's number or name,
  /// and never where green and red mean right and wrong.
  final List<Color> chapters;
  Color chapter(int id) => chapters[(id - 1) % chapters.length];

  /// Light wash of [c] over a card, for selected and marked states.
  Color tint(Color c) =>
      Color.alphaBlend(c.withValues(alpha: isDark ? .14 : .09), surface);

  bool get isDark => bg.computeLuminance() < .5;

  @override
  BColors copyWith() => this;

  @override
  BColors lerp(BColors? other, double t) => t < .5 ? this : other ?? this;
}

/// The land on the Home screen of the game look.
class MapColors {
  const MapColors({
    required this.sky,
    required this.far,
    required this.middle,
    required this.near,
    required this.road,
    required this.stop,
    required this.onStop,
    required this.cloud,
  });
  static MapColors of(bool dark) => dark ? night : day;

  static const day = MapColors(
    sky: Color(0xFFCDEBFF),
    far: Color(0xFFB5E3C0),
    middle: Color(0xFF96D5A6),
    near: Color(0xFF7CC792),
    road: Color(0xFFFFFFFF),
    stop: Color(0xFFE3E9F7),
    onStop: Color(0xFF55608C),
    cloud: Color(0xE6FFFFFF),
  );
  static const night = MapColors(
    sky: Color(0xFF11183A),
    far: Color(0xFF1C2A5C),
    middle: Color(0xFF223A63),
    near: Color(0xFF19304F),
    road: Color(0xFF3B4A86),
    stop: Color(0xFF33407A),
    onStop: Color(0xFFB4BEEC),
    cloud: Color(0xB3FFFFFF),
  );

  final Color sky, far, middle, near, road, stop, onStop, cloud;
  Color get boss => const Color(0xFFFF9CC0);
}

extension ThemeX on BuildContext {
  BColors get c => Theme.of(this).extension<BColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
  bool get calm => c.style == AppStyle.calm;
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

/// Gives a button a darker lower edge, like a key that can be pressed.
ButtonLayerBuilder _ledge(double alpha) =>
    (context, states, child) => CustomPaint(
      painter: _LedgePainter(
        states.contains(WidgetState.disabled) ||
                states.contains(WidgetState.pressed)
            ? 0
            : alpha,
      ),
      child: Padding(padding: const EdgeInsets.only(bottom: 4), child: child),
    );

class _LedgePainter extends CustomPainter {
  _LedgePainter(this.alpha);
  final double alpha;

  @override
  void paint(Canvas canvas, Size size) {
    if (alpha == 0) return;
    final all = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(18),
    );
    canvas.drawDRRect(
      all,
      RRect.fromLTRBR(
        0,
        0,
        size.width,
        size.height - 5,
        const Radius.circular(18),
      ),
      Paint()..color = Colors.black.withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(_LedgePainter old) => old.alpha != alpha;
}

ThemeData buildTheme(Brightness brightness, [AppStyle look = AppStyle.map]) {
  final c = BColors.of(look, brightness);
  final calm = look == AppStyle.calm;
  // The game look has rounder, heavier letters.
  FontWeight weight(FontWeight w) =>
      !calm && w.value < 600 ? FontWeight.w600 : w;
  TextStyle style(
    double size, [
    FontWeight w = FontWeight.w400,
    double h = 1.45,
  ]) => TextStyle(
    fontFamily: calm ? 'Instrument Sans' : 'Nunito',
    letterSpacing: 0,
    fontSize: size,
    fontWeight: weight(w),
    height: h,
    color: c.ink,
  );
  TextStyle title(double size, double height) => TextStyle(
    fontFamily: calm ? 'Instrument Sans' : 'Fredoka',
    letterSpacing: calm ? size * -.025 : 0,
    fontSize: size,
    fontWeight: FontWeight.w600,
    height: height,
    color: c.ink,
  );
  final shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(calm ? 27 : 18),
  );
  const minSize = Size(64, 54);
  final buttonText = TextStyle(
    fontFamily: calm ? 'Instrument Sans' : 'Fredoka',
    fontSize: calm ? 17 : 18,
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
      displaySmall: title(42, 1.1),
      headlineSmall: title(calm ? 32 : 28, 1.15),
      titleLarge: title(calm ? 21 : 22, 1.25),
      titleMedium: title(calm ? 20 : 21, 1.25),
      titleSmall: style(16, calm ? FontWeight.w600 : FontWeight.w800, 1.35),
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
      titleTextStyle: title(calm ? 18 : 20, 1.3),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: minSize,
        shape: shape,
        textStyle: buttonText,
        backgroundBuilder: calm ? null : _ledge(.24),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: minSize,
        shape: shape,
        textStyle: buttonText,
        side: calm
            ? BorderSide(color: c.inkMuted.withValues(alpha: .6))
            : BorderSide(color: c.line, width: 2),
        backgroundColor: calm ? null : c.surface,
        foregroundColor: calm ? null : c.ink,
        backgroundBuilder: calm ? null : _ledge(.12),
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
      elevation: 0,
      indicatorColor: c.accent,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => style(13, FontWeight.w600, 1.2).copyWith(
          color: s.contains(WidgetState.selected) ? c.ink : c.inkMuted,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? c.onAccent : c.inkMuted,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      indicatorColor: c.accent,
      selectedIconTheme: IconThemeData(color: c.onAccent),
      unselectedIconTheme: IconThemeData(color: c.inkMuted),
      selectedLabelTextStyle: style(15, FontWeight.w700, 1.2),
      unselectedLabelTextStyle: style(
        15,
        FontWeight.w500,
        1.2,
      ).copyWith(color: c.inkMuted),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: c.raised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
      backgroundColor: c.raised,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.raised,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.ink,
      contentTextStyle: style(15).copyWith(color: c.bg),
    ),
  );
}
