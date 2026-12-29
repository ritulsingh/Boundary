/// Content and progress types. Pure Dart: no Flutter imports.
library;

import 'dart:math';

enum TimeMode { standard, extended }

enum AnswerMode { practice, review, mock }

enum SubmitReason { user, timeout, abandoned }

T _enum<T extends Enum>(List<T> values, Object? name) => values.firstWhere(
  (v) => v.name == name,
  orElse: () => throw FormatException('Unknown value "$name"'),
);

// ---------------------------------------------------------------- content

/// One slot of the official exam table: [count] questions on any of
/// [objectives].
class ExamSlot {
  const ExamSlot(this.kLevel, this.count, this.objectives);
  final int kLevel;
  final int count;
  final List<String> objectives;

  int get chapter => int.parse(objectives.first.split('.').first);
}

class ExamConfig {
  const ExamConfig({
    required this.syllabusVersion,
    required this.questionCount,
    required this.durationMinutes,
    required this.extendedDurationMinutes,
    required this.passMark,
    required this.chapterWeights,
    this.chapterMinimums = const {},
    this.blueprint = const [],
    this.grouped = true,
    this.readyScore = 30,
    this.supportEmail = '',
    this.sampleExamUrl = '',
  });

  factory ExamConfig.fromJson(Map<String, dynamic> j) {
    Map<int, int> intMap(Object? m) => {
      for (final e in ((m as Map?) ?? {}).entries)
        int.parse(e.key as String): e.value as int,
    };
    return ExamConfig(
      syllabusVersion: j['syllabusVersion'] as String,
      questionCount: j['questionCount'] as int,
      durationMinutes: j['durationMinutes'] as int,
      extendedDurationMinutes: j['extendedDurationMinutes'] as int,
      passMark: j['passMark'] as int,
      chapterWeights: intMap(j['chapterWeights']),
      chapterMinimums: intMap(j['chapterMinimums']),
      blueprint: [
        for (final s in (j['blueprint'] as List?) ?? const [])
          ExamSlot(
            s['k'] as int,
            s['count'] as int,
            (s['objectives'] as List).cast<String>(),
          ),
      ],
      grouped: j['mockOrder'] != 'shuffled',
      readyScore: j['readyScore'] as int? ?? 30,
      supportEmail: j['supportEmail'] as String? ?? '',
      sampleExamUrl: j['sampleExamUrl'] as String? ?? '',
    );
  }

  final String syllabusVersion;
  final int questionCount;
  final int durationMinutes;
  final int extendedDurationMinutes;
  final int passMark;
  final Map<int, int> chapterWeights;
  final Map<int, int> chapterMinimums;

  /// Which objectives the questions of an exam come from. May be empty.
  final List<ExamSlot> blueprint;

  /// The official K-level of every learning objective.
  Map<String, int> get objectives => {
    for (final s in blueprint)
      for (final o in s.objectives) o: s.kLevel,
  };

  /// The fewest and the most questions an exam usually has on one topic. Takes
  /// each group as spread evenly over its objectives, as in the sample exams.
  (int, int) questionsOn(String topic) {
    var most = 0, fewest = 0;
    for (final s in blueprint) {
      final all = s.objectives.length;
      final here = s.objectives.where((o) => o.startsWith('$topic.')).length;
      final each = s.count ~/ all, extra = s.count % all;
      most += here * each + min(here, extra);
      fewest += here * each + max(0, extra - (all - here));
    }
    return (fewest, most);
  }

  final bool grouped;
  final int readyScore;
  final String supportEmail;
  final String sampleExamUrl;

  double get passRatio => passMark / questionCount;

  int minutesFor(TimeMode mode) =>
      mode == TimeMode.extended ? extendedDurationMinutes : durationMinutes;
}

class Topic {
  const Topic(this.id, this.title);
  final String id;
  final String title;
}

class Chapter {
  const Chapter(this.id, this.title, this.topics);
  final int id;
  final String title;
  final List<Topic> topics;
}

class Option {
  const Option({required this.id, required this.text, this.whyWrong});

  factory Option.fromJson(Map<String, dynamic> j) => Option(
    id: j['id'] as String,
    text: j['text'] as String,
    whyWrong: j['whyWrong'] as String?,
  );

