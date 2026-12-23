import '../rng.dart';
import 'drill.dart';

/// A tiny pseudocode tree: statements and IFs over integer inputs.
sealed class Node {
  const Node();
}

class Stmt extends Node {
  const Stmt(this.id, this.text);
  final int id;
  final String text;
}

class If extends Node {
  const If(
    this.id,
    this.variable,
    this.greater,
    this.limit,
    this.then, [
    this.otherwise,
  ]);
  final int id;
  final String variable;

  /// True for `variable > limit`, false for `variable < limit`.
  final bool greater;
  final int limit;
  final List<Node> then;
  final List<Node>? otherwise;

  bool eval(Map<String, int> env) =>
      greater ? env[variable]! > limit : env[variable]! < limit;

  String get condition => '$variable ${greater ? '>' : '<'} $limit';
}

class Trace {
  final Set<int> statements = {};
  final Set<String> branches = {};
}

void run(List<Node> nodes, Map<String, int> env, Trace out) {
  for (final n in nodes) {
    switch (n) {
      case Stmt():
        out.statements.add(n.id);
      case If():
        out.statements.add(n.id);
        final taken = n.eval(env);
        out.branches.add('${n.id}$taken');
        run(taken ? n.then : n.otherwise ?? const [], env, out);
    }
  }
}

List<String> render(List<Node> nodes, [int depth = 0]) {
  final pad = '  ' * depth;
  return [
    for (final n in nodes)
      ...switch (n) {
        Stmt() => ['$pad${n.text}'],
        If() => [
          '${pad}IF ${n.condition} THEN',
          ...render(n.then, depth + 1),
          if (n.otherwise != null) ...[
            '${pad}ELSE',
            ...render(n.otherwise!, depth + 1),
          ],
          '${pad}ENDIF',
        ],
      },
  ];
}

Iterable<If> _ifs(List<Node> nodes) sync* {
  for (final n in nodes) {
    if (n is If) {
      yield n;
      yield* _ifs(n.then);
      yield* _ifs(n.otherwise ?? const []);
    }
  }
}

Iterable<int> _allStatements(List<Node> nodes) sync* {
  for (final n in nodes) {
    switch (n) {
      case Stmt():
        yield n.id;
      case If():
        yield n.id;
        yield* _allStatements(n.then);
        yield* _allStatements(n.otherwise ?? const []);
    }
  }
}

class CoverageResult {
  const CoverageResult(this.statementTests, this.branchTests, this.feasible);

  /// Smallest input sets reaching 100%.
  final List<Map<String, int>> statementTests;
  final List<Map<String, int>> branchTests;

  /// False when some statement or branch can never be reached.
  final bool feasible;
}

/// Brute force: run inputs around every limit, then search for the smallest
/// subset that reaches 100%.
CoverageResult solveCoverage(List<Node> program) {
  final ifs = _ifs(program).toList();
  final values = <String, Set<int>>{};
  for (final i in ifs) {
    values.putIfAbsent(i.variable, () => {}).addAll([
      i.limit - 1,
      i.limit,
      i.limit + 1,
    ]);
  }
  var inputs = <Map<String, int>>[{}];
  for (final e in values.entries) {
    inputs = [
      for (final base in inputs)
        for (final v in e.value) {...base, e.key: v},
    ];
  }
  // Inputs taking the same path are interchangeable; keep one of each.
  final paths = <String, (Map<String, int>, Trace)>{};
  for (final env in inputs) {
    final t = Trace();
    run(program, env, t);
    paths.putIfAbsent(t.branches.join(','), () => (env, t));
  }
  final unique = paths.values.toList();
  final allStatements = _allStatements(program).toSet();
  final allBranches = {
    for (final i in ifs) ...['${i.id}true', '${i.id}false'],
  };

  List<Map<String, int>>? smallest(bool Function(List<Trace>) done) {
    for (var size = 1; size <= unique.length; size++) {
      List<Map<String, int>>? search(
        int from,
        List<(Map<String, int>, Trace)> chosen,
      ) {
        if (chosen.length == size) {
          return done([for (final c in chosen) c.$2])
              ? [for (final c in chosen) c.$1]
              : null;
        }
        for (var i = from; i < unique.length; i++) {
          final found = search(i + 1, [...chosen, unique[i]]);
          if (found != null) return found;
        }
        return null;
      }

      final found = search(0, const []);
      if (found != null) return found;
    }
    return null;
  }

  final s = smallest(
    (ts) =>
        {for (final t in ts) ...t.statements}.length == allStatements.length,
  );
  final b = smallest(
    (ts) => {for (final t in ts) ...t.branches}.length == allBranches.length,
  );
  return CoverageResult(s ?? const [], b ?? const [], s != null && b != null);
}

