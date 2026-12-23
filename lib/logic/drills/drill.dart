import '../rng.dart';
import 'coverage_drills.dart';
import 'estimation_drills.dart';
import 'partition_drills.dart';
import 'table_drills.dart';

enum DrillType {
  equivalence(
    'Equivalence partitioning',
    'Count partitions, pick covering values',
    '4.2.1',
  ),
  bva2('Boundary values (2-value)', 'Each boundary and its neighbour', '4.2.2'),
  bva3(
    'Boundary values (3-value)',
    'Each boundary and both neighbours',
    '4.2.2',
  ),
  decisionTable('Decision tables', 'Rules, actions and coverage', '4.2.3'),
  stateTransition(
    'State transitions',
    'Valid transitions and coverage',
    '4.2.4',
  ),
  codeCoverage(
    'Statement and branch coverage',
    'Minimum tests for 100%',
    '4.3.1–4.3.2',
  ),
  threePoint(
    'Three-point estimation',
    'Estimate and standard deviation',
    '5.1.4',
  ),
  ratio('Ratio estimation', 'Test effort from past projects', '5.1.4'),
  prioritisation(
    'Test case prioritisation',
    'Order by priority and dependency',
    '5.1.5',
  ),
  coveragePercent('Coverage %', 'Items covered out of the total', '4.1–4.3');

  const DrillType(this.title, this.subtitle, this.section);
  final String title;
  final String subtitle;
  final String section;
}

enum Difficulty {
  easy('Easy'),
  exam('Exam-level');

  const Difficulty(this.label);
  final String label;
}

/// How the user answers, together with the computed right answer.
sealed class DrillAnswer {
  const DrillAnswer();

  /// [response] is the type each subclass documents.
  bool check(Object? response);

  /// The right answer as display text.
  String get display;
}

class NumberField {
  const NumberField(
    this.label,
    this.value, {
    this.tolerance = 0,
    this.unit = '',
  });
  final String label;
  final double value;
  final double tolerance;
  final String unit;

  bool accepts(double v) => (v - value).abs() <= tolerance + 1e-9;
}

/// Response: `List<double?>`, one per field.
class NumberAnswer extends DrillAnswer {
  const NumberAnswer(this.fields);
  final List<NumberField> fields;

  @override
  bool check(Object? response) {
    if (response is! List || response.length != fields.length) return false;
    for (var i = 0; i < fields.length; i++) {
      final v = response[i];
      if (v is! num || !fields[i].accepts(v.toDouble())) return false;
    }
    return true;
  }

  @override
  String get display => fields.length == 1
      ? '${formatNumber(fields.first.value)}${fields.first.unit}'
      : fields
            .map((f) => '${f.label}: ${formatNumber(f.value)}${f.unit}')
            .join(', ');
}

/// Response: `Set<int>`. Order never matters.
class SetAnswer extends DrillAnswer {
  const SetAnswer(this.choices, this.correct);

  /// Values offered as chips, ascending. Always contains every correct value.
  final List<int> choices;
  final Set<int> correct;

  @override
  bool check(Object? response) =>
      response is Set<int> &&
      response.length == correct.length &&
      response.containsAll(correct);

  @override
  String get display => (correct.toList()..sort()).join(', ');
}

/// Response: `int`, the chosen index.
class ChoiceAnswer extends DrillAnswer {
  const ChoiceAnswer(this.options, this.correctIndex);
  final List<String> options;
  final int correctIndex;

  @override
  bool check(Object? response) => response == correctIndex;

  @override
  String get display => options[correctIndex];
}

/// Response: `List<String>`, items in the chosen order.
class OrderAnswer extends DrillAnswer {
  const OrderAnswer(this.items, this.correct);
  final List<String> items;
  final List<String> correct;

  @override
  bool check(Object? response) {
    if (response is! List || response.length != correct.length) return false;
    for (var i = 0; i < correct.length; i++) {
      if (response[i] != correct[i]) return false;
    }
    return true;
  }

  @override
  String get display => correct.join(' → ');
}

class DrillProblem {
  const DrillProblem({
    required this.scenario,
    required this.question,
    required this.answer,
    required this.solutionSteps,
  });

  /// Markdown subset: paragraphs, tables, code blocks.
  final String scenario;
  final String question;
  final DrillAnswer answer;
  final List<String> solutionSteps;
}

DrillProblem generateDrill(DrillType type, Difficulty difficulty, int seed) {
  final rng = Rng(seed);
  final exam = difficulty == Difficulty.exam;
  return switch (type) {
    DrillType.equivalence => equivalenceDrill(rng, exam),
    DrillType.bva2 => boundaryDrill(rng, exam, threeValue: false),
    DrillType.bva3 => boundaryDrill(rng, exam, threeValue: true),
    DrillType.decisionTable => decisionTableDrill(rng, exam),
    DrillType.stateTransition => stateTransitionDrill(rng, exam),
    DrillType.codeCoverage => codeCoverageDrill(rng, exam),
    DrillType.threePoint => threePointDrill(rng, exam),
    DrillType.ratio => ratioDrill(rng, exam),
    DrillType.prioritisation => prioritisationDrill(rng, exam),
    DrillType.coveragePercent => coveragePercentDrill(rng, exam),
  };
}

/// Up to two decimals, no trailing zeros.
String formatNumber(double v) {
  final s = v.toStringAsFixed(2);
  return s.replaceFirst(RegExp(r'\.?0+$'), '');
}

/// A percentage field; the exact value or its nearest whole number passes.
NumberField percentField(int covered, int total) => NumberField(
  'Coverage',
  covered * 100 / total,
  tolerance: covered * 100 % total == 0 ? 0 : .5,
  unit: '%',
);

String percentStep(int covered, int total) {
  final exact = covered * 100 % total == 0;
  return '$covered ÷ $total × 100 = '
      '${exact ? '' : 'about '}${formatNumber(covered * 100 / total)}%.';
}
