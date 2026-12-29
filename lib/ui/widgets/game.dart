import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/games/game.dart';
import '../app_scope.dart';
import '../theme.dart';
import 'common.dart';

/// A friendly beetle. Looks away with crossed eyes once it is beaten.
class BugPicture extends StatelessWidget {
  const BugPicture({
    super.key,
    required this.color,
    this.size = 72,
    this.beaten = false,
    this.ink,
  });

  /// Lines and head. On a picture they do not follow the text colour.
  final Color? ink;
  final Color color;
  final double size;
  final bool beaten;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _BugPainter(
        color,
        ink == null ? context.c.surface : Colors.white,
        ink ?? context.c.ink,
        beaten,
      ),
    ),
  );
}

class _BugPainter extends CustomPainter {
  _BugPainter(this.color, this.light, this.ink, this.beaten);
  final Color color, light, ink;
  final bool beaten;

  @override
  void paint(Canvas canvas, Size size) => paintBug(
    canvas,
    size,
    color: color,
    light: light,
    ink: ink,
    beaten: beaten,
  );

  @override
  bool shouldRepaint(_BugPainter old) =>
      old.color != color || old.beaten != beaten || old.ink != ink;
}

void paintBug(
  Canvas canvas,
  Size size, {
  required Color color,
  required Color light,
  required Color ink,
  required bool beaten,
}) {
  canvas.scale(size.width / 100);
  final line = Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round;
  for (final side in [-1.0, 1.0]) {
    double x(double d) => 50 + side * d;
    for (final (y, foot) in [(50.0, 40.0), (64.0, 66.0), (76.0, 90.0)]) {
      canvas.drawPath(
        Path()
          ..moveTo(x(24), y)
          ..lineTo(x(38), (y + foot) / 2 - 3)
          ..lineTo(x(44), foot),
        line,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(x(8), 20)
        ..quadraticBezierTo(x(12), 7, x(22), 6),
      line,
    );
  }
  canvas.drawCircle(const Offset(50, 29), 17, Paint()..color = ink);
  final body = Rect.fromLTRB(20, 34, 80, 94);
  canvas.drawOval(body, Paint()..color = color);
  canvas.drawLine(
    const Offset(50, 36),
    const Offset(50, 93),
    line..strokeWidth = 3,
  );
  final spot = Paint()..color = light.withValues(alpha: .55);
  for (final side in [-1.0, 1.0]) {
    canvas.drawCircle(Offset(50 + side * 15, 56), 5, spot);
    canvas.drawCircle(Offset(50 + side * 13, 75), 4, spot);
    final eye = Offset(50 + side * 8, 25);
    if (beaten) {
      final cross = Paint()
        ..color = light
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(eye.translate(-3, -3), eye.translate(3, 3), cross);
      canvas.drawLine(eye.translate(-3, 3), eye.translate(3, -3), cross);
    } else {
      canvas.drawCircle(eye, 5, Paint()..color = light);
      canvas.drawCircle(eye.translate(0, 1), 2.4, Paint()..color = ink);
    }
  }
}

/// Three stars, filled up to [count]. With [pop] they arrive one by one.
class Stars extends StatelessWidget {
  const Stars(this.count, {super.key, this.size = 20, this.pop = false});
  final int count;
  final double size;
  final bool pop;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$count of 3 stars',
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(
        milliseconds: pop && count > 0 && !context.reduceMotion ? 1100 : 0,
      ),
      builder: (context, t, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Stack(
              children: [
                if (i < count)
                  Transform.scale(
                    scale: Interval(
                      i * .2,
                      i * .2 + .6,
                      curve: Curves.elasticOut,
                    ).transform(t),
                    child: Icon(
                      Icons.star_rounded,
                      size: size,
                      color: context.c.accent,
                    ),
                  ),
                Icon(
                  Icons.star_outline_rounded,
                  size: size,
                  color: i < count ? context.c.flag : context.c.inkMuted,
                ),
              ],
            ),
        ],
      ),
    ),
  );
}

