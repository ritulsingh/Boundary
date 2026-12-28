import 'package:material_ui/material_ui.dart';

import '../../logic/games/state_maze.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/game.dart';
import 'boundary_game.dart';

class MazeLevels extends StatelessWidget {
  const MazeLevels({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('State Maze')),
    body: PageBody(
      children: [
        Text(
          'Heroes, doors and dragons are always in some state, and events move them to another. Find a way through before you run out of moves.',
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: 16),
        for (final l in MazeLevel.values)
          LevelPanel(
            number: l.index + 1,
            title: l.title,
            detail: '${l.technique}. ${l.rule}',
            stars: AppScope.of(context).game(l.id)?.stars ?? 0,
            onTap: () => push<void>(context, MazeScreen(level: l)),
          ),
      ],
    ),
  );
}

class MazeScreen extends StatefulWidget {
  const MazeScreen({super.key, required this.level, this.seed});
  final MazeLevel level;
  final int? seed;

  @override
  State<MazeScreen> createState() => _MazeScreenState();
}

class _MazeScreenState extends State<MazeScreen> with GameRounds {
  late final rounds = mazeGame(
    widget.level,
    widget.seed ?? AppScope.read(context).newSeed(),
  );

  /// Events sent in this round.
  final List<int> sent = [];

  @override
  String get gameId => widget.level.id;
  @override
  String get gameTitle => 'State Maze';
  @override
  int get roundCount => mazeRounds;
  @override
  Widget again() => MazeScreen(level: widget.level);

  MazeRound get round => rounds[index];

  /// The states passed so far, and what was tried in them.
  (int, Set<int>, Set<MazeStep>) get path {
    var state = round.start;
    final states = {state};
    final steps = <MazeStep>{};
    for (final e in sent) {
      steps.add((state, e));
      state = round.after(state, e);
      states.add(state);
    }
    return (state, states, steps);
  }

  void send(int event) {
    if (checked) return;
    setState(() => sent.add(event));
    if (round.covered(sent) == round.goal) {
      answer(true);
    } else if (sent.length == round.moves) {
      answer(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isOver) return end('rounds');
    final m = round.machine;
    final (state, states, steps) = path;
    final left = round.moves - sent.length;
    final stuck = sent.isNotEmpty && _wasInvalid;
    return Scaffold(
      appBar: gameBar('Round'),
      body: PageBody(
        controller: scroll,
        children: [
          Notice(widget.level.rule, icon: Icons.lightbulb_outline),
          Text(m.name, style: context.text.titleLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, s) in m.states.indexed)
                _StateChip(s, here: i == state, visited: states.contains(i)),
            ],
          ),
          const SizedBox(height: 12),
          MasteryBar(
            value: round.covered(sent) / round.goal,
            label: 'Goal reached',
            color: context.c.correct,
          ),
          Semantics(
            liveRegion: true,
            child: Text(
              '${round.covered(sent)} of ${round.goal} covered, '
              '${plural(left, 'move')} left.'
              '${stuck ? ' “${m.events[sent.last]}” is not allowed here: nothing happens.' : ''}',
              style: context.text.bodySmall,
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: GameTable(
              head: ['State', ...m.events],
              rows: [
                for (final (s, name) in m.states.indexed)
                  GameRow(name, marked: s == state, [
                    for (var e = 0; e < m.events.length; e++)
                      _MazeCell(
                        to: m.next[s][e] == null
                            ? null
                            : m.states[m.next[s][e]!],
                        tried: steps.contains((s, e)),
                      ),
                  ]),
              ],
            ),
          ),
          if (checked)
            Verdict(
              key: verdictKey,
              right: results.last,
              lines: [
                if (results.last)
                  'Done in ${plural(sent.length, 'move')}. The shortest way takes ${round.solution.length}.'
                else
                  'Out of moves. One short way: ${round.solution.map((e) => m.events[e]).join(', ')}.',
                switch (widget.level) {
                  MazeLevel.states => 'This is the weakest coverage: you can visit every state without using every way.',
                  MazeLevel.valid => 'If you use every valid transition, you visit every state as well.',
                  MazeLevel.all => 'In a real test, try only one transition that is not allowed per test case. Otherwise one defect can hide another.',
                },
              ],
            ),
        ],
      ),
      bottomNavigationBar: checked
          ? ActionBar(children: [nextButton('round')])
          : _Events(events: m.events, onTap: send),
    );
  }

  bool get _wasInvalid {
    var state = round.start;
    for (final e in sent.take(sent.length - 1)) {
      state = round.after(state, e);
    }
    return round.machine.next[state][sent.last] == null;
  }

  @override
  void nextRound() {
    sent.clear();
    super.nextRound();
  }
}

/// The events as buttons, two in a row.
class _Events extends StatelessWidget {
  const _Events({required this.events, required this.onTap});
  final List<String> events;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => ActionBar(
    children: [
      LayoutBuilder(
        builder: (context, box) => Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            for (final (i, e) in events.indexed)
              SizedBox(
                width: (box.maxWidth - 10) / 2,
                child: OutlinedButton(
                  onPressed: () => onTap(i),
                  child: Text(e),
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class _StateChip extends StatelessWidget {
  const _StateChip(this.name, {required this.here, required this.visited});
  final String name;
  final bool here, visited;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final color = here
        ? c.primary
        : visited
        ? c.correct
        : c.inkMuted;
    return Semantics(
      label:
          '$name${here
              ? ', you are here'
              : visited
              ? ', visited'
              : ''}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: here ? c.tint(c.primary) : c.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: here || visited ? color : c.line,
            width: here ? 2.5 : 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (here)
              BugPicture(color: c.primary, size: 26)
            else
              Icon(
                visited ? Icons.check_circle : Icons.circle_outlined,
                size: 20,
                color: color,
              ),
            const SizedBox(width: 8),
            Flexible(child: Text(name, style: context.text.titleSmall)),
          ],
        ),
      ),
    );
  }
}

class _MazeCell extends StatelessWidget {
  const _MazeCell({required this.to, required this.tried});
  final String? to;
  final bool tried;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${to ?? 'not allowed'}${tried ? ', tried' : ''}',
    excludeSemantics: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (to != null)
          Text(
            to!,
            textAlign: TextAlign.center,
            style: context.text.labelSmall!.copyWith(
              color: tried ? context.c.correct : null,
              fontWeight: tried ? FontWeight.w700 : null,
            ),
          ),
        if (tried)
          Icon(
            to == null ? Icons.block : Icons.check,
            size: 16,
            color: to == null ? context.c.flag : context.c.correct,
          )
        else if (to == null)
          const SizedBox(height: 16, width: 16),
      ],
    ),
  );
}
