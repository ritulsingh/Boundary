import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../logic/games/game.dart';
import '../../logic/games/guild.dart';
import '../../logic/models.dart';
import '../../logic/rng.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/game.dart';
import '../widgets/tour.dart';
import '../widgets/question_view.dart';
import 'bug_hunt.dart';
import 'question_detail.dart';
import 'victory.dart';

/// Practice and review: answer, check, read the explanation, go on.
class SessionScreen extends StatefulWidget {
  const SessionScreen({
    super.key,
    required this.title,
    required this.mode,
    required this.questions,
    this.boss,
  });
  final String title;
  final AnswerMode mode;
  final List<Question> questions;

  /// Makes this the boss fight of a chapter: every right answer is a hit, and
  /// there is as much time per question as in the real exam.
  final int? boss;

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
  late final Rank before;
  Timer? _ticker;
  int _fightMs = 0;
  int index = 0;
  int totalMs = 0;
  String? selected;
  bool checked = false;
  bool showExplanation = false;
  bool finished = false;
  bool celebrated = false;

  /// Points for the answer that was just checked.
  int won = 0;

  Question get question => widget.questions[index];

  @override
  void initState() {
    super.initState();
    before = AppScope.read(context).rank;
    if (widget.boss != null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (finished || checked) return;
        setState(() => _fightMs += 1000);
        if (_msLeft <= 0) finish();
      });
    }
    final rng = Rng(DateTime.now().microsecondsSinceEpoch);
    order = {
      for (final q in widget.questions)
        q.id: rng.shuffled(q.options.map((o) => o.id)),
    };
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _keys.dispose();
    _explanation.dispose();
    _scroll.dispose();
    super.dispose();
  }

  int get hits =>
      widget.questions.where((q) => chosen[q.id] == q.correct).length;

  /// Time left in a boss fight. It stands still while an answer is explained
  /// and while the app is in the background.
  int get _msLeft {
    final state = AppScope.read(context);
    final config = state.config;
    final each =
        config.minutesFor(state.settings.timeMode) *
        60000 ~/
        config.questionCount;
    return each * widget.questions.length - _fightMs;
  }

  void finish() {
    if (finished) return;
    if (widget.boss case final boss?) {
      AppScope.read(context).recordBoss(boss, hits);
    }
    setState(() => finished = true);
  }

  void check() {
    if (selected == null || checked) return;
    final state = AppScope.read(context);
    final ms = _watch.elapsedMilliseconds;
    final points = state.rank.points;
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
      won = state.rank.points - points;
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
      finish();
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
          title: widget.boss == null ? 'End session?' : 'Leave the fight?',
          message: widget.boss == null
              ? 'Your answers so far are saved.'
              : 'Only the hits so far will count.',
          action: widget.boss == null ? 'End session' : 'Leave',
        )) {
      if (!mounted) return;
      chosen.isEmpty ? Navigator.pop(context) : finish();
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
      final stars = starsFor(hits, widget.questions.length);
      if (widget.boss case final boss? when stars > 0 && !celebrated) {
        return VictoryScreen(
          title: 'BOSS CLEARED',
          boss: bossNames[boss]!,
          result: bossResult(hits),
          color: BColors.light.chapter(boss),
          stars: stars,
          onDone: () => setState(() => celebrated = true),
        );
      }
      return SessionSummary(
        title: widget.title,
        questions: widget.questions
            .where((q) => chosen.containsKey(q.id))
            .toList(),
        chosen: chosen,
        order: order,
        ms: totalMs,
        before: before,
        boss: widget.boss,
        review: widget.mode == AnswerMode.review,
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
              if (widget.boss != null)
                Text(
                  clock(_msLeft),
                  semanticsLabel: 'Time left ${clock(_msLeft)}',
                  style: context.text.titleMedium!.copyWith(
                    fontFeatures: tabular,
                    color: _msLeft < 60000 ? context.c.wrong : null,
                  ),
                ),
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
                  height: context.calm ? 4 : 14,
                  color: context.calm ? null : context.c.accent,
                ),
              ),
              const SizedBox(height: 10),
              if (widget.boss case final boss?) ...[
                _BossBar(chapter: boss, hits: hits),
                const SizedBox(height: 12),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  Tag(
                    'Chapter ${question.chapter}',
                    color: context.calm
                        ? null
                        : context.c.chapter(question.chapter),
                  ),
                  Tag(
                    '${question.topic} ${state.bank.topicTitle(question.topic)}',
                  ),
                  Tag('K${question.kLevel}'),
                ],
              ),
              const SizedBox(height: 16),
              if (!checked && widget.boss == null)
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
            verdict: checked
                ? (right: selected == question.correct, points: won)
                : null,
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

