import '../models.dart';
import '../rng.dart';

const ticketMachineId = 'city-ticket';

/// Tests the player can pay for before the first hint, and after the fix.
const firstCoins = 6, retestCoins = 4;

/// A machine that sells tickets by age, with one defect on an edge.
class TicketMachine {
  const TicketMachine(this.lo, this.hi, this.bug, this.broken);

  factory TicketMachine.of(int seed) {
    final rng = Rng(seed);
    final lo = rng.range(8, 21), hi = rng.range(55, 75);
    final edges = rng.shuffled([lo - 1, lo, hi, hi + 1]);
    return TicketMachine(
      lo,
      hi,
      edges[0],
      rng.nextInt(2) == 0 ? edges[1] : null,
    );
  }

  /// The youngest and the oldest age that get a ticket.
  final int lo, hi;

  /// The age that version 1 treats wrongly.
  final int bug;

  /// The age that the fix broke in version 2, if any.
  final int? broken;

  String get rule =>
      'Ages $lo to $hi get a ticket. Everyone else gets no ticket.';

  Set<int> get edges => {lo - 1, lo, hi, hi + 1};

  bool shouldSell(int age) => age >= lo && age <= hi;

  bool sells(int age, {required bool fixed}) =>
      shouldSell(age) != (age == (fixed ? broken : bug));

  List<ReportField> report(int seed) {
    final rng = Rng(seed);
    final sold = sells(bug, fixed: false);
    final (actual, expected) = sold
        ? ('Age $bug gets a ticket', 'Age $bug gets no ticket')
        : ('Age $bug gets no ticket', 'Age $bug gets a ticket');
    return [
      ReportField(
        'Title',
        'Which title helps the developer most?',
        rng.shuffled([
          ReportOption(
            sold
                ? 'Ticket machine sells a ticket to age $bug'
                : 'Ticket machine refuses a ticket to age $bug',
          ),
          const ReportOption(
            'The ticket machine is completely broken!',
            'This does not say what went wrong, and it is not true either.',
          ),
          const ReportOption(
            'The developer mixed up two signs in the code',
            'This is a guess about the cause. Report what you saw.',
          ),
        ]),
      ),
      ReportField(
        'Actual result',
        'What did the machine really do?',
        rng.shuffled([
          ReportOption(actual),
          ReportOption(
            expected,
            'This is what should happen. It is the expected result.',
          ),
          const ReportOption(
            'Some ages do not work',
            'Which ages? Nobody can repeat this test.',
          ),
        ]),
      ),
      ReportField(
        'Expected result',
        'What should the machine do?',
        rng.shuffled([
          ReportOption(expected),
          ReportOption(
            actual,
            'This is what you saw. It is the actual result.',
          ),
          const ReportOption(
            'The machine works well',
            'This is too vague to compare with what you saw.',
          ),
        ]),
      ),
    ];
  }

  /// What the tests of the fixed machine and the decision were worth.
  ({bool confirmed, bool regression, List<String> lines}) review(
    Set<int> tested, {
    required bool opened,
  }) {
    final others = edges.difference({bug});
    final missed = others.difference(tested).toList()..sort();
    final confirmed = tested.contains(bug);
    final right = opened == (broken == null);
    return (
      confirmed: confirmed,
      regression: missed.isEmpty && right,
      lines: [
        confirmed
            ? 'You tested $bug again and it works now. That is confirmation testing.'
            : 'You did not test $bug again. Confirmation testing repeats the test that failed.',
        missed.isEmpty
            ? 'You also tested the other edges. That is regression testing: did the fix break something else?'
            : 'You did not test ${missed.join(', ')}. Regression testing checks that the fix broke nothing else.',
        switch ((broken, opened)) {
          (null, true) => 'Version 2 has no bug left, so opening it was right.',
          (null, false) =>
            'Version 2 follows the rule everywhere, so it could have opened.',
          (final age?, true) =>
            'But the fix broke age $age, and now the machine is open with a bug.',
          (final age?, false) =>
            'The fix broke age $age, so sending it back was right. The developer repairs that too.',
        },
      ],
    );
  }
}

class ReportField {
  const ReportField(this.name, this.question, this.options);
  final String name, question;
  final List<ReportOption> options;

  ReportOption get right => options.firstWhere((o) => o.whyWrong == null);
}

class ReportOption {
  const ReportOption(this.text, [this.whyWrong]);
  final String text;

  /// Null for the right one.
  final String? whyWrong;
}

/// One question each on edges, defect reports and retesting.
List<Question> ticketQuestions(QuestionBank bank, int seed) {
  final rng = Rng(seed);
  return [
    for (final goal in const ['FL-4.2.2', 'FL-5.5.1', 'FL-2.2.3'])
      rng
          .shuffled(bank.questions.where((q) => q.learningObjective == goal))
          .first,
  ];
}
