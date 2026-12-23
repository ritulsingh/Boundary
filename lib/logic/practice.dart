import 'models.dart';
import 'rng.dart';

enum PracticeFilter {
  all('All'),
  unseen('Unseen only'),
  wrong('Previously wrong'),
  bookmarked('Bookmarked');

  const PracticeFilter(this.label);
  final String label;
}

/// Questions matching a practice setup. Empty [topics] and [chapters] mean the
/// whole syllabus.
List<Question> matchQuestions(
  QuestionBank bank,
  Map<String, QuestionStat> stats, {
  Set<int> chapters = const {},
  Set<String> topics = const {},
  PracticeFilter filter = PracticeFilter.all,
  int? kLevel,
}) => bank.questions.where((q) {
  if (chapters.isNotEmpty && !chapters.contains(q.chapter)) return false;
  if (topics.isNotEmpty && !topics.contains(q.topic)) return false;
  if (kLevel != null && q.kLevel != kLevel) return false;
  final s = stats[q.id];
  return switch (filter) {
    PracticeFilter.all => true,
    PracticeFilter.unseen => !(s?.seen ?? false),
    PracticeFilter.wrong => s != null && s.seen && s.correct < s.attempts,
    PracticeFilter.bookmarked => s?.bookmarked ?? false,
  };
}).toList();

/// Shuffles and trims to [length], unseen questions first so that short
/// sessions keep moving through the bank.
List<Question> buildSession(
  List<Question> matches,
  Map<String, QuestionStat> stats,
  int? length,
  int seed,
) {
  final mixed = Rng(seed).shuffled(matches);
  final ordered = [
    ...mixed.where((q) => !(stats[q.id]?.seen ?? false)),
    ...mixed.where((q) => stats[q.id]?.seen ?? false),
  ];
  return length == null ? ordered : ordered.take(length).toList();
}
