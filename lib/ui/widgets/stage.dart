import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../logic/models.dart';
import '../theme.dart';
import 'game.dart';
import 'hero.dart';

const stageSize = Size(340, 230);

/// Draws one [Scene] of an explainer. [t] runs from 0 to 1, and at 1 the
/// picture is complete. See content/README.md for the kinds of scenes.
class StagePainter extends CustomPainter {
  StagePainter(this.scene, this.t, this.c, this.font, {this.tooSmall});
  final Scene scene;
  final double t;
  final BColors c;
  final TextStyle font;

  /// Collects texts that do not fit at a readable size, for the tests.
  final List<String>? tooSmall;

  late Canvas _canvas;

  @override
  bool shouldRepaint(StagePainter old) =>
      old.scene != scene || old.t != t || old.c != c;

  @override
  void paint(Canvas canvas, Size size) {
    _canvas = canvas;
    canvas
      ..save()
      ..scale(size.width / stageSize.width);
    final parts = scene.source.split(' ; ');
    final items = parts.first.split(' | ');
    switch (scene.kind) {
      case 'chain':
        _chain(items, bug: false);
      case 'bug':
        _chain(items, bug: true);
      case 'line':
        _line(items, parts[1].split(' '));
      case 'table':
        _table(items);
      case 'states':
        _states(items, parts[1].split(' | '));
      case 'pyramid':
        _pyramid(items);
      case 'grid':
        _grid(items);
      case 'code':
        _code(parts.first.split(','), parts[1].split(' | '));
      case 'sum':
        _sum(items);
      case 'cards':
        _cards(items);
      case 'versus':
        _versus(items);
      case 'talk':
        _talk(items);
      case 'bars':
        _bars(items);
      case 'hunt':
        _hunt(items.first);
      default:
        throw FormatException('Unknown scene "${scene.kind}"');
    }
    canvas.restore();
  }

  // ---- Helpers ----

  double _seg(double from, double to, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((t - from) / (to - from)).clamp(0, 1));

  /// How far item [i] of [n] has arrived. They come one after the other.
  double _turn(int i, int n) => _seg(.85 * i / n, .85 * i / n + .15 + .3 / n);

  Paint _fill(Color color, [double alpha = 1]) =>
      Paint()..color = color.withValues(alpha: color.a * alpha);

