import '../rng.dart';
import 'drill.dart';

class PartitionRule {
  const PartitionRule(this.intro, this.unit, this.ranges, this.outcomes);
  final String intro;
  final String unit;

  /// Contiguous inclusive integer ranges, ascending.
  final List<(int, int)> ranges;
  final List<String> outcomes;

  int get min => ranges.first.$1;
  int get max => ranges.last.$2;

  /// Index of the partition holding [v]: 0 is below range, last is above.
  int partitionOf(int v) {
    if (v < min) return 0;
    for (var i = 0; i < ranges.length; i++) {
      if (v <= ranges[i].$2) return i + 1;
    }
    return ranges.length + 1;
  }

  int get partitionCount => ranges.length + 2;

  String get markdown => [
    intro,
    '',
    '| $unit | Result |',
    '| --- | --- |',
    for (var i = 0; i < ranges.length; i++)
      '| ${ranges[i].$1} to ${ranges[i].$2} | ${outcomes[i]} |',
    '',
    'Any value below $min or above $max is rejected. Only whole numbers can be entered.',
  ].join('\n');
}

/// The values boundary value analysis asks for. The invalid partitions next to
/// [ranges] have boundaries too, so the 3-value set reaches two steps out. Their
/// far ends are open and add nothing.
Set<int> boundaryValues(List<(int, int)> ranges, {required bool threeValue}) =>
    {
      for (final (lo, hi) in ranges) ...[
        lo - 1,
        lo,
        hi,
        hi + 1,
        if (threeValue) ...[lo - 2, lo + 1, hi - 1, hi + 2],
      ],
    };

const _themes = [
  (
    'A parcel service sets the delivery fee by weight.',
    'Weight (kg)',
    '€',
    1,
    12,
  ),
  (
    'A gym sets the monthly fee by the age of the member.',
    'Age (years)',
    '€',
    14,
    18,
  ),
  ('A cinema gives a discount by group size.', 'Group size', '€', 2, 10),
  ('A car park charges by the number of hours parked.', 'Hours', '€', 1, 6),
  (
    'A loan app sets the interest band by credit score.',
    'Score',
    'Band ',
    300,
    120,
  ),
  (
    'A print shop sets the price band by the number of copies ordered.',
    'Copies',
    'Band ',
    10,
    90,
  ),
];

PartitionRule makeRule(Rng rng, int count, {int minStart = 0}) {
  final (intro, unit, prefix, base, width) = rng.pick(_themes);
  var lo = base + rng.nextInt(5);
  if (lo < minStart) lo += minStart;
  final ranges = <(int, int)>[];
  for (var i = 0; i < count; i++) {
    final hi = lo + rng.range(5, 5 + width);
    ranges.add((lo, hi));
    lo = hi + 1;
  }
  var fee = rng.range(3, 6);
  final outcomes = <String>[];
  for (var i = 0; i < count; i++) {
    outcomes.add(
      prefix == '€' ? '€$fee' : '$prefix${String.fromCharCode(65 + i)}',
    );
    fee += rng.range(2, 7);
  }
  return PartitionRule(intro, unit, ranges, outcomes);
}

