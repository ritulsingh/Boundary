import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/analytics.dart';
import '../../logic/dates.dart';
import '../../logic/models.dart';
import '../../logic/srs.dart';
import '../../logic/study_plan.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/tour.dart';
import '../widgets/world_map.dart';
import 'bug_hunt.dart';
import 'lesson.dart';
import 'mock_exam.dart';
import 'mock_results.dart';
import 'practice.dart';
import 'session.dart';
import 'settings.dart';
import 'shell.dart';

void startReview(BuildContext context) => push<void>(
  context,
  SessionScreen(
    title: 'Review',
    mode: AnswerMode.review,
    questions: AppScope.read(context).reviewSet,
  ),
);

/// What the review cards say when [due] questions are waiting.
String reviewTitle(int due) =>
    'Review ${plural(reviewSetSize(due), 'question')}';

String reviewDetail(int due) => reviewSetSize(due) < due
    ? '$due are waiting. Do them in small sets, there is no rush.'
    : 'You missed these before. Now is the best time to see them again.';

/// How a plan task reads and what it opens.
class _TaskView {
  const _TaskView(this.title, this.detail, this.action, this.open);
  final String title;
  final String detail;
  final String action;
  final VoidCallback open;

  static _TaskView of(BuildContext context, PlanTask task) {
    final state = AppScope.of(context);
    switch (task.kind) {
      case PlanKind.resumeMock:
        return _TaskView(
          'Finish your mock exam',
          'The clock is running',
          'Resume',
          () => push<void>(context, const MockExamScreen()),
        );
      case PlanKind.review:
        return _TaskView(
          reviewTitle(task.total),
          reviewDetail(task.total),
          'Start review',
          () => startReview(context),
        );
      case PlanKind.lessons:
        final next = state.nextLesson;
        return _TaskView(
          next == null || task.isDone
              ? 'Read ${plural(task.total, 'lesson')}'
              : '${next.topic} ${state.bank.topicTitle(next.topic)}',
          next == null || task.isDone
              ? 'Done for today'
              : 'Lesson, ${next.minutes} min. ${next.summary}',
          'Read lesson',
          () => next == null
              ? Shell.goTo(context, Shell.learnTab)
              : push<void>(context, LessonScreen(topic: next.topic)),
        );
      case PlanKind.practice:
        final studying =
            state.readTopics.isNotEmpty && state.nextLesson != null;
        return _TaskView(
          'Answer ${plural(task.total, 'question')}',
          studying
              ? 'From the lessons you have read'
              : 'From the whole syllabus, weak chapters first',
          'Practise',
          () => push<void>(
            context,
            SessionScreen(
              title: 'Practice',
              mode: AnswerMode.practice,
              questions: state.planQuestions(),
            ),
          ),
        );
      case PlanKind.mock:
        return _TaskView(
          'Take a mock exam',
          '${state.config.questionCount} questions with the clock running',
          'Go to mock exam',
          () => Shell.goTo(context, Shell.mockTab),
        );
      case PlanKind.cheatSheet:
        return _TaskView(
          'Read the cheat sheet',
          'Every formula and list on one page',
          'Open',
          () => push<void>(
            context,
            GuideScreen(guide: state.lessons.guide('cheat')!),
          ),
        );
    }
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, this.heroKey, this.planKey, this.gameKey});

  /// Marks the parts that the guided tour points at.
  final Key? heroKey, planKey, gameKey;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final a = state.analytics;
    final plan = state.plan;
    final next = plan.where((t) => !t.isDone).firstOrNull;
    final view = next == null ? null : _TaskView.of(context, next);
    final done = plan.where((t) => t.isDone).length;
    final weak = a.weakestChapter;
    final last = a.scoredMocks.lastOrNull;
    final fresh = !state.hasActivity && state.openMock == null;
    final calm = context.calm;
    final title = view?.title ?? 'You finished today’s plan';
    final detail = view?.detail ?? 'Rest, or go on with some questions.';
    final button = FilledButton(
      onPressed: view?.open ?? () => Shell.goTo(context, Shell.practiceTab),
      child: Text(view?.action ?? 'Keep practising'),
    );
    final others = [
      for (final t in plan)
        if (t != next) _PlanRow(t),
    ];

    final top = calm
        ? [
            const _Countdown(),
            Column(
              key: heroKey,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: context.text.headlineSmall),
                const SizedBox(height: 6),
                Text(
                  detail,
                  style: context.text.bodyMedium!.copyWith(
                    color: context.c.inkMuted,
                  ),
                ),
                const SizedBox(height: 18),
                button,
              ],
            ),
            const SizedBox(height: 22),
            Column(
              key: planKey,
              children: [
                if (others.isEmpty)
                  Panel(
                    child: Text(
                      'Nothing else for today.',
                      style: context.text.bodySmall,
                    ),
                  )
                else
                  for (final row in others)
                    Panel(padding: EdgeInsets.zero, child: row),
              ],
            ),
          ]
        : [
            SectionTitle(
              fresh ? 'Welcome! Your plan' : 'Today',
              trailing: '$done of ${plan.length} done',
            ),
            Panel(
              key: planKey,
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(title, style: context.text.titleLarge),
                        const SizedBox(height: 4),
                        Text(detail, style: context.text.bodySmall),
                        const SizedBox(height: 14),
                        button,
                      ],
                    ),
                  ),
                  for (final row in others) ...[const Divider(), row],
                ],
              ),
            ),
          ];
    final rest = [
      if (state.settings.tourDone)
        const Tip(
          'style',
          'New: the app now has two styles, Game map and Calm focus. Change yours in Settings.',
        ),
      ...top,
      const SectionTitle('Learn by playing'),
      BugHuntCard(key: gameKey),
      const GameStrip(),
      const SectionTitle('Your last 7 days'),
      const _Week(),
      const SectionTitle('Your way to the exam'),
      const _Path(),
      if (state.settings.examDate == null ||
          daysUntil(state.now, state.settings.examDate!) < 0)
        const _SetDate(),
      if (weak != null)
        LinkPanel(
          icon: Icons.trending_up,
          color: context.c.chapter(weak),
          title: 'Weakest chapter',
          subtitle:
              '${a.bank.chapter(weak).title}, ${percent(a.chapter(weak).accuracy)} correct',
          onTap: () => showSetup(context, chapter: weak),
        ),
      if (last != null)
        LinkPanel(
          icon: last.passed! ? Icons.check_circle : Icons.timer_outlined,
          color: last.passed! ? context.c.correct : context.c.wrong,
          title: 'Last mock exam',
          subtitle:
              '${last.score}/${state.config.questionCount}, ${last.passed! ? 'pass' : 'fail'}',
          onTap: () => push<void>(context, MockResults(mockId: last.id)),
        ),
    ];
    if (calm) return PageBody(children: rest);

    // The map first, then a sheet with everything else.
    return _MapScroll(
      builder: (stopKey) => Column(
        children: [
          // The clock is running, so this cannot wait below the map.
          if (view != null && next!.kind == PlanKind.resumeMock)
            Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 8, gutter, 0),
              child: Notice(
                '${view.title}. ${view.detail}.',
                color: context.c.wrong,
                icon: Icons.timer_outlined,
                action: view.action,
                onAction: view.open,
              ),
            ),
          WorldMap(nextKey: heroKey, stopKey: stopKey),
          ColoredBox(
            color: MapColors.of(context.c.isDark).near,
            child: Container(
              decoration: BoxDecoration(
                color: context.c.bg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),
              padding: EdgeInsets.fromLTRB(
                gutter,
                0,
                gutter,
                32 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720 - 2 * gutter),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: rest,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Scrolls the map just enough to show the next lesson above the tabs, until
/// someone scrolls by hand. The first lesson is at the foot of the road, so a
/// small screen would hide it.
class _MapScroll extends StatefulWidget {
  const _MapScroll({required this.builder});
  final Widget Function(Key stopKey) builder;

  @override
  State<_MapScroll> createState() => _MapScrollState();
}

class _MapScrollState extends State<_MapScroll> {
  final _scroll = ScrollController();
  final _stop = GlobalKey();
  String? _next;
  bool _byHand = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = AppScope.of(context).nextLesson?.topic;
    if (next == _next) return;
    _next = next;
    _byHand = false;
    _show();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final stop = _stop.currentContext?.findRenderObject();
    if (!mounted || _byHand || stop == null || !_scroll.hasClients) return;
    final to =
        RenderAbstractViewport.of(stop).getOffsetToReveal(stop, 1).offset +
        MediaQuery.paddingOf(context).bottom +
        20;
    final position = _scroll.position;
    if (to > position.pixels) {
      position.jumpTo(min(to, position.maxScrollExtent));
    }
  });

  @override
  Widget build(BuildContext context) =>
      // The room changes when a notice comes or goes above the map.
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) {
          if (n.depth == 0) _show();
          return false;
        },
        child: NotificationListener<UserScrollNotification>(
          onNotification: (n) {
            if (n.depth == 0) _byHand = true;
            return false;
          },
          child: SingleChildScrollView(
            controller: _scroll,
            child: widget.builder(_stop),
          ),
        ),
      );
}

