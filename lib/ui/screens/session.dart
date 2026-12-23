import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../logic/models.dart';
import '../../logic/rng.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/tour.dart';
import '../widgets/question_view.dart';
import 'question_detail.dart';

/// Practice and review: answer, check, read the explanation, go on.
class SessionScreen extends StatefulWidget {
  const SessionScreen({
    super.key,
    required this.title,
    required this.mode,
    required this.questions,
  });
  final String title;
  final AnswerMode mode;
  final List<Question> questions;

  @override
  State<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends State<SessionScreen> {
  final _keys = FocusNode(debugLabel: 'session');
  final _explanation = FocusNode(
    debugLabel: 'explanation',
    skipTraversal: true,
  );
  final _scroll = ScrollController();
  final _panelKey = GlobalKey();
  final _watch = Stopwatch()..start();
  final Map<String, String> chosen = {};
  late final String sessionId = AppScope.read(context).newSessionId();
  late final Map<String, List<String>> order;
  int index = 0;
  int totalMs = 0;
  String? selected;
  bool checked = false;
  bool showExplanation = false;
  bool finished = false;

  Question get question => widget.questions[index];

  @override
  void initState() {
    super.initState();
    final rng = Rng(DateTime.now().microsecondsSinceEpoch);
    order = {
      for (final q in widget.questions)
        q.id: rng.shuffled(q.options.map((o) => o.id)),
    };
  }

  @override
  void dispose() {
    _keys.dispose();
    _explanation.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void check() {
    if (selected == null || checked) return;
    final state = AppScope.read(context);
    final ms = _watch.elapsedMilliseconds;
    state.recordAnswer(
      question: question,
      chosen: selected!,
      mode: widget.mode,
      sessionId: sessionId,
      msSpent: ms,
    );
    if (state.settings.soundAndHaptics) {
      SystemSound.play(SystemSoundType.click);
      HapticFeedback.mediumImpact();
    }
    totalMs += ms;
    chosen[question.id] = selected!;
    setState(() {
      checked = true;
      showExplanation =
          state.settings.explanationsAlways || selected != question.correct;
    });
    if (showExplanation) _revealExplanation();
  }

  void _revealExplanation() =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _panelKey.currentContext;
        if (!mounted || target == null) return;
        _explanation.requestFocus();
        Scrollable.ensureVisible(
          target,
          alignment: .35,
          duration: Duration(milliseconds: context.reduceMotion ? 0 : 200),
          curve: Curves.easeOut,
        );
      });

  void next() {
    if (index + 1 == widget.questions.length) {
      setState(() => finished = true);
      return;
    }
    setState(() {
      index++;
      selected = null;
      checked = false;
      showExplanation = false;
    });
    _watch.reset();
    _scroll.jumpTo(0);
    _keys.requestFocus();
  }

  Future<void> close() async {
    if (chosen.isEmpty ||
        await confirm(
          context,
          title: 'End session?',
          message: 'Your answers so far are saved.',
          action: 'End session',
        )) {
      if (!mounted) return;
      chosen.isEmpty ? Navigator.pop(context) : setState(() => finished = true);
    }
  }

