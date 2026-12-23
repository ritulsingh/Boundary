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
        _Hero(
          key: heroKey,
          next == null ? null : _TaskView.of(context, next),
          fresh: fresh,
        ),
        const SectionTitle('Today’s plan'),
        Panel(
          key: planKey,
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(children: [for (final t in plan) _PlanRow(t)]),
        ),
        const SectionTitle('Your way to the exam'),
        const _Path(),
        const _Countdown(),
        if (weak != null)
          LinkPanel(
            icon: Icons.trending_up,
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

class _StatusLine extends StatelessWidget {
  const _StatusLine();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final streak = state.streak.current;
    final date = state.settings.examDate;
    final days = date == null ? null : daysUntil(state.now, date);
    return Text(
      [
        if (days != null && days > 0) '${plural(days, 'day')} to your exam',
        if (days == 0) 'Exam day. Good luck!',
        streak > 0 ? '${plural(streak, 'day')} in a row' : 'Ready for today?',
      ].join('  ·  '),
      style: context.text.titleSmall!.copyWith(color: context.c.inkMuted),
    );
  }
}

/// The one thing to do now.
class _Hero extends StatelessWidget {
  const _Hero(this.task, {super.key, required this.fresh});
  final _TaskView? task;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = task;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.hero,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t == null
                ? 'All done'
                : fresh
                ? 'Start here'
                : 'Next',
            style: context.text.labelMedium!.copyWith(color: c.onHeroMuted),
          ),
          const SizedBox(height: 4),
          Text(
            t?.title ?? 'You finished today’s plan',
            style: context.text.headlineSmall!.copyWith(color: c.onHero),
          ),
          const SizedBox(height: 6),
          Text(
            t?.detail ?? 'Rest, or go on with a lesson or some questions.',
            style: context.text.bodyMedium!.copyWith(color: c.onHeroMuted),
          ),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: c.onHero,
              foregroundColor: c.hero,
            ),
            onPressed: t?.open ?? () => Shell.goTo(context, Shell.practiceTab),
            child: Text(t?.action ?? 'Keep practising'),
          ),
        ],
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
          stage('Learn', '$read of $lessons lessons', read / lessons),
          stage('Practise', '$seen of $all questions seen', seen / all),
          stage(
            'Mock exams',
            '$good of 3 with ${state.config.readyScore}+ points',
            good / 3,
          ),
          const Divider(height: 20),
          Row(
            children: [
              Expanded(
                child: Text('Readiness', style: context.text.titleSmall),
              ),
              Text(
                '${a.readiness}/100',
                style: context.text.titleLarge!.copyWith(fontFeatures: tabular),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '${a.verdict.label}. Based on your recent results. A guide, not a prediction.',
            style: context.text.bodySmall!.copyWith(
              color: a.verdict == Verdict.ready ? context.c.correct : null,
            ),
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
        < 0 => 'How did it go?',
        0 => 'Your exam is today',
        final d => 'Exam in ${plural(d, 'day')}',
      },
      subtitle: switch (days) {
        null => 'The daily plan then fits all the lessons in on time',
        < 0 => 'Your exam date has passed. Edit the date',
        _ => 'The plan spreads the lessons over the time left',
      },
      onTap: () => push<void>(context, const SettingsScreen()),
    );
  }
}