/// The boss and what is left of its health.
class _BossBar extends StatelessWidget {
  const _BossBar({required this.chapter, required this.hits});
  final int chapter, hits;

  @override
  Widget build(BuildContext context) {
    final left = bossHealth - hits;
    return Row(
      children: [
        BugPicture(
          color: context.c.chapter(chapter),
          size: 56,
          beaten: left <= 0,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(bossNames[chapter]!, style: context.text.titleSmall),
              MasteryBar(
                value: left / bossHealth,
                color: context.c.chapter(chapter),
                label: 'Health of the boss',
              ),
              Text(
                left > 0
                    ? '${plural(left, 'more hit')} to beat it'
                    : 'Beaten! Go on for more stars',
                style: context.text.bodySmall,
              ),
            ],
          ),
        ),
      ],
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
    required this.before,
    this.boss,
    this.review = false,
  });
  final String title;
  final List<Question> questions;
  final Map<String, String> chosen;
  final Map<String, List<String>> order;
  final int ms;

  /// The rank when the session began.
  final Rank before;

  /// The chapter whose boss was fought.
  final int? boss;

  /// Whether to offer the next set when more reviews are waiting.
  final bool review;

  @override
  Widget build(BuildContext context) {
    final next = review ? AppScope.of(context).reviewSet : const <Question>[];
    final wrong = questions.where((q) => chosen[q.id] != q.correct).toList();
    final right = questions.length - wrong.length;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text('$title summary'),
      ),
      body: Celebration(
        on: boss != null && starsFor(right, bossQuestions) > 0,
        child: PageBody(
          children: [
            if (boss case final boss?)
              _BossResult(chapter: boss, right: right)
            else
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
                value: right / questions.length,
                number: '$right/${questions.length}',
                status: 'right',
              ),
            PointsWon(before: before),
            if (questions.isNotEmpty) const SectionTitle('Your answers'),
            for (final q in questions)
              QuestionRow(
                question: q,
                chosen: chosen[q.id],
                order: order[q.id]!,
              ),
          ],
        ),
      ),
      bottomNavigationBar: ActionBar(
        children: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
          if (boss case final boss? when starsFor(right, bossQuestions) < 3)
            FilledButton(
              onPressed: () => startBoss(context, boss, replace: true),
              child: const Text('Fight again'),
            )
          else if (next.isNotEmpty)
            FilledButton(
              onPressed: () => Navigator.pushReplacement(
                context,
                pageRoute<void>(
                  context,
                  SessionScreen(
                    title: 'Review',
                    mode: AnswerMode.review,
                    questions: next,
                  ),
                ),
              ),
              child: Text('Review ${next.length} more'),
            )
          else if (wrong.isNotEmpty)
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

class _BossResult extends StatelessWidget {
  const _BossResult({required this.chapter, required this.right});
  final int chapter, right;

  @override
  Widget build(BuildContext context) {
    final stars = starsFor(right, bossQuestions);
    final name = bossNames[chapter]!;
    return Column(
      children: [
        BugPicture(
          color: context.c.chapter(chapter),
          size: 120,
          beaten: stars > 0,
        ),
        const SizedBox(height: 8),
        Stars(stars, size: 48, pop: true),
        const SizedBox(height: 8),
        Text(
          stars > 0 ? 'You beat the $name!' : 'The $name got away',
          textAlign: TextAlign.center,
          style: context.text.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          stars > 0
              ? '$right of $bossQuestions right'
              : '$right of $bossQuestions right. You need $bossHealth. Read why below, then try again.',
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
