import '../drills/partition_drills.dart';
import '../rng.dart';

enum BoundaryLevel {
  groups(
    'Hit every group',
    'Equivalence partitions',
    'Values in one group behave the same, so one test per group is enough.',
  ),
  twoValue(
    'Guard the edges',
    '2-value boundary analysis',
    'For each edge of the allowed range, test the edge and the value just outside it.',
  ),
  threeValue(
    'Surround the edges',
    '3-value boundary analysis',
    'Test each edge and the value on both sides of it. The first value outside the range is an edge too.',
  );

  const BoundaryLevel(this.title, this.technique, this.rule);
  final String title;
  final String technique;
  final String rule;

  String get id => 'boundary-${index + 1}';
}

const boundaryRounds = 5;

/// One screen of "Break the Boundary": a rule, and values to test it with.
class BoundaryRound {
  const BoundaryRound(
    this.level,
    this.text,
    this.ranges,
    this.outcomes,
    this.values,
  );

  final BoundaryLevel level;
  final String text;

  /// Allowed ranges, next to each other, lowest first.
  final List<(int, int)> ranges;
  final List<String> outcomes;

  /// Values to choose from, ascending.
  final List<int> values;

  /// What the technique asks for. For [BoundaryLevel.groups] any one value of
  /// each group will do, so there is no single set.
  Set<int> get targets =>
      boundaryValues(ranges, threeValue: level == BoundaryLevel.threeValue);

  int get groupCount => ranges.length + 2;

  /// The fewest tests that do the job.
  int get tests => level == BoundaryLevel.groups ? groupCount : targets.length;

  int groupOf(int v) {
    if (v < ranges.first.$1) return 0;
    for (final (i, r) in ranges.indexed) {
      if (v <= r.$2) return i + 1;
    }
    return ranges.length + 1;
  }

  String groupName(int group) => group == 0
      ? 'below ${ranges.first.$1}'
      : group == groupCount - 1
      ? 'above ${ranges.last.$2}'
      : '${ranges[group - 1].$1} to ${ranges[group - 1].$2}';

  bool check(Set<int> picked) =>
      picked.length == tests &&
      (level == BoundaryLevel.groups
          ? picked.map(groupOf).toSet().length == groupCount
          : picked.containsAll(targets));

  /// Whether testing [v] was useful, given everything that was picked.
  bool isUseful(int v, Set<int> picked) => level == BoundaryLevel.groups
      ? picked
                .where((p) => groupOf(p) == groupOf(v))
                .reduce((a, b) => a < b ? a : b) ==
            v
      : targets.contains(v);

  List<String> explain(Set<int> picked) {
    if (level == BoundaryLevel.groups) {
      final hit = picked.map(groupOf).toSet();
      return [
        'The groups are: ${[for (var g = 0; g < groupCount; g++) groupName(g)].join('; ')}.',
        for (var g = 0; g < groupCount; g++)
          if (!hit.contains(g))
            'You had no test for the group ${groupName(g)}.',
        for (var g = 0; g < groupCount; g++)
          if (picked.where((v) => groupOf(v) == g).length > 1)
            'You tested the group ${groupName(g)} more than once. One value is enough.',
      ];
    }
    final (lo, hi) = (ranges.first.$1, ranges.last.$2);
    final three = level == BoundaryLevel.threeValue;
    return [
      if (three) ...[
        'The edges are $lo and $hi, and also ${lo - 1} and ${hi + 1}, where the values that are not allowed begin.',
        'Take each edge and both of its neighbours, and count every value once.',
      ] else
        for (final (a, b) in ranges)
          'For $a to $b: test $a and $b, and the values just outside, ${a - 1} and ${b + 1}.',
      'Tests needed: ${(targets.toList()..sort()).join(', ')}.',
    ];
  }
}

/// Text, lowest start, highest start, longest range, results of two ranges.
const _themes = [
  (
    'A player name must have the right number of characters.',
    5,
    8,
    14,
    ('Short name', 'Long name'),
  ),
  (
    'A player needs the right level to enter the arena.',
    10,
    30,
    40,
    ('Bronze arena', 'Silver arena'),
  ),
  (
    'A guild must have the right number of members.',
    5,
    12,
    30,
    ('Small guild', 'Large guild'),
  ),
  (
    'A shop sells gold coins in one order.',
    10,
    50,
    60,
    ('Normal price', 'Bulk price'),
  ),
  (
    'A player must be the right age to join the tournament.',
    12,
    18,
    50,
    ('Junior cup', 'Main cup'),
  ),
  (
    'A race car must have the right weight in kilos.',
    500,
    700,
    90,
    ('Light class', 'Heavy class'),
  ),
  (
    'A potion restores health points.',
    15,
    40,
    35,
    ('Small potion', 'Big potion'),
  ),
];

List<BoundaryRound> boundaryGame(BoundaryLevel level, int seed) {
  final rng = Rng(seed);
  final themes = rng.shuffled(_themes).take(boundaryRounds).toList();
  return [
    for (final (i, t) in themes.indexed)
      // Two ranges make the last rounds harder. With three values per edge
      // that would be too much to tap.
      _round(rng, level, t, i >= 3 && level != BoundaryLevel.threeValue),
  ];
}

BoundaryRound _round(
  Rng rng,
  BoundaryLevel level,
  (String, int, int, int, (String, String)) theme,
  bool two,
) {
  final (text, minStart, maxStart, width, names) = theme;
  final lo = rng.range(minStart, maxStart);
  final mid = lo + rng.range(9, width);
  final ranges = [(lo, mid), if (two) (mid + 1, mid + 1 + rng.range(9, width))];
  final values = <int>{};
  if (level == BoundaryLevel.groups) {
    values.addAll([rng.range(0, lo - 3), lo - 1 - rng.nextInt(2)]);
    for (final (a, b) in ranges) {
      final half = (a + b) ~/ 2;
      values.addAll([rng.range(a, half), rng.range(half + 1, b)]);
    }
    final hi = ranges.last.$2;
    values.addAll([hi + rng.range(1, 3), hi + rng.range(8, 20)]);
  } else {
    final three = level == BoundaryLevel.threeValue;
    values.addAll(boundaryValues(ranges, threeValue: three));
    for (final (a, b) in ranges) {
      values.addAll([
        (a + b) ~/ 2,
        three ? a - 3 : a - 2,
        three ? b + 3 : b + 2,
        if (!three) ...[a + 1, b - 1],
      ]);
    }
  }
  return BoundaryRound(
    level,
    text,
    ranges,
    two ? [names.$1, names.$2] : const ['Allowed'],
    values.toList()..sort(),
  );
}
