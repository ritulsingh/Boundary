import '../rng.dart';
import 'drill.dart';

DrillProblem threePointDrill(Rng rng, bool exam) {
  late int a, m, b;
  // Multiples of 3 keep E and SD to at most one decimal place.
  do {
    a = rng.range(2, exam ? 40 : 12);
    m = a + rng.range(1, exam ? 25 : 8);
    b = m + rng.range(2, exam ? 50 : 14);
  } while ((a + 4 * m + b) % (exam ? 3 : 6) != 0 ||
      (b - a) % (exam ? 3 : 6) != 0);
  final e = (a + 4 * m + b) / 6;
  final sd = (b - a) / 6;
  final unit = rng.pick(const ['person-days', 'person-hours']);
  final what = rng.pick(const [
    'system testing of a payment feature',
    'regression testing of a mobile app',
    'testing a new report module',
    'testing a data migration',
  ]);
  return DrillProblem(
    scenario:
        'The team estimates $what with three-point estimation.\n\n'
        '| Estimate | Effort ($unit) |\n| --- | --- |\n'
        '| Optimistic (a) | $a |\n| Most likely (m) | $m |\n| Pessimistic (b) | $b |',
    question: 'What are the estimate E and the standard deviation SD?',
    answer: NumberAnswer([
      NumberField('E', e, tolerance: .05),
      NumberField('SD', sd, tolerance: .05),
    ]),
    solutionSteps: [
      'E = (a + 4m + b) ÷ 6 = ($a + ${4 * m} + $b) ÷ 6 = ${a + 4 * m + b} ÷ 6 = ${formatNumber(e)}.',
      'SD = (b − a) ÷ 6 = ($b − $a) ÷ 6 = ${b - a} ÷ 6 = ${formatNumber(sd)}.',
      'Answer: ${formatNumber(e)} ± ${formatNumber(sd)} $unit, so between ${formatNumber(e - sd)} and ${formatNumber(e + sd)}.',
    ],
  );
}

DrillProblem ratioDrill(Rng rng, bool exam) {
  final (dev, test) = rng.pick(const [
    (3, 2),
    (2, 1),
    (4, 1),
    (5, 2),
    (5, 3),
    (4, 3),
    (1, 1),
  ]);
  final newDev = dev * rng.range(4, 30) * 10;
  final answer = newDev ~/ dev * test;
  if (!exam) {
    return DrillProblem(
      scenario:
          'In past projects of the organisation, the ratio of development effort to test effort was $dev:$test. '
          'The development effort of a new, similar project is estimated at $newDev person-days.',
      question: 'What is the estimated test effort in person-days?',
      answer: NumberAnswer([NumberField('Test effort', answer.toDouble())]),
      solutionSteps: [
        'The ratio $dev:$test means $test ${test == 1 ? 'day' : 'days'} of testing for every $dev ${dev == 1 ? 'day' : 'days'} of development.',
        'Answer: $newDev ÷ $dev × $test = $answer person-days.',
      ],
    );
  }
  final pastUnit = rng.range(5, 40) * 10;
  final pastDev = dev * pastUnit;
  final pastTest = test * pastUnit;
  final total = rng.chance(.5);
  return DrillProblem(
    scenario:
        'The last similar project took $pastDev person-hours of development and $pastTest person-hours of testing. '
        '${total ? 'A new project has a total budget of ${newDev + answer} person-hours for development and testing together.' : 'The development effort of a new project is estimated at $newDev person-hours.'}',
    question: 'Using estimation based on ratios, what is the test effort in person-hours?',
    answer: NumberAnswer([NumberField('Test effort', answer.toDouble())]),
    solutionSteps: [
      'Past ratio of development to test: $pastDev:$pastTest = $dev:$test.',
      if (total) ...[
        'Testing is $test of every ${dev + test} parts of the total.',
        'Answer: ${newDev + answer} ÷ ${dev + test} × $test = $answer person-hours.',
      ] else
        'Answer: $newDev ÷ $dev × $test = $answer person-hours.',
    ],
  );
}

class PrioritisedCase {
  const PrioritisedCase(this.id, this.priority, this.needs);
  final String id;

  /// 1 is the highest. Unique within a problem.
  final int priority;
  final List<String> needs;
}

/// Goes through the cases by priority and runs each as early as possible,
/// placing its unmet prerequisites (highest priority first) just before it.
List<String> executionOrder(List<PrioritisedCase> cases) {
  final byId = {for (final c in cases) c.id: c};
  final done = <String>[];
  void place(PrioritisedCase c) {
    if (done.contains(c.id)) return;
    final needs = [for (final id in c.needs) byId[id]!]
      ..sort((a, b) => a.priority.compareTo(b.priority));
    needs.forEach(place);
    done.add(c.id);
  }

  ([...cases]..sort((a, b) => a.priority.compareTo(b.priority))).forEach(place);
  return done;
}

DrillProblem prioritisationDrill(Rng rng, bool exam) {
  while (true) {
    final n = exam ? rng.range(5, 6) : 4;
    final ids = [for (var i = 1; i <= n; i++) 'TC$i'];
    final priorities = rng.shuffled(List.generate(n, (i) => i + 1));
    // Edges only point from later to earlier in a hidden order: no cycles.
    final hidden = rng.shuffled(ids);
    final needs = {for (final id in ids) id: <String>[]};
    for (var i = 0; i < (exam ? 3 : 1); i++) {
      final from = rng.range(1, n - 1);
      final to = hidden[rng.nextInt(from)];
      final list = needs[hidden[from]]!;
      // One prerequisite each keeps a single valid order.
      if (list.isEmpty) list.add(to);
    }
    final cases = [
      for (var i = 0; i < n; i++)
        PrioritisedCase(ids[i], priorities[i], needs[ids[i]]!),
    ];
    final byPriority = ([...cases]
      ..sort((a, b) => a.priority.compareTo(b.priority)));
    final order = executionOrder(cases);
    // Skip problems where the dependencies change nothing.
    if (order.join() == byPriority.map((c) => c.id).join()) continue;
    final steps = <String>[];
    final placed = <String>{};
    for (final c in byPriority) {
      if (placed.contains(c.id)) continue;
      final upTo = order.sublist(placed.length, order.indexOf(c.id) + 1);
      steps.add(
        upTo.length == 1
            ? '${c.id} (priority ${c.priority}) has nothing left to wait for. Run it next.'
            : '${c.id} (priority ${c.priority}) needs ${upTo.take(upTo.length - 1).join(', then ')} first. Run ${upTo.join(', then ')}.',
      );
      placed.addAll(upTo);
    }
    return DrillProblem(
      scenario:
          '| Test case | Priority | Depends on |\n| --- | --- | --- |\n'
          '${cases.map((c) => '| ${c.id} | ${c.priority} | ${c.needs.isEmpty ? '–' : c.needs.join(', ')} |').join('\n')}\n\n'
          'Priority 1 is the highest. A test case can run only after the one it depends on.',
      question: 'Put the test cases in execution order, so that each higher-priority test runs as early as its dependencies allow.',
      answer: OrderAnswer(ids, order),
      solutionSteps: [...steps, 'Answer: ${order.join(' → ')}.'],
    );
  }
}