/// Confetti that falls once over [child]. Nothing under reduced motion.
class Celebration extends StatelessWidget {
  const Celebration({super.key, required this.on, required this.child});
  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!on || context.reduceMotion) return child;
    final colors = [context.c.accent, ...context.c.chapters];
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 2400),
                builder: (context, t, _) =>
                    CustomPaint(painter: _ConfettiPainter(t, colors)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, this.colors);
  final double t;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final random = Random(7);
    for (var i = 0; i < 70; i++) {
      final x = random.nextDouble(), delay = random.nextDouble() * .35;
      final speed = .8 + random.nextDouble() * .6;
      final turn = random.nextDouble() * 6;
      final own = t - delay;
      if (own <= 0) continue;
      canvas
        ..save()
        ..translate(
          size.width * x + sin(own * 9 + turn) * 14,
          -20 + size.height * own * speed * 1.4,
        )
        ..rotate(turn + own * 8)
        ..drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-4, -6, 8, 12),
            const Radius.circular(2),
          ),
          Paint()
            ..color = colors[i % colors.length].withValues(
              alpha: ((1 - t) * 3).clamp(0, 1),
            ),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

/// Points won since [before], and a new rank if there is one.
class PointsWon extends StatelessWidget {
  const PointsWon({super.key, required this.before});
  final Rank before;

  @override
  Widget build(BuildContext context) {
    final rank = AppScope.of(context).rank;
    final won = rank.points - before.points;
    if (won <= 0) return const SizedBox.shrink();
    final up = rank.level > before.level;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Notice(
        up
            ? '+$won points. New rank: ${rank.title}!'
            : '+$won points'
                  '${rank.nextTitle == null ? '' : '. ${rank.toNext} more to ${rank.nextTitle}'}',
        icon: up ? Icons.military_tech : Icons.add_circle_outline,
      ),
    );
  }
}

/// The last screen of a mini-game.
class GameEnd extends StatelessWidget {
  const GameEnd({
    super.key,
    required this.title,
    required this.right,
    required this.total,
    required this.what,
    required this.before,
    required this.onAgain,
    this.children = const [],
  });
  final String title;
  final int right, total;

  /// What was counted, such as "cards".
  final String what;
  final Rank before;
  final VoidCallback onAgain;
  final List<Widget> children;

  /// The fewest right answers that give more stars than this time.
  int get _nextStar {
    var n = right + 1;
    while (starsFor(n, total) <= starsFor(right, total)) {
      n++;
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    final stars = starsFor(right, total);
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, title: Text(title)),
      body: Celebration(
        on: stars == 3,
        child: PageBody(
          children: [
            const SizedBox(height: 16),
            Center(
              child: BugPicture(
                color: context.c.chapter(4),
                size: 104,
                beaten: stars > 0,
              ),
            ),
            const SizedBox(height: 12),
            Center(child: Stars(stars, size: 56, pop: true)),
            const SizedBox(height: 12),
            Text(
              switch (stars) {
                3 => 'Perfect!',
                2 => 'Great work',
                1 => 'Good, you passed',
                _ => 'Not yet. Try again',
              },
              textAlign: TextAlign.center,
              style: context.text.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              '$right of $total $what right',
              textAlign: TextAlign.center,
              style: context.text.bodyMedium,
            ),
            if (stars < 3)
              Text(
                '$_nextStar right gets you ${plural(starsFor(_nextStar, total), 'star')}',
                textAlign: TextAlign.center,
                style: context.text.bodySmall,
              ),
            PointsWon(before: before),
            ...children,
          ],
        ),
      ),
      bottomNavigationBar: ActionBar(
        children: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
          FilledButton(onPressed: onAgain, child: const Text('Play again')),
        ],
      ),
    );
  }
}

/// Right or wrong, and why.
class Verdict extends StatelessWidget {
  const Verdict({super.key, required this.right, required this.lines});
  final bool right;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final color = right ? context.c.correct : context.c.wrong;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.c.tint(color),
          border: Border.all(color: color, width: 1.5),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(right ? Icons.check_circle : Icons.cancel, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    right ? 'Right!' : 'Not quite',
                    style: context.text.titleMedium,
                  ),
                ),
              ],
            ),
            for (final l in lines) ...[
              const SizedBox(height: 6),
              Text(l, style: context.text.bodyMedium!.copyWith(fontSize: 15)),
            ],
          ],
        ),
      ),
    );
  }
}

void gameFeedback(BuildContext context, {required bool right}) {
  if (!AppScope.read(context).settings.soundAndHaptics) return;
  SystemSound.play(SystemSoundType.click);
  right ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact();
}

