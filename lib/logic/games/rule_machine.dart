import '../rng.dart';

enum RuleLevel {
  predict(
    'What happens?',
    'Read the table',
    'Find the column that matches the switches. Its X shows the result.',
  ),
  trigger(
    'Make it happen',
    'Rules with a dash',
    'Set the switches so that the wanted result happens. A dash means: this condition does not matter.',
  ),
  gap(
    'Find the gap',
    'Missing rules',
    'One combination of switches has no rule. Finding such gaps is a strength of decision tables. Set the switches to it.',
  );

  const RuleLevel(this.title, this.technique, this.rule);
  final String title;
  final String technique;
  final String rule;

  String get id => 'rules-${index + 1}';
}

const ruleRounds = 5;

/// One column of a decision table. A null condition does not matter.
class Rule {
  const Rule(this.conditions, this.result);
  final List<bool?> conditions;

  /// Index into the results.
  final int result;

  bool matches(List<bool> switches) {
    for (final (i, c) in conditions.indexed) {
      if (c != null && c != switches[i]) return false;
    }
    return true;
  }
}

class RuleRound {
  const RuleRound({
    required this.level,
    required this.name,
    required this.conditions,
    required this.results,
    required this.rules,
    required this.switches,
    required this.wanted,
  });
  final RuleLevel level;
  final String name;
  final List<String> conditions;
  final List<String> results;
  final List<Rule> rules;

  /// How the switches stand at the start.
  final List<bool> switches;

  /// The result to predict or to cause. Not used when looking for the gap.
  final int wanted;

  /// Number of the matching column, or null in the gap.
  int? ruleFor(List<bool> switches) {
    final i = rules.indexWhere((r) => r.matches(switches));
    return i < 0 ? null : i;
  }

  bool checkSwitches(List<bool> set) {
    final rule = ruleFor(set);
    return level == RuleLevel.gap
        ? rule == null
        : rule != null && rules[rule].result == wanted;
  }

  Iterable<List<bool>> get combinations sync* {
    for (var n = 0; n < 1 << conditions.length; n++) {
      yield [for (var i = 0; i < conditions.length; i++) n >> i & 1 == 1];
    }
  }

  String describe(List<bool?> values) => [
    for (final (i, v) in values.indexed)
      if (v != null) '“${conditions[i]}” ${v ? 'on' : 'off'}',
  ].join(', ');

  List<String> explain(List<bool> set) {
    final rule = ruleFor(set);
    switch (level) {
      case RuleLevel.predict:
        return [
          'The switches match column R${rule! + 1}. Result: ${results[rules[rule].result]}.',
        ];
      case RuleLevel.trigger:
        final right = rules.indexWhere((r) => r.result == wanted);
        return [
          if (rules[rule!].result != wanted)
            'Your switches match column R${rule + 1}: ${results[rules[rule].result]}.',
          'Column R${right + 1} gives “${results[wanted]}”: ${describe(rules[right].conditions)}.'
              '${rules[right].conditions.contains(null) ? ' The rest does not matter.' : ''}',
        ];
      case RuleLevel.gap:
        final gap = combinations.firstWhere((c) => ruleFor(c) == null);
        return [
          if (rule != null)
            'Your switches match column R${rule + 1}, so there is a rule for them.',
          'No column covers this: ${describe(gap)}.',
          'Three conditions give 2 × 2 × 2 = 8 combinations. A dash covers both on and off.',
        ];
    }
  }
}

const _themes = [
  (
    'The treasure chest',
    ['Has the key', 'Chest is cursed', 'It is night'],
    ['Chest opens', 'Trap goes off', 'Ghost appears', 'Nothing happens'],
  ),
  (
    'The arena gate',
    ['Has a ticket', 'Carries a weapon', 'Is a champion'],
    ['Gate opens', 'Guard asks', 'Alarm rings', 'Gate stays shut'],
  ),
  (
    'The magic shop',
    ['Is a member', 'Buys 10 potions', 'It is a holiday'],
    ['Free gift', '20% off', '10% off', 'Normal price'],
  ),
  (
    'The space ship',
    ['Engine is on', 'Shield is up', 'Enemy is near'],
    ['Fly on', 'Slow down', 'Turn back', 'Send for help'],
  ),
  (
    'The robot helper',
    ['Battery is full', 'Path is free', 'Owner calls'],
    ['Drive', 'Wait', 'Beep', 'Charge'],
  ),
];

List<RuleRound> ruleGame(RuleLevel level, int seed) {
  final rng = Rng(seed);
  return [for (final t in rng.shuffled(_themes)) _round(rng, level, t)];
}

RuleRound _round(
  Rng rng,
  RuleLevel level,
  (String, List<String>, List<String>) theme,
) {
  final (name, allConditions, allResults) = theme;
  final count = level == RuleLevel.predict ? 2 : 3;
  final conditions = rng.shuffled(allConditions).take(count).toList();
  final results = rng.shuffled(allResults);
  final order = rng.shuffled(List.generate(count, (i) => i));
  final on = [for (var i = 0; i < count; i++) rng.chance(.5)];

  // Conditions in a random order and with random signs.
  List<bool?> column(List<bool?> v) {
    final out = List<bool?>.filled(count, null);
    for (final (i, x) in v.indexed) {
      if (x != null) out[order[i]] = x == on[i];
    }
    return out;
  }

  final columns = [
    if (level == RuleLevel.predict)
      for (final a in [true, false])
        for (final b in [true, false]) column([a, b])
    else if (rng.chance(.5)) ...[
      column([true, null, null]),
      column([false, true, null]),
      column([false, false, true]),
      column([false, false, false]),
    ] else ...[
      column([true, true, null]),
      column([true, false, null]),
      column([false, null, true]),
      column([false, true, false]),
      if (level == RuleLevel.trigger) column([false, false, false]),
    ],
  ];
  if (level == RuleLevel.gap && columns.first.whereType<bool>().length == 1) {
    columns.removeLast();
  }
  final mixed = rng.shuffled(columns);
  final rules = [
    // With five columns, two of them share a result.
    for (final (i, c) in mixed.indexed) Rule(c, i % results.length),
  ];
  final wanted = rng.nextInt(results.length);
  var switches = [for (var i = 0; i < count; i++) rng.chance(.5)];
  final round = RuleRound(
    level: level,
    name: name,
    conditions: conditions,
    results: results.take(rules.length).toList(),
    rules: rules,
    switches: switches,
    wanted: wanted,
  );
  if (level == RuleLevel.predict) return round;
  // The start must not be the answer already.
  while (round.checkSwitches(switches)) {
    switches = [for (var i = 0; i < count; i++) rng.chance(.5)];
  }
  return RuleRound(
    level: level,
    name: name,
    conditions: conditions,
    results: round.results,
    rules: rules,
    switches: switches,
    wanted: wanted,
  );
}
