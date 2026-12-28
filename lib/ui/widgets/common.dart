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
  const ActionBar({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    decoration: BoxDecoration(
      color: context.c.surface,
      border: Border(top: BorderSide(color: context.c.line)),
    ),
    child: SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: gutter,
              vertical: 10,
            ),
            child: Row(
              children: [
                for (final (i, w) in children.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(child: w),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: context.c.surface,
      elevation: 1.5,
      shadowColor: context.c.ink.withValues(alpha: .25),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: context.c.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : MergeSemantics(
              child: Semantics(
                button: true,
                child: InkWell(
                  onTap: onTap,
                  child: Padding(padding: padding, child: child),
                ),
              ),
            ),
    ),
  );
}

/// Icon in a soft square, used to start a row.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.color});
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.c.primary;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: context.c.tint(color),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: color, size: 22),
    );
  }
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
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    padding: const EdgeInsets.all(14),
    child: Row(
      children: [
        IconBadge(icon, color: color),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: context.text.titleSmall!.copyWith(fontSize: 16),
              ),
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
    padding: const EdgeInsets.only(top: 20, bottom: 10),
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
  });
  final double value;
  final double? mark;
  final Color? color;
  final double height;
  final String? label;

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
            color ?? context.c.primary,
            context.c.line,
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

/// The pale blue card. One per screen at most: it holds what matters most there.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    this.label,
    required this.title,
    required this.detail,
    this.action,
    this.onAction,
    this.ring,
    this.ringText,
    this.steps,
    this.stepsDone = 0,
  });
  final String? label;
  final String title;
  final String detail;
  final String? action;
  final VoidCallback? onAction;
  final double? ring;
  final String? ringText;

  /// Shown as short marks beside the label, filled for [stepsDone] of them.
  final int? steps;
  final int stepsDone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.hero,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (label != null) ...[
                      Row(
                        children: [
                          Container(
                            width: 4,
                            height: 16,
                            decoration: BoxDecoration(
                              color: c.accent,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              label!,
                              style: context.text.labelMedium!.copyWith(
                                color: c.onHeroMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (steps case final steps?)
                            Semantics(
                              label: '$stepsDone of $steps done today',
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var i = 0; i < steps; i++)
                                    Container(
                                      width: 22,
                                      height: 8,
                                      margin: const EdgeInsets.only(left: 5),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(4),
                                        color: i < stepsDone
                                            ? c.correct
                                            : c.onHero.withValues(alpha: .16),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      title,
                      style: context.text.headlineSmall!.copyWith(
                        color: c.onHero,
                        fontSize: 24,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      detail,
                      style: context.text.bodyMedium!.copyWith(
                        color: c.onHeroMuted,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
              if (ring != null) ...[
                const SizedBox(width: 16),
                ProgressRing(
                  value: ring!,
                  size: 84,
                  track: c.onHero.withValues(alpha: .14),
                  child: Text(
                    ringText ?? '',
                    style: context.text.titleLarge!.copyWith(
                      color: c.onHero,
                      fontFeatures: tabular,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (action != null) ...[
            const SizedBox(height: 18),
            FilledButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    );
  }
}

/// A chapter's number in its colour.
class ChapterBadge extends StatelessWidget {
  const ChapterBadge(this.chapter, {super.key});
  final int chapter;

  @override
  Widget build(BuildContext context) {
    final color = context.c.chapter(chapter);
    return ExcludeSemantics(
      child: Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: context.c.tint(color),
          borderRadius: BorderRadius.circular(12),
        ),
        child: FittedBox(
          child: Text(
            '$chapter',
            style: context.text.titleLarge!.copyWith(color: color),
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
        border: Border.all(color: color.withValues(alpha: .5)),
        borderRadius: BorderRadius.circular(8),
        color: context.c.surface,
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
          border: Border.all(color: color.withValues(alpha: .5)),
          borderRadius: BorderRadius.circular(10),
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