  final String id;
  final String text;
  final String? whyWrong;

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    if (whyWrong != null) 'whyWrong': whyWrong,
  };
}

class Question {
  const Question({
    required this.id,
    required this.chapter,
    required this.topic,
    required this.kLevel,
    required this.stem,
    required this.options,
    required this.correct,
    required this.explanation,
    required this.difficulty,
    this.learningObjective,
    this.tags = const [],
    this.reviewedBy,
  });

  factory Question.fromJson(Map<String, dynamic> j) => Question(
    id: j['id'] as String,
    chapter: j['chapter'] as int,
    topic: j['topic'] as String,
    learningObjective: j['learningObjective'] as String?,
    kLevel: j['kLevel'] as int,
    stem: j['stem'] as String,
    options: [
      for (final o in j['options'] as List)
        Option.fromJson((o as Map).cast<String, dynamic>()),
    ],
    correct: j['correct'] as String,
    explanation: j['explanation'] as String,
    difficulty: j['difficulty'] as int,
    tags: ((j['tags'] as List?) ?? const []).cast<String>(),
    reviewedBy: j['reviewedBy'] as String?,
  );

  final String id;
  final int chapter;
  final String topic;
  final String? learningObjective;
  final int kLevel;
  final String stem;
  final List<Option> options;
  final String correct;
  final String explanation;
  final int difficulty;
  final List<String> tags;
  final String? reviewedBy;

  /// Learning objective without its prefix, such as "4.2.2".
  String? get lo => learningObjective?.replaceFirst('FL-', '');

  Option option(String id) => options.firstWhere((o) => o.id == id);

  /// "FL-4.2.2" becomes "Syllabus 4.2.2".
  String get reference =>
      'Syllabus ${learningObjective?.replaceFirst('FL-', '') ?? topic}';

  Map<String, dynamic> toJson() => {
    'id': id,
    'chapter': chapter,
    'topic': topic,
    if (learningObjective != null) 'learningObjective': learningObjective,
    'kLevel': kLevel,
    'stem': stem,
    'options': [for (final o in options) o.toJson()],
    'correct': correct,
    'explanation': explanation,
    'difficulty': difficulty,
    if (tags.isNotEmpty) 'tags': tags,
    if (reviewedBy != null) 'reviewedBy': reviewedBy,
  };
}

class QuestionBank {
  QuestionBank({
    required this.contentVersion,
    required this.syllabusVersion,
    required this.chapters,
    required this.questions,
  }) : byId = {for (final q in questions) q.id: q};

  factory QuestionBank.fromJson(Map<String, dynamic> j) => QuestionBank(
    contentVersion: j['contentVersion'] as String,
    syllabusVersion: j['syllabusVersion'] as String,
    chapters: [
      for (final c in j['chapters'] as List)
        Chapter(c['id'] as int, c['title'] as String, [
          for (final t in c['topics'] as List)
            Topic(t['id'] as String, t['title'] as String),
        ]),
    ],
    questions: [
      for (final q in j['questions'] as List)
        Question.fromJson((q as Map).cast<String, dynamic>()),
    ],
  );

  final String contentVersion;
  final String syllabusVersion;
  final List<Chapter> chapters;
  final List<Question> questions;
  final Map<String, Question> byId;

  List<Question> inChapter(int id) =>
      questions.where((q) => q.chapter == id).toList();

  Chapter chapter(int id) => chapters.firstWhere((c) => c.id == id);

  String topicTitle(String id) {
    for (final c in chapters) {
      for (final t in c.topics) {
        if (t.id == id) return t.title;
      }
    }
    return id;
  }
}

/// The part of a lesson that teaches one learning objective.
class LessonSection {
  const LessonSection(this.objective, this.kLevel, this.title, this.body);
  final String objective;
  final int kLevel;
  final String title;
  final String body;
}

int _minutes(String text) => (text.split(RegExp(r'\s+')).length / 170).ceil();

/// One moving picture with a sentence about it. The stage draws [source].
class Scene {
  const Scene(this.kind, this.source, this.caption);

  factory Scene.fromJson(Map<String, dynamic> j) =>
      Scene(j['kind'] as String, j['source'] as String, j['caption'] as String);

  final String kind;
  final String source;
  final String caption;