/// The calm look starts with the days left, or the lessons left.
class _Countdown extends StatelessWidget {
  const _Countdown();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final date = state.settings.examDate;
    final days = date == null ? -1 : daysUntil(state.now, date);
    final read = state.readTopics.length;
    final total = state.lessons.all.length;
    final streak = state.streak.current;
    final (number, what) = days == 0
        ? ('0', 'days left. Good luck today!')
        : days > 0
        ? ('$days', '${days == 1 ? 'day' : 'days'} to your exam')
        : read < total
        ? (
            '${total - read}',
            '${total - read == 1 ? 'lesson' : 'lessons'} to go',
          )
        : ('${state.analytics.readiness}', 'of 100, your readiness');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        BigNumber(number, what),
        const SizedBox(height: 20),
        Ruler(value: read / total),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Text(
              '$read of $total lessons read',
              style: context.text.labelMedium!.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (streak > 0)
              Text(
                '${plural(streak, 'day')} in a row',
                style: context.text.bodySmall,
              ),
          ],
        ),
        const SizedBox(height: 32),
      ],
    );
  }
}

/// Streak and exam countdown on top of the map.
class StatusChips extends StatelessWidget {
  const StatusChips({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final streak = state.streak.current;
    final date = state.settings.examDate;
    final days = date == null ? null : daysUntil(state.now, date);
    Widget chip(IconData icon, Color color, String text, String spoken) =>
        Semantics(
          label: spoken,
          excludeSemantics: true,
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 21, color: color),
                const SizedBox(width: 6),
                Text(
                  text,
                  style: context.text.titleMedium!.copyWith(fontSize: 16),
                ),
              ],
            ),
          ),
        );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        children: [
          chip(
            Icons.local_fire_department,
            streak > 0 ? const Color(0xFFF2711C) : c.inkMuted,
            '$streak',
            '${plural(streak, 'day')} in a row',
          ),
          if (days != null && days >= 0) ...[
            const SizedBox(width: 8),
            chip(
              Icons.event_outlined,
              c.primary,
              days == 0 ? 'Exam day' : plural(days, 'day'),
              days == 0
                  ? 'Exam day. Good luck!'
                  : '${plural(days, 'day')} to your exam',
            ),
          ],
        ],
      ),
    );
  }
}

