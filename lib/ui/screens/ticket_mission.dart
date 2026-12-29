import 'package:material_ui/material_ui.dart';

import '../../logic/games/game.dart';
import '../../logic/games/ticket_machine.dart';
import '../../logic/models.dart';
import '../../logic/rng.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/game.dart';
import '../widgets/hero.dart';
import '../widgets/iso.dart';
import '../widgets/question_view.dart';

enum _Step {
  test('Find the bug'),
  report('Report it'),
  retest('Test the repair'),
  exam('Like in the exam'),
  end('');

  const _Step(this.title);
  final String title;
}

/// One age that was tried, and whether the machine sold a ticket.
typedef _Run = ({int age, bool sold});

/// The work of a tester from start to end: find a defect, report it, test the
/// repair, then answer exam questions about just that.
class TicketMission extends StatefulWidget {
  const TicketMission({super.key, this.seed});
  final int? seed;

  @override
  State<TicketMission> createState() => _TicketMissionState();
}

class _TicketMissionState extends State<TicketMission> {
  late final int seed = widget.seed ?? AppScope.read(context).newSeed();
  late final machine = TicketMachine.of(seed);
  late final fields = machine.report(seed);
  late final questions = ticketQuestions(AppScope.read(context).bank, seed);
  late final order = {
    for (final q in questions)
      q.id: Rng(seed + 1).shuffled(q.options.map((o) => o.id)),
  };
  late final String sessionId = AppScope.read(context).newSessionId();
  late final Rank before;
  final _scroll = ScrollController();
  final _watch = Stopwatch()..start();
  final _verdict = GlobalKey();

  /// What counts for the stars, in order.
  final checks = <(String, bool)>[];

  _Step step = _Step.test;
  String typed = '';
  int coins = firstCoins;

  final runs = <_Run>[], retests = <_Run>[];
  bool waiting = false; // for the player to judge the last result
  bool? judgedRight;
  bool misjudged = false, helped = false, found = false;

  int item = 0; // field of the report, or exam question
  int? pick;
  String? chosen;
  bool answered = false;
  int _askedAt = 0;

  bool? opened;