  /// A question for the reader instead of a picture. The [source] is
  /// "Question | +right | wrong | wrong", and the caption explains the answer.
  bool get isQuestion => kind == 'ask';
  String get question => source.split(' | ').first;
  Iterable<({String text, bool right})> get options => source
      .split(' | ')
      .skip(1)
      .map(
        (o) => o.startsWith('+')
            ? (text: o.substring(1), right: true)
            : (text: o, right: false),
      );

  /// How long the picture moves.
  Duration get motion => const Duration(milliseconds: 3600);

  /// With time to read the caption and to look at the finished picture.
  Duration get time =>
      Duration(milliseconds: max(6000, 2500 + caption.length * 60));
}

/// Explains one learning objective with a few scenes.
class Explainer {
  const Explainer(this.objective, this.title, this.scenes);

  factory Explainer.fromJson(Map<String, dynamic> j) =>
      Explainer(j['objective'] as String, j['title'] as String, [
        for (final s in j['scenes'] as List)
          Scene.fromJson((s as Map).cast<String, dynamic>()),
      ]);

  final String objective;
  final String title;
  final List<Scene> scenes;

  Duration get time => scenes.fold(Duration.zero, (sum, s) => sum + s.time);
}

/// Teaches one syllabus topic.
class Lesson {
  Lesson(
    this.topic,
    this.summary,
    this.sections,
    this.keyPoints, [
    this.explainers = const [],
  ]);

  factory Lesson.fromJson(Map<String, dynamic> j) => Lesson(
    j['topic'] as String,
    j['summary'] as String,
    [
      for (final s in j['sections'] as List)
        LessonSection(
          s['objective'] as String,
          s['kLevel'] as int,
          s['title'] as String,
          s['body'] as String,
        ),
    ],
    (j['keyPoints'] as List).cast<String>(),
    [
      for (final e in (j['explainers'] as List?) ?? const [])
        Explainer.fromJson((e as Map).cast<String, dynamic>()),
    ],
  );

  final String topic;
  final String summary;
  final List<LessonSection> sections;
  final List<String> keyPoints;

  /// In the order of the sections.
  final List<Explainer> explainers;

  Explainer? explainer(String objective) =>
      explainers.where((e) => e.objective == objective).firstOrNull;

  int get chapter => int.parse(topic.split('.').first);

  /// Reading time.
  late final int minutes = _minutes(sections.map((s) => s.body).join(' '));
}

/// A page about the whole exam, such as the cheat sheet.
class Guide {
  Guide(this.id, this.title, this.summary, this.body);

  factory Guide.fromJson(Map<String, dynamic> j) => Guide(
    j['id'] as String,
    j['title'] as String,
    j['summary'] as String,
    j['body'] as String,
  );

  final String id;
  final String title;
  final String summary;
  final String body;

  late final int minutes = _minutes(body);
}

class Lessons {
  Lessons(this.all, this.guides) : _byTopic = {for (final l in all) l.topic: l};

  factory Lessons.fromJson(Map<String, dynamic> j) => Lessons(
    [
      for (final l in j['lessons'] as List)
        Lesson.fromJson((l as Map).cast<String, dynamic>()),
    ],
    [
      for (final g in j['guides'] as List)
        Guide.fromJson((g as Map).cast<String, dynamic>()),
    ],
  );

  /// In syllabus order.
  final List<Lesson> all;
  final List<Guide> guides;
  final Map<String, Lesson> _byTopic;

  Lesson? operator [](String topic) => _byTopic[topic];
  Explainer? explainerFor(Question q) => this[q.topic]?.explainer(q.lo ?? '');
  Guide? guide(String id) => guides.where((g) => g.id == id).firstOrNull;
}

class GlossaryTerm {
  const GlossaryTerm({
    required this.id,
    required this.term,
    required this.definition,
    required this.chapter,
    this.seeAlso = const [],
  });

  factory GlossaryTerm.fromJson(Map<String, dynamic> j) => GlossaryTerm(
    id: j['id'] as String,
    term: j['term'] as String,
    definition: j['definition'] as String,
    chapter: j['chapter'] as int,
    seeAlso: ((j['seeAlso'] as List?) ?? const []).cast<String>(),
  );

  final String id;
  final String term;
  final String definition;
  final int chapter;
  final List<String> seeAlso;
}

// --------------------------------------------------------------- progress