  Paint _stroke(Color color, double width, [double alpha = 1]) => Paint()
    ..color = color.withValues(alpha: color.a * alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static (String, String?) _named(String s) {
    final at = s.indexOf(': ');
    return at < 0 ? (s, null) : (s.substring(0, at), s.substring(at + 2));
  }

  /// Writes [text] into [box], smaller if it needs to be.
  void _text(
    String text,
    Rect box, {
    double size = 14,
    Color? color,
    bool bold = false,
    double alpha = 1,
    TextAlign align = TextAlign.center,
  }) {
    if (alpha <= 0) return;
    final ink = color ?? c.ink;
    late TextPainter p;
    var s = size;
    for (; ; s -= .5) {
      p = TextPainter(
        text: TextSpan(
          text: text,
          style: font.copyWith(
            fontSize: s,
            height: 1.2,
            letterSpacing: 0,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            color: ink.withValues(alpha: ink.a * alpha),
          ),
        ),
        textAlign: align,
        textDirection: TextDirection.ltr,
      )..layout();
      // Measured before wrapping, or long words would count as breakable.
      final word = p.minIntrinsicWidth;
      p.layout(maxWidth: box.width);
      final fits = p.height <= box.height + .5 && word <= box.width;
      if (fits || s <= 7) break;
    }
    if (s < 11) tooSmall?.add('$text ($s)');
    p.paint(
      _canvas,
      Offset(
        align == TextAlign.center ? box.center.dx - p.width / 2 : box.left,
        box.center.dy - p.height / 2,
      ),
    );
    p.dispose();
  }

  void _panel(Rect r, Color tone, double alpha, {bool strong = false}) {
    final shape = RRect.fromRectAndRadius(r, const Radius.circular(12));
    _canvas
      ..drawRRect(shape, _fill(c.surface, alpha))
      ..drawRRect(shape, _fill(c.tint(tone), alpha))
      ..drawRRect(
        shape,
        _stroke(tone, strong ? 2.5 : 1, strong ? alpha : alpha * .4),
      );
  }

  /// "Name: detail" inside a panel.
  void _named2(
    Rect r,
    String item,
    Color tone,
    double alpha, {
    double size = 14,
  }) {
    final (name, detail) = _named(item);
    final inner = r.deflate(7);
    if (detail == null || r.height < 50) {
      _text(
        item,
        inner,
        size: detail == null ? size : 13,
        color: tone,
        bold: true,
        alpha: alpha,
      );
      return;
    }
    final split = inner.top + inner.height * .42;
    _text(
      name,
      Rect.fromLTRB(inner.left, inner.top, inner.right, split),
      size: size,
      color: tone,
      bold: true,
      alpha: alpha,
    );
    _text(
      detail,
      Rect.fromLTRB(inner.left, split + 2, inner.right, inner.bottom),
      size: size - 1,
      alpha: alpha,
    );
  }

  void _arrow(Offset a, Offset b, double grow, Color color) {
    if (grow <= 0) return;
    final end = Offset.lerp(a, b, grow)!;
    final angle = (b - a).direction;
    _canvas.drawLine(a, end, _stroke(color, 2.5));
    for (final side in [-2.5, 2.5]) {
      _canvas.drawLine(
        end,
        end + Offset.fromDirection(angle + side, 7),
        _stroke(color, 2.5),
      );
    }
  }

  void _bug(Offset center, double size, {bool beaten = false}) {
    if (size <= 0) return;
    _canvas
      ..save()
      ..translate(center.dx - size / 2, center.dy - size / 2);
    paintBug(
      _canvas,
      Size.square(size),
      color: c.chapter(4),
      light: Colors.white,
      ink: const Color(0xFF2A2E3B),
      beaten: beaten,
    );
    _canvas.restore();
  }

  void _ball(Offset at, [double r = 9]) => _canvas
    ..drawCircle(at, r, _fill(c.accent))
    ..drawCircle(at, r, _stroke(c.onAccent, 2));

  void _mark(Offset at, bool good, double alpha, [double r = 10]) {
    if (alpha <= 0) return;
    _canvas.drawCircle(at, r * alpha, _fill(good ? c.correct : c.wrong));
    final pen = _stroke(c.surface, 2.4, alpha);
    final k = r * .4;
    if (good) {
      _canvas.drawPath(
        Path()
          ..moveTo(at.dx - k, at.dy)
          ..lineTo(at.dx - k * .2, at.dy + k * .8)
          ..lineTo(at.dx + k * 1.1, at.dy - k * .8),
        pen,
      );
    } else {
      _canvas
        ..drawLine(at.translate(-k, -k), at.translate(k, k), pen)
        ..drawLine(at.translate(-k, k), at.translate(k, -k), pen);
    }
  }

  // ---- Scenes ----

  /// Steps with a ball that moves along them. With [bug] a bug makes the way
  /// and grows. Up to three steps stand side by side, more stand in a list.
  void _chain(List<String> items, {required bool bug}) {
    final n = items.length;
    // Where the traveller is, counted in steps.
    final at = _seg(.05, .95, Curves.linear) * (n - 1);
    final step = at.floor().clamp(0, n - 1);
    final walk = Curves.easeInOut.transform(
      ((at - step) * 1.8 - .8).clamp(0, 1),
    );
    final here = min(step + walk, n - 1.0);
    double seen(int i) => (here - i + 1).clamp(0.0, 1.0);

    if (n <= 3) {
      const gap = 24.0;
      final w = (340 - 16 - (n - 1) * gap) / n;
      Rect box(int i) => Rect.fromLTWH(8 + i * (w + gap), 86, w, 112);
      for (var i = 0; i < n; i++) {
        final a = seen(i);
        if (i > 0) {
          _arrow(
            Offset(box(i - 1).right + 4, 142),
            Offset(box(i).left - 4, 142),
            a,
            c.inkMuted,
          );
        }
        _panel(box(i), c.chapter(i + 1), a, strong: here.round() == i);
        _named2(box(i), items[i], c.chapter(i + 1), a);
      }
      final x = box(0).center.dx + here * (w + gap);
      final hop = sin((here % 1) * pi) * 18;
      if (bug) {
        _bug(Offset(x, 54 - hop), 34 + 26 * here / max(1, n - 1));
      } else {
        _ball(Offset(x, 66 - hop), 11);
      }
      return;
    }
    final h = 226 / n;
    for (var i = 0; i < n; i++) {
      final a = seen(i), tone = c.chapter(i % 6 + 1);
      final r = Rect.fromLTWH(44, 2 + i * h, 288, h - 7);
      if (i > 0) {
        _canvas.drawLine(
          Offset(22, 2 + (i - .5) * h),
          Offset(22, 2 + (i - .5 + a) * h),
          _stroke(c.line, 4, a),
        );
      }
      _panel(r, tone, a, strong: here.round() == i);
      final (name, detail) = _named(items[i]);
      final split = detail == null ? r.right - 8 : r.left + 116;
      _text(
        name,
        Rect.fromLTRB(r.left + 10, r.top, split, r.bottom),
        color: tone,
        bold: true,
        alpha: a,
        align: TextAlign.left,
      );
      if (detail != null) {
        _text(
          detail,
          Rect.fromLTRB(split + 6, r.top, r.right - 8, r.bottom),
          size: 13,
          alpha: a,
          align: TextAlign.left,
        );
      }
    }
    final p = Offset(22, 2 + (here + .5) * h - 3);
    bug ? _bug(p, 24 + 14 * here / (n - 1)) : _ball(p);
  }

  /// Partitions such as "+Child=0..12", and test values that drop on them.
  void _line(List<String> zones, List<String> values) {
    final w = 324 / zones.length;
    final parsed = [
      for (final z in zones)
        () {
          final [name, range] = z.substring(1).split('=');
          final [lo, hi] = range.split('..').map(int.parse).toList();
          return (good: z[0] == '+', name: name, lo: lo, hi: hi);
        }(),
    ];
    for (final (i, z) in parsed.indexed) {
      final a = _seg(i * .1, i * .1 + .2);
      final tone = z.good ? c.correct : c.wrong;
      final r = Rect.fromLTWH(8 + i * w + 2, 118, w - 4, 46);
      _panel(r, tone, a);
      _text(z.name, r.deflate(5), color: tone, bold: true, alpha: a);
    }
    double? before;
    for (final (i, v) in values.indexed) {
      final n = int.parse(v);
      final at = parsed.indexWhere((z) => n >= z.lo && n <= z.hi);
      final z = parsed[at];
      final span = max(1, z.hi - z.lo);
      final x = 8 + at * w + 2 + 17 + (w - 38) * (n - z.lo) / span;
      if (before != null && x - before < 32) tooSmall?.add('$v is too close');
      before = x;
      final start = .4 + .5 * i / values.length;
      final a = _seg(start, start + .12);
      final drop = _seg(start, start + .16, Curves.bounceOut);
      if (a <= 0) continue;
      final y = 40 + 40 * drop;
      _canvas.drawLine(Offset(x, y + 14), Offset(x, 116), _stroke(c.ink, 2, a));
      _canvas.drawCircle(Offset(x, y), 16, _fill(c.accent, a));
      _text(
        v,
        Rect.fromCenter(center: Offset(x, y), width: 28, height: 20),
        color: c.onAccent,
        bold: true,
        alpha: a,
      );
      _mark(Offset(x, 186), z.good, _seg(start + .1, start + .2));
    }
  }

  /// Rows such as "Member: Y Y N N". The last row holds the results.
  void _table(List<String> rows) {
    final cells = [
      for (final r in rows)
        () {
          final (name, values) = _named(r);
          return (name, values!.split(' '));
        }(),
    ];
    final n = cells.first.$2.length;
    const left = 104.0;
    final w = (332 - left) / n, h = min(50.0, 200 / (rows.length + .7));
    final top = (230 - h * (rows.length + .7)) / 2;
    for (var k = 0; k < n; k++) {
      final a = _turn(k + 1, n + 1);
      _text(
        '${k + 1}',
        Rect.fromLTWH(left + k * w, top, w, h * .7),
        size: 13,
        color: c.inkMuted,
        bold: true,
        alpha: a,
      );
    }
    for (final (i, (name, values)) in cells.indexed) {
      final y = top + h * (i + .7), last = i == cells.length - 1;
      _text(
        name,
        Rect.fromLTWH(8, y, left - 14, h - 4),
        bold: true,
        color: last ? c.primary : c.ink,
        alpha: _seg(0, .15),
        align: TextAlign.left,
      );
      for (final (k, v) in values.indexed) {
        final a = _turn(k + 1, n + 1);
        final tone = last
            ? c.primary
            : v == 'Y'
            ? c.correct
            : v == 'N'
            ? c.wrong
            : c.inkMuted;
        final r = Rect.fromLTWH(
          left + k * w + 2,
          y + (1 - a) * -14,
          w - 4,
          h - 4,
        );
        _panel(r, tone, a, strong: last);
        _text(v, r.deflate(3), color: tone, bold: true, alpha: a);
      }
    }
  }

  /// States by name and events such as "close>2", or "lock>x" if the state
  /// does not allow the event.
  void _states(List<String> names, List<String> events) {
    final n = names.length;
    Offset node(int i) => Offset(340 / n * (i + .5), 124);
    const r = 42.0;
    final at = _seg(.12, .97, Curves.linear) * events.length;
    var state = 0;
    var ball = node(0).translate(0, 30);
    var now = 0;
    for (final (i, e) in events.indexed) {
      final [name, to] = e.split('>');
      final p = (at - i).clamp(0.0, 1.0);
      if (p <= 0) break;
      final move = Curves.easeInOut.transform(min(1, p * 1.5));
      if (to == 'x') {
        final shake = sin(p * pi * 6) * 6 * (1 - p);
        final label = Rect.fromCenter(
          center: node(state).translate(shake, -84),
          width: 92,
          height: 30,
        );
        // Only the newest refusal stays, so labels never pile up.
        if (at - i < 1.05 || i == events.length - 1) {
          _panel(label, c.wrong, move, strong: true);
          _text(
            name,
            label.deflate(4),
            color: c.wrong,
            bold: true,
            alpha: move,
          );
          _mark(node(state).translate(shake, -56), false, move, 9);
        }
        ball = node(state).translate(shake, 30);
        continue;
      }
      final target = int.parse(to) - 1;
      final forward = target > state;
      final side = forward ? -1.0 : 1.0;
      final a = node(state).translate(forward ? 22 : -22, side * 37);
      final b = node(target).translate(forward ? -22 : 22, side * 37);
      final ctrl = Offset((a.dx + b.dx) / 2, 124 + side * 92);
      Offset curve(double u) =>
          Offset.lerp(Offset.lerp(a, ctrl, u), Offset.lerp(ctrl, b, u), u)!;
      final path = Path()..moveTo(a.dx, a.dy);
      for (var u = 0.0; u <= move; u += .05) {
        path.lineTo(curve(u).dx, curve(u).dy);
      }
      _canvas.drawPath(path, _stroke(c.primary, 3));
      if (move >= 1) {
        final d = (b - ctrl).direction;
        for (final s in [-2.5, 2.5]) {
          _canvas.drawLine(
            b,
            b + Offset.fromDirection(d + s, 9),
            _stroke(c.primary, 3),
          );
        }
      }
      _text(
        name,
        Rect.fromCenter(
          center: Offset(ctrl.dx, 124 + side * 82),
          width: 96,
          height: 20,
        ),
        bold: true,
        color: c.primary,
        alpha: move,
      );
      ball = move < 1 ? curve(move) : node(target).translate(0, 30);
      if (move > .5) now = target;
      state = target;
    }
    for (final (i, s) in names.indexed) {
      final a = _seg(i * .03, i * .03 + .1);
      final tone = c.chapter(i + 1);
      _canvas
        ..drawCircle(node(i), r * a, _fill(c.surface))
        ..drawCircle(node(i), r * a, _fill(c.tint(tone)))
        ..drawCircle(node(i), r * a, _stroke(tone, now == i ? 4 : 1.5));
      _text(
        s,
        Rect.fromCenter(center: node(i), width: 72, height: 34),
        color: tone,
        bold: true,
        alpha: a,
      );
    }
    _ball(ball, 8);
  }

  void _pyramid(List<String> layers) {
    final n = layers.length;
    final h = 216 / n;
    for (var i = 0; i < n; i++) {
      final a = _turn(n - 1 - i, n);
      final w = 324 * (.5 + .5 * i / (n - 1));
      final r = Rect.fromLTWH(170 - w / 2, 8 + i * h - (1 - a) * 50, w, h - 6);
      _panel(r, c.chapter(i + 1), a);
      _named2(r, layers[i], c.chapter(i + 1), a);
    }
  }

  void _grid(List<String> cells) {
    for (final (i, s) in cells.indexed) {
      final a = _turn(i, cells.length);
      final r = Rect.fromLTWH(8 + (i % 2) * 165, 8 + (i ~/ 2) * 109, 159, 103);
      _panel(r.deflate((1 - a) * 20), c.chapter(i + 1), a);
      _named2(r, s, c.chapter(i + 1), a);
    }
  }

  /// IF without ELSE as a small graph. [ways] are the tests that run.
  void _code(List<String> ways, List<String> meters) {
    const top = Offset(112, 18),
        test = Offset(112, 74),
        work = Offset(112, 146),
        end = Offset(112, 210);
    const yes = [top, test, work, end];
    const no = [top, test, Offset(24, 74), Offset(24, 210), end];
    void route(List<Offset> points, Paint paint, [double upTo = 1]) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      final m = path.computeMetrics().first;
      _canvas.drawPath(m.extractPath(0, m.length * upTo), paint);
      if (upTo > 0 && upTo < 1) {
        _ball(m.getTangentForOffset(m.length * upTo)!.position);
      }
    }

    route(no, _stroke(c.line, 4));
    route(yes, _stroke(c.line, 4));
    final runs = [
      for (final (i, _) in ways.indexed)
        _seg(
          .1 + .6 * i / ways.length,
          .1 + .6 * (i + 1) / ways.length,
          Curves.easeInOut,
        ),
    ];
    for (final (i, way) in ways.indexed) {
      if (runs[i] > 0) {
        route(way == 'yes' ? yes : no, _stroke(c.correct, 5), runs[i]);
      }
    }
    final did = ways.contains('yes') && runs[ways.indexOf('yes')] > .6;
    final diamond = Path()
      ..addPolygon([
        test.translate(0, -30),
        test.translate(62, 0),
        test.translate(0, 30),
        test.translate(-62, 0),
      ], true);
    _canvas
      ..drawPath(diamond, _fill(c.surface))
      ..drawPath(diamond, _fill(c.tint(c.primary)))
      ..drawPath(diamond, _stroke(c.primary, 2));
    _text(
      'over €50?',
      Rect.fromCenter(center: test, width: 78, height: 22),
      size: 13,
      bold: true,
    );
    final box = Rect.fromCenter(center: work, width: 104, height: 38);
    _panel(box, did ? c.correct : c.primary, 1, strong: did);
    _text('free delivery', box.deflate(4), size: 13, bold: true);
    _canvas.drawCircle(end, 8, _fill(c.ink));
    _text(
      'no',
      const Rect.fromLTWH(28, 52, 22, 18),
      size: 13,
      color: c.inkMuted,
    );
    _text(
      'yes',
      const Rect.fromLTWH(118, 105, 30, 18),
      size: 13,
      color: c.inkMuted,
    );
    for (final (i, m) in meters.indexed) {
      final (name, value) = _named(m);
      final full = int.parse(value!) / 100;
      final a = _seg(.72 + i * .1, .86 + i * .1);
      final y = 58.0 + i * 78;
      _text(
        name,
        Rect.fromLTWH(208, y, 124, 20),
        bold: true,
        align: TextAlign.left,
      );
      final bar = RRect.fromLTRBR(
        208,
        y + 24,
        332,
        y + 36,
        const Radius.circular(6),
      );
      _canvas
        ..drawRRect(bar, _fill(c.line))
        ..save()
        ..clipRRect(bar)
        ..drawRect(
          Rect.fromLTWH(208, y + 24, 124 * full * a, 12),
          _fill(full == 1 ? c.correct : c.flag),
        )
        ..restore();
      _text(
        '${(full * a * 100).round()}%',
        Rect.fromLTWH(208, y + 39, 124, 20),
        color: full == 1 ? c.correct : c.flag,
        bold: true,
        align: TextAlign.left,
      );
    }
  }

