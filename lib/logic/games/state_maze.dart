import '../rng.dart';

enum MazeLevel {
  states(
    'Visit every state',
    'All states coverage',
    'Move through the machine until you have been in every state.',
  ),
  valid(
    'Use every way',
    'Valid transitions coverage',
    'Use every filled cell of the table at least once.',
  ),
  all(
    'Try everything',
    'All transitions coverage',
    'Try every event in every state. An empty cell means: not allowed, so nothing should happen. You have to try those too.',
  );

  const MazeLevel(this.title, this.technique, this.rule);
  final String title;
  final String technique;
  final String rule;

  String get id => 'maze-${index + 1}';
}

const mazeRounds = 3;

/// Moves allowed on top of the shortest way.
const mazeSpareMoves = 2;

class StateMachine {
  const StateMachine(this.name, this.states, this.events, this.next);
  final String name;
  final List<String> states;
  final List<String> events;

  /// For every state, the state each event leads to. Null means not allowed.
  final List<List<int?>> next;

  int get validCount => next.expand((r) => r).nonNulls.length;
}

/// An event tried in a state.
typedef MazeStep = (int state, int event);

class MazeRound {
  MazeRound(this.level, this.machine, this.start);
  final MazeLevel level;
  final StateMachine machine;
  final int start;

  /// The shortest list of events that reaches the goal.
  late final List<int> solution = _solve();
  int get moves => solution.length + mazeSpareMoves;

  int get goal => switch (level) {
    MazeLevel.states => machine.states.length,
    MazeLevel.valid => machine.validCount,
    MazeLevel.all => machine.states.length * machine.events.length,
  };

  int after(int state, int event) => machine.next[state][event] ?? state;

  /// What a list of events covers, counted once each.
  int covered(List<int> events) {
    var state = start;
    final states = {start};
    final steps = <MazeStep>{};
    for (final e in events) {
      if (level == MazeLevel.all || machine.next[state][e] != null) {
        steps.add((state, e));
      }
      state = after(state, e);
      states.add(state);
    }
    return level == MazeLevel.states ? states.length : steps.length;
  }

  /// Breadth first over the valid moves. An attempt at an invalid one leaves
  /// the state as it is, so those are added on the first visit to each state.
  List<int> _solve() {
    final m = machine;
    final ways = <MazeStep>[
      for (var s = 0; s < m.states.length; s++)
        for (var e = 0; e < m.events.length; e++)
          if (m.next[s][e] != null) (s, e),
    ];
    final onlyStates = level == MazeLevel.states;
    final full = (1 << (onlyStates ? m.states.length : ways.length)) - 1;
    final first = (start, onlyStates ? 1 << start : 0);
    final from = <(int, int), ((int, int), int)?>{first: null};
    final queue = [first];
    (int, int)? end;
    for (var i = 0; i < queue.length; i++) {
      final at = queue[i];
      if (at.$2 == full) {
        end = at;
        break;
      }
      for (final (w, (s, e)) in ways.indexed) {
        if (s != at.$1) continue;
        final to = m.next[s][e]!;
        final next = (to, at.$2 | 1 << (onlyStates ? to : w));
        if (from.containsKey(next)) continue;
        from[next] = (at, e);
        queue.add(next);
      }
    }
    final events = <int>[];
    for (var at = end!; from[at] != null; at = from[at]!.$1) {
      events.insert(0, from[at]!.$2);
    }
    if (level != MazeLevel.all) return events;
    final out = <int>[];
    final seen = <int>{};
    var state = start;
    void tryInvalid() {
      if (!seen.add(state)) return;
      for (var e = 0; e < m.events.length; e++) {
        if (m.next[state][e] == null) out.add(e);
      }
    }

    tryInvalid();
    for (final e in events) {
      out.add(e);
      state = m.next[state][e]!;
      tryInvalid();
    }
    return out;
  }
}

/// In every machine each state can be reached from every other one.
const stateMachines = [
  StateMachine(
    'A game hero',
    ['Idle', 'Running', 'Jumping'],
    ['run', 'jump', 'stop', 'land'],
    [
      [1, 2, null, null],
      [null, 2, 0, null],
      [null, null, null, 0],
    ],
  ),
  StateMachine(
    'A castle door',
    ['Open', 'Closed', 'Locked'],
    ['open', 'close', 'lock', 'unlock'],
    [
      [null, 1, null, null],
      [0, null, 2, null],
      [null, null, null, 1],
    ],
  ),
  StateMachine(
    'A game round',
    ['Menu', 'Playing', 'Paused', 'Game over'],
    ['play', 'pause', 'lose', 'quit'],
    [
      [1, null, null, null],
      [null, 2, 3, null],
      [1, null, null, 0],
      [1, null, null, 0],
    ],
  ),
  StateMachine(
    'A quest',
    ['New', 'Active', 'Done', 'Failed'],
    ['accept', 'finish', 'fail', 'reset'],
    [
      [1, null, null, null],
      [null, 2, 3, null],
      [null, null, null, 0],
      [1, null, null, 0],
    ],
  ),
  StateMachine(
    'A sleeping dragon',
    ['Asleep', 'Awake', 'Angry'],
    ['call', 'poke', 'wait'],
    [
      [1, 2, null],
      [null, 2, 0],
      [null, null, 1],
    ],
  ),
];

List<MazeRound> mazeGame(MazeLevel level, int seed) {
  final rng = Rng(seed);
  return [
    for (final m in rng.shuffled(stateMachines).take(mazeRounds))
      MazeRound(level, m, rng.nextInt(m.states.length)),
  ];
}