class Settings {
  const Settings({
    this.examDate,
    this.dailyGoal = 20,
    this.timeMode = TimeMode.standard,
    this.theme = 'light',
    this.style = 'map',
    this.explanationsAlways = true,
    this.soundAndHaptics = false,
    this.narration = true,
    this.onboardingDone = false,
    this.tourDone = false,
    this.tipsSeen = const {},
  });

  factory Settings.fromJson(Map<String, dynamic> j) => Settings(
    examDate: j['examDate'] as String?,
    dailyGoal: j['dailyGoal'] as int? ?? 20,
    timeMode: _enum(TimeMode.values, j['timeMode'] ?? 'standard'),
    // "system" was the old default, not a choice. Following the phone is now
    // "auto".
    theme: switch (j['theme']) {
      'dark' => 'dark',
      'auto' => 'auto',
      _ => 'light',
    },
    style: j['style'] == 'calm' ? 'calm' : 'map',
    explanationsAlways: j['explanations'] != 'wrongOnly',
    soundAndHaptics: j['soundAndHaptics'] as bool? ?? false,
    narration: j['narration'] as bool? ?? true,
    onboardingDone: j['onboardingDone'] as bool? ?? false,
    tourDone: j['tourDone'] as bool? ?? false,
    tipsSeen: {...?(j['tipsSeen'] as List?)?.cast<String>()},
  );

  /// "YYYY-MM-DD", local date.
  final String? examDate;
  final int dailyGoal;
  final TimeMode timeMode;

  /// "light", "dark" or "auto", which follows the phone.
  final String theme;

  /// "map", which looks like a game, or "calm", which is mostly text.
  final String style;
  final bool explanationsAlways;
  final bool soundAndHaptics;

  /// Whether a voice reads the explainers aloud.
  final bool narration;
  final bool onboardingDone;

  /// Whether the guided tour was finished or skipped.
  final bool tourDone;

  /// Tips the user has closed.
  final Set<String> tipsSeen;

  Settings copyWith({
    String? examDate,
    bool clearExamDate = false,
    int? dailyGoal,
    TimeMode? timeMode,
    String? theme,
    String? style,
    bool? explanationsAlways,
    bool? soundAndHaptics,
    bool? narration,
    bool? onboardingDone,
    bool? tourDone,
    Set<String>? tipsSeen,
  }) => Settings(
    examDate: clearExamDate ? null : examDate ?? this.examDate,
    dailyGoal: dailyGoal ?? this.dailyGoal,
    timeMode: timeMode ?? this.timeMode,
    theme: theme ?? this.theme,
    style: style ?? this.style,
    explanationsAlways: explanationsAlways ?? this.explanationsAlways,
    soundAndHaptics: soundAndHaptics ?? this.soundAndHaptics,
    narration: narration ?? this.narration,
    onboardingDone: onboardingDone ?? this.onboardingDone,
    tourDone: tourDone ?? this.tourDone,
    tipsSeen: tipsSeen ?? this.tipsSeen,
  );

  Map<String, dynamic> toJson() => {
    if (examDate != null) 'examDate': examDate,
    'dailyGoal': dailyGoal,
    'timeMode': timeMode.name,
    'theme': theme,
    'style': style,
    'explanations': explanationsAlways ? 'always' : 'wrongOnly',
    'soundAndHaptics': soundAndHaptics,
    'narration': narration,
    'onboardingDone': onboardingDone,
    'tourDone': tourDone,
    'tipsSeen': tipsSeen.toList(),
  };
}

class QuestionStat {
  const QuestionStat({
    required this.questionId,
    this.attempts = 0,
    this.correct = 0,
    this.lastAnsweredAt = 0,
    this.lastRight,
    this.srsBox = 0,
    this.dueAt,
    this.bookmarked = false,
  });

  factory QuestionStat.fromJson(Map<String, dynamic> j) => QuestionStat(
    questionId: j['questionId'] as String,
    attempts: j['attempts'] as int,
    correct: j['correct'] as int,
    lastAnsweredAt: j['lastAnsweredAt'] as int,
    lastRight: j['lastResult'] == null ? null : j['lastResult'] == 'right',
    srsBox: j['srsBox'] as int,
    dueAt: j['dueAt'] as int?,
    bookmarked: j['bookmarked'] as bool,
  );

