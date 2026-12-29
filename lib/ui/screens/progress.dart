import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../logic/analytics.dart';
import '../../logic/models.dart';
import '../../logic/scoring.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/tour.dart';
import 'mock_results.dart';
import 'practice.dart';

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final a = state.analytics;
    final streak = state.streak;
    return PageBody(
      children: [
        HeroCard(
          label: 'Readiness',
          title: a.verdict.label,
          detail: a.verdict == Verdict.ready
              ? 'Your last mocks and every chapter look good.'
              : 'Aim for ${state.config.readyScore} or more in three mocks, with every chapter at 60%.',
          value: a.readiness / 100,
          number: '${a.readiness}',
          status: 'of 100',
        ),
        const SizedBox(height: 12),
        Panel(
          child: LayoutBuilder(
            builder: (context, box) {
              final columns = box.maxWidth >= 520 ? 4 : 2;
              final width = (box.maxWidth - 16 * (columns - 1)) / columns;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (final (label, value) in [
                    ('Questions answered', '${a.answered}'),
                    (
                      'Correct',
                      a.overall.total == 0 ? '–' : percent(a.overall.ratio),
                    ),
                    ('Study time', duration(state.totalStudyMs)),
                    (
                      'Streak (best ${streak.best})',
                      plural(streak.current, 'day'),
                    ),
                  ])
                    SizedBox(
                      width: width,
                      child: MergeSemantics(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              value,
                              style: context.text.headlineSmall!.copyWith(
                                fontSize: 24,
                                fontFeatures: tabular,
                              ),
                            ),
                            Text(label, style: context.text.bodySmall),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const SectionTitle('Mastery by chapter'),
        Tip(
          'progress',
          'The line across each bar is the pass mark, ${percent(state.config.passRatio)}. Try to get every chapter past it.',
        ),
        for (final c in state.bank.chapters)
          () {
            final m = a.chapter(c.id);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${c.id}. ${c.title}',
                          style: context.text.labelMedium,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        m.enoughData ? '${m.percent}%' : 'Not enough data',
                        style: context.text.bodySmall!.copyWith(
                          fontFeatures: tabular,
                        ),
                      ),
                    ],
                  ),
                  ExcludeSemantics(
                    child: MasteryBar(
                      color: context.c.chapter(c.id),
                      value: m.enoughData ? m.value : 0,
                      mark: state.config.passRatio,
                    ),
                  ),
                ],
              ),
            );
          }(),
        const SectionTitle('Accuracy by topic'),
        for (final c in state.bank.chapters)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (final t in c.topics) _TopicTile(chapter: c.id, topic: t),
                for (var i = c.topics.length; i < 5; i++)
                  const Expanded(child: SizedBox()),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Text(
          'Stronger colour means more right answers. Grey means not tried yet. Tap a topic to practise it.',
          style: context.text.bodySmall,
        ),
        const SectionTitle('Mock exam scores'),
        a.scoredMocks.isEmpty
            ? Text(
                'Your scores appear here after your first mock exam.',
                style: context.text.bodySmall,
              )
            : _MockChart(mocks: a.scoredMocks, config: state.config),
        const SectionTitle('Accuracy by knowledge level'),
        for (final (k, name) in const [
          (1, 'K1 Remember'),
          (2, 'K2 Understand'),
          (3, 'K3 Apply'),
        ])
          () {
            final t = a.byKLevel[k] ?? Tally();
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(name, style: context.text.labelMedium),
                      ),
                      Text(
                        t.total == 0
                            ? 'Not tried yet'
                            : '${percent(t.ratio)} of ${t.total}',
                        style: context.text.bodySmall!.copyWith(
                          fontFeatures: tabular,
                        ),
                      ),
                    ],
                  ),
                  ExcludeSemantics(
                    child: MasteryBar(
                      value: t.ratio,
                      mark: state.config.passRatio,
                    ),
                  ),
                ],
              ),
            );
          }(),
      ],
    );
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({required this.chapter, required this.topic});
  final int chapter;
  final Topic topic;

  @override
  Widget build(BuildContext context) {
    final m = AppScope.of(context).analytics.topic(topic.id);
    final c = context.c;
    final tried = m.answers > 0;
    // One hue, stronger with accuracy.
    final fill = tried
        ? Color.alphaBlend(
            c.primary.withValues(alpha: .1 + .9 * m.accuracy),
            c.bg,
          )
        : c.line;
    double contrast(Color text) {
      final a = text.computeLuminance() + .05,
          b = fill.computeLuminance() + .05;
      return max(a, b) / min(a, b);
    }

    final ink = contrast(c.ink) >= contrast(c.bg) ? c.ink : c.bg;
    final value = tried ? percent(m.accuracy) : '–';
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Tooltip(
          message: '${topic.id} ${topic.title}',
          excludeFromSemantics: true,
          child: Semantics(
            button: true,
            label:
                '${topic.id} ${topic.title}, ${tried ? '$value correct' : 'not tried yet'}',
            excludeSemantics: true,
            onTap: () => showSetup(context, chapter: chapter, topic: topic.id),
            child: Material(
              color: fill,
              borderRadius: BorderRadius.circular(8),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () =>
                    showSetup(context, chapter: chapter, topic: topic.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      Text(
                        topic.id,
                        style: context.text.labelSmall!.copyWith(color: ink),
                      ),
                      FittedBox(
                        child: Text(
                          value,
                          style: context.text.labelMedium!.copyWith(
                            color: ink,
                            fontWeight: FontWeight.w700,
                            fontFeatures: tabular,
                          ),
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
    );
  }
}

/// Score per mock, with the pass mark as a horizontal line. Tap a point to
/// read it.
class _MockChart extends StatefulWidget {
  const _MockChart({required this.mocks, required this.config});
  final List<MockAttempt> mocks;
  final ExamConfig config;

  @override
  State<_MockChart> createState() => _MockChartState();
}

class _MockChartState extends State<_MockChart> {
  static const left = 32.0, right = 14.0, height = 190.0;
  int? picked;

  @override
  Widget build(BuildContext context) {
    // The latest 20 fit a phone; older ones stay in the export.
    final mocks = widget.mocks.length > 20
        ? widget.mocks.sublist(widget.mocks.length - 20)
        : widget.mocks;
    final index = (picked ?? mocks.length - 1).clamp(0, mocks.length - 1);
    final m = mocks[index];
    final max = widget.config.questionCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label:
              'Mock scores, oldest first: ${mocks.map((m) => '${m.score}').join(', ')}. Pass mark ${widget.config.passMark}.',
          child: LayoutBuilder(
            builder: (context, box) {
              void pick(double x) {
                if (mocks.length < 2) return;
                final step = (box.maxWidth - left - right) / (mocks.length - 1);
                setState(
                  () => picked = ((x - left) / step).round().clamp(
                    0,
                    mocks.length - 1,
                  ),
                );
              }

              return MouseRegion(
                onHover: (e) => pick(e.localPosition.dx),
                child: GestureDetector(
                  onTapDown: (d) => pick(d.localPosition.dx),
                  onHorizontalDragUpdate: (d) => pick(d.localPosition.dx),
                  child: CustomPaint(
                    size: Size(box.maxWidth, height),
                    painter: _ChartPainter(
                      [for (final m in mocks) m.score!],
                      index,
                      max,
                      widget.config.passMark,
                      context.c,
                      context.text.labelSmall!.copyWith(
                        color: context.c.inkMuted,
                        fontFeatures: tabular,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        ExcludeSemantics(
          child: Text(
            'Dashed line: pass mark, ${widget.config.passMark} of $max.',
            style: context.text.bodySmall!.copyWith(color: context.c.inkMuted),
          ),
        ),
        const SizedBox(height: 10),
        Panel(
          onTap: () => push<void>(context, MockResults(mockId: m.id)),
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${MaterialLocalizations.of(context).formatMediumDate(DateTime.fromMillisecondsSinceEpoch(m.startedAt))}: '
                  '${m.score}/$max, ${m.passed! ? 'pass' : 'fail'}',
                  style: context.text.titleSmall,
                ),
              ),
              Icon(Icons.chevron_right, color: context.c.inkMuted),
            ],
          ),
        ),
      ],
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(
    this.scores,
    this.picked,
    this.max,
    this.pass,
    this.c,
    this.label,
  );
  final List<int> scores;
  final int picked, max, pass;
  final BColors c;
  final TextStyle label;

  @override
  void paint(Canvas canvas, Size size) {
    const left = _MockChartState.left,
        right = _MockChartState.right,
        top = 10.0,
        bottom = 10.0;
    double y(num v) => top + (size.height - top - bottom) * (1 - v / max);
    double x(int i) => scores.length == 1
        ? (left + size.width - right) / 2
        : left + (size.width - left - right) * i / (scores.length - 1);
    void text(String s, Offset at, {bool rightAlign = false, Color? color}) {
      final p = TextPainter(
        text: TextSpan(
          text: s,
          style: label.copyWith(color: color),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      p.paint(
        canvas,
        Offset(rightAlign ? at.dx - p.width : at.dx, at.dy - p.height / 2),
      );
    }

    for (final v in [0, max ~/ 2, max]) {
      canvas.drawLine(
        Offset(left, y(v)),
        Offset(size.width - right, y(v)),
        Paint()..color = c.line,
      );
      text('$v', Offset(left - 8, y(v)), rightAlign: true);
    }
    // Dashed pass mark, explained in the caption below the chart.
    final pen = Paint()
      ..color = c.ink
      ..strokeWidth = 1.5;
    for (var d = left; d < size.width - right; d += 8) {
      canvas.drawLine(
        Offset(d, y(pass)),
        Offset(min(d + 4, size.width - right), y(pass)),
        pen,
      );
    }
    text('$pass', Offset(left - 8, y(pass)), rightAlign: true, color: c.ink);

    final line = Path();
    for (var i = 0; i < scores.length; i++) {
      i == 0
          ? line.moveTo(x(i), y(scores[i]))
          : line.lineTo(x(i), y(scores[i]));
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = c.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    for (var i = 0; i < scores.length; i++) {
      final at = Offset(x(i), y(scores[i]));
      final r = i == picked ? 6.5 : 4.0;
      canvas
        ..drawCircle(at, r + 2, Paint()..color = c.bg)
        ..drawCircle(at, r, Paint()..color = c.primary);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.scores != scores || old.picked != picked || old.c != c;
}