  /// A calculation, line by line. The last line is the result.
  void _sum(List<String> lines) {
    final h = min(56.0, 220 / lines.length);
    final top = (230 - h * lines.length) / 2;
    for (final (i, s) in lines.indexed) {
      final a = _turn(i, lines.length), last = i == lines.length - 1;
      final r = Rect.fromLTWH(20, top + i * h + (1 - a) * 16, 300, h - 8);
      if (last) _panel(r, c.correct, a, strong: true);
      _text(
        s,
        r.deflate(5),
        size: last ? 22 : 18,
        bold: true,
        color: last ? c.correct : c.ink,
        alpha: a,
      );
    }
  }

  /// A list. "+" is good, "-" is bad.
  void _cards(List<String> items) {
    final n = items.length;
    final h = min(54.0, 226 / n);
    final top = (230 - h * n) / 2;
    for (final (i, s) in items.indexed) {
      final a = _turn(i, n);
      final sign = s[0] == '+' || s[0] == '-' ? s[0] : null;
      final tone = switch (sign) {
        '+' => c.correct,
        '-' => c.wrong,
        _ => c.chapter(i % 6 + 1),
      };
      final r = Rect.fromLTWH(12 + (1 - a) * 60, top + i * h, 316, h - 7);
      _panel(r, tone, a);
      final spot = Offset(r.left + 22, r.center.dy);
      if (sign == null) {
        _canvas.drawCircle(spot, 5, _fill(tone, a));
      } else {
        _mark(spot, sign == '+', a);
      }
      _text(
        sign == null ? s : s.substring(1),
        Rect.fromLTRB(r.left + 42, r.top + 2, r.right - 8, r.bottom - 2),
        size: 15,
        bold: true,
        alpha: a,
        align: TextAlign.left,
      );
    }
  }

