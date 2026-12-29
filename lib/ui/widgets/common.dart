import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

const gutter = 16.0;

/// Scrolling page body, centred and capped at reading width.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.controller});
  final List<Widget> children;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(gutter, 8, gutter, 32),
        children: children,
      ),
    ),
  );
}

/// Bottom action area with the same width as [PageBody]. It rises with the
/// keyboard: the iOS number pad has no return key, so it must not cover it.
class ActionBar extends StatelessWidget {
  const ActionBar({super.key, required this.children, this.verdict});
  final List<Widget> children;

  /// Right or wrong, and the points won. Only the game look shows it here.
  final ({bool right, int points})? verdict;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final v = context.calm ? null : verdict;
    final color = v == null
        ? null
        : v.right
        ? c.correct
        : c.wrong;
    final row = Row(
      children: [
        for (final (i, w) in children.indexed) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: w),
        ],
      ],
    );
    final title = context.text.titleLarge!.copyWith(color: color);
    return Container(
      margin: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      decoration: BoxDecoration(
        color: color == null ? c.bg : c.tint(color),
        borderRadius: color == null
            ? null
            : const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                gutter,
                v == null ? 10 : 16,
                gutter,
                12,
              ),
              child: v == null
                  ? row
                  : FilledButtonTheme(
                      data: FilledButtonThemeData(
                        style: FilledButtonTheme.of(context).style!.copyWith(
                          backgroundColor: WidgetStatePropertyAll(color),
                          foregroundColor: WidgetStatePropertyAll(c.surface),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // The explanation says it to screen readers.
                          ExcludeSemantics(
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    v.right ? 'Right!' : 'Not quite',
                                    style: title,
                                  ),
                                ),
                                if (v.points > 0)
                                  Text('+${v.points} points', style: title),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          row,
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.onTap,
    this.color,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final VoidCallback? onTap;

  /// Washes the card in this colour.
  final Color? color;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final calm = context.calm;
    // The calm look has a line instead of a card.
    final padding = calm
        ? EdgeInsets.symmetric(vertical: this.padding.vertical == 0 ? 0 : 14)
        : this.padding;
    final body = onTap == null
        ? Padding(padding: padding, child: child)
        : MergeSemantics(
            child: Semantics(
              button: true,
              child: InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
            ),
          );
    if (calm) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: c.line)),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: SizedBox(width: double.infinity, child: body),
          ),
        ),
      );
    }
    final shape = BorderRadius.circular(22);
    return Padding(
      padding: const EdgeInsets.only(bottom: 17),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: shape,
          boxShadow: [BoxShadow(color: c.line, offset: const Offset(0, 5))],
        ),
        child: Material(
          color: color == null ? c.surface : c.tint(color!),
          borderRadius: shape,
          clipBehavior: Clip.antiAlias,
          child: body,
        ),
      ),
    );
  }
}

/// Coloured icon that starts a row.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.color});
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => context.calm
      ? Icon(icon, color: context.c.primary, size: 26)
      : Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color ?? context.c.primary,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: context.c.surface, size: 24),
        );
}

/// A card that leads somewhere.
class LinkPanel extends StatelessWidget {
  const LinkPanel({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.color,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      Panel(onTap: onTap, padding: _padding, child: _row(context));

  static const _padding = EdgeInsets.all(16);

  Widget _row(BuildContext context) => Row(
    children: [
      if (!context.calm) ...[
        IconBadge(icon, color: color),
        const SizedBox(width: 14),
      ],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: context.text.titleSmall!.copyWith(fontSize: 17)),
            const SizedBox(height: 2),
            Text(subtitle, style: context.text.bodySmall),
          ],
        ),
      ),
      if (onTap != null) ...[
        const SizedBox(width: 8),
        Icon(Icons.chevron_right, color: context.c.inkMuted),
      ],
    ],
  );
}

