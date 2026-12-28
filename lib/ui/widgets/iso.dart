import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Draws blocks seen from above at an angle. One cell is [unit] wide and half
/// as high; z goes straight up in pixels of the unscaled scene.
class Iso {
  const Iso(this.canvas, {this.unit = 84});
  final Canvas canvas;
  final double unit;

  static Offset project(double x, double y, [double z = 0, double unit = 84]) =>
      Offset((x - y) * unit / 2, (x + y) * unit / 4 - z);

  Offset at(double x, double y, [double z = 0]) => project(x, y, z, unit);

  void shape(List<Offset> points, Color color) =>
      canvas.drawPath(Path()..addPolygon(points, true), Paint()..color = color);

  void floor(double x, double y, double w, double d, Color color) =>
      shape([at(x, y), at(x + w, y), at(x + w, y + d), at(x, y + d)], color);

  static Color light(Color c, double by) => Color.lerp(c, Colors.white, by)!;
  static Color dark(Color c, double by) => Color.lerp(c, Colors.black, by)!;

  void box(
    double x,
    double y,
    double w,
    double d,
    double height,
    Color color, {
    double from = 0,
  }) {
    final top = from + height;
    shape([
      at(x, y, top),
      at(x + w, y, top),
      at(x + w, y + d, top),
      at(x, y + d, top),
    ], light(color, .3));
    front(x, x + w, y + d, from, top, color);
    side(x + w, y, y + d, from, top, dark(color, .22));
  }

  /// A flat piece on the face that looks to the lower left.
  void front(
    double x0,
    double x1,
    double y,
    double z0,
    double z1,
    Color color,
  ) => shape([
    at(x0, y, z0),
    at(x1, y, z0),
    at(x1, y, z1),
    at(x0, y, z1),
  ], color);

  /// A flat piece on the face that looks to the lower right.
  void side(
    double x,
    double y0,
    double y1,
    double z0,
    double z1,
    Color color,
  ) => shape([
    at(x, y0, z0),
    at(x, y1, z0),
    at(x, y1, z1),
    at(x, y0, z1),
  ], color);

  /// Words that lie on the lower left face, centred on a point of it and made
  /// smaller if they are longer than [cells].
  void frontText(
    String text,
    double x,
    double y,
    double z,
    TextStyle style, {
    required double cells,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final o = at(x, y, z);
    canvas
      ..save()
      ..translate(o.dx, o.dy)
      ..skew(0, .5)
      ..scale(min(1, cells * unit / 2 / painter.width));
    painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
    canvas.restore();
    painter.dispose();
  }
}

abstract final class CityColors {
  static const sky = Color(0xFFD9EEFA),
      grass = Color(0xFFBFE3A8),
      grassAlt = Color(0xFFB5DC9D),
      road = Color(0xFFEDE6D8),
      roadAlt = Color(0xFFE5DDCC),
      soil = Color(0xFFC9A87C),
      leaf = Color(0xFF6DB35F),
      trunk = Color(0xFF9A6B43),
      glass = Color(0xFFD8F3FF),
      machine = Color(0xFFF08A3C),
      screen = Color(0xFF1E2A44),
      good = Color(0xFF6CE5A2),
      bad = Color(0xFFFF9C94);
}

/// The ticket machine on two by two cells: a screen, keys, a coin slot and the
/// tray where a ticket comes out ([ticket] 0 to 1).
void paintTicketMachine(
  Iso iso,
  double x,
  double y,
  double height, {
  String text = 'TICKETS',
  Color textColor = CityColors.good,
  double ticket = 0,
}) {
  final f = y + 2, h = height;
  iso
    ..box(x - .08, y - .08, 2.16, 2.16, h * .06, const Color(0xFF6B7288))
    ..box(x, y, 2, 2, h * .88, CityColors.machine, from: h * .06)
    ..box(
      x - .06,
      y - .06,
      2.12,
      2.12,
      h * .06,
      const Color(0xFFFFD257),
      from: h * .94,
    )
    ..front(x + .2, x + 1.8, f, h * .54, h * .86, CityColors.screen)
    ..frontText(
      text,
      x + 1,
      f,
      h * .70,
      TextStyle(
        color: textColor,
        fontSize: iso.unit * .185,
        fontWeight: FontWeight.w800,
        letterSpacing: 0,
      ),
      cells: 1.45,
    );
  for (var i = 0; i < 3; i++) {
    for (var j = 0; j < 3; j++) {
      iso.front(
        x + .25 + i * .22,
        x + .42 + i * .22,
        f,
        h * (.40 - j * .1),
        h * (.47 - j * .1),
        const Color(0xFFFFF3E2),
      );
    }
  }
  iso
    ..front(x + 1.45, x + 1.52, f, h * .36, h * .48, CityColors.screen)
    ..front(x + 1.1, x + 1.8, f, h * .16, h * .28, CityColors.screen);
  if (ticket > 0) {
    iso.front(
      x + 1.2,
      x + 1.7,
      f,
      h * (.24 - .16 * ticket),
      h * .24,
      const Color(0xFFFFFFFF),
    );
  }
  for (final side in [.35, 1.15]) {
    iso.side(
      x + 2,
      y + side,
      y + side + .5,
      h * .3,
      h * .8,
      const Color(0xFFFFB57A),
    );
  }
}
