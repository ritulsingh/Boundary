import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// The agent who walks the map and asks the questions.
class Buddy extends StatelessWidget {
  const Buddy({super.key, this.width = 72});
  final double width;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(width, width * 1.25),
      painter: _BuddyPainter(
        context.c.isDark ? const Color(0xFF5A69D8) : const Color(0xFF2C3A78),
      ),
    ),
  );
}

class _BuddyPainter extends CustomPainter {
  _BuddyPainter(this.suit);
  final Color suit;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    const scarf = Color(0xFFFF7AA8), eye = Color(0xFF1B1B2B);
    Paint fill(Color c) => Paint()..color = c;
    Paint line(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void box(double x, double y, double w, double h, double r, Color c) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          fill(c),
        );
    canvas.drawPath(
      Path()
        ..moveTo(34, 60)
        ..cubicTo(18, 58, 10, 66, 2, 62)
        ..cubicTo(8, 74, 20, 76, 34, 72)
        ..close(),
      fill(scarf),
    );
    box(31, 58, 38, 42, 15, suit);
    box(35, 92, 12, 27, 6, suit);
    box(53, 92, 12, 27, 6, suit);
    canvas
      ..drawLine(const Offset(64, 66), const Offset(84, 76), line(suit, 12))
      ..drawCircle(const Offset(50, 34), 28, fill(suit))
      ..drawArc(
        Rect.fromCircle(center: const Offset(50, 34), radius: 24),
        -2.6,
        1,
        false,
        line(const Color(0x59FFFFFF), 5),
      );
    box(30, 26, 42, 18, 9, const Color(0xFFFFE2C6));
    canvas
      ..drawCircle(const Offset(43, 35), 3.5, fill(eye))
      ..drawCircle(const Offset(60, 35), 3.5, fill(eye));
    box(31, 54, 38, 9, 4.5, scarf);
    canvas.drawPath(
      Path()
        ..moveTo(42, 79)
        ..lineTo(48, 85)
        ..lineTo(59, 73),
      line(Colors.white, 5),
    );
  }

  @override
  bool shouldRepaint(_BuddyPainter old) => old.suit != suit;
}
