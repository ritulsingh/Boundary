import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/app_updater.dart';
import '../data/progress.dart';
import '../data/progress_store.dart';
import '../data/voice.dart';
import '../logic/analytics.dart';
import '../logic/dates.dart';
import '../logic/drills/drill.dart';
import '../logic/games/boundary_game.dart';
import '../logic/games/game.dart';
import '../logic/games/rule_machine.dart';
import '../logic/games/sort_game.dart';
import '../logic/games/state_maze.dart';
import '../logic/games/term_match.dart';
import '../logic/mock_generator.dart';
import '../logic/models.dart';
import '../logic/practice.dart';
import '../logic/scoring.dart';
import '../logic/srs.dart';
import '../logic/study_plan.dart';

/// The app's single source of truth: read-only content plus the user's
/// progress. Reads are synchronous; writes go through to storage.
class AppState extends ChangeNotifier {
  AppState({
    required this.config,
    required this.bank,
    required this.glossary,
    required this.lessons,
    required this.store,
    required this._data,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    store.onStorageFailure = notifyListeners;
  }

  /// Longest time counted for one question, so an idle phone is not "study".
  static const maxMsPerAnswer = 5 * 60 * 1000;

  /// Longest reading time counted for one lesson.
  static const maxMsPerLesson = 20 * 60 * 1000;

  final ExamConfig config;
  final QuestionBank bank;
  final List<GlossaryTerm> glossary;
  final Lessons lessons;
  final ProgressStore store;
  final DateTime Function() _clock;
  ProgressData _data;
  Analytics? _analytics;
  Map<String, Question> _snapshot = {};
  final _random = Random();
  int _counter = 0;

  /// Set when this launch brought different questions. Shown once.
  bool contentUpdated = false;

  /// Set when an exam ran out of time while the app was closed.
  String? justTimedOut;

  /// Reads the explainers aloud. Null where there is no voice.
  Voice? voice;

  /// Brings new versions of the app. Null where a store does that.
  AppUpdater? updater;

  DateTime get now => _clock();
  Settings get settings => _data.settings;
  Map<String, QuestionStat> get stats => _data.stats;
  bool get persistent => store.persistent;
  MockAttempt? get openMock => _data.openMock;
  Iterable<DrillResult> get drillResults => _data.drills.values;
  Map<String, FlashcardState> get flashcards => _data.flashcards;
  MockAttempt? mock(String id) => _data.mocks[id];

  Analytics get analytics => _analytics ??= Analytics(
    bank: bank,
    config: config,
    stats: _data.stats,
    events: _data.events.values.toList(),
    mocks: _data.mocks.values.toList(),
  );

  bool get hasActivity =>
      _data.events.isNotEmpty ||
      _data.drills.isNotEmpty ||
      _data.games.isNotEmpty ||
      _data.lessons.isNotEmpty;

  bool isRead(String topic) => _data.lessons.containsKey(topic);

  Set<String> get readTopics => {
    for (final l in lessons.all)
      if (isRead(l.topic)) l.topic,
  };

  /// First lesson not read yet, in syllabus order.
  Lesson? get nextLesson =>
      lessons.all.where((l) => !isRead(l.topic)).firstOrNull;

  bool _isToday(int ms) =>
      dayKey(DateTime.fromMillisecondsSinceEpoch(ms)) == dayKey(now);

  /// Today's plan, most useful task first.
  List<PlanTask> get plan => planToday(
    hasOpenMock: openMock != null,
    dueCount: dueQuestions.length,
    lessonsLeft: lessons.all.length - readTopics.length,
    lessonsToday: _data.lessons.values.where((l) => _isToday(l.readAt)).length,
    answeredToday: today.questionsAnswered,
    dailyGoal: settings.dailyGoal,
    lastMockAt: analytics.scoredMocks.lastOrNull?.startedAt,
    mockToday: analytics.scoredMocks.any((m) => _isToday(m.startedAt)),
    now: now,
    daysToExam: settings.examDate == null
        ? null
        : daysUntil(now, settings.examDate!),
  );

  /// Questions for the plan's practice task: the topics studied so far, then
  /// the weakest chapter, then everything.
  List<Question> planQuestions() {
    final read = readTopics;
    final weak = analytics.weakestChapter;
    final studying = read.isNotEmpty && read.length < lessons.all.length;
    final pool = matchQuestions(
      bank,
      stats,
      topics: studying ? read : const {},
      chapters: !studying && weak != null && analytics.chapter(weak).value < .6
          ? {weak}
          : const {},
    );
    final left = settings.dailyGoal - today.questionsAnswered;
    return buildSession(pool, stats, left.clamp(5, 20), newSeed());
  }

  List<Question> get dueQuestions {
    final t = now;
    final due =
        _data.stats.values
            .where((s) => isDue(s, t) && bank.byId.containsKey(s.questionId))
            .toList()
          ..sort((a, b) => a.dueAt!.compareTo(b.dueAt!));
    return [for (final s in due) bank.byId[s.questionId]!];
  }

  /// The questions to review now, the longest waiting first.
  List<Question> get reviewSet {
    final due = dueQuestions;
    return due.take(reviewSetSize(due.length)).toList();
  }

  List<Question> get bookmarkedQuestions =>
      bank.questions.where((q) => isBookmarked(q.id)).toList();

  bool isBookmarked(String id) => _data.stats[id]?.bookmarked ?? false;

  DailyLog get today => _data.daily[dayKey(now)] ?? DailyLog(dayKey(now), 0, 0);
  int get totalStudyMs => _data.daily.values.fold(0, (s, d) => s + d.msStudied);
  ({int current, int best}) get streak => streaks(activeDays, now);

  /// Days with at least one answer or lesson.
  Set<String> get activeDays => {
    for (final d in _data.daily.values)
      if (d.questionsAnswered > 0) d.date,
    for (final l in _data.lessons.values)
      dayKey(DateTime.fromMillisecondsSinceEpoch(l.readAt)),
  };

  String _newId() =>
      '${now.microsecondsSinceEpoch.toRadixString(36)}-${(_counter++).toRadixString(36)}-${_random.nextInt(1 << 32).toRadixString(36)}';
  String newSessionId() => _newId();
  int newSeed() => _random.nextInt(1 << 32);

  void _changed() {
    _analytics = null;
    notifyListeners();
  }

  // ------------------------------------------------------------- start-up

  /// Runs once after loading: applies content changes, then closes an exam
  /// whose time ran out while the app was closed.
  Future<void> start() async {
    final previous = await store.meta('contentVersion');
    if (await store.meta('mockSnapshot') case final String s) {
      _snapshot = {
        for (final q in jsonDecode(s) as List)
          q['id'] as String: Question.fromJson((q as Map).cast()),
      };
    }
    if (previous != bank.contentVersion) {
      final removed = _data.stats.keys
          .where((id) => !bank.byId.containsKey(id))
          .toList();
      removed.forEach(_data.stats.remove);
      await store.write((b) {
        removed.forEach(b.deleteStat);
        b.meta('contentVersion', bank.contentVersion);
        b.meta('schemaVersion', currentSchemaVersion);
      });
      contentUpdated = previous != null;
    }
    final open = openMock;
    if (open != null && mustEndMock(open, now.millisecondsSinceEpoch)) {
      submitMock(SubmitReason.timeout);
      justTimedOut = open.id;
    }
    _changed();
  }

  // ------------------------------------------------------------- settings

  void updateSettings(Settings s) {
    _data.settings = s;
    store.write((b) => b.settings(s));
    notifyListeners();
  }

  // -------------------------------------------------------------- lessons

  void finishLesson(String topic, int msSpent) {
    final first = !isRead(topic);
    final read = _data.lessons.putIfAbsent(
      topic,
      () => LessonRead(topic, now.millisecondsSinceEpoch),
    );
    final day = _logDay(0, min(msSpent, maxMsPerLesson));
    store.write((b) {
      if (first) b.lesson(read);
      b.daily(day);
    });
    _changed();
  }

  // ------------------------------------------------------------ answering

  DailyLog _logDay(int questions, int ms) {
    final t = today;
    return _data.daily[t.date] = DailyLog(
      t.date,
      t.questionsAnswered + questions,
      t.msStudied + ms,
    );
  }

  void recordAnswer({
    required Question question,
    required String chosen,
    required AnswerMode mode,
    required String sessionId,
    required int msSpent,
  }) {
    final ms = min(msSpent, maxMsPerAnswer);
    final right = chosen == question.correct;
    final event = AnswerEvent(
      id: _newId(),
      questionId: question.id,
      mode: mode,
      sessionId: sessionId,
      chosen: chosen,
      isCorrect: right,
      msSpent: ms,
      at: now.millisecondsSinceEpoch,
    );
    final stat = applyAnswer(_data.stats[question.id], question.id, right, now);
    _data.events[event.id] = event;
    _data.stats[question.id] = stat;
    final day = _logDay(1, ms);
    store.write(
      (b) => b
        ..event(event)
        ..stat(stat)
        ..daily(day),
    );
    _changed();
  }

  void toggleBookmark(String questionId) {
    final s = _data.stats[questionId] ?? QuestionStat(questionId: questionId);
    final next = s.withBookmark(!s.bookmarked);
    _data.stats[questionId] = next;
    store.write((b) => b.stat(next));
    _changed();
  }

  void recordDrill(
    DrillType type,
    Difficulty difficulty,
    int seed,
    bool right,
    int msSpent,
  ) {
    final result = DrillResult(
      id: _newId(),
      drillType: type.name,
      difficulty: difficulty.name,
      params: {'seed': seed},
      isCorrect: right,
      at: now.millisecondsSinceEpoch,
    );
    _data.drills[result.id] = result;
    final day = _logDay(1, min(msSpent, maxMsPerAnswer));
    store.write(
      (b) => b
        ..drill(result)
        ..daily(day),
    );
    _changed();
  }

  /// Accuracy over the last 20 problems of one drill type; null if none.
  double? drillAccuracy(DrillType type) {
    final list =
        _data.drills.values.where((d) => d.drillType == type.name).toList()
          ..sort((a, b) => b.at.compareTo(a.at));
    if (list.isEmpty) return null;
    final recent = list.take(20);
    return recent.where((d) => d.isCorrect).length / recent.length;
  }

  void recordFlashcard(String termId, bool knew) {
    final next = applyFlashcard(_data.flashcards[termId], termId, knew, now);
    _data.flashcards[termId] = next;
    store.write((b) => b.flashcard(next));
    notifyListeners();
  }

  // --------------------------------------------------------------- games

  static final gameLevelCount =
      BoundaryLevel.values.length +
      sortLevels.length +
      MazeLevel.values.length +
      RuleLevel.values.length +
      termLevels.length +
      1; // the ticket machine of Bug City

  GameBest? game(String id) => _data.games[id];

  Rank get rank => Rank.of(
    pointsFor(bank, _data.stats, _data.games.values),
    maxPoints(bank, gameLevelCount),
  );

  int lessonsLeftIn(int chapter) =>
      bank.chapter(chapter).topics.where((t) => !isRead(t.id)).length;

  /// Keeps the best result. The day counts as studied, but a whole game fills
  /// the daily goal by one only: the goal is about exam questions.
  void recordGame(String id, int right, int total, int msSpent) {
    final result = GameBest(
      id,
      starsFor(right, total),
      right,
      total,
      now.millisecondsSinceEpoch,
    );
    final better = result.beats(_data.games[id]);
    if (better) _data.games[id] = result;
    final day = _logDay(1, min(msSpent, maxMsPerLesson));
    store.write((b) {
      if (better) b.game(result);
      b.daily(day);
    });
    _changed();
  }

  /// A boss fight. Its answers were already recorded one by one.
  void recordBoss(int chapter, int right) {
    final result = GameBest(
      bossId(chapter),
      starsFor(right, bossQuestions),
      right,
      bossQuestions,
      now.millisecondsSinceEpoch,
    );
    if (!result.beats(_data.games[result.id])) return;
    _data.games[result.id] = result;
    store.write((b) => b.game(result));
    _changed();
  }

  // ----------------------------------------------------------- mock exams

  List<Question> mockQuestions(MockAttempt m) => [
    for (final id in m.questionIds) ?(bank.byId[id] ?? _snapshot[id]),
  ];

  MockAttempt startMock(TimeMode mode) {
    final previous = analytics.scoredMocks;
    final seed = newSeed();
    final draw = generateMock(
      bank: bank,
      config: config,
      seed: seed,
      previousMocks: [for (final m in previous) m.questionIds],
    );
    draw.warnings.forEach(debugPrint);
    final start = now.millisecondsSinceEpoch;
    final attempt = MockAttempt(
      id: _newId(),
      seed: seed,
      questionIds: [for (final q in draw.questions) q.id],
      optionOrder: draw.optionOrder,
      timeMode: mode,
      startedAt: start,
      lastSeenAt: start,
      endsAt: start + config.minutesFor(mode) * 60000,
      contentVersion: bank.contentVersion,
    );
    _snapshot = {for (final q in draw.questions) q.id: q};
    _data.mocks[attempt.id] = attempt;
    // A copy of the questions, in case an update removes one mid-exam.
    final copy = jsonEncode([for (final q in draw.questions) q.toJson()]);
    store.write(
      (b) => b
        ..mock(attempt)
        ..meta('mockSnapshot', copy),
    );
    _changed();
    return attempt;
  }

  void _saveMock(MockAttempt m) {
    final next = m.copyWith(lastSeenAt: now.millisecondsSinceEpoch);
    _data.mocks[next.id] = next;
    store.write((b) => b.mock(next));
    notifyListeners();
  }

  void answerMock(String questionId, String optionId) {
    final m = openMock;
    if (m == null) return;
    _saveMock(m.copyWith(answers: {...m.answers, questionId: optionId}));
  }

  void toggleFlag(String questionId) {
    final m = openMock;
    if (m == null) return;
    _saveMock(
      m.copyWith(
        flagged: m.flagged.contains(questionId)
            ? m.flagged.where((id) => id != questionId).toList()
            : [...m.flagged, questionId],
      ),
    );
  }

  /// Moves to another question and books the time spent on the current one.
  void moveMock(int index, int msSpent) {
    final m = openMock;
    if (m == null) return;
    final id = m.questionIds[m.currentIndex];
    _saveMock(
      m.copyWith(
        currentIndex: index,
        msPerQuestion: {
          ...m.msPerQuestion,
          id: (m.msPerQuestion[id] ?? 0) + msSpent,
        },
      ),
    );
  }

  /// Keeps the last-seen time fresh while the exam is open.
  void touchMock() {
    final m = openMock;
    if (m != null) _saveMock(m);
  }

  void abandonMock() {
    final m = openMock;
    if (m == null) return;
    final done = m.copyWith(
      submittedAt: now.millisecondsSinceEpoch,
      submitReason: SubmitReason.abandoned,
    );
    _data.mocks[m.id] = done;
    store.write((b) => b.mock(done));
    _changed();
  }

  /// Scores the open exam and feeds every answer into stats, as practice does.
  void submitMock(SubmitReason reason) {
    final m = openMock;
    if (m == null) return;
    final questions = mockQuestions(m);
    final result = scoreMock(questions, m.answers, config.passMark);
    final t = now;
    final done = m.copyWith(
      submittedAt: min(t.millisecondsSinceEpoch, m.endsAt),
      submitReason: reason,
      score: result.score,
      passed: result.passed,
    );
    final events = <AnswerEvent>[];
    final changed = <QuestionStat>[];
    var ms = 0;
    for (final q in questions) {
      if (!bank.byId.containsKey(q.id)) continue;
      final chosen = m.answers[q.id];
      final right = chosen == q.correct;
      final spent = min(m.msPerQuestion[q.id] ?? 0, maxMsPerAnswer);
      ms += spent;
      events.add(
        AnswerEvent(
          id: _newId(),
          questionId: q.id,
          mode: AnswerMode.mock,
          sessionId: m.id,
          chosen: chosen,
          isCorrect: right,
          msSpent: spent,
          at: t.millisecondsSinceEpoch,
        ),
      );
      changed.add(applyAnswer(_data.stats[q.id], q.id, right, t));
    }
    _data.mocks[m.id] = done;
    for (final e in events) {
      _data.events[e.id] = e;
    }
    for (final s in changed) {
      _data.stats[s.questionId] = s;
    }
    final day = _logDay(m.answers.length, ms);
    store.write((b) {
      b.mock(done);
      events.forEach(b.event);
      changed.forEach(b.stat);
      b.daily(day);
    });
    _changed();
  }

  // --------------------------------------------------------------- backup

  String exportJson() =>
      jsonEncode(buildExport(_data, bank.contentVersion, now));
  String get exportFileName => 'boundary-progress-${dayKey(now)}.json';

  Future<void> importProgress(
    ProgressData incoming, {
    required bool merge,
  }) async {
    _data = merge ? _data.mergedWith(incoming) : incoming;
    _data.stats.removeWhere((id, _) => !bank.byId.containsKey(id));
    if (!_data.settings.onboardingDone) {
      _data.settings = _data.settings.copyWith(onboardingDone: true);
    }
    final open = openMock;
    if (open != null && mustEndMock(open, now.millisecondsSinceEpoch)) {
      submitMock(SubmitReason.timeout);
    }
    _changed();
    await store.replaceAll(_data);
  }

  Future<void> resetAll() async {
    _data = ProgressData();
    _changed();
    await store.replaceAll(_data);
  }
}
