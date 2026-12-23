import '../rng.dart';
import 'drill.dart';

// -------------------------------------------------------- decision tables

class _DtTheme {
  const _DtTheme(this.intro, this.conditions, this.actions);
  final String intro;
  final List<String> conditions;

  /// Action for 0, 1, 2... conditions that are true.
  final List<String> actions;
}

const _dtThemes = [
  _DtTheme(
    'An online shop decides the discount for an order.',
    [
      'Customer is a member',
      'Order is over €50',
      'Voucher entered',
      'First order',
    ],
    [
      'No discount',
      '5% discount',
      '10% discount',
      '15% discount',
      '20% discount',
    ],
  ),
  _DtTheme(
    'A bank app decides how to handle a loan request.',
    [
      'Income verified',
      'Good credit history',
      'Existing customer',
      'Has a guarantor',
    ],
    [
      'Reject',
      'Ask for documents',
      'Manual review',
      'Approve',
      'Approve at a lower rate',
    ],
  ),
  _DtTheme(
    'An airline app decides the baggage allowance.',
    [
      'Business class',
      'Frequent flyer',
      'Long-haul flight',
      'Travelling with a child',
    ],
    [
      'Cabin bag only',
      '1 checked bag',
      '2 checked bags',
      '3 checked bags',
      '4 checked bags',
    ],
  ),
];

DrillProblem decisionTableDrill(Rng rng, bool exam) => switch (rng.nextInt(3)) {
  0 => _maxRules(rng, exam),
  1 => _dtAction(rng, exam),
  _ => _dtCoverage(rng, exam),
};

DrillProblem _maxRules(Rng rng, bool exam) {
  final theme = rng.pick(_dtThemes);
  final n = exam ? rng.range(3, 4) : rng.range(2, 3);
  final names = rng.shuffled(theme.conditions).take(n).toList();
  final counts = List.filled(n, 2);
  final lines = [for (final c in names) '- $c (yes or no)'];
  if (exam && rng.chance(.6)) {
    final (label, values) = rng.pick(const [
      ('Channel', ['web', 'app', 'phone']),
      ('Region', ['north', 'south', 'east', 'west']),
      ('Account type', ['basic', 'plus', 'premium']),
    ]);
    counts[n - 1] = values.length;
    lines[n - 1] = '- $label (${values.join(', ')})';
  }
  final total = counts.reduce((a, b) => a * b);
  return DrillProblem(
    scenario:
        '${theme.intro} The conditions are independent of each other:\n\n${lines.join('\n')}',
    question: 'What is the maximum number of rules (columns) in the full decision table?',
    answer: NumberAnswer([NumberField('Rules', total.toDouble())]),
    solutionSteps: [
      'Count the possible values of each condition: ${counts.join(', ')}.',
      'A full table has one rule for every combination, so multiply them.',
      'Answer: ${counts.join(' × ')} = $total.',
    ],
  );
}

class _Table {
  _Table(this.intro, this.conditions, this.rules, this.actions);
  final String intro;
  final List<String> conditions;
  final List<List<bool>> rules;
  final List<String> actions;

  String get markdown {
    final header = [for (var i = 0; i < rules.length; i++) 'R${i + 1}'];
    return [
      intro,
      '',
      '| Condition | ${header.join(' | ')} |',
      '| --- |${' --- |' * rules.length}',
      for (var c = 0; c < conditions.length; c++)
        '| ${conditions[c]} | ${rules.map((r) => r[c] ? 'T' : 'F').join(' | ')} |',
      '| **Action** | ${actions.join(' | ')} |',
    ].join('\n');
  }

  String describe(List<bool> rule) => [
    for (var c = 0; c < conditions.length; c++)
      '${conditions[c]}: ${rule[c] ? 'yes' : 'no'}',
  ].join('; ');
}

_Table _makeTable(Rng rng, int n) {
  final theme = rng.pick(_dtThemes);
  final conditions = rng.shuffled(theme.conditions).take(n).toList();
  final rules = [
    for (var i = 0; i < (1 << n); i++)
      [for (var c = 0; c < n; c++) (i >> (n - 1 - c)) & 1 == 0],
  ];
  return _Table(theme.intro, conditions, rules, [
    for (final r in rules) theme.actions[r.where((v) => v).length],
  ]);
}

