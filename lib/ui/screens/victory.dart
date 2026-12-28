import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/games/guild.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/game.dart';
import '../widgets/hero.dart';

/// The finishing slash. Shown only after the result is settled: it rewards a
/// pass and never decides one.
class VictoryScreen extends StatefulWidget {
  const VictoryScreen({
    super.key,
    required this.title,
    required this.boss,
    required this.result,
    required this.color,
    required this.stars,
    required this.onDone,
    this.note,
    this.crown = false,
  });

  /// Such as "BOSS CLEARED".
  final String title;
  final String boss, result;
  final String? note;
  final Color color;

  /// 1 to 3. More stars, more slashes.
  final int stars;
  final bool crown;
  final VoidCallback onDone;

  @override
  State<VictoryScreen> createState() => _VictoryScreenState();
}

class _VictoryScreenState extends State<VictoryScreen>
    with SingleTickerProviderStateMixin {
  late final _play = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );
  bool _hit = false;

  @override
  void initState() {
    super.initState();
    _play
      ..addListener(() {
        if (_hit || _play.value < _slashAt) return;
        _hit = true;
        if (AppScope.read(context).settings.soundAndHaptics) {
          HapticFeedback.heavyImpact();
        }
      })
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) setState(() {});
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_play.isAnimating || _play.isCompleted) return;
    if (context.reduceMotion) {
      _hit = true;
      _play.value = 1;
    } else {
      _play.forward();
    }
  }

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  void _skip() {
    _hit = true;
    _play.value = 1;
  }

  @override
  Widget build(BuildContext context) {
    final style = context.text;
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) widget.onDone();
        },
        child: Scaffold(
          backgroundColor: Neon.night,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                children: [
                  Positioned.fill(
                    child: ExcludeSemantics(
                      child: CustomPaint(
                        painter: _ScenePainter(
                          _play,
                          widget.color,
                          widget.stars,
                          widget.crown,
                        ),
                      ),
                    ),
                  ),
                  SingleChildScrollView(
                    child: Column(
                      children: [
                        SizedBox(
                          height: _floorOf(box.maxHeight) + 28,
                          width: double.infinity,
                        ),
                        FadeTransition(
                          opacity: CurvedAnimation(
                            parent: _play,
                            curve: const Interval(.62, .78),
                          ),
                          // Read out at once, not only when it has faded in.
                          alwaysIncludeSemantics: true,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                            child: Semantics(
                              liveRegion: true,
                              child: Column(
                                children: [
                                  ScaleTransition(
                                    scale: Tween(begin: 1.6, end: 1.0).animate(
                                      CurvedAnimation(
                                        parent: _play,
                                        curve: const Interval(
                                          .62,
                                          .78,
                                          curve: Curves.easeOutBack,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      widget.title,
                                      textAlign: TextAlign.center,
                                      style: style.displaySmall!.copyWith(
                                        fontSize: 34,
                                        color: Neon.cyan,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'You beat the ${widget.boss}. ${victoryLine(widget.stars)}',
                                    textAlign: TextAlign.center,
                                    style: style.bodyLarge!.copyWith(
                                      color: Neon.text,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.result,
                                    textAlign: TextAlign.center,
                                    style: style.titleMedium!.copyWith(
                                      color: Neon.orange,
                                    ),
                                  ),
                                  if (widget.note case final note?) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      note,
                                      textAlign: TextAlign.center,
                                      style: style.bodySmall!.copyWith(
                                        color: Neon.muted,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: SafeArea(
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Padding(
                  padding: const EdgeInsets.all(gutter),
                  child: SizedBox(
                    width: double.infinity,
                    child: _play.isCompleted
                        ? FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: Neon.cyan,
                              foregroundColor: Neon.night,
                            ),
                            onPressed: widget.onDone,
                            child: const Text('See result'),
                          )
                        : TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: Neon.text,
                            ),
                            onPressed: _skip,
                            child: const Text('Skip'),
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

const _slashAt = .34;

/// Where the agent stands. The words come below.
double _floorOf(double height) => max(170, height * .54);

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.play, this.color, this.stars, this.crown)
    : super(repaint: play);
  final Animation<double> play;
  final Color color;
  final int stars;
  final bool crown;

  /// How far the part from [a] to [b] has come, 0 to 1.
  double _part(double a, double b, [Curve curve = Curves.linear]) =>
      curve.transform(((play.value - a) / (b - a)).clamp(0, 1));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final floor = _floorOf(size.height);
    _room(canvas, size, floor);

    final unit = min(size.width / 360, floor / 285);
    final bossSize = 190 * unit;
    final boss = Offset(size.width / 2 + 62 * unit, floor - bossSize * .47);

    // ------------------------------------------------ the boss, and its end
    final split = _part(.42, .8, Curves.easeOut);
    final fade = 1 - _part(.45, .72);
    void drawBoss() {
      canvas
        ..save()
        ..translate(-bossSize / 2, -bossSize / 2)
        ..save();
      paintBug(
        canvas,
        Size.square(bossSize),
        color: Color.lerp(color, Neon.violet, .15)!,
        light: Neon.text,
        ink: const Color(0xFF090C1C),
        beaten: play.value >= _slashAt,
      );
      canvas.restore();
      final s = bossSize / 100;
      if (play.value < _slashAt) {
        // Angry brows, as long as it can fight.
        for (final side in [-1.0, 1.0]) {
          canvas.drawLine(
            Offset((50 + side * 3) * s, 21.5 * s),
            Offset((50 + side * 15) * s, 15.5 * s),
            Paint()
              ..color = Neon.orange
              ..strokeWidth = 3 * s
              ..strokeCap = StrokeCap.round,
          );
        }
      }
      if (crown) {
        canvas.drawPath(
          Path()
            ..moveTo(38 * s, 15 * s)
            ..lineTo(36 * s, 0)
            ..lineTo(44 * s, 7 * s)
            ..lineTo(50 * s, -4 * s)
            ..lineTo(56 * s, 7 * s)
            ..lineTo(64 * s, 0)
            ..lineTo(62 * s, 15 * s)
            ..close(),
          Paint()..color = Neon.orange,
        );
      }
      canvas.restore();
    }

    if (fade > 0) {
      final glow = Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: .55 * fade),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: boss, radius: bossSize * .8));
      canvas.drawCircle(boss, bossSize * .8, glow);
      final reach = bossSize;
      if (split == 0) {
        canvas
          ..save()
          ..translate(
            boss.dx + (play.value < _slashAt ? sin(play.value * 60) * 1.5 : 0),
            boss.dy,
          );
        drawBoss();
        canvas.restore();
      }
      for (final side in split == 0 ? const <double>[] : [-1.0, 1.0]) {
        // Two halves along a slanted cut.
        canvas
          ..saveLayer(
            Rect.fromCircle(center: boss, radius: reach * 1.6),
            Paint()..color = Colors.white.withValues(alpha: fade),
          )
          ..translate(
            boss.dx + side * split * 34 * unit,
            boss.dy - side * split * 26 * unit,
          )
          ..rotate(side * split * .12);
        canvas.clipPath(
          Path()..addPolygon([
            Offset(-reach, reach * .55),
            Offset(reach, -reach * .55),
            Offset(reach, side > 0 ? reach * 1.3 : -reach * 1.3),
            Offset(-reach, side > 0 ? reach * 1.3 : -reach * 1.3),
          ], true),
        );
        drawBoss();
        canvas.restore();
      }
    }

    // --------------------------------------------------- digital fragments
    final random = Random(3);
    final burst = play.value - .42;
    for (var i = 0; i < 90 + stars * 30; i++) {
      final angle = random.nextDouble() * 2 * pi;
      final start = sqrt(random.nextDouble()) * bossSize * .34;
      final speed = 50 + random.nextDouble() * 150;
      final delay = random.nextDouble() * .12;
      final side = (2 + random.nextDouble() * 5) * unit;
      final age = (burst - delay) / .46;
      if (age <= 0 || age >= 1) continue;
      final at =
          boss +
          Offset(cos(angle), sin(angle)) * (start + speed * age * unit) -
          Offset(0, 90 * age * age * unit);
      canvas.drawRect(
        Rect.fromCenter(center: at, width: side, height: side),
        Paint()
          ..color = [
            color,
            Neon.cyan,
            Neon.violet,
            if (stars == 3) Neon.orange,
          ][i % (stars == 3 ? 4 : 3)].withValues(alpha: 1 - age),
      );
    }

    // -------------------------------------------------------- the slashes
    for (var i = 0; i < stars; i++) {
      final from = _slashAt + i * .03;
      final grow = _part(from, from + .04, Curves.easeOut);
      final gone = _part(from + .05, from + .16);
      if (grow == 0 || gone == 1) continue;
      final tilt = [-.5, .45, -1.3][i];
      final arm = Offset(cos(tilt), sin(tilt)) * bossSize * .95;
      final a = boss - arm, b = Offset.lerp(boss - arm, boss + arm, grow)!;
      for (final (w, c) in [(16.0, Neon.cyan), (5.0, Neon.text)]) {
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = c.withValues(alpha: (w > 10 ? .45 : 1) * (1 - gone))
            ..strokeWidth = w * unit * (1 - gone * .7)
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    // ----------------------------------------------------------- the agent
    final enter = _part(0, .16, Curves.easeOut);
    final dash = _part(.27, .37, Curves.easeInOut);
    final back = _part(.6, .74, Curves.easeInOut);
    final scale = 120 * unit / 140;
    final rest = size.width / 2 - 165 * unit;
    final x = play.value < .6
        ? rest - (1 - enter) * 160 * unit + dash * 225 * unit
        // Steps back to the middle to take a bow.
        : rest + 225 * unit - back * 112 * unit;
    void agent(double x, double alpha) {
      canvas.saveLayer(
        Rect.fromLTWH(x - 40, floor - 190 * scale, 220 * scale, 240 * scale),
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
      canvas
        ..translate(x, floor - 134 * scale)
        ..scale(scale);
      paintAgent(
        canvas,
        blade: -.9 + _part(.27, .36) * 1.5 - back * 2.1,
        lean: dash > 0 && dash < 1 ? .28 : 0,
        wind: play.value * 22,
      );
      canvas.restore();
    }

    if (dash > 0 && dash < 1) {
      agent(x - 46 * unit, .2);
      agent(x - 24 * unit, .4);
    }
    agent(x, 1);

    final flash = _part(_slashAt, .36) * (1 - _part(.36, .43));
    if (flash > 0) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Neon.text.withValues(alpha: flash * .35),
              Neon.text.withValues(alpha: 0),
            ],
          ).createShader(Offset.zero & size),
      );
    }
  }

  /// A dark lab: glow, stars and a grid on the floor.
  void _room(Canvas canvas, Size size, double floor) {
    final all = Offset.zero & size;
    canvas.drawRect(
      all,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Neon.night, Neon.dusk, Neon.night],
          stops: [0, .72, 1],
        ).createShader(all),
    );
    final random = Random(1);
    for (var i = 0; i < 40; i++) {
      canvas.drawCircle(
        Offset(
          random.nextDouble() * size.width,
          random.nextDouble() * floor * .8,
        ),
        .6 + random.nextDouble() * 1.2,
        Paint()
          ..color = Neon.text.withValues(alpha: .15 + random.nextDouble() * .4),
      );
    }
    final grid = Paint()
      // Fades out where the words are.
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Neon.cyan.withValues(alpha: .35),
          Neon.cyan.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromLTRB(0, floor - 36, size.width, floor + 60))
      ..strokeWidth = 1;
    final top = floor - 36, middle = size.width / 2;
    for (var i = -12; i <= 12; i++) {
      canvas.drawLine(
        Offset(middle + i * size.width * .07, top),
        Offset(middle + i * size.width * .2, size.height),
        grid,
      );
    }
    for (var i = 0; i < 6; i++) {
      final y = top + (size.height - top) * pow(i / 5, 1.8);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.color != color || old.stars != stars;
}
