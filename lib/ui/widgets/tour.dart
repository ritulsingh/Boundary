import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../theme.dart';
import 'common.dart';

/// A hint shown at the place it is about until the user closes it.
class Tip extends StatelessWidget {
  const Tip(this.id, this.text, {super.key});
  final String id;
  final String text;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final s = state.settings;
    if (s.tipsSeen.contains(id)) return const SizedBox.shrink();
    return Notice(
      text,
      icon: Icons.lightbulb_outline,
      action: 'Got it',
      onAction: () =>
          state.updateSettings(s.copyWith(tipsSeen: {...s.tipsSeen, id})),
    );
  }
}

class TourStep {
  const TourStep(this.target, this.title, this.text, {this.tab = 0});

  /// Finds the part of the screen to highlight. Null while it is not on screen.
  final Rect? Function() target;
  final String title;
  final String text;

  /// Tab to show behind the step.
  final int tab;
}

/// Dims the app and explains one part of it at a time.
class TourOverlay extends StatefulWidget {
  const TourOverlay({
    super.key,
    required this.steps,
    required this.index,
    required this.onStep,
    required this.onDone,
  });
  final List<TourStep> steps;
  final int index;
  final ValueChanged<int> onStep;
  final VoidCallback onDone;

  @override
  State<TourOverlay> createState() => _TourOverlayState();
}

class _TourOverlayState extends State<TourOverlay> {
  Rect? hole;

  /// The target can move with the step, the window size or the text size, so
  /// it is measured after every layout.
  void _measure() {
    if (!mounted) return;
    final box = context.findRenderObject()! as RenderBox;
    final found = widget.steps[widget.index].target();
    final next = found
        ?.shift(-box.localToGlobal(Offset.zero))
        .inflate(6)
        .intersect((Offset.zero & box.size).deflate(4));
    final usable = next != null && next.width > 20 && next.height > 20;
    if ((usable ? next : null) != hole) {
      setState(() => hole = usable ? next : null);
    }
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final media = MediaQuery.of(context);
    final still = media.disableAnimations;
    return BlockSemantics(
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            Positioned.fill(
              // Taps outside the card do nothing, so no step is lost.
              child: AbsorbPointer(
                child: hole == null
                    ? const CustomPaint(painter: TourDim(null))
                    : TweenAnimationBuilder<Rect?>(
                        tween: RectTween(end: hole),
                        duration: still
                            ? Duration.zero
                            : const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        builder: (_, rect, _) =>
                            CustomPaint(painter: TourDim(rect)),
                      ),
              ),
            ),
            _place(box.biggest, media, _card(context)),
          ],
        ),
      ),
    );
  }

  /// Puts the card next to the highlighted part, on the side with more room.
  Widget _place(Size size, MediaQueryData media, Widget card) {
    const gap = 14.0, least = 230.0;
    final safe = media.padding;
    final top = safe.top + gap, bottom = safe.bottom + gap;
    final h = hole;
    Widget at({
      double? up,
      double? down,
      double left = gutter,
      Alignment align = Alignment.bottomCenter,
    }) => Positioned(
      top: up ?? top,
      bottom: down ?? bottom,
      left: left,
      right: gutter,
      child: Align(alignment: align, child: card),
    );
    if (h == null) return at(align: Alignment.center);
    // Beside a side rail.
    if (h.right < size.width * .3 && size.width >= 900) {
      return at(
        up: max(top, min(h.top, size.height - least - bottom)),
        left: h.right + gap,
        align: Alignment.topLeft,
      );
    }
    final above = h.top - gap - top;
    final below = size.height - h.bottom - gap - bottom;
    if (max(above, below) < least) {
      // Large text: cover part of the highlight rather than cut the card.
      return at(
        align: above > below ? Alignment.topCenter : Alignment.bottomCenter,
      );
    }
    return below >= above
        ? at(up: h.bottom + gap, align: Alignment.topCenter)
        : at(down: size.height - h.top + gap);
  }

  Widget _card(BuildContext context) {
    final step = widget.steps[widget.index];
    final count = widget.steps.length;
    final last = widget.index == count - 1;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Material(
        color: context.c.surface,
        elevation: 8,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                liveRegion: true,
                container: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${widget.index + 1} of $count',
                      style: context.text.labelMedium!.copyWith(
                        color: context.c.primary,
                        fontFeatures: tabular,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(step.title, style: context.text.titleLarge),
                    const SizedBox(height: 6),
                    Text(step.text, style: context.text.bodyMedium),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  if (!last)
                    TextButton(
                      onPressed: widget.onDone,
                      child: const Text('Skip tour'),
                    ),
                  if (widget.index > 0)
                    TextButton(
                      onPressed: () => widget.onStep(widget.index - 1),
                      child: const Text('Back'),
                    ),
                  FilledButton(
                    autofocus: true,
                    onPressed: last
                        ? widget.onDone
                        : () => widget.onStep(widget.index + 1),
                    child: Text(last ? 'Start studying' : 'Next'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The dark layer, with a window at [hole].
class TourDim extends CustomPainter {
  const TourDim(this.hole);
  final Rect? hole;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = const Color(0xB3000000);
    final h = hole;
    if (h == null) {
      canvas.drawRect(Offset.zero & size, dim);
      return;
    }
    final window = RRect.fromRectAndRadius(h, const Radius.circular(18));
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(window),
      dim,
    );
    canvas.drawRRect(
      window,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFFFFFFFF),
    );
  }

  @override
  bool shouldRepaint(TourDim old) => old.hole != hole;
}