DrillProblem _dtAction(Rng rng, bool exam) {
  final table = _makeTable(rng, exam ? 3 : 2);
  final index = rng.nextInt(table.rules.length);
  final options = rng.shuffled(table.actions.toSet());
  final right = table.actions[index];
  return DrillProblem(
    scenario:
        '${table.markdown}\n\nA test case has this input: ${table.describe(table.rules[index])}.',
    question: 'What is the expected result?',
    answer: ChoiceAnswer(options, options.indexOf(right)),
    solutionSteps: [
      'Turn the input into condition values: ${table.rules[index].map((v) => v ? 'T' : 'F').join(', ')}.',
      'Find the column with exactly those values: R${index + 1}.',
      'Answer: read the action in that column, "$right".',
    ],
  );
}

DrillProblem _dtCoverage(Rng rng, bool exam) {
  final table = _makeTable(rng, exam ? 3 : 2);
  final total = table.rules.length;
  final covered = rng.range(1, total - 1);
  final ruleIds = rng
      .shuffled(List.generate(total, (i) => i))
      .take(covered)
      .toList();
  // Duplicates are the trap: two tests on the same rule cover it once.
  final tests = rng.shuffled([
    ...ruleIds,
    for (var i = 0; i < (exam ? 2 : 1); i++) rng.pick(ruleIds),
  ]);
  return DrillProblem(
    scenario:
        '${table.markdown}\n\nAll rules are feasible. These tests were run:\n\n'
        '${[for (var i = 0; i < tests.length; i++) '- T${i + 1}: ${table.describe(table.rules[tests[i]])}'].join('\n')}',
    question: 'What decision table coverage did the tests reach, in percent? Round to the nearest whole number.',
    answer: NumberAnswer([percentField(covered, total)]),
    solutionSteps: [
      'Match each test to a rule: ${[for (var i = 0; i < tests.length; i++) 'T${i + 1} = R${tests[i] + 1}'].join(', ')}.',
      'Count each rule once. $covered different ${covered == 1 ? 'rule was' : 'rules were'} exercised out of $total feasible rules.',
      'Answer: ${percentStep(covered, total)}',
    ],
  );
}

// ------------------------------------------------------ state transitions

class StateMachine {
  const StateMachine(this.name, this.states, this.transitions);
  final String name;

  /// The first state is the start state.
  final List<String> states;
  final List<(String, String, String)> transitions; // from, event, to

  List<String> get events => {for (final t in transitions) t.$2}.toList();

  int find(String state, String event) =>
      transitions.indexWhere((t) => t.$1 == state && t.$2 == event);

  String get markdown => [
    '$name starts in state **${states.first}**. The state table shows the next state for each event. A dash means the transition is invalid.',
    '',
    '| State | ${events.join(' | ')} |',
    '| --- |${' --- |' * events.length}',
    for (final s in states)
      '| $s | ${events.map((e) {
        final i = find(s, e);
        return i < 0 ? '–' : transitions[i].$3;
      }).join(' | ')} |',
  ].join('\n');
}

const _machines = [
  StateMachine(
    'A media player',
    ['Stopped', 'Playing', 'Paused'],
    [
      ('Stopped', 'play', 'Playing'),
      ('Playing', 'pause', 'Paused'),
      ('Paused', 'play', 'Playing'),
      ('Playing', 'stop', 'Stopped'),
      ('Paused', 'stop', 'Stopped'),
    ],
  ),
  StateMachine(
    'A support ticket',
    ['New', 'Open', 'Solved', 'Closed'],
    [
      ('New', 'assign', 'Open'),
      ('Open', 'solve', 'Solved'),
      ('Solved', 'reopen', 'Open'),
      ('Solved', 'close', 'Closed'),
      ('New', 'close', 'Closed'),
      ('Closed', 'reopen', 'Open'),
    ],
  ),
  StateMachine(
    'An online order',
    ['Created', 'Paid', 'Shipped', 'Delivered', 'Cancelled'],
    [
      ('Created', 'pay', 'Paid'),
      ('Paid', 'ship', 'Shipped'),
      ('Shipped', 'deliver', 'Delivered'),
      ('Created', 'cancel', 'Cancelled'),
      ('Paid', 'cancel', 'Cancelled'),
      ('Delivered', 'return', 'Paid'),
    ],
  ),
  StateMachine(
    'A bank card',
    ['Inactive', 'Active', 'Blocked', 'Expired'],
    [
      ('Inactive', 'activate', 'Active'),
      ('Active', 'block', 'Blocked'),
      ('Blocked', 'unblock', 'Active'),
      ('Active', 'expire', 'Expired'),
      ('Blocked', 'expire', 'Expired'),
      ('Inactive', 'expire', 'Expired'),
    ],
  ),
];

