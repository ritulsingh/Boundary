import 'package:material_ui/material_ui.dart';

import '../../logic/drills/drill.dart';
import '../../logic/models.dart';
import '../../logic/practice.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/md_text.dart';
import '../widgets/tour.dart';
import 'drills.dart';
import 'explainer.dart';
import 'session.dart';

/// Opens the lesson at the part that covers [question].
void openLesson(BuildContext context, Question question) => push<void>(
  context,
  LessonScreen(topic: question.topic, objective: question.lo),
);

const _drills = {
  '4.2': [
    DrillType.equivalence,
    DrillType.bva2,
    DrillType.bva3,
    DrillType.decisionTable,
    DrillType.stateTransition,
  ],
  '4.3': [DrillType.codeCoverage],
  '5.1': [DrillType.threePoint, DrillType.ratio, DrillType.prioritisation],
};

/// Opens the moving pictures of a lesson or of one part.
class _Watch extends StatelessWidget {
  const _Watch(this.explainers, {required this.title});
  final List<Explainer> explainers;
  final String title;

  @override
  Widget build(BuildContext context) {
    final time = explainers.fold(Duration.zero, (sum, e) => sum + e.time);
    final s = time.inSeconds;
    return LinkPanel(
      icon: Icons.play_arrow_rounded,
      color: context.c.chapter(4),
      title: title,
      subtitle:
          'Moving pictures, ${s < 60 ? 'under 1 min' : 'about ${(s / 60).round()} min'}',
      onTap: () => push<void>(context, ExplainerScreen(explainers: explainers)),
    );
  }
}

/// Text in one scroll view, with a bar that shows how far you are.
class _Reader extends StatefulWidget {
  const _Reader({
    super.key,
    required this.title,
    required this.children,
    this.actions,
    this.progress,
  });
  final String title;
  final List<Widget> children;
  final List<Widget>? actions;

  /// Fills the bar. Null follows the scrolling.
  final double? progress;

  @override
  State<_Reader> createState() => _ReaderState();
}

class _ReaderState extends State<_Reader> {
  final _scroll = ScrollController();
  final _read = ValueNotifier<double>(0);

  @override
  void dispose() {
    _scroll.dispose();
    _read.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      bottom: PreferredSize(
        preferredSize: Size.fromHeight(context.calm ? 4 : 16),
        child: ExcludeSemantics(
          child: ValueListenableBuilder(
            valueListenable: _read,
            builder: (context, v, _) => Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.calm ? 0 : gutter,
              ),
              child: LinearProgressIndicator(
                value: widget.progress ?? v,
                minHeight: context.calm ? 4 : 14,
                borderRadius: BorderRadius.circular(context.calm ? 0 : 7),
                color: context.calm ? context.c.primary : context.c.accent,
                backgroundColor: context.c.line,
              ),
            ),
          ),
        ),
      ),
    ),
    body: NotificationListener<ScrollNotification>(
      onNotification: (n) {
        final m = n.metrics;
        if (m.axis == Axis.vertical && m.maxScrollExtent > 0) {
          _read.value = (m.pixels / m.maxScrollExtent).clamp(0, 1);
        }
        return false;
      },
      child: Scrollbar(
        controller: _scroll,
        child: SingleChildScrollView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(gutter, 16, gutter, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720 - 2 * gutter),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: widget.children,
              ),
            ),
          ),
        ),
      ),
    ),
    bottomNavigationBar: widget.actions == null
        ? null
        : ActionBar(children: widget.actions!),
  );
}

