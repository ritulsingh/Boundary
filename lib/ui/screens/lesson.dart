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

/// Long text in one scroll view, with a thin bar that shows how far you are.
class _Reader extends StatefulWidget {
  const _Reader({required this.title, required this.children, this.actions});
  final String title;
  final List<Widget> children;
  final List<Widget>? actions;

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
        preferredSize: const Size.fromHeight(3),
        child: ExcludeSemantics(
          child: ValueListenableBuilder(
            valueListenable: _read,
            builder: (context, v, _) => LinearProgressIndicator(
              value: v,
              minHeight: 3,
              color: context.c.primary,
              backgroundColor: context.c.line,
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

class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.topic, this.objective});
  final String topic;

  /// Opens at this section instead of at the top.
  final String? objective;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  final _watch = Stopwatch()..start();
  final _target = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.objective != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final at = _target.currentContext;
        if (at != null) Scrollable.ensureVisible(at);
      });
    }
  }

  void _finish() {
    AppScope.read(context)
        .finishLesson(widget.topic, _watch.elapsedMilliseconds);
    _watch.reset();
  }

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
    final all = state.lessons.all;
    final lesson = state.lessons[widget.topic];
    if (lesson == null) {
      return const Scaffold(body: EmptyState(title: 'No lesson here yet'));
    }
    final at = all.indexOf(lesson);
    final next = at + 1 < all.length ? all[at + 1] : null;
    final (fewest, most) = state.config.questionsOn(lesson.topic);
    final drills = _drills[lesson.topic] ?? const <DrillType>[];
    return _Reader(
      title: 'Lesson ${lesson.topic}',
      actions: [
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
      ],
      children: [
        Semantics(
          header: true,
          child: Text(
            state.bank.topicTitle(lesson.topic),
            style: context.text.headlineSmall,
          ),
        ),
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
          'When you finish, use the buttons below. Both mark the lesson as read, and “Test yourself” also asks you 5 questions about it.',
        ),
        for (final s in lesson.sections)
          Panel(
            key: s.objective == widget.objective ? _target : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${s.objective}   K${s.kLevel} '
                  '${const ['Remember', 'Understand', 'Apply'][s.kLevel - 1]}',
                  style: context.text.labelMedium!.copyWith(
                    color: context.c.primary,
                    fontFeatures: tabular,
                  ),
                ),
                const SizedBox(height: 2),
                Semantics(
                  header: true,
                  child: Text(s.title, style: context.text.titleLarge),
                ),
                const SizedBox(height: 12),
                MdText(s.body),
              ],
            ),
          ),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text('Key points', style: context.text.titleLarge),
              ),
              const SizedBox(height: 10),
              for (final k in lesson.keyPoints)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2, right: 10),
                        child: Icon(
                          Icons.check_circle_outline,
                          size: 20,
                          color: context.c.primary,
                        ),
                      ),
                      Expanded(child: MdText(k)),
                    ],
                  ),
                ),
            ],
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
      ],
    );
  }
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
