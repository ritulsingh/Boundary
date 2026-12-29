import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../logic/games/game.dart';
import '../../logic/models.dart';
import '../app_scope.dart';
import '../screens/briefing.dart';
import '../screens/lesson.dart';
import '../theme.dart';
import 'buddy.dart';
import 'common.dart';
import 'game.dart';

/// One chapter as a road: a stop for each lesson, the boss at its end.
class WorldMap extends StatefulWidget {
  const WorldMap({super.key, this.nextKey, this.stopKey});

  /// Marks the sign beside the next lesson.
  final Key? nextKey;

  /// Marks the stop of the next lesson.
  final Key? stopKey;

  @override
  State<WorldMap> createState() => _WorldMapState();
}

class _WorldMapState extends State<WorldMap> {
  /// The world picked by hand, and the next lesson at that time. Finishing it
  /// leads back to where the agent is.
  (int, String?)? _picked;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final next = state.nextLesson;
    final chapters = state.bank.chapters;
    final here = next?.chapter ?? chapters.last.id;
    final id = _picked != null && _picked!.$2 == next?.topic
        ? _picked!.$1
        : here;
    final chapter = state.bank.chapter(id);
    void go(int to) => setState(() => _picked = (to, next?.topic));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter, 8, gutter, 0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720 - 2 * gutter),
            child: _WorldSign(
              chapter: chapter,
              onBack: id == chapters.first.id ? null : () => go(id - 1),
              onNext: id == chapters.last.id ? null : () => go(id + 1),
            ),
          ),
        ),
        _Scene(
          key: ValueKey(id),
          chapter: chapter,
          next: next,
          nextKey: widget.nextKey,
          stopKey: widget.stopKey,
        ),
      ],
    );
  }
}

/// The world's name and how much of it is done.
class _WorldSign extends StatelessWidget {
  const _WorldSign({
    required this.chapter,
    required this.onBack,
    required this.onNext,
  });
  final Chapter chapter;
  final VoidCallback? onBack, onNext;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final done = chapter.topics.where((t) => state.isRead(t.id)).length;
    final small = context.text.labelMedium!.copyWith(
      color: c.onHeroMuted,
      fontWeight: FontWeight.w800,
    );
    Widget arrow(IconData icon, String tooltip, VoidCallback? onTap) =>
        IconButton(
          onPressed: onTap,
          tooltip: tooltip,
          icon: Icon(icon),
          color: c.onHero,
          disabledColor: c.onHero.withValues(alpha: .3),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 16),
      decoration: BoxDecoration(
        color: c.hero,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Color.lerp(c.hero, Colors.black, .3)!,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              arrow(Icons.chevron_left, 'Previous world', onBack),
              Expanded(
                child: Column(
                  children: [
                    Text('World ${chapter.id}', style: small),
                    Text(
                      chapter.title,
                      textAlign: TextAlign.center,
                      style: context.text.titleLarge!.copyWith(
                        color: c.onHero,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
              arrow(Icons.chevron_right, 'Next world', onNext),
            ],
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(child: HeroBar(done / chapter.topics.length)),
                const SizedBox(width: 12),
                Text(
                  '$done of ${chapter.topics.length}',
                  semanticsLabel:
                      '$done of ${chapter.topics.length} lessons done',
                  style: small.copyWith(fontFeatures: tabular),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Scene extends StatelessWidget {
  const _Scene({
    super.key,
    required this.chapter,
    required this.next,
    required this.nextKey,
    required this.stopKey,
  });
  final Chapter chapter;
  final Lesson? next;
  final Key? nextKey, stopKey;

  static const _step = 92.0, _foot = 62.0, _head = 74.0;

  /// Where the stops are across the road, from the first lesson up.
  static const _across = [.28, .62, .74, .4, .27, .6];

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final m = MapColors.of(c.isDark);
    final count = chapter.topics.length + 1;
    final height = _foot + _step * (count - 1) + _head;
    return LayoutBuilder(
      builder: (context, box) {
        // On a wide screen the road stays in the middle of the land.
        final road = min(box.maxWidth, 520.0);
        final left = (box.maxWidth - road) / 2;
        Offset at(int i) => Offset(
          left + road * _across[i % _across.length],
          height - _foot - _step * i,
        );
        Widget stop(int i, double size, Widget child) => Positioned(
          left: at(i).dx - size / 2,
          top: at(i).dy - size / 2,
          child: child,
        );
        final here = chapter.topics.indexWhere((t) => t.id == next?.topic);
        return SizedBox(
          height: height,
          child: Stack(
            children: [
              Positioned.fill(
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: _LandPainter(m, [
                      for (var i = 0; i < count; i++) at(i),
                    ], c.isDark),
                  ),
                ),
              ),
              for (final (i, t) in chapter.topics.indexed)
                () {
                  final read = state.isRead(t.id);
                  final now = i == here;
                  final size = now ? 82.0 : 62.0;
                  return stop(
                    i,
                    size,
                    _Stop(
                      key: now ? stopKey : null,
                      size: size,
                      label:
                          'Lesson ${t.id} ${t.title}, ${read
                              ? 'done'
                              : now
                              ? 'your next lesson'
                              : 'not read yet'}',
                      color: now
                          ? c.hero
                          : read
                          ? c.accent
                          : m.stop,
                      onTap: () =>
                          push<void>(context, LessonScreen(topic: t.id)),
                      child: Icon(
                        now
                            ? Icons.play_arrow_rounded
                            : read
                            ? Icons.check_rounded
                            : Icons.menu_book_rounded,
                        size: now
                            ? 50
                            : read
                            ? 38
                            : 28,
                        color: now
                            ? c.onHero
                            : read
                            ? const Color(0xFF5B3F00)
                            : m.onStop,
                      ),
                    ),
                  );
                }(),
              stop(count - 1, 86, _boss(context)),
              if (here >= 0) ..._sign(context, at(here), road, left, here),
            ],
          ),
        );
      },
    );
  }

  Widget _boss(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final m = MapColors.of(c.isDark);
    final lessons = state.lessonsLeftIn(chapter.id);
    final stars = state.game(bossId(chapter.id))?.stars ?? 0;
    final name = bossNames[chapter.id]!;
    return _Stop(
      size: 86,
      label:
          'Boss: $name, ${lessons > 0
              ? 'locked'
              : stars > 0
              ? 'beaten'
              : 'ready to fight'}',
      color: lessons > 0 ? m.stop : m.boss,
      onTap: () => lessons > 0
          ? toast(
              context,
              'Read ${plural(lessons, 'more lesson')} in this world to fight the $name',
            )
          : push<void>(context, BriefingScreen(chapter: chapter.id)),
      child: Stack(
        alignment: Alignment.center,
        children: [
          BugPicture(
            color: BColors.fills[3],
            size: 62,
            beaten: stars > 0,
            ink: const Color(0xFF3A0A20),
          ),
          if (lessons > 0)
            Align(
              alignment: const Alignment(.8, .9),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: c.surface,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.lock_rounded, size: 18, color: c.inkMuted),
              ),
            ),
        ],
      ),
    );
  }

