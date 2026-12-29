import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../theme.dart';

/// Two small pictures of the app to choose from.
class StylePicker extends StatelessWidget {
  const StylePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final s = state.settings;
    // Large text needs the full width.
    final below = MediaQuery.textScalerOf(context).scale(10) > 14;
    final cards = [
      for (final (id, name, detail) in const [
        ('map', 'Game map', 'Play your way through'),
        ('calm', 'Calm focus', 'Just you and the text'),
      ])
        _StyleCard(
          id: id,
          name: name,
          detail: detail,
          on: s.style == id,
          onTap: () => state.updateSettings(
            s.copyWith(style: id, tipsSeen: {...s.tipsSeen, 'style'}),
          ),
        ),
    ];
    return below
        ? Column(
            children: [cards.first, const SizedBox(height: 12), cards.last],
          )
        : IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: cards.first),
                const SizedBox(width: 12),
                Expanded(child: cards.last),
              ],
            ),
          );
  }
}

class _StyleCard extends StatelessWidget {
  const _StyleCard({
    required this.id,
    required this.name,
    required this.detail,
    required this.on,
    required this.onTap,
  });
  final String id, name, detail;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: on,
        child: Material(
          color: c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: on ? c.primary : c.line, width: on ? 3 : 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(11, 11, 11, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(15),
                        child: SizedBox(
                          width: 180,
                          child: AspectRatio(
                            aspectRatio: 140 / 150,
                            child: CustomPaint(
                              painter: id == 'map'
                                  ? _MiniMap(c.isDark)
                                  : _MiniCalm(c.isDark),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(name, style: context.text.titleSmall),
                      ),
                      Icon(
                        on ? Icons.check_circle : Icons.radio_button_off,
                        color: on ? c.primary : c.inkMuted,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(detail, style: context.text.bodySmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniMap extends CustomPainter {
  _MiniMap(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 140);
    final m = MapColors.of(dark);
    Paint fill(Color c) => Paint()..color = c;
    canvas
      ..drawRect(const Rect.fromLTWH(0, 0, 140, 150), fill(m.sky))
      ..drawPath(
        Path()
          ..moveTo(0, 62)
          ..cubicTo(40, 40, 90, 70, 140, 48)
          ..lineTo(140, 150)
          ..lineTo(0, 150),
        fill(m.far),
      )
      ..drawPath(
        Path()
          ..moveTo(0, 108)
          ..cubicTo(40, 86, 90, 118, 140, 92)
          ..lineTo(140, 150)
          ..lineTo(0, 150),
        fill(m.near),
      )
      ..drawPath(
        Path()
          ..moveTo(34, 150)
          ..cubicTo(40, 122, 104, 128, 100, 100)
          ..cubicTo(96, 72, 36, 88, 44, 62)
          ..cubicTo(50, 44, 84, 46, 88, 34),
        Paint()
          ..color = m.road
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(const Offset(50, 126), 11, fill(const Color(0xFFFFCB3D)))
      ..drawCircle(const Offset(100, 98), 15, fill(const Color(0xFF4353E8)))
      ..drawPath(
        Path()
          ..moveTo(96, 91)
          ..lineTo(107, 98)
          ..lineTo(96, 105)
          ..close(),
        fill(Colors.white),
      )
      ..drawCircle(const Offset(46, 66), 10, fill(m.stop))
      ..drawCircle(const Offset(90, 34), 14, fill(m.boss));
  }

  @override
  bool shouldRepaint(_MiniMap old) => old.dark != dark;
}

class _MiniCalm extends CustomPainter {
  _MiniCalm(this.dark);
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 140);
    final c = dark ? BColors.calmDark : BColors.calmLight;
    Paint fill(Color c) => Paint()..color = c;
    void bar(double x, double y, double w, double h, Color c) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(h / 2),
          ),
          fill(c),
        );
    canvas.drawRect(const Rect.fromLTWH(0, 0, 140, 150), fill(c.bg));
    TextPainter(
        text: TextSpan(
          text: '24',
          style: TextStyle(
            fontFamily: 'Instrument Sans',
            fontSize: 48,
            height: 1,
            letterSpacing: -3,
            fontWeight: FontWeight.w500,
            color: c.ink,
          ),
        ),
        textDirection: TextDirection.ltr,
      )
      ..layout()
      ..paint(canvas, const Offset(12, 14));
    bar(14, 71, 112, 2, c.line);
    bar(14, 71, 58, 3, c.primary);
    bar(14, 83, 74, 8, c.ink);
    bar(14, 99, 112, 20, c.primary);
    bar(14, 129, 112, 2, c.line);
    bar(14, 141, 112, 2, c.line);
  }

  @override
  bool shouldRepaint(_MiniCalm old) => old.dark != dark;
}