  @override
  void initState() {
    super.initState();
    before = AppScope.read(context).rank;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _showVerdict([double alignment = .5]) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _verdict.currentContext;
        if (!mounted || target == null) return;
        Scrollable.ensureVisible(
          target,
          alignment: alignment,
          duration: Duration(milliseconds: context.reduceMotion ? 0 : 200),
        );
      });

  void _next(_Step to) {
    setState(() {
      step = to;
      item = 0;
      pick = chosen = null;
      answered = false;
      typed = '';
      if (to == _Step.retest) coins = retestCoins;
    });
    _askedAt = _watch.elapsedMilliseconds;
    _top();
  }

  // ----------------------------------------------------------- the machine

  List<_Run> get _log => step == _Step.retest ? retests : runs;

  bool get _known => _log.any((r) => '${r.age}' == typed);

  void _run() {
    final age = int.parse(typed);
    final sold = machine.sells(age, fixed: step == _Step.retest);
    gameFeedback(context, right: true);
    setState(() {
      _log.add((age: age, sold: sold));
      coins--;
      typed = '';
      judgedRight = null;
      waiting = step == _Step.test;
    });
    _top();
  }

  void _judge(bool bug) {
    final isBug = runs.last.age == machine.bug;
    gameFeedback(context, right: bug == isBug);
    setState(() {
      waiting = false;
      judgedRight = bug == isBug;
      misjudged |= bug != isBug;
      if (isBug) {
        found = true;
        checks
          ..add(('Found the bug with $firstCoins coins', !helped))
          ..add(('Judged every result right', !misjudged));
      } else if (coins == 0) {
        helped = true;
        coins = retestCoins;
      }
    });
    // At the top, so that the keys below it stay in view.
    _showVerdict(0);
  }

  List<String> get _judgement {
    final r = runs.last;
    final should = machine.shouldSell(r.age);
    return [
      'The rule says: age ${r.age} gets ${should ? 'a' : 'no'} ticket. The machine gave ${r.sold ? 'a' : 'no'} ticket.',
      found
          ? 'That is the bug! It sits on an edge of the allowed ages, like so many bugs do.'
          : 'So this works as it should. Keep looking.',
      if (!found && helped)
        'Here are $coins more coins and a hint: test at the edges. Those are ${machine.lo} and ${machine.hi}, and the ages just outside, ${machine.lo - 1} and ${machine.hi + 1}.',
    ];
  }

  void _decide(bool open) {
    final review = machine.review({
      for (final r in retests) r.age,
    }, opened: open);
    gameFeedback(context, right: review.confirmed && review.regression);
    setState(() {
      opened = open;
      typed = '';
      checks
        ..add(('Repeated the failed test', review.confirmed))
        ..add(('Tested the other edges and decided right', review.regression));
    });
    _showVerdict();
  }

  // ------------------------------------------------- report and questions

  void _checkField() {
    final f = fields[item];
    final right = f.options[pick!].whyWrong == null;
    gameFeedback(context, right: right);
    setState(() {
      answered = true;
      checks.add(('Defect report: ${f.name.toLowerCase()}', right));
    });
    _showVerdict();
  }

  void _checkQuestion() {
    final q = questions[item];
    final now = _watch.elapsedMilliseconds;
    AppScope.read(context).recordAnswer(
      question: q,
      chosen: chosen!,
      mode: AnswerMode.practice,
      sessionId: sessionId,
      msSpent: now - _askedAt,
    );
    gameFeedback(context, right: chosen == q.correct);
    setState(() {
      answered = true;
      checks.add(('Exam question ${item + 1}', chosen == q.correct));
    });
    _showVerdict();
  }

  void _nextItem(int count, VoidCallback done) {
    if (item + 1 == count) return done();
    setState(() {
      item++;
      pick = chosen = null;
      answered = false;
    });
    _askedAt = _watch.elapsedMilliseconds;
    _top();
  }

  void _finish() {
    AppScope.read(context).recordGame(
      ticketMachineId,
      checks.where((c) => c.$2).length,
      checks.length,
      _watch.elapsedMilliseconds,
    );
    _next(_Step.end);
  }

  Future<void> _leave() async {
    if (await confirm(
          context,
          title: 'Leave the mission?',
          message: 'You will start from the beginning next time.',
          action: 'Leave',
        ) &&
        mounted) {
      Navigator.pop(context);
    }
  }

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    if (step == _Step.end) {
      return GameEnd(
        title: 'Ticket machine',
        right: checks.where((c) => c.$2).length,
        total: checks.length,
        what: 'checks',
        before: before,
        onAgain: () => Navigator.pushReplacement(
          context,
          pageRoute<void>(context, const TicketMission()),
        ),
        children: [
          const SectionTitle('Your mission'),
          for (final (name, right) in checks)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Icon(
                    right ? Icons.check_circle : Icons.cancel,
                    size: 20,
                    color: right ? context.c.correct : context.c.wrong,
                    semanticLabel: right ? 'Right' : 'Wrong',
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(name, style: context.text.labelMedium)),
                ],
              ),
            ),
        ],
      );
    }
    return PopScope(
      canPop: runs.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: 'Leave game',
            onPressed: () => Navigator.maybePop(context),
          ),
          title: Text(
            '${step.index + 1} of 4: ${step.title}',
            style: context.text.titleMedium,
          ),
        ),
        body: PageBody(
          controller: _scroll,
          children: switch (step) {
            _Step.report => _reportPage(),
            _Step.exam => _examPage(),
            _ => _machinePage(),
          },
        ),
        bottomNavigationBar: ActionBar(children: _actions()),
      ),
    );
  }

  List<Widget> _actions() => switch (step) {
    _Step.test when waiting => [
      OutlinedButton(
        onPressed: () => _judge(false),
        child: const Text('Works right'),
      ),
      FilledButton(
        onPressed: () => _judge(true),
        child: const Text('That is a bug'),
      ),
    ],
    _Step.test when found => [
      FilledButton(
        onPressed: () => _next(_Step.report),
        child: const Text('Write the report'),
      ),
    ],
    _Step.retest when opened != null => [
      FilledButton(
        onPressed: () => _next(_Step.exam),
        child: const Text('Go on'),
      ),
    ],
    _Step.retest when retests.isNotEmpty && typed.isEmpty => [
      OutlinedButton(
        onPressed: () => _decide(false),
        child: const Text('Send it back'),
      ),
      FilledButton(
        onPressed: () => _decide(true),
        child: const Text('Open it'),
      ),
    ],
    _Step.report => [
      answered
          ? FilledButton(
              onPressed: () =>
                  _nextItem(fields.length, () => _next(_Step.retest)),
              child: Text(
                item + 1 == fields.length ? 'Send the report' : 'Next',
              ),
            )
          : FilledButton(
              onPressed: pick == null ? null : _checkField,
              child: const Text('Check'),
            ),
    ],
    _Step.exam => [
      answered
          ? FilledButton(
              onPressed: () => _nextItem(questions.length, _finish),
              child: Text(item + 1 == questions.length ? 'See result' : 'Next'),
            )
          : FilledButton(
              onPressed: chosen == null ? null : _checkQuestion,
              child: const Text('Check'),
            ),
    ],
    _ => [
      FilledButton(
        onPressed: typed.isEmpty || _known || coins == 0 ? null : _run,
        child: const Text('Insert coin and test'),
      ),
    ],
  };

  String get _status {
    if (typed.isNotEmpty && _known) return 'You tested age $typed already.';
    if (typed.isNotEmpty) return 'Test age $typed?';
    if (waiting) {
      final r = runs.last;
      return 'Age ${r.age}: ${r.sold ? 'the machine gives a ticket' : 'no ticket'}. Is that right?';
    }
    if (step == _Step.retest) {
      final last = retests.isEmpty
          ? ''
          : 'Age ${retests.last.age}: ${retests.last.sold ? 'a ticket' : 'no ticket'}. ';
      return coins == 0
          ? '${last}No coins left. Is version 2 ready?'
          : '$last${plural(coins, 'coin')} left. Which age?';
    }
    return '${plural(coins, 'coin')} left. Which age?';
  }

  List<Widget> _machinePage() {
    final retest = step == _Step.retest;
    final last = _log.isEmpty || typed.isNotEmpty ? null : _log.last;
    final done = retest ? opened != null : found && !waiting;
    return [
      _Scene(
        key: ValueKey((step, _log.length)),
        typed: typed,
        last: last,
        version: retest ? 2 : 1,
      ),
      const SizedBox(height: 12),
      if (retest && retests.isEmpty) ...[
        Text(
          'The developer built version 2. Is the bug gone, and does the rest still work?',
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: 12),
      ],
      if (!retest && runs.isEmpty) ...[
        Text(
          'One age is treated wrongly. Find it!',
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: 12),
      ],
      if (judgedRight case final right? when !retest) ...[
        Verdict(key: _verdict, right: right, lines: _judgement),
        const SizedBox(height: 12),
      ],
      if (opened case final open?) ...[
        () {
          final r = machine.review({
            for (final t in retests) t.age,
          }, opened: open);
          return Verdict(
            key: _verdict,
            right: r.confirmed && r.regression,
            lines: r.lines,
          );
        }(),
        const SizedBox(height: 12),
      ],
      // Next to the keys: that is where it is needed.
      Notice(machine.rule, icon: Icons.rule),
      if (!done) ...[
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(_status, style: context.text.titleMedium),
              ),
            ),
            if (!waiting && coins > 0)
              IconButton(
                onPressed: typed.isEmpty
                    ? null
                    : () => setState(
                        () => typed = typed.substring(0, typed.length - 1),
                      ),
                tooltip: 'Delete',
                icon: const Icon(Icons.backspace_outlined),
              ),
          ],
        ),
        const SizedBox(height: 4),
        if (!waiting && coins > 0)
          _Keypad(
            onDigit: (d) => setState(() {
              if (typed == '0') typed = '';
              if (typed.length < 3) typed += '$d';
            }),
          ),
      ],
      if (_log.isNotEmpty) ...[
        const SectionTitle('Your tests'),
        GameTable(
          head: const ['Age', 'Machine'],
          rows: [
            for (final r in _log)
              GameRow('${r.age}', [
                Text(
                  r.sold ? 'Ticket' : 'No ticket',
                  style: context.text.labelMedium,
                ),
              ], marked: !retest && found && r.age == machine.bug),
          ],
        ),
      ],
    ];
  }

  List<Widget> _reportPage() {
    final f = fields[item];
    Widget line(String name, String? value) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$name: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: value ?? '...'),
          ],
        ),
        style: context.text.labelMedium,
      ),
    );
    String? value(int i) =>
        i < item || i == item && answered ? fields[i].right.text : null;
    return [
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const IconBadge(Icons.assignment_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Defect report 1',
                    style: context.text.titleMedium,
                  ),
                ),
              ],
            ),
            line(fields[0].name, value(0)),
            line('Test object', 'Ticket machine, version 1'),
            line('Steps', '1. Type the age ${machine.bug}. 2. Insert a coin.'),
            line(fields[1].name, value(1)),
            line(fields[2].name, value(2)),
          ],
        ),
      ),
      Text('${f.name}: ${f.question}', style: context.text.titleMedium),
      const SizedBox(height: 12),
      for (final (i, o) in f.options.indexed)
        OptionTile(
          letter: 'ABC'[i],
          text: o.text,
          look: !answered
              ? (pick == i ? OptionLook.selected : OptionLook.normal)
              : o.whyWrong == null
              ? OptionLook.correct
              : pick == i
              ? OptionLook.wrongPick
              : OptionLook.dimmed,
          note: answered && pick == i ? o.whyWrong : null,
          onTap: answered ? null : () => setState(() => pick = i),
        ),
      if (answered)
        Verdict(
          key: _verdict,
          right: f.options[pick!].whyWrong == null,
          lines: [
            switch (item) {
              0 => 'A good title says in a few words what happened, and where.',
              1 => 'The actual result is what you saw. No guess, no opinion.',
              _ => 'The expected result comes from the rule. With both results, everyone sees why this is a defect.',
            },
          ],
        ),
    ];
  }

  List<Widget> _examPage() {
    final q = questions[item];
    return [
      Text(
        'Question ${item + 1} of ${questions.length} about what you just did',
        style: context.text.bodySmall,
      ),
      const SizedBox(height: 12),
      QuestionView(
        key: ValueKey(q.id),
        question: q,
        order: order[q.id]!,
        chosen: chosen,
        reveal: answered,
        onSelect: (id) => setState(() => chosen = id),
      ),
      if (answered) ...[
        const SizedBox(height: 8),
        ExplanationPanel(
          key: _verdict,
          question: q,
          order: order[q.id]!,
          chosen: chosen,
        ),
      ],
    ];
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onDigit});
  final ValueChanged<int> onDigit;

  @override
  Widget build(BuildContext context) {
    Widget key(int d) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 52),
            padding: EdgeInsets.zero,
            backgroundColor: context.c.surface,
            foregroundColor: context.c.ink,
          ),
          onPressed: () => onDigit(d),
          child: Text(
            '$d',
            style: context.text.titleLarge!.copyWith(fontFeatures: tabular),
          ),
        ),
      ),
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          children: [
            for (final row in const [
              [1, 2, 3, 4, 5],
              [6, 7, 8, 9, 0],
            ])
              Row(children: [for (final d in row) key(d)]),
          ],
        ),
      ),
    );
  }
}