/// The road between two stops of the map. [from], [at] and [to] are the middle
/// of the stop before, this one and the next; null where the road ends.
class RoadPainter extends CustomPainter {
  RoadPainter(this.from, this.at, this.to, this.color);
  final double? from, to;
  final double at;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    final mid = size.height / 2;
    if (from case final from?) {
      canvas.drawPath(
        Path()
          ..moveTo((from + at) / 2, 0)
          ..quadraticBezierTo(at, min(12, mid / 2), at, mid),
        paint,
      );
    }
    if (to case final to?) {
      canvas.drawPath(
        Path()
          ..moveTo(at, mid)
          ..quadraticBezierTo(
            at,
            size.height - min(12, mid / 2),
            (at + to) / 2,
            size.height,
          ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(RoadPainter old) =>
      old.from != from || old.at != at || old.to != to || old.color != color;
}

/// What every mini-game does: rounds that are right or wrong, a result that is
/// saved after the last one, and an end screen.
mixin GameRounds<T extends StatefulWidget> on State<T> {
  final _watch = Stopwatch()..start();
  final scroll = ScrollController();
  final verdictKey = GlobalKey();
  final results = <bool>[];
  late final Rank before;
  int index = 0;

  String get gameId;
  String get gameTitle;
  int get roundCount;

  /// The same level again, with new rounds.
  Widget again();

  /// True once this round was answered.
  bool get checked => results.length > index;
  bool get isOver => index == roundCount;
  bool get isLast => results.length == roundCount;

  @override
  void initState() {
    super.initState();
    before = AppScope.read(context).rank;
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void answer(bool right) {
    if (checked || isOver) return;
    gameFeedback(context, right: right);
    setState(() => results.add(right));
    if (isLast) _save();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = verdictKey.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: .5,
        duration: Duration(milliseconds: context.reduceMotion ? 0 : 200),
      );
    });
  }

  void nextRound() {
    setState(() => index++);
    if (!isOver && scroll.hasClients) scroll.jumpTo(0);
  }

  /// Ends the game now. What was not answered counts as wrong.
  void endGame() {
    if (isOver) return;
    final open = !isLast;
    setState(() {
      while (results.length < roundCount) {
        results.add(false);
      }
      index = roundCount;
    });
    if (open) _save();
  }

  void _save() => AppScope.read(context).recordGame(
    gameId,
    results.where((r) => r).length,
    roundCount,
    _watch.elapsedMilliseconds,
  );

  Widget end(String what, {List<Widget> children = const []}) => GameEnd(
    title: gameTitle,
    right: results.where((r) => r).length,
    total: roundCount,
    what: what,
    before: before,
    onAgain: () =>
        Navigator.pushReplacement(context, pageRoute<void>(context, again())),
    children: children,
  );

  AppBar gameBar(String what, {List<Widget>? actions}) => AppBar(
    leading: IconButton(
      icon: const Icon(Icons.close),
      tooltip: 'Leave game',
      onPressed: () => Navigator.maybePop(context),
    ),
    title: Text(
      '$what ${index + 1} of $roundCount',
      style: context.text.titleMedium,
    ),
    actions: actions,
  );

  Widget nextButton(String what) => FilledButton(
    onPressed: nextRound,
    child: Text(isLast ? 'See result' : 'Next $what'),
  );
}

/// A small table with a first column of names. Scrolls sideways if it must.
class GameTable extends StatelessWidget {
  const GameTable({super.key, required this.head, required this.rows});
  final List<String> head;
  final List<GameRow> rows;

  @override
  Widget build(BuildContext context) {
    final line = BorderSide(color: context.c.line);
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: box.maxWidth),
          child: Table(
            // Without a flex: it would make all columns as wide as the widest.
            defaultColumnWidth: const IntrinsicColumnWidth(),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: TableBorder(horizontalInside: line, bottom: line),
            children: [
              TableRow(
                children: [
                  for (final (i, h) in head.indexed)
                    _cell(
                      Text(
                        h,
                        textAlign: i == 0 ? TextAlign.start : TextAlign.center,
                        style: context.text.labelSmall!.copyWith(
                          color: context.c.inkMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              for (final r in rows)
                TableRow(
                  decoration: BoxDecoration(
                    color: r.marked ? context.c.tint(context.c.primary) : null,
                  ),
                  children: [
                    _cell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 150),
                        child: Text(r.name, style: context.text.labelMedium),
                      ),
                    ),
                    for (final c in r.cells) _cell(Center(child: c)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
    child: child,
  );
}

class GameRow {
  const GameRow(this.name, this.cells, {this.marked = false});
  final String name;
  final List<Widget> cells;
  final bool marked;
}
