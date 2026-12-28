import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/games/game.dart';
import '../../logic/games/guild.dart';
import '../../logic/models.dart';
import '../../logic/scoring.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/question_view.dart';
import 'mock_results.dart';
import 'session.dart';
import 'victory.dart';

/// The exam itself. Everything is saved as it changes, and the timer only ever
/// compares the clock with the stored end time.
class MockExamScreen extends StatefulWidget {
  const MockExamScreen({super.key});

  @override
  State<MockExamScreen> createState() => _MockExamScreenState();
}

class _MockExamScreenState extends State<MockExamScreen>
    with WidgetsBindingObserver {
  static const minute = 60000;
  final _scroll = ScrollController();
  final _watch = Stopwatch()..start();
  late final String mockId;
  late final List<Question> questions;
  late Timer _ticker;
  int _ticks = 0;
  int? _lastRemaining;

  /// Minutes named in the banner: 10, 5 or 1. Null when hidden.
  int? warning;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    final state = AppScope.read(context);
    final m = state.openMock!;
    mockId = m.id;
    questions = state.mockQuestions(m);
    WidgetsBinding.instance.addObserver(this);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  @override
  void dispose() {
    _ticker.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _watch.start();
      tick();
    } else {
      _watch.stop();
    }
  }

  void tick() {
    final state = AppScope.read(context);
    final m = state.openMock;
    if (_leaving || m == null) return;
    final now = state.now.millisecondsSinceEpoch;
    if (mustEndMock(m, now)) return finish(SubmitReason.timeout);
    if (++_ticks % 15 == 0) state.touchMock();
    final left = m.endsAt - now;
    final before = _lastRemaining;
    if (before != null) {
      for (final w in [10, 5, 1]) {
        if (before > w * minute && left <= w * minute) warning = w;
      }
    }
    _lastRemaining = left;
    setState(() {});
  }

  void go(int index) {
    final spent = _watch.elapsedMilliseconds;
    _watch.reset();
    AppScope.read(context).moveMock(index, spent);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void finish(SubmitReason reason) {
    _leaving = true;
    final state = AppScope.read(context);
    go(state.openMock!.currentIndex);
    state.submitMock(reason);
    final navigator = Navigator.of(context)..popUntil((r) => r.isFirst);
    final m = state.mock(mockId)!;
    final results = MockResults(mockId: mockId);
    if (!m.passed!) {
      navigator.push(pageRoute<void>(context, results));
      return;
    }
    final total = m.questionIds.length;
    navigator.push(
      pageRoute<void>(
        context,
        Builder(
          builder: (context) => VictoryScreen(
            title: 'EXAM CLEARED',
            boss: examBoss,
            result: '${m.score} of $total right',
            note: 'This was a practice exam. The certificate comes from the real one.',
            color: BColors.light.chapter(4),
            crown: true,
            // The pass mark decides. Stars only make the scene bigger.
            stars: max(1, starsFor(m.score!, total)),
            onDone: () => Navigator.pushReplacement(
              context,
              pageRoute<void>(context, results),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> submit() async {
    final m = AppScope.read(context).openMock!;
    final open = questions.length - m.answers.length;
    final flagged = m.flagged.length;
    final parts = [
      if (open > 0) '$open unanswered',
      if (flagged > 0) '$flagged flagged',
    ];
    final ok = await confirm(
      context,
      title: 'Submit exam?',
      message: parts.isEmpty
          ? 'You have answered every question.'
          : 'You have ${parts.join(' and ')} ${(flagged > 0 ? flagged : open) == 1 ? 'question' : 'questions'}.',
      action: 'Submit',
    );
    if (ok && mounted && !_leaving) finish(SubmitReason.user);
  }

  KeyEventResult onKey(FocusNode _, KeyEvent e) {
    final state = AppScope.read(context);
    final m = state.openMock;
    if (e is! KeyDownEvent || m == null) return KeyEventResult.ignored;
    final q = questions[m.currentIndex];
    final pick = answerKeyIndex(e.logicalKey);
    if (pick != null) {
      state.answerMock(q.id, m.optionOrder[q.id]![pick]);
    } else if (e.logicalKey == LogicalKeyboardKey.arrowRight &&
        m.currentIndex < questions.length - 1) {
      go(m.currentIndex + 1);
    } else if (e.logicalKey == LogicalKeyboardKey.arrowLeft &&
        m.currentIndex > 0) {
      go(m.currentIndex - 1);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Future<void> showPalette() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheet) => SingleChildScrollView(
      child: Palette(
        questions: questions,
        onJump: (i) {
          Navigator.pop(sheet);
          go(i);
        },
        onSubmit: () {
          Navigator.pop(sheet);
          submit();
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final m = state.openMock;
    if (m == null) return const Scaffold();
    final index = m.currentIndex;
    final q = questions[index];
    final flagged = m.flagged.contains(q.id);
    final left = m.endsAt - state.now.millisecondsSinceEpoch;
    final last = index == questions.length - 1;

    final questionPage = PageBody(
      controller: _scroll,
      children: [
        const SizedBox(height: 8),
        QuestionView(
          key: ValueKey(q.id),
          question: q,
          order: m.optionOrder[q.id]!,
          chosen: m.answers[q.id],
          onSelect: (id) => state.answerMock(q.id, id),
        ),
      ],
    );

    // The time warning stays above the scrolling question, always in view.
    final content = Column(
      children: [
        if (warning != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 8, gutter, 0),
            child: Notice(
              '${plural(warning!, 'minute')} left',
              color: warning! > 5 ? context.c.flag : context.c.wrong,
              icon: Icons.timer_outlined,
              action: 'OK',
              onAction: () => setState(() => warning = null),
            ),
          ),
        Expanded(child: questionPage),
      ],
    );

    return Focus(
      autofocus: true,
      onKeyEvent: onKey,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Leave exam. The clock keeps running.',
            onPressed: () {
              go(index);
              Navigator.pop(context);
              toast(context, 'Exam saved. The clock keeps running.');
            },
          ),
          titleSpacing: 0,
          title: Row(
            children: [
              TimerPill(ms: left),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  '${index + 1}/${questions.length}',
                  semanticsLabel:
                      'Question ${index + 1} of ${questions.length}',
                  style: context.text.titleSmall!.copyWith(
                    fontFeatures: tabular,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: Icon(flagged ? Icons.flag : Icons.outlined_flag),
              color: flagged ? context.c.flag : null,
              tooltip: flagged ? 'Remove flag' : 'Flag for later',
              onPressed: () => state.toggleFlag(q.id),
            ),
            if (!context.wide)
              IconButton(
                icon: const Icon(Icons.grid_view),
                tooltip: 'Questions',
                onPressed: showPalette,
              ),
            const SizedBox(width: 4),
          ],
        ),
        body: context.wide
            ? Row(
                children: [
                  Expanded(child: content),
                  const VerticalDivider(width: 1),
                  SizedBox(
                    width: 340,
                    child: SingleChildScrollView(
                      child: Palette(
                        questions: questions,
                        onJump: go,
                        onSubmit: submit,
                      ),
                    ),
                  ),
                ],
              )
            : content,
        bottomNavigationBar: ActionBar(
          children: [
            OutlinedButton(
              onPressed: index == 0 ? null : () => go(index - 1),
              child: const Text('Previous'),
            ),
            last
                ? FilledButton(onPressed: submit, child: const Text('Submit'))
                : FilledButton(
                    onPressed: () => go(index + 1),
                    child: const Text('Next'),
                  ),
          ],
        ),
      ),
    );
  }
}

class TimerPill extends StatelessWidget {
  const TimerPill({super.key, required this.ms});
  final int ms;

  @override
  Widget build(BuildContext context) {
    const minute = 60000;
    final color = ms <= 5 * minute
        ? context.c.wrong
        : ms <= 10 * minute
        ? context.c.flag
        : context.c.ink;
    // The label changes once a minute and is not a live region, so screen
    // readers never read out the seconds.
    return Semantics(
      label: '${plural((ms / minute).ceil(), 'minute')} left',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: context.c.tint(color),
          border: Border.all(color: color.withValues(alpha: .4)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.timer_outlined, size: 16, color: color),
            const SizedBox(width: 5),
            Text(
              clock(ms),
              style: context.text.titleSmall!.copyWith(
                color: color,
                fontFeatures: tabular,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The question grid: answered cells are filled, flagged ones carry a flag.
class Palette extends StatelessWidget {
  const Palette({
    super.key,
    required this.questions,
    required this.onJump,
    required this.onSubmit,
  });
  final List<Question> questions;
  final ValueChanged<int> onJump;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final m = AppScope.of(context).openMock;
    if (m == null) return const SizedBox.shrink();
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.fromLTRB(gutter, 8, gutter, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Questions', style: context.text.titleMedium),
          const SizedBox(height: 4),
          Text(
            '${m.answers.length} answered, ${questions.length - m.answers.length} unanswered, ${m.flagged.length} flagged',
            style: context.text.bodySmall,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, q) in questions.indexed)
                () {
                  final answered = m.answers.containsKey(q.id);
                  final flagged = m.flagged.contains(q.id);
                  final current = i == m.currentIndex;
                  return Semantics(
                    button: true,
                    selected: current,
                    label:
                        'Question ${i + 1}, ${answered ? 'answered' : 'unanswered'}${flagged ? ', flagged' : ''}',
                    excludeSemantics: true,
                    onTap: () => onJump(i),
                    child: SizedBox.square(
                      dimension: 46,
                      child: Material(
                        color: answered ? c.primary : c.bg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: BorderSide(
                            color: current
                                ? c.ink
                                : answered
                                ? c.primary
                                : c.inkMuted,
                            width: current ? 3 : 1,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => onJump(i),
                          child: Stack(
                            children: [
                              Center(
                                child: Text(
                                  '${i + 1}',
                                  textScaler: TextScaler.noScaling,
                                  style: context.text.labelMedium!.copyWith(
                                    color: answered ? c.onPrimary : c.ink,
                                    fontFeatures: tabular,
                                  ),
                                ),
                              ),
                              if (flagged)
                                Positioned(
                                  top: 0,
                                  right: 0,
                                  child: Container(
                                    color: c.flag,
                                    padding: const EdgeInsets.all(1),
                                    child: Icon(
                                      Icons.flag,
                                      size: 12,
                                      color: c.bg,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }(),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: onSubmit, child: const Text('Submit exam')),
        ],
      ),
    );
  }
}