  KeyEventResult onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent || finished) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final pick = answerKeyIndex(k);
    if (pick != null && !checked) {
      setState(() => selected = order[question.id]![pick]);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.keyB && !checked ||
        k == LogicalKeyboardKey.keyB) {
      AppScope.read(context).toggleBookmark(question.id);
      return KeyEventResult.handled;
    }
    // A focused button or option handles Enter itself.
    if (k == LogicalKeyboardKey.enter &&
        (_keys.hasPrimaryFocus || _explanation.hasPrimaryFocus)) {
      checked ? next() : check();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    if (finished) {
      return SessionSummary(
        title: widget.title,
        questions: widget.questions
            .where((q) => chosen.containsKey(q.id))
            .toList(),
        chosen: chosen,
        order: order,
        ms: totalMs,
      );
    }
    final state = AppScope.of(context);
    final marked = state.isBookmarked(question.id);
    final last = index + 1 == widget.questions.length;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: Focus(
        focusNode: _keys,
        autofocus: true,
        onKeyEvent: onKey,
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.close),
              tooltip: 'End session',
              onPressed: close,
            ),
            title: Text(
              '${index + 1}/${widget.questions.length}',
              style: context.text.titleMedium!.copyWith(fontFeatures: tabular),
              semanticsLabel:
                  'Question ${index + 1} of ${widget.questions.length}',
            ),
            actions: [
              IconButton(
                icon: Icon(marked ? Icons.bookmark : Icons.bookmark_border),
                color: marked ? context.c.primary : null,
                tooltip: marked ? 'Remove bookmark' : 'Bookmark',
                onPressed: () => state.toggleBookmark(question.id),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: PageBody(
            controller: _scroll,
            children: [
              ExcludeSemantics(
                child: MasteryBar(
                  value: (index + (checked ? 1 : 0)) / widget.questions.length,
                  height: 4,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  Tag(
                    'Chapter ${question.chapter}',
                    color: context.c.chapter(question.chapter),
                  ),
                  Tag(
                    '${question.topic} ${state.bank.topicTitle(question.topic)}',
                  ),
                  Tag('K${question.kLevel}'),
                ],
              ),
              const SizedBox(height: 16),
              if (!checked)
                const Tip(
                  'question',
                  'Choose an answer, then tap Check to see why it is right or wrong.',
                ),
              QuestionView(
                key: ValueKey(question.id),
                question: question,
                order: order[question.id]!,
                chosen: selected,
                reveal: checked,
                onSelect: (id) => setState(() => selected = id),
              ),
              if (checked && showExplanation) ...[
                const SizedBox(height: 8),
                ExplanationPanel(
                  key: _panelKey,
                  question: question,
                  order: order[question.id]!,
                  chosen: selected,
                  focusNode: _explanation,
                ),
                ReportLink(question: question),
              ] else if (checked)
                TextButton(
                  onPressed: () {
                    setState(() => showExplanation = true);
                    _revealExplanation();
                  },
                  child: const Text('Show explanation'),
                ),
            ],
          ),
          bottomNavigationBar: ActionBar(
            children: [
              checked
                  ? FilledButton(
                      onPressed: next,
                      child: Text(last ? 'See summary' : 'Next'),
                    )
                  : FilledButton(
                      onPressed: selected == null ? null : check,
                      child: const Text('Check'),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 1-4 or A-D as an option index.
int? answerKeyIndex(LogicalKeyboardKey k) {
  const rows = [
    [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
    ],
    [
      LogicalKeyboardKey.numpad1,
      LogicalKeyboardKey.numpad2,
      LogicalKeyboardKey.numpad3,
      LogicalKeyboardKey.numpad4,
    ],
    [
      LogicalKeyboardKey.keyA,
      LogicalKeyboardKey.keyB,
      LogicalKeyboardKey.keyC,
      LogicalKeyboardKey.keyD,
    ],
  ];
  for (final r in rows) {
    final i = r.indexOf(k);
    if (i >= 0) return i;
  }
  return null;
}

class ReportLink extends StatelessWidget {
  const ReportLink({super.key, required this.question});
  final Question question;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton(
      onPressed: () async {
        final state = AppScope.read(context);
        final info = await PackageInfo.fromPlatform();
        await Clipboard.setData(
          ClipboardData(
            text:
                'Problem with question ${question.id}\n'
                'App ${info.version}, content ${state.bank.contentVersion}\n\nWhat is wrong: ',
          ),
        );
        if (!context.mounted) return;
        final email = state.config.supportEmail;
        toast(
          context,
          email.isEmpty
              ? 'Report copied. Paste it in a message to us.'
              : 'Report copied. Send it to $email',
        );
      },
      child: const Text('Report a problem'),
    ),
  );
}

class SessionSummary extends StatelessWidget {
  const SessionSummary({
    super.key,
    required this.title,
    required this.questions,
    required this.chosen,
    required this.order,
    required this.ms,
  });
  final String title;
  final List<Question> questions;
  final Map<String, String> chosen;
  final Map<String, List<String>> order;
  final int ms;

  @override
  Widget build(BuildContext context) {
    final wrong = questions.where((q) => chosen[q.id] != q.correct).toList();
    final right = questions.length - wrong.length;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text('$title summary'),
      ),
      body: PageBody(
        children: [
          HeroCard(
            title: switch (right / questions.length) {
              1 => 'All correct!',
              >= .8 => 'Great work',
              >= .65 => 'Good, keep going',
              _ => 'Keep at it',
            },
            detail:
                '${percent(right / questions.length)} correct in ${duration(ms)}.'
                '${wrong.isEmpty ? '' : ' The ones you missed will come back for review.'}',
            ring: right / questions.length,
            ringText: '$right/${questions.length}',
          ),
          const SectionTitle('Your answers'),
          for (final q in questions)
            QuestionRow(question: q, chosen: chosen[q.id], order: order[q.id]!),
        ],
      ),
      bottomNavigationBar: ActionBar(
        children: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
          if (wrong.isNotEmpty)
            FilledButton(
              onPressed: () => Navigator.pushReplacement(
                context,
                pageRoute<void>(
                  context,
                  SessionScreen(
                    title: 'Practice',
                    mode: AnswerMode.practice,
                    questions: wrong,
                  ),
                ),
              ),
              child: const Text('Redo mistakes'),
            ),
        ],
      ),
    );
  }
}