/// Several links in one card, with a line between them.
class LinkGroup extends StatelessWidget {
  const LinkGroup(this.links, {super.key});
  final List<LinkPanel> links;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, l) in links.indexed) ...[
          if (i > 0) Divider(indent: context.calm ? 0 : 72),
          MergeSemantics(
            child: Semantics(
              button: true,
              child: InkWell(
                onTap: l.onTap,
                child: Padding(
                  padding: context.calm
                      ? const EdgeInsets.symmetric(vertical: 14)
                      : LinkPanel._padding,
                  child: l._row(context),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;

  /// Short status at the end of the line.
  final String? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: context.text.titleMedium),
          ),
        ),
        if (trailing != null)
          Text(
            trailing!,
            style: context.text.bodySmall!.copyWith(fontFeatures: tabular),
          ),
      ],
    ),
  );
}

/// The word "boundary" with a short vertical tick before the b.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 20});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Boundary',
    excludeSemantics: true,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size * .14,
            height: size * 1.15,
            decoration: BoxDecoration(
              color: context.c.accent,
              borderRadius: BorderRadius.circular(size * .07),
            ),
          ),
          SizedBox(width: size * .22),
          Text(
            'boundary',
            style: context.text.titleLarge!.copyWith(
              fontSize: size,
              letterSpacing: -.3,
            ),
          ),
        ],
      ),
    ),
  );
}

/// The brand motif: a number line that fills up to [value], with a tick at
/// [mark].
class MasteryBar extends StatelessWidget {
  const MasteryBar({
    super.key,
    required this.value,
    this.mark,
    this.color,
    this.height = 8,
    this.label,
    this.semantic = false,
  });
  final double value;
  final double? mark;
  final Color? color;
  final double height;
  final String? label;

  /// Whether [color] means something, so that the calm look keeps it.
  final bool semantic;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    value: '${(value * 100).round()}%',
    child: SizedBox(
      height: height + 8,
      width: double.infinity,
      child: Growing(
        value: value,
        builder: (context, value) => CustomPaint(
          painter: _BarPainter(
            value,
            mark,
            context.calm && !semantic
                ? context.c.primary
                : color ?? context.c.primary,
            context.c.ink.withValues(alpha: .13),
            context.c.ink,
            height,
          ),
        ),
      ),
    ),
  );
}

/// Moves to a new [value] smoothly. The first one shows at once.
class Growing extends StatelessWidget {
  const Growing({super.key, required this.value, required this.builder});
  final double value;
  final Widget Function(BuildContext context, double value) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: value.clamp(0, 1).toDouble()),
    duration: Duration(milliseconds: context.reduceMotion ? 0 : 500),
    curve: Curves.easeOutCubic,
    builder: (context, value, _) => builder(context, value),
  );
}

class _BarPainter extends CustomPainter {
  _BarPainter(
    this.value,
    this.mark,
    this.fill,
    this.track,
    this.tick,
    this.height,
  );
  final double value;
  final double? mark;
  final Color fill, track, tick;
  final double height;

  @override
  void paint(Canvas canvas, Size size) {
    final top = (size.height - height) / 2;
    final r = Radius.circular(height / 2);
    canvas.drawRRect(
      RRect.fromLTRBR(0, top, size.width, top + height, r),
      Paint()..color = track,
    );
    if (value > 0) {
      final w = max(height, size.width * value);
      canvas.drawRRect(
        RRect.fromLTRBR(0, top, w, top + height, r),
        Paint()..color = fill,
      );
    }
    if (mark != null) {
      final x = size.width * mark!;
      canvas.drawRect(
        Rect.fromLTRB(x - 1, 0, x + 1, size.height),
        Paint()..color = tick,
      );
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.value != value ||
      old.mark != mark ||
      old.fill != fill ||
      old.track != track;
}

class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    required this.child,
    this.size = 88,
    this.color,
    this.track,
  });
  final double value;

  /// Shrinks to fit inside the ring.
  final Widget child;
  final double size;
  final Color? color, track;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          child: Growing(
            value: value,
            builder: (context, value) => CircularProgressIndicator(
              value: value,
              strokeWidth: size * .09,
              strokeCap: StrokeCap.round,
              color: color ?? context.c.primary,
              backgroundColor: track ?? context.c.line,
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.all(size * .19),
          child: FittedBox(fit: BoxFit.scaleDown, child: child),
        ),
      ],
    ),
  );
}