/// The last seven days, filled where the user studied.
class _Week extends StatelessWidget {
  const _Week();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final active = state.activeDays;
    final names = MaterialLocalizations.of(context).narrowWeekdays;
    final days = [for (var i = -6; i <= 0; i++) startOfDay(state.now, i)];
    final count = days.where((d) => active.contains(dayKey(d))).length;
    return Semantics(
      label: 'Studied on $count of the last 7 days',
      excludeSemantics: true,
      child: Panel(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            for (final d in days)
              Expanded(
                child: Column(
                  children: [
                    Text(
                      names[d.weekday % 7],
                      style: context.text.labelSmall!.copyWith(
                        color: d == days.last ? c.ink : c.inkMuted,
                        fontWeight: d == days.last ? FontWeight.w700 : null,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: active.contains(dayKey(d)) ? c.accent : c.bg,
                        border: Border.all(
                          color: active.contains(dayKey(d))
                              ? c.accent
                              : d == days.last
                              ? c.inkMuted
                              : c.line,
                        ),
                      ),
                      child: active.contains(dayKey(d))
                          ? Icon(Icons.check, size: 18, color: c.onAccent)
                          : null,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PlanRow extends StatelessWidget {
  const _PlanRow(this.task);
  final PlanTask task;

  IconData get _icon => switch (task.kind) {
    PlanKind.resumeMock || PlanKind.mock => Icons.timer_outlined,
    PlanKind.review => Icons.replay,
    PlanKind.lessons => Icons.menu_book_outlined,
    PlanKind.practice => Icons.quiz_outlined,
    PlanKind.cheatSheet => Icons.fact_check_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final v = _TaskView.of(context, task);
    final title = task.kind == PlanKind.lessons
        ? 'Read ${plural(task.total, 'lesson')}'
        : v.title;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: v.open,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.calm ? 0 : 16,
              vertical: context.calm ? 13 : 12,
            ),
            child: Row(
              children: [
                Semantics(
                  label: task.isDone ? 'Done' : 'To do',
                  child: context.calm && task.isDone
                      ? Icon(Icons.check, color: c.correct, size: 26)
                      : IconBadge(
                          task.isDone ? Icons.check : _icon,
                          color: task.isDone ? c.correct : null,
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    title,
                    style: context.text.titleSmall!.copyWith(
                      color: task.isDone ? c.inkMuted : c.ink,
                    ),
                  ),
                ),
                if (task.total > 1 && task.done > 0 && !task.isDone)
                  Text(
                    '${task.done} of ${task.total}',
                    style: context.text.bodySmall!.copyWith(
                      fontFeatures: tabular,
                    ),
                  ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, color: c.inkMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Learn, practise, mock: how far each stage is, and the readiness score.
class _Path extends StatelessWidget {
  const _Path();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final a = state.analytics;
    final read = state.readTopics.length;
    final lessons = state.lessons.all.length;
    final seen = a.seenIn(state.bank.questions);
    final all = state.bank.questions.length;
    final good = a.scoredMocks
        .where((m) => m.score! >= state.config.readyScore)
        .length;
    Widget stage(String title, String value, double done) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: context.text.titleSmall)),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: context.text.bodySmall!.copyWith(
                    fontFeatures: tabular,
                  ),
                ),
              ),
            ],
          ),
          ExcludeSemantics(child: MasteryBar(value: done)),
        ],
      ),
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProgressRing(
                value: a.readiness / 100,
                size: 72,
                child: Text(
                  '${a.readiness}',
                  style: context.text.titleLarge!.copyWith(
                    fontFeatures: tabular,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Readiness: ${a.verdict.label.toLowerCase()}',
                      style: context.text.titleSmall!.copyWith(
                        fontSize: 16,
                        color: a.verdict == Verdict.ready
                            ? context.c.correct
                            : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Out of 100, from your recent results. A guide, not a prediction.',
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          stage('Learn', '$read of $lessons lessons', read / lessons),
          stage('Practise', '$seen of $all questions seen', seen / all),
          stage(
            'Mock exams',
            '$good of 3 with ${state.config.readyScore}+ points',
            good / 3,
          ),
        ],
      ),
    );
  }
}

class _SetDate extends StatelessWidget {
  const _SetDate();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final date = state.settings.examDate;
    final days = date == null ? null : daysUntil(state.now, date);
    return LinkPanel(
      icon: Icons.event_outlined,
      title: switch (days) {
        null => 'Set your exam date',
        _ => 'How did it go?',
      },
      subtitle: switch (days) {
        null => 'The daily plan then fits all the lessons in on time',
        _ => 'Your exam date has passed. Edit the date',
      },
      onTap: () => push<void>(context, const SettingsScreen()),
    );
  }
}
