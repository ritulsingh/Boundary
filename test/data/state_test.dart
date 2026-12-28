import 'dart:convert';

import 'package:boundary/data/progress.dart';
import 'package:boundary/data/progress_store.dart';
import 'package:boundary/logic/models.dart';
import 'package:boundary/logic/scoring.dart';
import 'package:boundary/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

import '../logic/helpers.dart';

final _lessons = Lessons([
  for (final t in ['1.1', '1.2', '2.1']) Lesson(t, 's', const [], const []),
], const []);

void main() {
  // Serialises like a real file, so reopening is a true restart.
  final factory = databaseFactoryMemoryFs;
  var device = 0;
  late DateTime now;
  setUp(() {
    device++;
    now = DateTime(2027, 1, 10, 9);
  });

  Future<AppState> open([QuestionBank? bank]) async {
    final store = await ProgressStore.open(
      () => factory.openDatabase('device$device.db'),
    );
    final s = AppState(
      config: config,
      bank: bank ?? makeBank(),
      glossary: const [],
      lessons: _lessons,
      store: store,
      data: await store.load(),
      clock: () => now,
    );
    await s.start();
    return s;
  }

  void answer(AppState s, String id, String chosen) => s.recordAnswer(
    question: s.bank.byId[id]!,
    chosen: chosen,
    mode: AnswerMode.practice,
    sessionId: 's',
    msSpent: 4000,
  );

  test('progress survives a restart', () async {
    var s = await open();
    answer(s, 'c1-1.1-0', 'b');
    s.toggleBookmark('c2-2.1-0');
    s.updateSettings(s.settings.copyWith(dailyGoal: 40, onboardingDone: true));
    await s.store.close();
    s = await open();
    expect(s.settings.dailyGoal, 40);
    expect(s.stats['c1-1.1-0']!.srsBox, 1);
    expect(s.isBookmarked('c2-2.1-0'), isTrue);
    expect(s.today.questionsAnswered, 1);
    expect(s.dueQuestions, isEmpty);
    now = DateTime(2027, 1, 11);
    expect(s.dueQuestions.single.id, 'c1-1.1-0');
  });

  test(
    'a mock resumes exactly after a restart and the clock keeps running',
    () async {
      var s = await open();
      final m = s.startMock(TimeMode.standard);
      expect(m.endsAt - m.startedAt, 60 * 60000);
      s.answerMock(m.questionIds[0], 'a');
      s.toggleFlag(m.questionIds[1]);
      s.moveMock(7, 30000);
      await s.store.close();
      now = now.add(const Duration(minutes: 20));
      s = await open();
      final r = s.openMock!;
      expect((r.currentIndex, r.endsAt), (7, m.endsAt));
      expect(r.answers, {m.questionIds[0]: 'a'});
      expect(r.flagged, [m.questionIds[1]]);
      expect(r.optionOrder, m.optionOrder);
      expect(mustEndMock(r, now.millisecondsSinceEpoch), isFalse);
    },
  );

  test('a mock that timed out while closed is submitted on open', () async {
    var s = await open();
    final m = s.startMock(TimeMode.extended);
    expect(m.endsAt - m.startedAt, 75 * 60000);
    for (final id in m.questionIds.take(30)) {
      s.answerMock(id, 'a');
    }
    await s.store.close();
    now = now.add(const Duration(hours: 9));
    s = await open();
    final done = s.mock(m.id)!;
    expect(s.justTimedOut, m.id);
    expect(
      (done.submitReason, done.score, done.passed),
      (SubmitReason.timeout, 30, true),
    );
    expect(done.submittedAt, m.endsAt);
    // The ten unanswered questions join the review queue.
    now = now.add(const Duration(days: 1));
    expect(s.dueQuestions.length, 10);
    expect((s.analytics.overall.total, s.analytics.answered), (40, 30));
  });

  test('abandoned mocks are not scored', () async {
    final s = await open();
    s.startMock(TimeMode.standard);
    s.abandonMock();
    expect(s.openMock, isNull);
    expect(s.analytics.scoredMocks, isEmpty);
    expect(s.analytics.overall.total, 0);
  });

  test(
    'content update drops removed stats but finishes the open mock',
    () async {
      var s = await open();
      answer(s, 'c1-1.1-0', 'b');
      answer(s, 'c6-6.1-0', 'b');
      final m = s.startMock(TimeMode.standard);
      await s.store.close();
      final old = makeBank();
      s = await open(
        QuestionBank(
          contentVersion: 'v2',
          syllabusVersion: '4.0',
          chapters: old.chapters,
          questions: old.questions.where((q) => q.chapter != 6).toList(),
        ),
      );
      expect(s.contentUpdated, isTrue);
      expect(s.stats.keys, ['c1-1.1-0']);
      expect(s.mockQuestions(s.openMock!).length, 40);
      for (final id in m.questionIds) {
        s.answerMock(id, 'a');
      }
      s.submitMock(SubmitReason.user);
      expect(s.mock(m.id)!.score, 40);
      expect(s.stats.keys.any((id) => id.startsWith('c6')), isFalse);
    },
  );

  test('export then import on another device restores everything', () async {
    final a = await open();
    answer(a, 'c1-1.1-0', 'b');
    a.recordFlashcard('t', true);
    final m = a.startMock(TimeMode.standard);
    a.answerMock(m.questionIds.first, 'a');
    a.submitMock(SubmitReason.user);
    a.updateSettings(
      a.settings.copyWith(examDate: '2027-02-01', onboardingDone: true),
    );
    a.finishLesson('1.1', 60000);
    final file = a.exportJson();

    device++;
    var b = await open();
    await b.importProgress(parseExport(jsonDecode(file)), merge: false);
    await b.store.close();
    b = await open();
    Map sorted(String f) => {
      for (final e in ((jsonDecode(f) as Map)['data'] as Map).entries)
        e.key: e.value is List
            ? ((e.value as List).map(jsonEncode).toList()..sort())
            : e.value,
    };
    expect(sorted(b.exportJson()), sorted(file));

    // Merging the same file again changes nothing.
    await b.importProgress(parseExport(jsonDecode(file)), merge: true);
    expect(sorted(b.exportJson()), sorted(file));
  });

  test('lessons: saved, counted once, and part of the plan', () async {
    var s = await open();
    expect(s.nextLesson!.topic, '1.1');
    s.finishLesson('1.1', 120000);
    now = DateTime(2027, 1, 11, 9);
    s.finishLesson('1.1', 60000);
    s.finishLesson('1.2', 60000);
    expect(s.streak.current, 2);
    expect(s.totalStudyMs, 240000);
    expect(s.planQuestions().map((q) => q.topic).toSet(), {'1.1', '1.2'});
    await s.store.close();
    s = await open();
    expect(s.readTopics, {'1.1', '1.2'});
    expect(s.nextLesson!.topic, '2.1');
    await s.resetAll();
    expect(s.readTopics, isEmpty);
  });

  test('a backup made before lessons existed still imports', () async {
    final s = await open();
    final json = jsonDecode(s.exportJson()) as Map;
    (json['data'] as Map).remove('lessonReads');
    expect(parseExport(json).lessons, isEmpty);
  });

  test('bad imports are refused', () async {
    final s = await open();
    final good = jsonDecode(s.exportJson()) as Map<String, dynamic>;
    String error(Object? json) {
      try {
        parseExport(json);
        return 'accepted';
      } on ImportException catch (e) {
        return e.message;
      }
    }

    expect(error([1]), contains('not a Boundary backup'));
    expect(error({...good, 'app': 'other'}), contains('not a Boundary backup'));
    expect(
      error({...good, 'schemaVersion': 99}),
      contains('Update Boundary first'),
    );
    expect(
      error({
        ...good,
        'data': {'settings': {}},
      }),
      contains('damaged'),
    );
    expect(good['exportedAt'], matches(r'^2027-01-10T09:00:00[+-]\d\d:\d\d$'));
  });

  test('runs in memory when storage cannot be opened', () async {
    final store = await ProgressStore.open(() => throw Exception('blocked'));
    final s = AppState(
      config: config,
      bank: makeBank(),
      glossary: const [],
      lessons: _lessons,
      store: store,
      data: await store.load(),
    );
    await s.start();
    answer(s, 'c1-1.1-0', 'a');
    expect(s.persistent, isFalse);
    expect(s.stats.length, 1);
  });

  test('reset clears everything', () async {
    var s = await open();
    answer(s, 'c1-1.1-0', 'b');
    await s.resetAll();
    await s.store.close();
    s = await open();
    expect(
      (s.stats.isEmpty, s.hasActivity, s.settings.onboardingDone),
      (true, false, false),
    );
  });

  test('games: best result is kept, survives a restart and a merge', () async {
    var s = await open();
    s.recordGame('sort-1', 8, 10, 1000);
    s.recordGame('sort-1', 3, 10, 1000);
    s.recordBoss(2, 7);
    await s.store.close();
    s = await open();
    expect((s.game('sort-1')!.right, s.game('boss-2')!.stars), (8, 1));
    expect(s.streak.current, 1);
    final backup = (jsonDecode(s.exportJson()) as Map).cast<String, dynamic>();
    s.recordBoss(2, 10);
    s.recordGame('sort-2', 10, 10, 1000);
    await s.importProgress(parseExport(backup), merge: true);
    expect(s.game('boss-2')!.stars, 3);
    expect(s.game('sort-2')!.stars, 3);
    // Backups from before the games existed still work.
    (backup['data'] as Map).remove('gameBests');
    await s.importProgress(parseExport(backup), merge: false);
    expect(s.game('boss-2'), isNull);
  });
}
