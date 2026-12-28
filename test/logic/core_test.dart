import 'package:boundary/logic/analytics.dart';
import 'package:boundary/logic/dates.dart';
import 'package:boundary/logic/mock_generator.dart';
import 'package:boundary/logic/models.dart';
import 'package:boundary/logic/practice.dart';
import 'package:boundary/logic/rng.dart';
import 'package:boundary/logic/scoring.dart';
import 'package:boundary/logic/srs.dart';
import 'package:boundary/logic/study_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

MockAttempt mock(
  int score,
  int at, {
  SubmitReason reason = SubmitReason.user,
}) => MockAttempt(
  id: '$at',
  seed: 1,
  questionIds: const [],
  optionOrder: const {},
  timeMode: TimeMode.standard,
  startedAt: at,
  endsAt: at + 3600000,
  contentVersion: 'test',
  submittedAt: at + 1,
  submitReason: reason,
  score: reason == SubmitReason.abandoned ? null : score,
  passed: score >= 26,
);

/// Answers every question in the bank once, right with the given pattern.
Analytics analyticsFor(
  QuestionBank bank,
  List<MockAttempt> mocks, {
  bool Function(Question)? right,
  bool seen = true,
}) {
  final ok = right ?? (_) => true;
  final events = <AnswerEvent>[];
  final stats = <String, QuestionStat>{};
  if (seen) {
    for (final (i, q) in bank.questions.indexed) {
      events.add(
        AnswerEvent(
          id: '$i',
          questionId: q.id,
          mode: AnswerMode.practice,
          sessionId: 's',
          chosen: 'a',
          isCorrect: ok(q),
          msSpent: 1,
          at: i,
        ),
      );
      stats[q.id] = QuestionStat(
        questionId: q.id,
        attempts: 1,
        correct: ok(q) ? 1 : 0,
      );
    }
  }
  return Analytics(
    bank: bank,
    config: config,
    stats: stats,
    events: events,
    mocks: mocks,
  );
}

