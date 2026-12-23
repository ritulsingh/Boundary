import 'models.dart';

class Tally {
  int correct = 0;
  int total = 0;

  void add(bool right) {
    total++;
    if (right) correct++;
  }

  double get ratio => total == 0 ? 0 : correct / total;
}

class MockScore {
  MockScore(this.score, this.passed, this.byChapter, this.byKLevel);
  final int score;
  final bool passed;
  final Map<int, Tally> byChapter;
  final Map<int, Tally> byKLevel;
}

MockScore scoreMock(
  List<Question> questions,
  Map<String, String> answers,
  int passMark,
) {
  final byChapter = <int, Tally>{};
  final byK = <int, Tally>{};
  var score = 0;
  for (final q in questions) {
    final right = answers[q.id] == q.correct;
    if (right) score++;
    byChapter.putIfAbsent(q.chapter, Tally.new).add(right);
    byK.putIfAbsent(q.kLevel, Tally.new).add(right);
  }
  return MockScore(score, score >= passMark, byChapter, byK);
}

/// Whether an open exam must be ended now: time is up, or the device clock was
/// moved back by more than the exam's own length.
bool mustEndMock(MockAttempt m, int nowMs) =>
    nowMs >= m.endsAt || nowMs < m.lastSeenAt - (m.endsAt - m.startedAt);
