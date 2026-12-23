import 'models.dart';
import 'scoring.dart';

const minAnswersForMastery = 5;

class Mastery {
  const Mastery({
    required this.answers,
    required this.accuracy,
    required this.coverage,
  });

  final int answers;

  /// Correct share of the last 30 answers.
  final double accuracy;

  /// Share of the questions seen at least once.
  final double coverage;

  bool get enoughData => answers >= minAnswersForMastery;

  double get value => accuracy * (coverage / 0.6).clamp(0.0, 1.0);

  int get percent => (value * 100).round();
}

enum Verdict {
  notReady('Not ready yet'),
  close('Getting close'),
  ready('Ready to book');

  const Verdict(this.label);
  final String label;
}

/// Everything the Home, Practice and Progress screens show, computed once from
/// the answer log.
class Analytics {
  Analytics({
    required this.bank,
    required this.config,
    required this.stats,
    required List<AnswerEvent> events,
    required List<MockAttempt> mocks,
  }) {
    final sorted = [...events]..sort((a, b) => a.at.compareTo(b.at));
    for (final e in sorted) {
      final q = bank.byId[e.questionId];
      if (q == null) continue;
      _byChapter.putIfAbsent(q.chapter, () => []).add(e.isCorrect);
      _byTopic.putIfAbsent(q.topic, () => []).add(e.isCorrect);
      byKLevel.putIfAbsent(q.kLevel, Tally.new).add(e.isCorrect);
      overall.add(e.isCorrect);
      if (e.chosen != null) answered++;
    }
    scoredMocks = mocks.where((m) => m.isScored).toList()
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  }

  final QuestionBank bank;
  final ExamConfig config;
  final Map<String, QuestionStat> stats;
  final Map<int, List<bool>> _byChapter = {};
  final Map<String, List<bool>> _byTopic = {};
  final Map<int, Tally> byKLevel = {};
  final Tally overall = Tally();

  /// Answers given. Mock questions left blank count in [overall] only.
  int answered = 0;

  /// Oldest first.
  late final List<MockAttempt> scoredMocks;

  int seenIn(Iterable<Question> questions) =>
      questions.where((q) => stats[q.id]?.seen ?? false).length;

  Mastery _mastery(List<bool>? results, Iterable<Question> questions) {
    final all = results ?? const [];
    final last = all.length > 30 ? all.sublist(all.length - 30) : all;
    final total = questions.length;
    return Mastery(
      answers: all.length,
      accuracy: last.isEmpty ? 0 : last.where((r) => r).length / last.length,
      coverage: total == 0 ? 0 : seenIn(questions) / total,
    );
  }

  Mastery chapter(int id) => _mastery(_byChapter[id], bank.inChapter(id));

  Mastery topic(String id) =>
      _mastery(_byTopic[id], bank.questions.where((q) => q.topic == id));

  /// Lowest-mastery chapter among those with enough data; null if none.
  int? get weakestChapter {
    int? worst;
    for (final c in bank.chapters) {
      final m = chapter(c.id);
      if (!m.enoughData) continue;
      if (worst == null || m.value < chapter(worst).value) worst = c.id;
    }
    return worst;
  }

  List<MockAttempt> get _last3 => scoredMocks.length <= 3
      ? scoredMocks
      : scoredMocks.sublist(scoredMocks.length - 3);

  /// 0-100. A heuristic, not a prediction.
  int get readiness {
    final totalWeight = config.chapterWeights.values.fold(0, (a, b) => a + b);
    var mastery = 0.0;
    for (final e in config.chapterWeights.entries) {
      mastery += chapter(e.key).value * e.value / totalWeight;
    }
    final coverage = bank.questions.isEmpty
        ? 0.0
        : seenIn(bank.questions) / bank.questions.length;
    final last = _last3;
    if (last.isEmpty) {
      return ((mastery * .35 + coverage * .15) / .5 * 100).round();
    }
    final mock =
        last.fold(0, (s, m) => s + m.score!) /
        last.length /
        config.questionCount;
    return ((mock * .5 + mastery * .35 + coverage * .15) * 100).round();
  }

  Verdict get verdict {
    final last = _last3;
    if (last.length == 3 &&
        last.every((m) => m.score! >= config.readyScore) &&
        bank.chapters.every((c) {
          final m = chapter(c.id);
          return m.enoughData && m.value >= .6;
        })) {
      return Verdict.ready;
    }
    if (last.isNotEmpty && last.last.score! >= config.passMark) {
      return Verdict.close;
    }
    return Verdict.notReady;
  }
}