/// The strongest card. One per screen at most: it holds what matters most
/// there. In the calm look it is not a card but simply the first thing.
class HeroSurface extends StatelessWidget {
  const HeroSurface({super.key, required this.child, this.value});
  final Widget child;

  /// Fills a bar, or a ruler in the calm look.
  final double? value;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (context.calm) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (value case final value?) ...[
            Ruler(value: value),
            const SizedBox(height: 24),
          ],
          child,
          const SizedBox(height: 8),
        ],
      );
    }
    return Container(
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: c.hero,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Color.lerp(c.hero, Colors.black, .3)!,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: FilledButtonTheme(
        data: FilledButtonThemeData(
          style: FilledButtonTheme.of(context).style!.copyWith(
            backgroundColor: WidgetStatePropertyAll(c.heroAction),
            foregroundColor: WidgetStatePropertyAll(c.onHeroAction),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            child,
            if (value case final value?) ...[
              const SizedBox(height: 14),
              HeroBar(value),
            ],
          ],
        ),
      ),
    );
  }
}

/// Yellow progress on a [HeroSurface].
class HeroBar extends StatelessWidget {
  const HeroBar(this.value, {super.key});
  final double value;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Growing(
      value: value,
      builder: (context, value) => CustomPaint(
        size: const Size.fromHeight(14),
        painter: _BarPainter(
          value,
          null,
          context.c.accent,
          context.c.onHero.withValues(alpha: .28),
          context.c.onHero,
          14,
        ),
      ),
    ),
  );
}

/// Forty steps that fill up to [value].
class Ruler extends StatelessWidget {
  const Ruler({super.key, required this.value});
  final double value;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Growing(
      value: value,
      builder: (context, value) => CustomPaint(
        size: const Size.fromHeight(22),
        painter: _RulerPainter(value, context.c.primary, context.c.line),
      ),
    ),
  );
}

/// A number that can be read from across the room, and what it means.
class BigNumber extends StatelessWidget {
  const BigNumber(this.number, this.what, {super.key});
  final String number, what;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          flex: 3,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              number,
              textScaler: TextScaler.noScaling,
              style: context.text.displaySmall!.copyWith(
                fontSize: 132,
                height: .92,
                letterSpacing: -5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          flex: 2,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              what,
              style: context.text.bodyLarge!.copyWith(
                fontSize: 19,
                height: 1.2,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Forty steps, like the forty questions of the exam.
class _RulerPainter extends CustomPainter {
  _RulerPainter(this.value, this.color, this.rest);
  final double value;
  final Color color, rest;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i <= 40; i++) {
      final x = 1 + (size.width - 2) * i / 40;
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x, size.height - (i % 10 == 0 ? 22 : 12)),
        Paint()
          ..strokeWidth = 2
          ..color = value > 0 && i <= value * 40 ? color : rest,
      );
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.value != value || old.color != color || old.rest != rest;
}

class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    this.label,
    required this.title,
    required this.detail,
    this.action,
    this.onAction,
    this.value,
    this.number,
    this.status,
  });
  final String? label;
  final String title;
  final String detail;
  final String? action;
  final VoidCallback? onAction;

  /// How far the bar is filled.
  final double? value;

  /// The same as a large number beside the title.
  final String? number;

  /// Short status at the end of the label's line.
  final String? status;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final small = context.text.labelMedium!.copyWith(
      color: c.onHeroMuted,
      fontWeight: FontWeight.w700,
      fontFeatures: tabular,
    );
    final calm = context.calm;
    return HeroSurface(
      value: calm ? null : value,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (calm && value != null) ...[
            if (number != null) ...[
              BigNumber(number!, status ?? ''),
              const SizedBox(height: 20),
            ],
            Ruler(value: value!),
            const SizedBox(height: 22),
          ],
          if (label != null) ...[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              children: [
                Text(label!, style: small),
                // The calm look has it beside the large number.
                if (status != null && !(calm && number != null))
                  Text(status!, style: small),
              ],
            ),
            const SizedBox(height: 6),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: context.text.headlineSmall!.copyWith(color: c.onHero),
                ),
              ),
              if (number != null && !calm) ...[
                const SizedBox(width: 16),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 104),
                  child: FittedBox(
                    child: Text(
                      number!,
                      style: context.text.displaySmall!.copyWith(
                        color: c.onHero,
                        height: 1,
                        fontFeatures: tabular,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            detail,
            style: context.text.bodyMedium!.copyWith(color: c.onHeroMuted),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    );
  }
}