void main() {
  test('rng matches the reference mulberry32', () {
    final expected = {
      1: [0.6270739405881613, 0.002735721180215478, 0.5274470399599522],
      42: [0.6011037519201636, 0.44829055899754167, 0.8524657934904099],
      4294967295: [0.8964226141106337, 0.189478256739676, 0.7156526781618595],
    };
    for (final e in expected.entries) {
      final r = Rng(e.key);
      expect([r.nextDouble(), r.nextDouble(), r.nextDouble()], e.value);
    }
  });

  group('mock generation', () {
    final bank = makeBank();

    test('always 40 unique questions split 8/6/4/11/9/2, grouped', () {
      for (var seed = 0; seed < 300; seed++) {
        final d = generateMock(bank: bank, config: config, seed: seed);
        expect(d.questions.map((q) => q.id).toSet().length, 40);
        for (final e in config.chapterWeights.entries) {
          expect(d.questions.where((q) => q.chapter == e.key).length, e.value);
        }
        final chapters = d.questions.map((q) => q.chapter).toList();
        expect(chapters, [...chapters]..sort());
        expect(d.warnings, isEmpty);
      }
    });

    test('spreads evenly over topics', () {
      final d = generateMock(bank: bank, config: config, seed: 9);
      final perTopic = <String, int>{};
      for (final q in d.questions.where((q) => q.chapter == 4)) {
        perTopic[q.topic] = (perTopic[q.topic] ?? 0) + 1;
      }
      expect(perTopic.length, 5);
      expect(perTopic.values.every((v) => v == 2 || v == 3), isTrue);
    });

    test('same seed, same exam', () {
      final a = generateMock(bank: bank, config: config, seed: 5);
      final b = generateMock(bank: bank, config: config, seed: 5);
      expect(a.questions.map((q) => q.id), b.questions.map((q) => q.id));
      expect(a.optionOrder, b.optionOrder);
      expect(a.optionOrder.values.every((o) => o.toSet().length == 4), isTrue);
    });

    test('prefers unseen, then avoids the last two mocks', () {
      final history = <List<String>>[];
      for (var i = 0; i < 4; i++) {
        final ids = generateMock(
          bank: bank,
          config: config,
          seed: i,
          previousMocks: history,
        ).questions.map((q) => q.id).toList();
        expect(
          ids.toSet().intersection({for (final h in history) ...h}),
          isEmpty,
        );
        history.add(ids);
      }
      final small = makeBank(perTopic: 9);
      final h2 = <List<String>>[];
      for (var i = 0; i < 6; i++) {
        final ids = generateMock(
          bank: small,
          config: config,
          seed: i,
          previousMocks: h2,
        ).questions.map((q) => q.id).toList();
        final last2 = h2.length < 2 ? h2 : h2.sublist(h2.length - 2);
        expect(
          ids.toSet().intersection({for (final h in last2) ...h}),
          isEmpty,
        );
        h2.add(ids);
      }
    });

    test('fills a short chapter and warns', () {
      final d = generateMock(
        bank: makeBank(skip: {6}),
        config: config,
        seed: 1,
      );
      expect(d.questions.length, 40);
      expect(d.warnings.single, contains('Chapter 6'));
    });
  });

  test('scoring counts unanswered as wrong and uses the pass mark', () {
    final qs = generateMock(
      bank: makeBank(),
      config: config,
      seed: 3,
    ).questions;
    final answers = {for (final q in qs.take(26)) q.id: 'a', qs[26].id: 'b'};
    final s = scoreMock(qs, answers, 26);
    expect(s.score, 26);
    expect(s.passed, isTrue);
    expect(s.byChapter.values.fold(0, (a, t) => a + t.total), 40);
    expect(s.byKLevel.values.fold(0, (a, t) => a + t.correct), 26);
    expect(
      scoreMock(qs, {...answers}..remove(qs.first.id), 26).passed,
      isFalse,
    );
  });

  test('mock ends at zero or when the clock jumps back too far', () {
    const hour = 3600000;
    const m = MockAttempt(
      id: 'm',
      seed: 1,
      questionIds: [],
      optionOrder: {},
      timeMode: TimeMode.standard,
      startedAt: 10 * hour,
      endsAt: 11 * hour,
      lastSeenAt: 10 * hour + 1000,
      contentVersion: 'x',
    );
    expect(mustEndMock(m, 11 * hour - 1), isFalse);
    expect(mustEndMock(m, 11 * hour), isTrue);
    expect(mustEndMock(m, 10 * hour - 60000), isFalse);
    expect(mustEndMock(m, 8 * hour), isTrue);
  });

  group('spaced repetition', () {
    final now = DateTime(2027, 1, 10, 21, 45);
    int day(int n) => DateTime(2027, 1, 10 + n).millisecondsSinceEpoch;

    test('wrong enters box 1; right climbs 3, 7, 14, 30 days, then leaves', () {
      var s = applyAnswer(null, 'q', false, now);
      expect((s.srsBox, s.dueAt), (1, day(1)));
      for (final (box, days) in [(2, 3), (3, 7), (4, 14), (5, 30)]) {
        s = applyAnswer(s, 'q', true, now);
        expect((s.srsBox, s.dueAt), (box, day(days)));
      }
      s = applyAnswer(s, 'q', true, now);
      expect((s.srsBox, s.dueAt), (0, null));
      expect((s.attempts, s.correct), (6, 5));
    });

    test('right answers never enter the queue; wrong resets to box 1', () {
      final s = applyAnswer(null, 'q', true, now);
      expect(s.dueAt, isNull);
      final high = QuestionStat(
        questionId: 'q',
        attempts: 3,
        correct: 3,
        srsBox: 4,
        dueAt: day(0),
        bookmarked: true,
      );
      final w = applyAnswer(high, 'q', false, now);
      expect((w.srsBox, w.bookmarked), (1, true));
    });

    test('due from the start of the local day', () {
      final s = applyAnswer(null, 'q', false, now);
      expect(isDue(s, DateTime(2027, 1, 10, 23, 59)), isFalse);
      expect(isDue(s, DateTime(2027, 1, 11)), isTrue);
    });

    test('unknown flashcards come back sooner', () {
      final no = applyFlashcard(null, 't', false, now);
      final yes = applyFlashcard(null, 't', true, now);
      expect(no.dueAt, lessThan(yes.dueAt));
    });
  });

  group('analytics', () {
    final bank = makeBank();

    test('mastery scales by coverage and needs five answers', () {
      const few = Mastery(answers: 3, accuracy: 1, coverage: .3);
      expect(few.enoughData, isFalse);
      expect(few.percent, 50);
      expect(
        const Mastery(answers: 40, accuracy: .8, coverage: .9).percent,
        80,
      );
    });

    test('accuracy uses only the last 30 answers', () {
      var n = 0;
      final a = analyticsFor(
        bank,
        [],
        right: (q) => q.chapter != 1 || n++ ~/ 2 >= 30,
      );
      expect(a.chapter(1).accuracy, 1.0);
    });

    test('readiness with no mocks moves the weight to the rest', () {
      expect(analyticsFor(bank, []).readiness, 100);
      expect(analyticsFor(bank, [], seen: false).readiness, 0);
      expect(analyticsFor(bank, [mock(20, 1)]).readiness, 75);
    });

    test('verdict rules', () {
      final good = [mock(30, 1), mock(31, 2), mock(35, 3)];
      expect(analyticsFor(bank, good).verdict, Verdict.ready);
      expect(
        analyticsFor(bank, good, right: (q) => q.chapter != 6).verdict,
        Verdict.close,
      );
      expect(
        analyticsFor(bank, [mock(29, 1), mock(31, 2), mock(35, 3)]).verdict,
        Verdict.close,
      );
      expect(
        analyticsFor(bank, [...good, mock(25, 4)]).verdict,
        Verdict.notReady,
      );
      expect(
        analyticsFor(bank, [
          ...good,
          mock(0, 4, reason: SubmitReason.abandoned),
        ]).verdict,
        Verdict.ready,
      );
      expect(analyticsFor(bank, []).verdict, Verdict.notReady);
    });
  });

  test('practice filters', () {
    final bank = makeBank(perTopic: 2);
    final q = bank.questions;
    final stats = {
      q[0].id: QuestionStat(questionId: q[0].id, attempts: 2, correct: 1),
      q[1].id: QuestionStat(questionId: q[1].id, attempts: 1, correct: 1),
      q[2].id: QuestionStat(questionId: q[2].id, bookmarked: true),
    };
    int count(PracticeFilter f) =>
        matchQuestions(bank, stats, filter: f).length;
    expect(count(PracticeFilter.unseen), q.length - 2);
    expect(count(PracticeFilter.wrong), 1);
    expect(count(PracticeFilter.bookmarked), 1);
    expect(
      matchQuestions(bank, stats, chapters: {4}, topics: {'4.2'}).length,
      2,
    );
    expect(buildSession(q, stats, 10, 1).length, 10);
  });

  test('review sets are small and never end on a tiny one', () {
    expect([0, 1, 20, 21, 73].map(reviewSetSize), [0, 1, 20, 15, 15]);
    for (var due = 21; due < 300; due++) {
      var left = due, last = 0;
      while (left > 0) {
        last = reviewSetSize(left);
        left -= last;
      }
      expect(last, greaterThanOrEqualTo(6), reason: '$due');
    }
  });

  group('study plan', () {
    final now = DateTime(2027, 1, 10, 9);
    Map<PlanKind, PlanTask> plan({
      bool open = false,
      int due = 0,
      int left = 22,
      int read = 0,
      int answered = 0,
      int? mockDaysAgo,
      int? days,
    }) => {
      for (final t in planToday(
        hasOpenMock: open,
        dueCount: due,
        lessonsLeft: left,
        lessonsToday: read,
        answeredToday: answered,
        dailyGoal: 20,
        lastMockAt: mockDaysAgo == null
            ? null
            : now.subtract(Duration(days: mockDaysAgo)).millisecondsSinceEpoch,
        mockToday: mockDaysAgo == 0,
        now: now,
        daysToExam: days,
      ))
        t.kind: t,
    };

    test('order of tasks', () {
      expect(plan(open: true, due: 3).keys, [
        PlanKind.resumeMock,
        PlanKind.review,
        PlanKind.lessons,
        PlanKind.practice,
      ]);
    });

    test('lessons fit in before the exam, whatever the date', () {
      expect(plan()[PlanKind.lessons]!.total, 1);
      expect(plan(days: 60)[PlanKind.lessons]!.total, 1);
      expect(plan(days: 0)[PlanKind.lessons]!.total, 22);
      for (final start in [1, 3, 5, 10, 21, 45, 90]) {
        var left = 22;
        for (var d = start; d > 0 && left > 0; d--) {
          left -= plan(left: left, days: d)[PlanKind.lessons]!.total;
        }
        expect(left, 0, reason: '$start days');
      }
    });

    test('reading during the day does not move the target', () {
      final before = plan(days: 14)[PlanKind.lessons]!.total;
      final after = plan(days: 14, left: 21, read: 1)[PlanKind.lessons]!;
      expect((after.done, after.total), (1, before));
    });

    test('mocks start after the lessons or in the last week', () {
      expect(plan().containsKey(PlanKind.mock), isFalse);
      expect(plan(left: 0).containsKey(PlanKind.mock), isTrue);
      expect(plan(left: 0, mockDaysAgo: 3).containsKey(PlanKind.mock), isFalse);
      expect(plan(left: 0, mockDaysAgo: 6).containsKey(PlanKind.mock), isTrue);
      expect(plan(days: 6, mockDaysAgo: 3).containsKey(PlanKind.mock), isTrue);
      expect(plan(days: 0).containsKey(PlanKind.mock), isFalse);
      expect(plan(left: 0, mockDaysAgo: 0)[PlanKind.mock]!.isDone, isTrue);
    });

    test('cheat sheet at the end; a past date is ignored', () {
      expect(plan(days: 2).containsKey(PlanKind.cheatSheet), isTrue);
      expect(plan(days: 3).containsKey(PlanKind.cheatSheet), isFalse);
      expect(plan(days: -4)[PlanKind.lessons]!.total, 1);
    });
  });

  test('dates and streaks', () {
    final now = DateTime(2027, 3, 1, 8);
    expect(daysUntil(now, '2027-03-11'), 10);
    expect(daysUntil(now, '2027-02-28'), -1);
    expect(streaks({'2027-02-27', '2027-02-28'}, now), (current: 2, best: 2));
    expect(streaks({'2027-02-26'}, now), (current: 0, best: 1));
    expect(streaks({}, now), (current: 0, best: 0));
  });
}
