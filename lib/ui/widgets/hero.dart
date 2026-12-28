import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Colours of the night scenes. Only for short moments, never for reading.
abstract final class Neon {
  static const night = Color(0xFF0B1026),
      dusk = Color(0xFF251550),
      cyan = Color(0xFF4DE3FF),
      violet = Color(0xFFA77BFF),
      orange = Color(0xFFFF9A3D),
      text = Color(0xFFF3F5FF),
      muted = Color(0xFFC3C9EA),
      suit = Color(0xFF2B3356),
      suitLight = Color(0xFF46517F);
}

/// The player's agent: helmet with a glowing visor, scarf and a light blade.
class AgentPicture extends StatelessWidget {
  const AgentPicture({super.key, this.size = 96});
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(size * .9, size),
      painter: const _AgentPainter(),
    ),
  );
}

class _AgentPainter extends CustomPainter {
  const _AgentPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.height / 140);
    paintAgent(canvas, blade: -.9);
  }

  @override
  bool shouldRepaint(_AgentPainter old) => false;
}

/// Draws the agent into a box of 126 by 140, facing right. [blade] is the
/// angle of the blade, [lean] tilts the body forward, [wind] moves the scarf,
/// and [step], from -1 to 1, swings the legs.
void paintAgent(
  Canvas canvas, {
  required double blade,
  double lean = 0,
  double wind = 0,
  double step = 0,
}) {
  Paint fill(Color c) => Paint()..color = c;
  Paint line(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  canvas
    ..save()
    ..translate(52, 132)
    ..rotate(lean)
    ..translate(-52, -132);
  // Scarf, behind everything.
  final wave = sin(wind) * 5;
  canvas.drawPath(
    Path()
      ..moveTo(48, 62)
      ..quadraticBezierTo(26, 58 + wave, 2, 74 - wave)
      ..lineTo(8, 88 - wave)
      ..quadraticBezierTo(30, 74 + wave, 50, 74)
      ..close(),
    fill(Neon.violet),
  );
  // Legs and boots.
  for (final (hip, knee, foot) in [
    (45.0, 38.0 + step * 12, 32.0 + step * 24),
    (59.0, 66.0 - step * 12, 70.0 - step * 24),
  ]) {
    canvas
      ..drawPath(
        Path()
          ..moveTo(hip, 98)
          ..lineTo(knee, 114)
          ..lineTo(foot, 128),
        line(Neon.suit, 13),
      )
      ..drawLine(Offset(foot, 130), Offset(foot + 7, 130), line(Neon.cyan, 5));
  }
  // Body with the check mark of the guild.
  canvas
    ..drawRRect(
      RRect.fromLTRBR(34, 62, 70, 104, const Radius.circular(13)),
      fill(Neon.suit),
    )
    ..drawPath(
      Path()
        ..moveTo(43, 82)
        ..lineTo(50, 89)
        ..lineTo(62, 75),
      line(Neon.cyan, 4.5),
    )
    // Scarf around the neck.
    ..drawLine(const Offset(40, 63), const Offset(64, 63), line(Neon.violet, 9))
    // Helmet.
    ..drawCircle(const Offset(52, 36), 26, fill(Neon.suit))
    ..drawArc(
      Rect.fromCircle(center: const Offset(52, 36), radius: 22),
      -2.6,
      1.3,
      false,
      line(Neon.suitLight, 5),
    )
    ..drawRRect(
      RRect.fromLTRBR(44, 28, 78, 44, const Radius.circular(8)),
      fill(Neon.cyan),
    )
    ..drawLine(const Offset(52, 33), const Offset(60, 33), line(Neon.text, 3));
  // Arm and blade.
  const hand = Offset(82, 84);
  canvas
    ..drawPath(
      Path()
        ..moveTo(65, 72)
        ..lineTo(74, 84)
        ..lineTo(hand.dx, hand.dy),
      line(Neon.suitLight, 10),
    )
    ..save()
    ..translate(hand.dx, hand.dy)
    ..rotate(blade)
    ..drawLine(
      const Offset(6, 0),
      const Offset(50, 0),
      line(Neon.orange.withValues(alpha: .35), 12),
    )
    ..drawLine(const Offset(6, 0), const Offset(50, 0), line(Neon.orange, 5))
    ..drawLine(const Offset(-5, 0), const Offset(6, 0), line(Neon.suit, 8))
    ..restore()
    ..restore();
}
