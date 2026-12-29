import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../logic/games/city.dart';
import '../../logic/games/ticket_machine.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/game.dart';
import '../widgets/hero.dart';
import '../widgets/iso.dart';
import 'ticket_mission.dart';

/// Bug City: a small world to walk through. Every place is broken software.
class CityScreen extends StatefulWidget {
  const CityScreen({super.key});

  @override
  State<CityScreen> createState() => _CityScreenState();
}

class _CityScreenState extends State<CityScreen>
    with SingleTickerProviderStateMixin {
  late final _walk = AnimationController(vsync: this)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) setState(() => _here = _goal);
    });
  List<Cell> _path = [cityStart];

  /// Where the agent is going, and where it stands.
  Place? _goal, _here;

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  /// Where the agent is now, and whether it looks to the left.
  (Offset, bool) get _agent {
    final at = _walk.value * (_path.length - 1);
    final i = min(at.floor(), max(0, _path.length - 2));
    final (ax, ay) = _path[i];
    final (bx, by) = _path[min(i + 1, _path.length - 1)];
    final t = at - i;
    return (
      Offset(ax + (bx - ax) * t + .5, ay + (by - ay) * t + .5),
      (bx - by) < (ax - ay),
    );
  }

  void _go(Cell to, [Place? place]) {
    final (at, _) = _agent;
    final path = cityPath((at.dx.floor(), at.dy.floor()), to);
    setState(() {
      _path = path;
      _goal = place;
      _here = null;
    });
    _walk.duration = Duration(milliseconds: 190 * (path.length - 1));
    if (path.length == 1 || context.reduceMotion) {
      _walk.value = 1;
      setState(() => _here = place);
    } else {
      _walk.forward(from: 0);
    }
  }

  void _tap(Offset p, Offset origin, double zoom) {
    final o = (p - origin) / zoom;
    for (final place in Place.values.reversed) {
      if (_outline(place).contains(o)) return _go(place.door, place);
    }
    // The way back from the picture to the ground.
    final a = o.dx / 42, b = o.dy / 21;
    _go(nearestRoad((a + b) / 2, (b - a) / 2));
  }

  @override
  Widget build(BuildContext context) {
    final fixed = (AppScope.of(context).game(ticketMachineId)?.stars ?? 0) > 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Bug City')),
      body: LayoutBuilder(
        builder: (context, box) => ClipRect(
          child: AnimatedBuilder(
            animation: _walk,
            builder: (context, _) {
              final (agent, left) = _agent;
              // A small screen shows the city from further away.
              final zoom = min(
                box.maxWidth / 460,
                box.maxHeight / 560,
              ).clamp(.7, 1.0);
              // The picture follows the agent, a little below the middle.
              final origin =
                  Offset(box.maxWidth / 2, box.maxHeight * .62) -
                  Iso.project(agent.dx, agent.dy) * zoom;
              return Stack(
                children: [
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: GestureDetector(
                        onTapUp: (d) => _tap(d.localPosition, origin, zoom),
                        child: SceneLight(
                          child: CustomPaint(
                            painter: _CityPainter(
                              origin: origin,
                              zoom: zoom,
                              agent: agent,
                              left: left,
                              step: _walk.isAnimating
                                  ? sin(_walk.value * (_path.length - 1) * pi)
                                  : 0,
                              fixed: fixed,
                              bug: BColors.light.chapter(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  for (final p in Place.values.reversed)
                    _sign(p, origin, zoom, fixed),
                ],
              );
            },
          ),
        ),
      ),
      bottomNavigationBar: _Dialogue(
        place: _here,
        fixed: fixed,
        onWalk: () => _go(Place.ticket.door, Place.ticket),
        onStart: () => push<void>(context, const TicketMission()),
      ),
    );
  }

  Widget _sign(Place p, Offset origin, double zoom, bool fixed) {
    final c = context.c;
    final open = p == Place.ticket;
    // The office is low and in front: above it, the sign would hide the agent.
    final low = p == Place.office;
    // The control room is behind the ticket machine: its sign goes higher.
    final up = p == Place.control ? 70 : 34;
    return Positioned.fill(
      child: CustomSingleChildLayout(
        delegate: _SignLayout(
          low
              ? origin + Iso.project(p.at.$1 + 2, p.at.$2 + 2, 14) * zoom
              : origin +
                    Iso.project(p.at.$1 + 1, p.at.$2 + 1, p.height + up) * zoom,
          above: !low,
        ),
        child: MergeSemantics(
          child: Semantics(
            button: true,
            hint: open ? 'Walk there' : 'Not open yet',
            child: Material(
              color: c.surface,
              shape: StadiumBorder(
                side: BorderSide(
                  color: open ? c.primary : c.line,
                  width: open ? 2 : 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _go(p.door, p),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          !open
                              ? Icons.lock_outline
                              : fixed
                              ? Icons.check_circle
                              : Icons.bug_report,
                          size: 18,
                          color: !open
                              ? c.inkMuted
                              : fixed
                              ? c.correct
                              : c.wrong,
                        ),
                        const SizedBox(width: 6),
                        Text(p.title, style: context.text.labelMedium),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts a sign at a point. Off the screen it waits at the edge, so that every
/// place can always be found.
class _SignLayout extends SingleChildLayoutDelegate {
  _SignLayout(this.at, {required this.above});
  final Offset at;
  final bool above;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size child) => Offset(
    (at.dx - child.width / 2).clamp(8, max(8, size.width - child.width - 8)),
    (at.dy - (above ? child.height : 0)).clamp(
      8,
      max(8, size.height - child.height - 8),
    ),
  );

  @override
  bool shouldRelayout(_SignLayout old) => old.at != at;
}

/// The block that a place fills in the picture.
Path _outline(Place p) {
  final x = p.at.$1.toDouble(), y = p.at.$2.toDouble(), h = p.height;
  const s = Place.size;
  return Path()..addPolygon([
    Iso.project(x, y, h),
    Iso.project(x + s, y, h),
    Iso.project(x + s, y),
    Iso.project(x + s, y + s),
    Iso.project(x, y + s),
    Iso.project(x, y + s, h),
  ], true);
}

/// What the city says, and what to do next.
class _Dialogue extends StatelessWidget {
  const _Dialogue({
    required this.place,
    required this.fixed,
    required this.onWalk,
    required this.onStart,
  });
  final Place? place;
  final bool fixed;
  final VoidCallback onWalk, onStart;

  @override
  Widget build(BuildContext context) {
    final there = place == Place.ticket;
    final text = switch (place) {
      null when fixed =>
        'The ticket machine works again. Look around, or test a new machine.',
      null => 'Welcome to Bug City, agent! People are angry at the ticket machine. Tap the ground to walk.',
      Place.ticket when fixed =>
        'A new ticket machine arrived, with new ages and a new bug.',
      Place.ticket => 'Someone here was treated wrongly. Test the machine, report the bug, and test the repair.',
      final p => '${p.title}: not open yet.',
    };
    return Container(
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
              padding: const EdgeInsets.fromLTRB(gutter, 14, gutter, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(text, style: context.text.bodyMedium),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: there ? onStart : onWalk,
                    child: Text(
                      there ? 'Start testing' : 'Walk to the ticket machine',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CityPainter extends CustomPainter {
  _CityPainter({
    required this.origin,
    required this.zoom,
    required this.agent,
    required this.left,
    required this.step,
    required this.fixed,
    required this.bug,
  });
  final Offset origin, agent;
  final bool left, fixed;
  final double step, zoom;
  final Color bug;

  static const _trees = [
    (1, 0), (0, 3), (3, 0), (8, 0), (10, 1), (7, 3), (10, 3), //
    (0, 7), (1, 10), (3, 7), (7, 10), (10, 7), (0, 0), (0, 10),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = CityColors.sky)
      ..translate(origin.dx, origin.dy)
      ..scale(zoom);
    final iso = Iso(canvas);
    const n = citySize + .0;
    iso
      ..front(0, n, n, -22, 0, CityColors.soil)
      ..side(n, 0, n, -22, 0, Iso.dark(CityColors.soil, .15));
    for (var x = 0; x < citySize; x++) {
      for (var y = 0; y < citySize; y++) {
        final even = (x + y).isEven;
        iso.floor(
          x + .0,
          y + .0,
          1.01,
          1.01,
          isRoad((x, y))
              ? (even ? CityColors.road : CityColors.roadAlt)
              : (even ? CityColors.grass : CityColors.grassAlt),
        );
      }
    }

    // Everything that stands, from the back to the front.
    final things = <(double, double, double, double, void Function())>[
      for (final (x, y) in _trees)
        (x + .0, y + .0, 1, 40, () => _tree(iso, x + .5, y + .5)),
      for (final p in Place.values)
        (p.at.$1 + .0, p.at.$2 + .0, 2, p.height, () => _place(iso, p)),
    ]..sort((a, b) => (a.$1 + a.$2 + a.$3).compareTo(b.$1 + b.$2 + b.$3));
    bool before((double, double, double, double, void Function()) t) =>
        agent.dx >= t.$1 + t.$3 || agent.dy >= t.$2 + t.$3;
    for (final t in things.where(before)) {
      t.$5();
    }
    _drawAgent(canvas);
    for (final t in things.where((t) => !before(t))) {
      // Whatever stands in front of the agent becomes see-through.
      final middle = Iso.project(t.$1 + t.$3 / 2, t.$2 + t.$3 / 2);
      final away = Iso.project(agent.dx, agent.dy) - middle;
      final near = away.dx.abs() < t.$3 * 42 + 14 && away.dy > -t.$4 - 20;
      if (near) {
        canvas.saveLayer(null, Paint()..color = const Color(0x80FFFFFF));
      }
      t.$5();
      if (near) canvas.restore();
    }
  }

  void _drawAgent(Canvas canvas) {
    final at = Iso.project(agent.dx, agent.dy);
    canvas
      ..drawOval(
        Rect.fromCenter(center: at, width: 40, height: 18),
        Paint()..color = const Color(0x33000000),
      )
      ..save()
      ..translate(at.dx, at.dy - step.abs() * 3)
      ..scale(left ? -.58 : .58, .58)
      ..translate(-52, -132);
    paintAgent(canvas, blade: -.9, step: step, wind: agent.dx + agent.dy);
    canvas.restore();
  }

  void _tree(Iso iso, double x, double y) {
    iso
      ..canvas.drawOval(
        Rect.fromCenter(center: iso.at(x, y), width: 40, height: 18),
        Paint()..color = const Color(0x22000000),
      )
      ..box(x - .07, y - .07, .14, .14, 16, CityColors.trunk);
    final top = iso.at(x, y, 34);
    iso.canvas
      ..drawCircle(top, 20, Paint()..color = CityColors.leaf)
      ..drawCircle(
        top.translate(-6, -6),
        10,
        Paint()..color = Iso.light(CityColors.leaf, .3),
      );
  }

  void _place(Iso iso, Place p) {
    final x = p.at.$1.toDouble(), y = p.at.$2.toDouble(), h = p.height;
    const wood = Color(0xFF7A5236);
    void windows(double from, double to, {bool door = true}) {
      for (var z = from; z + 16 <= to; z += 28) {
        for (final u in [.25, .85, 1.45]) {
          iso
            ..front(x + u, x + u + .32, y + 2, z, z + 16, CityColors.glass)
            ..side(x + 2, y + u, y + u + .32, z, z + 16, CityColors.glass);
        }
      }
    }

    switch (p) {
      case Place.ticket:
        paintTicketMachine(
          iso,
          x,
          y,
          h,
          text: fixed ? 'OPEN' : 'ERROR',
          textColor: fixed ? CityColors.good : CityColors.bad,
        );
        if (!fixed) {
          final top = iso.at(x + 1, y + 1, h);
          iso.canvas
            ..save()
            ..translate(top.dx - 24, top.dy - 38);
          paintBug(
            iso.canvas,
            const Size.square(48),
            color: bug,
            light: Colors.white,
            ink: const Color(0xFF2A2E3B),
            beaten: false,
          );
          iso.canvas.restore();
        }
      case Place.bank:
        iso
          ..box(x, y, 2, 2, h, const Color(0xFF6F93DB))
          ..front(x + .7, x + 1.3, y + 2, 0, 46, wood)
          ..box(x - .1, y - .1, 2.2, 2.2, 8, const Color(0xFFF2EEE3), from: h);
        for (final u in [.15, .5, 1.4, 1.75]) {
          iso.front(
            x + u,
            x + u + .12,
            y + 2,
            0,
            h - 8,
            const Color(0xFFF2EEE3),
          );
        }
      case Place.lift:
        iso
          ..box(x, y, 2, 2, h, const Color(0xFFA98BDD))
          ..side(x + 2, y + .6, y + 1.4, 0, h - 14, CityColors.glass)
          ..side(x + 2, y + .65, y + 1.35, 34, 70, const Color(0xFF6A4BA8));
      case Place.office:
        iso.box(x, y, 2, 2, h, const Color(0xFF5DB7AE));
        windows(18, h);
      case Place.control:
        iso.box(x, y, 2, 2, h, const Color(0xFF8C97AE));
        windows(40, h - 20);
        iso
          ..front(x + .7, x + 1.3, y + 2, 0, 32, wood)
          ..box(x + .9, y + .9, .2, .2, 26, const Color(0xFFE36A5C), from: h);
    }
  }

  @override
  bool shouldRepaint(_CityPainter old) =>
      old.origin != origin ||
      old.agent != agent ||
      old.fixed != fixed ||
      old.step != step ||
      old.left != left;
}