/// One lesson in short parts: what it covers, one page for each learning
/// objective, then the key points.
class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.topic, this.objective});
  final String topic;

  /// Opens at this part instead of at the start.
  final String? objective;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  final _watch = Stopwatch()..start();

  /// 0 is the start page, then the parts, then the key points.
  int _page = 0;

  @override
  void initState() {
    super.initState();
    final sections = AppScope.read(context).lessons[widget.topic]?.sections;
    _page =
        1 +
        (sections?.indexWhere((s) => s.objective == widget.objective) ?? -1);
  }

  void _finish() {
    AppScope.read(context)
        .finishLesson(widget.topic, _watch.elapsedMilliseconds);
    _watch.reset();
  }

  void _open(int page) => setState(() => _page = page);

  Future<void> _test() async {
    _finish();
    final state = AppScope.read(context);
    _watch.stop();
    await push<void>(
      context,
      SessionScreen(
        title: 'Lesson ${widget.topic}',
        mode: AnswerMode.practice,
        questions: buildSession(
          matchQuestions(state.bank, state.stats, topics: {widget.topic}),
          state.stats,
          5,
          state.newSeed(),
        ),
      ),
    );
    _watch.start();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final lesson = state.lessons[widget.topic];
    if (lesson == null) {
      return const Scaffold(body: EmptyState(title: 'No lesson here yet'));
    }
    final parts = lesson.sections.length;
    final last = parts + 1;
    return _Reader(
      key: ValueKey(_page), // every page starts at the top
      title: 'Lesson ${lesson.topic}',
      progress: _page / last,
      actions: _page == 0
          ? [
              FilledButton(
                onPressed: () => _open(1),
                child: const Text('Start lesson'),
              ),
            ]
          : _page < last
          ? [
              OutlinedButton(
                onPressed: () => _open(_page - 1),
                child: const Text('Previous'),
              ),
              FilledButton(
                onPressed: () => _open(_page + 1),
                child: Text(_page == parts ? 'Key points' : 'Next part'),
              ),
            ]
          : _lastActions(context, lesson),
      children: _page == 0
          ? _start(context, lesson)
          : _page < last
          ? _part(context, lesson, lesson.sections[_page - 1])
          : _keyPoints(context, lesson),
    );
  }

  List<Widget> _lastActions(BuildContext context, Lesson lesson) {
    final all = AppScope.of(context).lessons.all;
    final at = all.indexOf(lesson);
    final next = at + 1 < all.length ? all[at + 1] : null;
    return [
      OutlinedButton(
        onPressed: () {
          _finish();
          next == null
              ? Navigator.pop(context)
              : Navigator.pushReplacement(
                  context,
                  pageRoute<void>(context, LessonScreen(topic: next.topic)),
                );
        },
        child: Text(next == null ? 'Finish' : 'Next lesson'),
      ),
      FilledButton(onPressed: _test, child: const Text('Test yourself')),
    ];
  }

  Widget _title(BuildContext context, String text) => Semantics(
    header: true,
    child: Text(text, style: context.text.headlineSmall),
  );

  List<Widget> _start(BuildContext context, Lesson lesson) {
    final state = AppScope.of(context);
    final (fewest, most) = state.config.questionsOn(lesson.topic);
    return [
      _title(context, state.bank.topicTitle(lesson.topic)),
      const SizedBox(height: 6),
      Text(
        lesson.summary,
        style: context.text.bodyLarge!.copyWith(color: context.c.inkMuted),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          Tag('${lesson.minutes} min', icon: Icons.schedule),
          if (most > 0)
            Tag(
              '${fewest == most
                  ? most
                  : fewest == 0
                  ? 'Up to $most'
                  : '$fewest to $most'} exam '
              '${most == 1 ? 'question' : 'questions'}',
              icon: Icons.quiz_outlined,
            ),
          if (state.isRead(lesson.topic))
            Tag('Read', icon: Icons.check, color: context.c.correct),
        ],
      ),
      const SizedBox(height: 16),
      const Tip(
        'lesson',
        'Each lesson comes in short parts. At the end you get the key points, and “Test yourself” asks you 5 questions.',
      ),
      if (lesson.explainers.isNotEmpty)
        _Watch(lesson.explainers, title: 'Watch it first'),
      const SectionTitle('In this lesson'),
      for (final (i, s) in lesson.sections.indexed)
        Panel(
          onTap: () => _open(i + 1),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              _Number(i + 1, color: context.c.chapter(lesson.chapter)),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  s.title,
                  style: context.text.titleSmall!.copyWith(fontSize: 16),
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: context.c.inkMuted),
            ],
          ),
        ),
    ];
  }

  List<Widget> _part(BuildContext context, Lesson lesson, LessonSection s) {
    // A card for each heading keeps every step short.
    final cards = '\n${s.body}'.split('\n### ');
    return [
      Text(
        'Part $_page of ${lesson.sections.length}',
        style: context.text.labelMedium!.copyWith(
          color: context.calm
              ? context.c.inkMuted
              : context.c.chapter(lesson.chapter),
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 2),
      _title(context, s.title),
      const SizedBox(height: 4),
      Text(switch (s.kLevel) {
        1 => 'For the exam: remember this (K1)',
        2 => 'For the exam: understand and explain this (K2)',
        _ => 'For the exam: be able to do this (K3)',
      }, style: context.text.bodySmall),
      const SizedBox(height: 14),
      if (lesson.explainer(s.objective) case final e?)
        _Watch([e], title: 'Watch: ${e.title}'),
      for (final (i, body) in cards.indexed)
        if (body.trim().isNotEmpty)
          Panel(
            child: MdText(
              i == 0 ? body.trim() : '### ${body.trim()}',
              style: context.text.bodyLarge,
            ),
          ),
      if (s.objective.isNotEmpty)
        Text('Syllabus ${s.objective}', style: context.text.bodySmall),
    ];
  }

  List<Widget> _keyPoints(BuildContext context, Lesson lesson) {
    final drills = _drills[lesson.topic] ?? const <DrillType>[];
    return [
      _title(context, 'Key points'),
      const SizedBox(height: 4),
      Text(
        'Can you explain each one in your own words?',
        style: context.text.bodySmall,
      ),
      const SizedBox(height: 14),
      for (final (i, k) in lesson.keyPoints.indexed)
        Panel(
          child: Row(
            children: [
              _Number(i + 1, color: context.c.chapter(lesson.chapter)),
              const SizedBox(width: 14),
              Expanded(child: MdText(k, style: context.text.bodyLarge)),
            ],
          ),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => _open(0),
          icon: const Icon(Icons.replay, size: 18),
          label: const Text('Go through the lesson again'),
        ),
      ),
      if (drills.isNotEmpty) ...[
        const SectionTitle('Practise the method'),
        for (final d in drills)
          LinkPanel(
            icon: Icons.calculate_outlined,
            title: d.title,
            subtitle: d.subtitle,
            onTap: () => DrillsScreen.setup(context, d),
          ),
      ],
    ];
  }
}

class _Number extends StatelessWidget {
  const _Number(this.value, {required this.color});
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 34,
      height: 34,
      padding: const EdgeInsets.all(6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.c.tint(context.calm ? context.c.inkMuted : color),
        shape: BoxShape.circle,
      ),
      child: FittedBox(
        child: Text(
          '$value',
          style: context.text.titleSmall!.copyWith(
            color: context.calm ? context.c.ink : color,
          ),
        ),
      ),
    ),
  );
}

class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key, required this.guide});
  final Guide guide;

  @override
  Widget build(BuildContext context) => _Reader(
    title: guide.title,
    children: [
      Text(
        guide.summary,
        style: context.text.bodyLarge!.copyWith(color: context.c.inkMuted),
      ),
      const SizedBox(height: 16),
      // One card for each heading.
      for (final part in '\n${guide.body}'.split('\n### ').skip(1))
        Panel(child: MdText('### $part')),
    ],
  );
}