/// Drops up to two optional transitions, keeping every state reachable.
StateMachine _vary(StateMachine m, Rng rng) {
  var list = [...m.transitions];
  for (var i = rng.nextInt(3); i > 0; i--) {
    final trial = [...list]..removeAt(rng.nextInt(list.length));
    final reached = {m.states.first};
    for (var changed = true; changed;) {
      changed = false;
      for (final t in trial) {
        if (reached.contains(t.$1) && reached.add(t.$3)) changed = true;
      }
    }
    if (reached.length == m.states.length) list = trial;
  }
  return StateMachine(m.name, m.states, list);
}

DrillProblem stateTransitionDrill(Rng rng, bool exam) {
  final m = _vary(
    rng.pick(exam ? _machines.sublist(1) : _machines.sublist(0, 2)),
    rng,
  );
  return switch (rng.nextInt(3)) {
    0 => _countTransitions(m),
    1 => _sequenceValid(m, rng, exam),
    _ => _transitionCoverage(m, rng, exam),
  };
}

DrillProblem _countTransitions(StateMachine m) {
  final n = m.transitions.length;
  return DrillProblem(
    scenario: m.markdown,
    question: 'How many valid transitions does this machine have?',
    answer: NumberAnswer([NumberField('Valid transitions', n.toDouble())]),
    solutionSteps: [
      'Every filled cell in the table is one valid transition. Dashes do not count.',
      for (final s in m.states)
        '$s: ${m.transitions.where((t) => t.$1 == s).length} valid.',
      'Answer: $n.',
    ],
  );
}

/// Walks from the start state; may stop early in a state with no way out.
List<int> _walk(StateMachine m, Rng rng, int length) {
  var state = m.states.first;
  final path = <int>[];
  while (path.length < length) {
    final next = [
      for (var i = 0; i < m.transitions.length; i++)
        if (m.transitions[i].$1 == state) i,
    ];
    if (next.isEmpty) break;
    final i = rng.pick(next);
    path.add(i);
    state = m.transitions[i].$3;
  }
  return path;
}

DrillProblem _sequenceValid(StateMachine m, Rng rng, bool exam) {
  final path = _walk(m, rng, exam ? 5 : 3);
  final events = [for (final i in path) m.transitions[i].$2];
  if (rng.chance(.5)) {
    // Swap in an event that has no transition from the state reached so far.
    final at = rng.nextInt(events.length);
    final state = m.transitions[path[at]].$1;
    final bad = m.events.where((e) => m.find(state, e) < 0).toList();
    if (bad.isNotEmpty) events[at] = rng.pick(bad);
  }
  // Replay the final sequence, so the answer never depends on how it was built.
  final steps = <String>[];
  var state = m.states.first;
  int? failedAt;
  for (var i = 0; i < events.length; i++) {
    final t = m.find(state, events[i]);
    if (t < 0) {
      failedAt = i;
      steps.add(
        'In $state, "${events[i]}" has no transition, so the sequence is invalid here.',
      );
      break;
    }
    steps.add('In $state, "${events[i]}" leads to ${m.transitions[t].$3}.');
    state = m.transitions[t].$3;
  }
  final options = [for (final s in m.states) 'Valid, ends in $s', 'Invalid'];
  final right = failedAt == null
      ? options.indexOf('Valid, ends in $state')
      : options.length - 1;
  return DrillProblem(
    scenario: '${m.markdown}\n\nEvent sequence: ${events.join(' → ')}',
    question: 'Is this event sequence valid from the start state, and where does it end?',
    answer: ChoiceAnswer(options, right),
    solutionSteps: [...steps, 'Answer: ${options[right]}.'],
  );
}

DrillProblem _transitionCoverage(StateMachine m, Rng rng, bool exam) {
  final tests = [
    for (var i = 0; i < (exam ? 2 : 1); i++)
      _walk(m, rng, rng.range(2, exam ? 4 : 3)),
  ];
  final covered = {for (final t in tests) ...t};
  final total = m.transitions.length;
  String label(int i) =>
      '${m.transitions[i].$1} –${m.transitions[i].$2}→ ${m.transitions[i].$3}';
  return DrillProblem(
    scenario:
        '${m.markdown}\n\nEach test begins in the start state:\n\n'
        '${[for (var i = 0; i < tests.length; i++) '- T${i + 1}: ${tests[i].map((t) => m.transitions[t].$2).join(' → ')}'].join('\n')}',
    question: 'What valid transitions (0-switch) coverage do the tests reach, in percent? Round to the nearest whole number.',
    answer: NumberAnswer([percentField(covered.length, total)]),
    solutionSteps: [
      'The machine has $total valid transitions.',
      for (var i = 0; i < tests.length; i++)
        'T${i + 1} exercises: ${tests[i].map(label).join('; ')}.',
      'Counting each one once gives ${covered.length}.',
      'Answer: ${percentStep(covered.length, total)}',
    ],
  );
}
