import 'dart:math';

enum PlanKind { resumeMock, review, lessons, practice, mock, cheatSheet }

class PlanTask {
  const PlanTask(this.kind, {this.done = 0, this.total = 1});
  final PlanKind kind;
  final int done;
  final int total;

  bool get isDone => done >= total;
}

/// Days before the exam that are kept free of new lessons: a week for a normal
/// plan, less when the exam is close.
int revisionDays(int daysToExam) => min(7, daysToExam ~/ 3);

/// What to do today, in order: finish an open mock, review what is due, learn
/// something new, answer questions, and sit a mock once the lessons are done.
List<PlanTask> planToday({
  required bool hasOpenMock,
  required int dueCount,
  required int lessonsLeft,
  required int lessonsToday,
  required int answeredToday,
  required int dailyGoal,
  required int? lastMockAt,
  required bool mockToday,
  required DateTime now,
  int? daysToExam,
}) {
  final days = daysToExam == null || daysToExam < 0 ? null : daysToExam;

  // Lessons still to do when the day began, spread over the days left.
  final open = lessonsLeft + lessonsToday;
  final learningDays = days == null ? 0 : max(1, days - revisionDays(days));
  final perDay = days == null ? 1 : max(1, (open / learningDays).ceil());
  final target = min(open, perDay);

  final sinceMock = lastMockAt == null
      ? null
      : now.millisecondsSinceEpoch - lastMockAt;
  final rest = days != null && days <= 14 ? 2 : 5;
  final mockDue =
      // Not on the last day: rest helps more.
      (days == null || days >= 1) &&
      (lessonsLeft == 0 || days != null && days <= 7) &&
      (sinceMock == null || sinceMock >= Duration(days: rest).inMilliseconds);

  return [
    if (hasOpenMock) const PlanTask(PlanKind.resumeMock),
    if (dueCount > 0) PlanTask(PlanKind.review, total: dueCount),
    if (target > 0)
      PlanTask(
        PlanKind.lessons,
        done: min(lessonsToday, target),
        total: target,
      ),
    PlanTask(
      PlanKind.practice,
      done: min(answeredToday, dailyGoal),
      total: dailyGoal,
    ),
    if (!hasOpenMock && (mockDue || mockToday))
      PlanTask(PlanKind.mock, done: mockToday ? 1 : 0),
    if (days != null && days <= 2) const PlanTask(PlanKind.cheatSheet),
  ];
}