/// The agent at the machine. A sold ticket slides out.
class _Scene extends StatelessWidget {
  const _Scene({
    super.key,
    required this.typed,
    required this.last,
    required this.version,
  });
  final String typed;
  final _Run? last;
  final int version;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: context.reduceMotion ? 0 : 500),
        curve: Curves.easeOut,
        builder: (context, t, _) => SceneLight(
          child: CustomPaint(
            size: const Size(double.infinity, 224),
            painter: _ScenePainter(typed, last, version, t),
          ),
        ),
      ),
    ),
  );
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.typed, this.last, this.version, this.t);
  final String typed;
  final _Run? last;
  final int version;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = CityColors.sky)
      ..translate(size.width / 2 + 30, 116);
    final iso = Iso(canvas, unit: 92);
    for (var x = -9; x < 12; x++) {
      for (var y = -9; y < 12; y++) {
        iso.floor(
          x + .0,
          y + .0,
          1.01,
          1.01,
          (x + y).isEven ? CityColors.road : CityColors.roadAlt,
        );
      }
    }
    final sold = last?.sold ?? false;
    paintTicketMachine(
      iso,
      0,
      0,
      112,
      text: typed.isNotEmpty
          ? 'AGE $typed'
          : last == null
          ? 'VERSION $version'
          : sold
          ? 'TICKET'
          : 'NO TICKET',
      textColor: typed.isEmpty && last != null && !sold
          ? CityColors.bad
          : CityColors.good,
      ticket: typed.isEmpty && sold ? t : 0,
    );
    final at = iso.at(.1, 3);
    canvas
      ..drawOval(
        Rect.fromCenter(center: at, width: 56, height: 22),
        Paint()..color = const Color(0x33000000),
      )
      ..translate(at.dx, at.dy)
      ..scale(.78)
      ..translate(-52, -132);
    paintAgent(canvas, blade: -.9);
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.typed != typed ||
      old.last != last ||
      old.version != version ||
      old.t != t;
}