  final String questionId;
  final int attempts;
  final int correct;
  final int lastAnsweredAt;

  /// Null when the question is only bookmarked and was never answered.
  final bool? lastRight;
  final int srsBox;

  /// Null means the question is not in the review queue.
  final int? dueAt;
  final bool bookmarked;

  bool get seen => attempts > 0;

  QuestionStat withBookmark(bool value) => QuestionStat(
    questionId: questionId,
    attempts: attempts,
    correct: correct,
    lastAnsweredAt: lastAnsweredAt,
    lastRight: lastRight,
    srsBox: srsBox,
    dueAt: dueAt,
    bookmarked: value,
  );

  Map<String, dynamic> toJson() => {
    'questionId': questionId,
    'attempts': attempts,
    'correct': correct,
    'lastAnsweredAt': lastAnsweredAt,
    if (lastRight != null) 'lastResult': lastRight! ? 'right' : 'wrong',
    'srsBox': srsBox,
    if (dueAt != null) 'dueAt': dueAt,
    'bookmarked': bookmarked,
  };
}

class AnswerEvent {
  const AnswerEvent({
    required this.id,
    required this.questionId,
    required this.mode,
    required this.sessionId,
    required this.chosen,
    required this.isCorrect,
    required this.msSpent,
    required this.at,
  });

  factory AnswerEvent.fromJson(Map<String, dynamic> j) => AnswerEvent(
    id: j['id'] as String,
    questionId: j['questionId'] as String,
    mode: _enum(AnswerMode.values, j['mode']),
    sessionId: j['sessionId'] as String,
    chosen: j['chosen'] as String?,
    isCorrect: j['isCorrect'] as bool,
    msSpent: j['msSpent'] as int,
    at: j['at'] as int,
  );

  final String id;
  final String questionId;
  final AnswerMode mode;
  final String sessionId;
  final String? chosen;
  final bool isCorrect;
  final int msSpent;
  final int at;

  Map<String, dynamic> toJson() => {
    'id': id,
    'questionId': questionId,
    'mode': mode.name,
    'sessionId': sessionId,
    'chosen': chosen,
    'isCorrect': isCorrect,
    'msSpent': msSpent,
    'at': at,
  };
}

class MockAttempt {
  const MockAttempt({
    required this.id,
    required this.seed,
    required this.questionIds,
    required this.optionOrder,
    required this.timeMode,
    required this.startedAt,
    required this.endsAt,
    required this.contentVersion,
    this.answers = const {},
    this.flagged = const [],
    this.msPerQuestion = const {},
    this.currentIndex = 0,
    this.lastSeenAt = 0,
    this.submittedAt,
    this.submitReason,
    this.score,
    this.passed,
  });

  factory MockAttempt.fromJson(Map<String, dynamic> j) => MockAttempt(
    id: j['id'] as String,
    seed: j['seed'] as int,
    questionIds: (j['questionIds'] as List).cast<String>(),
    optionOrder: {
      for (final e in (j['optionOrder'] as Map).entries)
        e.key as String: (e.value as List).cast<String>(),
    },
    answers: (j['answers'] as Map).cast<String, String>(),
    flagged: (j['flagged'] as List).cast<String>(),
    msPerQuestion: ((j['msPerQuestion'] as Map?) ?? {}).cast<String, int>(),
    currentIndex: j['currentIndex'] as int? ?? 0,
    lastSeenAt: j['lastSeenAt'] as int? ?? 0,
    timeMode: _enum(TimeMode.values, j['timeMode']),
    startedAt: j['startedAt'] as int,
    endsAt: j['endsAt'] as int,
    submittedAt: j['submittedAt'] as int?,
    submitReason: j['submitReason'] == null
        ? null
        : _enum(SubmitReason.values, j['submitReason']),
    score: j['score'] as int?,
    passed: j['passed'] as bool?,
    contentVersion: j['contentVersion'] as String,
  );

  final String id;
  final int seed;
  final List<String> questionIds;
  final Map<String, List<String>> optionOrder;
  final Map<String, String> answers;
  final List<String> flagged;
  final Map<String, int> msPerQuestion;
  final int currentIndex;

