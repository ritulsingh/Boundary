import '../models.dart';
import '../rng.dart';

class TermLevel {
  const TermLevel(this.id, this.title, this.chapters, this.seconds);
  final String id;
  final String title;
  final Set<int> chapters;

  /// Time for the whole game. Longer with extended exam time.
  final int seconds;
}

const termLevels = [
  TermLevel('terms-1', 'Basics and lifecycle', {1, 2}, 120),
  TermLevel('terms-2', 'Reviews and techniques', {3, 4}, 120),
  TermLevel('terms-3', 'Managing and tools', {5, 6}, 120),
  TermLevel('terms-4', 'Everything, and faster', {1, 2, 3, 4, 5, 6}, 80),
];

const termRounds = 10;

class TermRound {
  const TermRound(this.answer, this.choices);
  final GlossaryTerm answer;
  final List<GlossaryTerm> choices;
}

List<TermRound> termGame(
  TermLevel level,
  List<GlossaryTerm> glossary,
  int seed,
) {
  final rng = Rng(seed);
  // A definition that names its own term would give the answer away.
  final pool = [
    for (final t in glossary)
      if (level.chapters.contains(t.chapter)) t,
  ];
  final asked = rng
      .shuffled(
        pool.where(
          (t) => !t.definition.toLowerCase().contains(t.term.toLowerCase()),
        ),
      )
      .take(termRounds);
  return [
    for (final t in asked)
      TermRound(
        t,
        rng.shuffled([
          t,
          // Terms of the same chapter are the ones that get mixed up.
          ...rng
              .shuffled(
                pool.where((o) => o.id != t.id && o.chapter == t.chapter),
              )
              .take(3),
        ]),
      ),
  ];
}