  void _versus(List<String> items) {
    for (final (i, s) in items.indexed) {
      final a = _seg(i * .4, i * .4 + .35);
      final tone = c.chapter(i == 0 ? 1 : 5);
      final r = Rect.fromLTWH(
        8 + i * 169 + (i == 0 ? -1 : 1) * (1 - a) * 60,
        42,
        155,
        146,
      );
      _panel(r, tone, a, strong: true);
      _named2(r.deflate(4), s, tone, a, size: 17);
    }
  }

  /// Speech bubbles, "Tester: text", left and right in turn.
  void _talk(List<String> items) {
    final n = items.length;
    final h = min(100.0, 224 / n);
    final top = (230 - h * n) / 2;
    for (final (i, s) in items.indexed) {
      final (who, says) = _named(s);
      final a = _turn(i, n), left = i.isEven;
      final tone = c.chapter(left ? 1 : 5);
      final x = left ? 36.0 : 304.0, y = top + i * h + h / 2 - 8;
      _canvas
        ..drawCircle(Offset(x, y - 11), 9, _fill(tone, a))
        ..drawArc(
          Rect.fromCenter(center: Offset(x, y + 17), width: 34, height: 32),
          pi,
          pi,
          true,
          _fill(tone, a),
        );
      _text(
        who,
        Rect.fromLTWH(x - 34, y + 18, 68, 16),
        size: 12,
        bold: true,
        color: tone,
        alpha: a,
      );
      final r = Rect.fromLTWH(
        left ? 76 : 14,
        top + i * h + 4 + (1 - a) * 12,
        250,
        h - 12,
      );
      final tip = left ? r.left : r.right;
      _canvas.drawPath(
        Path()
          ..moveTo(tip, r.center.dy - 7)
          ..lineTo(tip + (left ? -9 : 9), r.center.dy)
          ..lineTo(tip, r.center.dy + 7)
          ..close(),
        _fill(tone, a * .5),
      );
      _panel(r, tone, a);
      _text(says!, r.deflate(8), size: 14.5, alpha: a);
    }
  }

