import 'package:material_ui/material_ui.dart';

import '../../logic/analytics.dart';
import '../../logic/dates.dart';
import '../../logic/models.dart';
import '../../logic/study_plan.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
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
    questions: AppScope.read(context).dueQuestions,
  ),
);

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
          'Review ${plural(task.total, 'question')}',
          'You missed these before. Now is the best time to see them again.',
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
  const HomeScreen({super.key, this.heroKey, this.planKey});

  /// Marks the parts that the guided tour points at.
  final Key? heroKey, planKey;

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

    return PageBody(
      children: [
        if (fresh) ...[
          Text('Welcome to Boundary', style: context.text.headlineSmall),
          const SizedBox(height: 12),
        ] else ...[
          const _StatusLine(),
          const SizedBox(height: 12),
        ],
        HeroCard(
          key: heroKey,
          label: next == null
              ? 'All done'
              : fresh
              ? 'Start here'
              : 'Next',
          title: view?.title ?? 'You finished today’s plan',
          detail: view?.detail ?? 'Rest, or go on with some questions.',
          action: view?.action ?? 'Keep practising',
          onAction: view?.open ?? () => Shell.goTo(context, Shell.practiceTab),
        ),
        SectionTitle('Today’s plan', trailing: '$done of ${plan.length} done'),
        Panel(
          key: planKey,
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [for (final t in plan) _PlanRow(t)]),
        ),
        const _Week(),
        const SectionTitle('Your way to the exam'),
        const _Path(),
        if (state.settings.examDate == null ||
            daysUntil(state.now, state.settings.examDate!) < 0)
          const _Countdown(),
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
      ],
    );
  }
}

/// Exam countdown and streak.
class _StatusLine extends StatelessWidget {
  const _StatusLine();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final streak = state.streak.current;
    final date = state.settings.examDate;
    final days = date == null ? null : daysUntil(state.now, date);
    Widget chip(IconData icon, Color color, String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: context.c.surface,
        border: Border.all(color: context.c.line),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Flexible(child: Text(text, style: context.text.labelMedium)),
        ],
      ),
    );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (days != null && days >= 0)
          chip(
            Icons.event_outlined,
            context.c.primary,
            days == 0
                ? 'Exam day. Good luck!'
                : '${plural(days, 'day')} to your exam',
          ),
        chip(
          Icons.local_fire_department,
          streak > 0 ? context.c.flag : context.c.inkMuted,
          streak > 0 ? '${plural(streak, 'day')} in a row' : 'Ready for today?',
        ),
      ],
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
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(
                  task.isDone
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: task.isDone ? c.correct : c.inkMuted,
                  semanticLabel: task.isDone ? 'Done' : 'To do',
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

class _Countdown extends StatelessWidget {
  const _Countdown();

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