/// Dims a brightly drawn scene in dark mode.
class SceneLight extends StatelessWidget {
  const SceneLight({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => context.c.isDark
      ? ColorFiltered(
          colorFilter: const ColorFilter.mode(
            Color(0xFFA9B2C8),
            BlendMode.modulate,
          ),
          child: child,
        )
      : child;
}

/// A chapter's number in its colour.
class ChapterBadge extends StatelessWidget {
  const ChapterBadge(this.chapter, {super.key});
  final int chapter;

  @override
  Widget build(BuildContext context) {
    final color = context.calm ? context.c.inkMuted : BColors.fill(chapter);
    return ExcludeSemantics(
      child: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: context.calm ? context.c.tint(color) : color,
          borderRadius: BorderRadius.circular(14),
        ),
        child: FittedBox(
          child: Text(
            '$chapter',
            style: context.text.titleLarge!.copyWith(
              color: context.calm ? context.c.ink : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color, this.icon});
  final String text;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.c.inkMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: context.c.tint(color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              text,
              style: context.text.labelSmall!.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.message,
    this.action,
    this.onAction,
  });
  final String title;
  final String? message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 120,
            child: ExcludeSemantics(child: MasteryBar(value: 0, mark: .65)),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: context.text.titleMedium,
            textAlign: TextAlign.center,
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              style: context.text.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    ),
  );
}

/// Inline notice: storage warning, timer warning, update notice.
class Notice extends StatelessWidget {
  const Notice(
    this.text, {
    super.key,
    this.color,
    this.icon = Icons.info_outline,
    this.action,
    this.onAction,
  });
  final String text;
  final Color? color;
  final IconData icon;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.c.primary;
    final button = action == null
        ? null
        : TextButton(onPressed: onAction, child: Text(action!));
    // Large text needs the full width.
    final below = MediaQuery.textScalerOf(context).scale(10) > 14;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        constraints: const BoxConstraints(minHeight: 48),
        decoration: BoxDecoration(
          color: context.c.tint(color),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(text, style: context.text.labelMedium),
                  ),
                ),
                if (!below) ?button,
              ],
            ),
            if (below) ?button,
          ],
        ),
      ),
    );
  }
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool danger = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: danger
                ? FilledButton.styleFrom(
                    backgroundColor: context.c.wrong,
                    foregroundColor: context.c.bg,
                  )
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

void toast(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));

/// Page transition: a short fade while the page moves up a little, or nothing under reduced motion.
Route<T> pageRoute<T>(BuildContext context, Widget page) => PageRouteBuilder<T>(
  pageBuilder: (_, _, _) => page,
  transitionDuration: Duration(milliseconds: context.reduceMotion ? 0 : 180),
  reverseTransitionDuration: Duration(
    milliseconds: context.reduceMotion ? 0 : 150,
  ),
  transitionsBuilder: (_, animation, _, child) => FadeTransition(
    opacity: animation,
    child: SlideTransition(
      position: Tween(
        begin: const Offset(0, .03),
        end: Offset.zero,
      ).chain(CurveTween(curve: Curves.easeOutCubic)).animate(animation),
      child: child,
    ),
  ),
);

Future<T?> push<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push(pageRoute<T>(context, page));

String percent(double v) => '${(v * 100).round()}%';

String plural(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : many ?? '${one}s'}';

String duration(int ms) {
  final m = ms ~/ 60000;
  if (m < 1) return '${ms ~/ 1000} s';
  if (m < 60) return '$m min';
  return '${m ~/ 60} h ${m % 60} min';
}

String clock(int ms) {
  final s = max(0, (ms / 1000).ceil());
  return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}