  /// Last wall-clock time the exam was open, to detect a clock moved back.
  final int lastSeenAt;
  final TimeMode timeMode;
  final int startedAt;
  final int endsAt;
  final int? submittedAt;
  final SubmitReason? submitReason;
  final int? score;
  final bool? passed;
  final String contentVersion;

  bool get inProgress => submittedAt == null;

  /// Finished and scored; abandoned mocks never count.
  bool get isScored => submittedAt != null && score != null;

  MockAttempt copyWith({
    Map<String, String>? answers,
    List<String>? flagged,
    Map<String, int>? msPerQuestion,
    int? currentIndex,
    int? lastSeenAt,
    int? submittedAt,
    SubmitReason? submitReason,
    int? score,
    bool? passed,
  }) => MockAttempt(
    id: id,
    seed: seed,
    questionIds: questionIds,
    optionOrder: optionOrder,
    timeMode: timeMode,
    startedAt: startedAt,
    endsAt: endsAt,
    contentVersion: contentVersion,
    answers: answers ?? this.answers,
    flagged: flagged ?? this.flagged,
    msPerQuestion: msPerQuestion ?? this.msPerQuestion,
    currentIndex: currentIndex ?? this.currentIndex,
    lastSeenAt: lastSeenAt ?? this.lastSeenAt,
    submittedAt: submittedAt ?? this.submittedAt,
    submitReason: submitReason ?? this.submitReason,
    score: score ?? this.score,
    passed: passed ?? this.passed,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'seed': seed,
    'questionIds': questionIds,
    'optionOrder': optionOrder,
    'answers': answers,
    'flagged': flagged,
    'msPerQuestion': msPerQuestion,
    'currentIndex': currentIndex,
    'lastSeenAt': lastSeenAt,
    'timeMode': timeMode.name,
    'startedAt': startedAt,
    'endsAt': endsAt,
    if (submittedAt != null) 'submittedAt': submittedAt,
    if (submitReason != null) 'submitReason': submitReason!.name,
    if (score != null) 'score': score,
    if (passed != null) 'passed': passed,
    'contentVersion': contentVersion,
  };
}

class DrillResult {
  const DrillResult({
    required this.id,
    required this.drillType,
    required this.difficulty,
    required this.params,
    required this.isCorrect,
    required this.at,
  });

  factory DrillResult.fromJson(Map<String, dynamic> j) => DrillResult(
    id: j['id'] as String,
    drillType: j['drillType'] as String,
    difficulty: j['difficulty'] as String,
    params: (j['params'] as Map).cast<String, dynamic>(),
    isCorrect: j['isCorrect'] as bool,
    at: j['at'] as int,
  );

  final String id;
  final String drillType;
  final String difficulty;

  /// Holds the seed, which regenerates the exact problem.
  final Map<String, dynamic> params;
  final bool isCorrect;
  final int at;

  Map<String, dynamic> toJson() => {
    'id': id,
    'drillType': drillType,
    'difficulty': difficulty,
    'params': params,
    'isCorrect': isCorrect,
    'at': at,
  };
}

class FlashcardState {
  const FlashcardState(this.termId, this.box, this.dueAt);

  factory FlashcardState.fromJson(Map<String, dynamic> j) =>
      FlashcardState(j['termId'] as String, j['box'] as int, j['dueAt'] as int);

  final String termId;
  final int box;
  final int dueAt;

  Map<String, dynamic> toJson() => {
    'termId': termId,
    'box': box,
    'dueAt': dueAt,
  };
}

class LessonRead {
  const LessonRead(this.topic, this.readAt);

  factory LessonRead.fromJson(Map<String, dynamic> j) =>
      LessonRead(j['topic'] as String, j['readAt'] as int);

  final String topic;

  /// First time the lesson was finished.
  final int readAt;

  Map<String, dynamic> toJson() => {'topic': topic, 'readAt': readAt};
}

class DailyLog {
  const DailyLog(this.date, this.questionsAnswered, this.msStudied);

  factory DailyLog.fromJson(Map<String, dynamic> j) => DailyLog(
    j['date'] as String,
    j['questionsAnswered'] as int,
    j['msStudied'] as int,
  );

  final String date;
  final int questionsAnswered;
  final int msStudied;

  Map<String, dynamic> toJson() => {
    'date': date,
    'questionsAnswered': questionsAnswered,
    'msStudied': msStudied,
  };
}