DrillProblem equivalenceDrill(Rng rng, bool exam) {
  final rule = makeRule(rng, exam ? rng.range(3, 4) : 2);
  final n = rule.partitionCount;
  final names = [
    'below ${rule.min} (invalid)',
    for (final (lo, hi) in rule.ranges) '$lo to $hi (valid)',
    'above ${rule.max} (invalid)',
  ];
  if (rng.chance(.4)) {
    return DrillProblem(
      scenario: rule.markdown,
      question: 'How many equivalence partitions are there in total, counting valid and invalid ones?',
      answer: NumberAnswer([NumberField('Partitions', n.toDouble())]),
      solutionSteps: [
        'Valid partitions: ${rule.ranges.map((r) => '${r.$1} to ${r.$2}').join(', ')}. That is ${rule.ranges.length}.',
        'Invalid partitions: below ${rule.min} and above ${rule.max}. That is 2.',
        'Answer: ${rule.ranges.length} + 2 = $n.',
      ],
    );
  }

  int inside(int partition) {
    if (partition == 0) return rule.min - rng.range(1, rule.min.clamp(1, 5));
    if (partition == n - 1) return rule.max + rng.range(1, 9);
    final (lo, hi) = rule.ranges[partition - 1];
    return rng.range(lo, hi);
  }

  final good = [for (var p = 0; p < n; p++) inside(p)];
  // Each wrong set has the same size but skips a different partition.
  final skipped = rng.shuffled(List.generate(n, (i) => i)).take(3);
  final sets = <(List<int>, int?)>[(good, null)];
  for (final skip in skipped) {
    final values = {
      for (var p = 0; p < n; p++)
        if (p != skip) inside(p),
    };
    while (values.length < n) {
      values.add(
        inside(
          rng.pick([
            for (var p = 0; p < n; p++)
              if (p != skip) p,
          ]),
        ),
      );
    }
    sets.add((values.toList()..sort(), skip));
  }
  final mixed = rng.shuffled(sets);
  return DrillProblem(
    scenario: rule.markdown,
    question: 'Which set of test inputs covers every equivalence partition, valid and invalid?',
    answer: ChoiceAnswer([
      for (final s in mixed) s.$1.join(', '),
    ], mixed.indexWhere((s) => s.$2 == null)),
    solutionSteps: [
      'List the partitions: ${names.join('; ')}.',
      'Full coverage needs at least one value from each of the $n partitions.',
      for (final s in mixed)
        if (s.$2 != null)
          '${s.$1.join(', ')} misses the partition ${names[s.$2!]}.',
      'Answer: ${good.join(', ')} has one value in every partition.',
    ],
  );
}

DrillProblem boundaryDrill(Rng rng, bool exam, {required bool threeValue}) {
  // Room below the first boundary, so that no value is negative.
  final rule = makeRule(
    rng,
    exam ? rng.range(2, 3) : 1,
    minStart: threeValue ? 4 : 0,
  );
  final correct = boundaryValues(rule.ranges, threeValue: threeValue);
  final choices = {...correct};
  for (final (lo, hi) in rule.ranges) {
    choices.addAll([
      threeValue ? lo - 3 : lo - 2,
      threeValue ? hi + 3 : hi + 2,
      (lo + hi) ~/ 2,
      if (!threeValue) ...[lo + 1, hi - 1],
    ]);
  }
  final edges = {
    for (final (lo, hi) in rule.ranges) ...[
      if (threeValue) lo - 1,
      lo,
      hi,
      if (threeValue) hi + 1,
    ],
  }.toList()..sort();
  final answer = SetAnswer(choices.toList()..sort(), correct);
  final valid = rule.ranges.map((r) => '${r.$1} to ${r.$2}').join(', ');
  return DrillProblem(
    scenario: rule.markdown,
    question: threeValue
        ? 'Use 3-value boundary value analysis on all the limits between partitions, valid and invalid. Select every value to test: each boundary and both of its neighbours.'
        : 'Use 2-value boundary value analysis on the minimum and maximum of each valid partition. Select every value to test: each boundary and its nearest neighbour in the adjacent partition.',
    answer: answer,
    solutionSteps: [
      rule.ranges.length == 1
          ? 'The valid partition is $valid.'
          : 'The valid partitions are $valid.',
      if (threeValue)
        'The invalid partitions end at ${rule.min - 1} and start at ${rule.max + 1}. These are boundaries too.',
      'The boundaries are ${edges.join(', ')}.',
      for (final e in edges)
        threeValue
            ? 'Boundary $e: test ${e - 1}, $e and ${e + 1}.'
            : 'Boundary $e: its nearest neighbour in the next partition is ${rule.partitionOf(e - 1) != rule.partitionOf(e) ? e - 1 : e + 1}.',
      'Remove duplicates. Answer: ${answer.display}.',
    ],
  );
}