DrillProblem codeCoverageDrill(Rng rng, bool exam) {
  while (true) {
    final program = _makeProgram(rng, exam);
    final result = solveCoverage(program);
    if (!result.feasible) continue;
    String show(Map<String, int> env) =>
        env.entries.map((e) => '${e.key} = ${e.value}').join(', ');
    String list(List<Map<String, int>> tests) => [
      for (var i = 0; i < tests.length; i++) 'test ${i + 1}: ${show(tests[i])}',
    ].join('; ');
    final noElse = _ifs(program).where((i) => i.otherwise == null).length;
    final s = result.statementTests.length;
    final b = result.branchTests.length;
    final variables = {for (final i in _ifs(program)) i.variable};
    return DrillProblem(
      scenario:
          '```\nREAD ${variables.join(', ')}\n${render(program).join('\n')}\n```\n\nInputs are whole numbers.',
      question: 'What is the minimum number of tests for 100% statement coverage, and for 100% branch coverage?',
      answer: NumberAnswer([
        NumberField('Statement coverage', s.toDouble()),
        NumberField('Branch coverage', b.toDouble()),
      ]),
      solutionSteps: [
        'Statement coverage: every line must run at least once.',
        'The smallest set that does this has $s ${s == 1 ? 'test' : 'tests'} (${list(result.statementTests)}).',
        noElse == 0
            ? 'Branch coverage: every IF must be both true and false. Each IF here has an ELSE, so statement coverage already forces both outcomes.'
            : 'Branch coverage: every IF must be both true and false. $noElse ${noElse == 1 ? 'IF has' : 'IFs have'} no ELSE, so the false outcome runs no extra line but must still be tested.',
        'The smallest set that does this has $b ${b == 1 ? 'test' : 'tests'} (${list(result.branchTests)}).',
        'Answer: $s for statement coverage and $b for branch coverage.',
      ],
    );
  }
}

List<Node> _makeProgram(Rng rng, bool exam) {
  var id = 0;
  var label = 0;
  Stmt stmt() => Stmt(id++, 'PRINT "${String.fromCharCode(65 + label++)}"');
  If cond(List<Node> Function() then, List<Node> Function()? otherwise) {
    final self = id++;
    return If(
      self,
      rng.pick(const ['x', 'y']),
      rng.chance(.5),
      rng.range(1, 9) * 5,
      then(),
      otherwise?.call(),
    );
  }

  List<Node> Function()? maybeElse() => rng.chance(.5) ? () => [stmt()] : null;
  final simple = [
    () => [
      cond(() => [stmt()], maybeElse()),
    ],
    () => [
      cond(() => [stmt()], maybeElse()),
      cond(() => [stmt()], maybeElse()),
    ],
  ];
  final harder = [
    () => [
      cond(() => [stmt()], maybeElse()),
      cond(() => [stmt()], maybeElse()),
    ],
    () => [
      cond(
        () => [
          stmt(),
          cond(() => [stmt()], maybeElse()),
        ],
        maybeElse(),
      ),
    ],
    () => [
      cond(
        () => [stmt()],
        () => [
          cond(() => [stmt()], maybeElse()),
        ],
      ),
      cond(() => [stmt()], maybeElse()),
    ],
    () => [
      cond(() => [stmt()], maybeElse()),
      cond(() => [stmt()], maybeElse()),
      cond(() => [stmt()], maybeElse()),
    ],
  ];
  return [...rng.pick(exam ? harder : simple)(), stmt()];
}

DrillProblem coveragePercentDrill(Rng rng, bool exam) {
  final (scenario, item) = rng.pick(const [
    (
      'A component test run was measured with a coverage tool.',
      'executable statements',
    ),
    ('A component test run was measured with a coverage tool.', 'branches'),
    (
      'A tester derived equivalence partitions for a booking form.',
      'equivalence partitions',
    ),
    (
      'A tester derived boundary values for a fare calculator.',
      'boundary values',
    ),
    (
      'A test team traced its test cases back to the test basis.',
      'requirements',
    ),
  ]);
  if (!exam) {
    final total = rng.pick(const [10, 20, 25, 40, 50]);
    final covered = rng.range(total ~/ 3, total - 1);
    return DrillProblem(
      scenario:
          '$scenario There are $total $item. The tests covered $covered of them.',
      question: 'What is the coverage, in percent? Round to the nearest whole number.',
      answer: NumberAnswer([percentField(covered, total)]),
      solutionSteps: [
        'Coverage = items covered ÷ total items × 100.',
        'Answer: ${percentStep(covered, total)}',
      ],
    );
  }
  final total = rng.pick(const [20, 25, 40, 50, 80]);
  final first = rng.range(total ~/ 3, total ~/ 2);
  final overlap = rng.range(1, first ~/ 2);
  final second = rng.range(overlap + 1, total - first + overlap - 1);
  final covered = first + second - overlap;
  return DrillProblem(
    scenario:
        '$scenario There are $total $item. Test suite A covers $first of them and suite B covers $second. '
        '$overlap ${overlap == 1 ? 'is' : 'are'} covered by both suites.',
    question: 'What coverage do the two suites reach together, in percent? Round to the nearest whole number.',
    answer: NumberAnswer([percentField(covered, total)]),
    solutionSteps: [
      'Do not count shared items twice: $first + $second − $overlap = $covered different items.',
      'Coverage = items covered ÷ total items × 100.',
      'Answer: ${percentStep(covered, total)}',
    ],
  );
}
