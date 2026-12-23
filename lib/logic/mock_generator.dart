import 'models.dart';
import 'rng.dart';

class MockDraw {
  MockDraw(this.questions, this.optionOrder, this.warnings);
  final List<Question> questions;
  final Map<String, List<String>> optionOrder;
  final List<String> warnings;
}

/// Draws a mock exam. [previousMocks] is question IDs per earlier mock, oldest
/// first. The same inputs and [seed] always give the same exam.
MockDraw generateMock({
  required QuestionBank bank,
  required ExamConfig config,
  required int seed,
  List<List<String>> previousMocks = const [],
}) {
  final rng = Rng(seed);
  final warnings = <String>[];
  final everUsed = {for (final m in previousMocks) ...m};
  final recent = {
    for (final m in previousMocks.skip(
      previousMocks.length > 2 ? previousMocks.length - 2 : 0,
    ))
      ...m,
  };
  // 0 = never in a mock, 1 = not in the last two, 2 = anything else.
  int tier(Question q) => !everUsed.contains(q.id)
      ? 0
      : !recent.contains(q.id)
      ? 1
      : 2;

  final picked = <Question>[];
  final pickedIds = <String>{};

  void draw(int chapter, int count) {
    final byTopic = <String, List<Question>>{};
    for (final q in bank.inChapter(chapter)) {
      if (!pickedIds.contains(q.id)) {
        byTopic.putIfAbsent(q.topic, () => []).add(q);
      }
    }
    var topics = rng.shuffled(byTopic.keys);
    var left = count;
    while (left > 0 && topics.isNotEmpty) {
      for (final t in topics) {
        if (left == 0) break;
        final pool = byTopic[t]!;
        final best = pool.map(tier).reduce((a, b) => a < b ? a : b);
        final q = _weightedPick(
          pool.where((q) => tier(q) == best).toList(),
          rng,
        );
        pool.remove(q);
        picked.add(q);
        pickedIds.add(q.id);
        left--;
      }
      topics = topics.where((t) => byTopic[t]!.isNotEmpty).toList();
    }
  }

  /// Fills one slot of the official table, taking turns between objectives.
  void drawSlot(ExamSlot slot) {
    final used = {for (final o in slot.objectives) o: 0};
    for (var i = 0; i < slot.count; i++) {
      final pool = bank.questions
          .where((q) => !pickedIds.contains(q.id) && used.containsKey(q.lo))
          .toList();
      if (pool.isEmpty) return;
      int rank(Question q) => tier(q) * 100 + used[q.lo]!;
      final best = pool.map(rank).reduce((a, b) => a < b ? a : b);
      final open = pool.where((q) => rank(q) == best).toList();
      final objective = rng.pick(open.map((q) => q.lo!).toSet().toList());
      final q = _weightedPick(
        open.where((q) => q.lo == objective).toList(),
        rng,
      );
      picked.add(q);
      pickedIds.add(q.id);
      used[objective] = used[objective]! + 1;
    }
  }

  config.blueprint.forEach(drawSlot);
  for (final e in config.chapterWeights.entries) {
    final before = picked.where((q) => q.chapter == e.key).length;
    draw(e.key, e.value - before);
    final got = picked.where((q) => q.chapter == e.key).length;
    if (got < e.value) {
      warnings.add('Chapter ${e.key} has $got of ${e.value} mock questions');
    }
  }
  // Fill any shortfall from the chapters with the most questions.
  final bySize = config.chapterWeights.keys.toList()
    ..sort(
      (a, b) => bank.inChapter(b).length.compareTo(bank.inChapter(a).length),
    );
  for (final c in bySize) {
    final missing = config.questionCount - picked.length;
    if (missing <= 0) break;
    draw(c, missing);
  }

  final ordered = config.grouped
      ? [
          for (final c in config.chapterWeights.keys.toList()..sort())
            ...rng.shuffled(picked.where((q) => q.chapter == c)),
        ]
      : rng.shuffled(picked);
  return MockDraw(ordered, {
    for (final q in ordered) q.id: rng.shuffled(q.options.map((o) => o.id)),
  }, warnings);
}

/// Mostly difficulty 2, with a few 1s and 3s.
Question _weightedPick(List<Question> pool, Rng rng) {
  int weight(Question q) => q.difficulty == 2 ? 5 : 1;
  var roll = rng.nextInt(pool.fold(0, (s, q) => s + weight(q)));
  for (final q in pool) {
    roll -= weight(q);
    if (roll < 0) return q;
  }
  return pool.last;
}