  /// The agent on one side of the next stop, its name on the other.
  List<Widget> _sign(
    BuildContext context,
    Offset at,
    double road,
    double left,
    int here,
  ) {
    final onLeft = at.dx - left > road / 2;
    const gap = 52.0;
    final topic = chapter.topics[here];
    return [
      Positioned(
        top: at.dy - 34,
        left: onLeft ? at.dx + 40 : at.dx - 40 - 50,
        child: const IgnorePointer(child: Buddy(width: 50)),
      ),
      Positioned(
        left: onLeft ? left + 14 : at.dx + gap,
        width: onLeft
            ? at.dx - gap - left - 14
            : left + road - at.dx - gap - 14,
        top: at.dy - 80,
        height: 160,
        child: Align(
          alignment: onLeft ? Alignment.centerRight : Alignment.centerLeft,
          // The same lesson is in the plan below in any text size.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.15,
            child: Material(
              key: nextKey,
              color: context.c.surface,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: MergeSemantics(
                child: Semantics(
                  button: true,
                  child: InkWell(
                    onTap: () =>
                        push<void>(context, LessonScreen(topic: topic.id)),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Next, ${next!.minutes} min',
                            style: context.text.bodySmall,
                          ),
                          Text(
                            '${topic.id} ${topic.title}',
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.titleMedium!.copyWith(
                              fontSize: 17,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

/// A round button with a thick lower edge.
class _Stop extends StatelessWidget {
  const _Stop({
    super.key,
    required this.size,
    required this.label,
    required this.color,
    required this.onTap,
    required this.child,
  });
  final double size;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    onTap: onTap,
    excludeSemantics: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color.lerp(color, const Color(0xFF1C2454), .28)!,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Material(
        color: color,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Center(child: child),
          ),
        ),
      ),
    ),
  );
}

/// Hills, sky and the road through all [stops].
class _LandPainter extends CustomPainter {
  _LandPainter(this.m, this.stops, this.dark);
  final MapColors m;
  final List<Offset> stops;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.clipRect(Offset.zero & size);
    final air = Paint()..color = m.cloud;
    if (dark) {
      for (final (x, y, r) in const [
        (.1, 22.0, 1.6),
        (.3, 48.0, 1.2),
        (.82, 30.0, 1.8),
        (.92, 74.0, 1.4),
        (.07, 88.0, 1.4),
        (.42, 16.0, 1.2),
      ]) {
        canvas.drawCircle(Offset(w * x, y), r, air);
      }
    } else {
      for (final (x, y) in const [(.8, 34.0), (.06, 60.0)]) {
        final o = Offset(w * x, y);
        canvas.drawPath(
          Path()
            ..addOval(Rect.fromCircle(center: o, radius: 14))
            ..addOval(Rect.fromCircle(center: o.translate(19, -7), radius: 19))
            ..addOval(Rect.fromCircle(center: o.translate(40, 0), radius: 14))
            ..addRect(Rect.fromLTRB(o.dx, o.dy, o.dx + 40, o.dy + 14)),
          air,
        );
      }
    }
    for (final (top, color) in [
      (86.0, m.far),
      (max(150.0, h * .42), m.middle),
      (max(210.0, h * .74), m.near),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(0, top + 18)
          ..cubicTo(w * .25, top - 40, w * .42, top + 26, w * .64, top - 8)
          ..cubicTo(w * .8, top - 32, w * .92, top - 22, w, top - 14)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        Paint()..color = color,
      );
    }
    final road = Path()..moveTo(stops.first.dx - 46, h + 20);
    road.quadraticBezierTo(
      stops.first.dx - 34,
      stops.first.dy + 20,
      stops.first.dx,
      stops.first.dy,
    );
    for (var i = 1; i < stops.length; i++) {
      final a = stops[i - 1], b = stops[i];
      final bend = (a.dy - b.dy) * .55;
      road.cubicTo(a.dx, a.dy - bend, b.dx, b.dy + bend, b.dx, b.dy);
    }
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      road,
      pen
        ..color = m.road
        ..strokeWidth = 26,
    );
    pen
      ..color = const Color(0xFFFFCB3D)
      ..strokeWidth = 4;
    for (final part in road.computeMetrics()) {
      for (var d = 6.0; d < part.length; d += 16) {
        canvas.drawPath(part.extractPath(d, d + 2), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_LandPainter old) =>
      old.m != m || old.stops.first != stops.first || old.dark != dark;
}