  /// "Name: 9 bugs". The first number is the length of the bar.
  void _bars(List<String> items) {
    final parsed = [
      for (final s in items)
        () {
          final (name, value) = _named(s);
          final n = RegExp(r'\d[\d,]*').firstMatch(value!)![0]!;
          return (name, value, double.parse(n.replaceAll(',', '')));
        }(),
    ];
    final most = parsed.map((p) => p.$3).reduce(max);
    final n = items.length;
    final h = min(62.0, 226 / n);
    final top = (230 - h * n) / 2;
    for (final (i, (name, value, size)) in parsed.indexed) {
      final a = _turn(i, n), y = top + i * h;
      final big = size == most;
      _text(
        name,
        Rect.fromLTWH(12, y, 200, h * .42),
        bold: true,
        alpha: a,
        align: TextAlign.left,
      );
      final w = max(8.0, 216 * size / most * a);
      _canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(12, y + h * .44, w, h * .36),
          const Radius.circular(6),
        ),
        _fill(big ? c.chapter(4) : c.chapter(1), a),
      );
      _text(
        value,
        Rect.fromLTWH(18 + w, y + h * .4, 322 - w, h * .44),
        bold: true,
        color: big ? c.chapter(4) : c.chapter(1),
        alpha: a,
        align: TextAlign.left,
      );
    }
  }

  /// The agent walks up to a bug and catches it.
  void _hunt(String sign) {
    final walk = _seg(0, .55, Curves.easeInOut);
    final hit = _seg(.6, .72);
    _canvas.drawLine(
      const Offset(16, 206),
      const Offset(324, 206),
      _stroke(c.line, 5),
    );
    _bug(
      Offset(258, 172 + (walk < 1 ? sin(t * 40) * 2 : 0)),
      64,
      beaten: hit > .5,
    );
    _canvas
      ..save()
      ..translate(20 + 116 * walk, 88)
      ..scale(.84);
    paintAgent(
      _canvas,
      blade: -.9 + 1.2 * sin(hit * pi) + .3 * hit,
      lean: .08 * sin(hit * pi),
      wind: t * 14,
      step: walk < 1 ? sin(walk * 22) : 0,
    );
    _canvas.restore();
    final a = _seg(.7, .85);
    final r = Rect.fromLTWH(20, 14 + (1 - a) * 14, 300, 50);
    _panel(r, c.primary, a, strong: true);
    _text(sign, r.deflate(7), size: 17, bold: true, color: c.primary, alpha: a);
  }
}
