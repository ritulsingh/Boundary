import 'package:boundary/logic/drills/coverage_drills.dart';
import 'package:boundary/logic/drills/drill.dart';
import 'package:boundary/logic/drills/estimation_drills.dart';
import 'package:boundary/logic/drills/partition_drills.dart';
import 'package:flutter_test/flutter_test.dart';

const seeds = 400;

Iterable<DrillProblem> each(DrillType t, [Difficulty? only]) sync* {
  for (final d in Difficulty.values) {
    if (only != null && d != only) continue;
    for (var s = 0; s < seeds; s++) {
      yield generateDrill(t, d, s);
    }
  }
}

/// Data rows of the first table in the scenario, header included.
List<List<String>> table(String md) => [
  for (final l in md.split('\n'))
    if (l.startsWith('|') && !l.startsWith('| ---'))
      l.substring(1, l.length - 1).split('|').map((c) => c.trim()).toList(),
];

/// Valid ranges, re-read from the displayed text.
List<(int, int)> ranges(String md) => [
  for (final m in RegExp(
    r'^\| (\d+) to (\d+) \|',
    multiLine: true,
  ).allMatches(md))
    (int.parse(m[1]!), int.parse(m[2]!)),
];

List<int> ints(String s) =>
    RegExp(r'\d+').allMatches(s).map((m) => int.parse(m[0]!)).toList();

void main() {
  for (final t in DrillType.values) {
    test('${t.name}: reproducible, solvable, never throws', () {
      for (final d in Difficulty.values) {
        for (var s = 0; s < seeds; s++) {
          final a = generateDrill(t, d, s), b = generateDrill(t, d, s);
          expect(
            '${a.scenario}${a.question}${a.answer.display}',
            '${b.scenario}${b.question}${b.answer.display}',
          );
          expect(a.solutionSteps.length, greaterThan(1));
          expect(a.answer.check(null), isFalse);
          switch (a.answer) {
            case ChoiceAnswer(:final options, :final correctIndex):
              expect(
                options.toSet().length,
                options.length,
                reason: a.scenario,
              );
              expect(a.answer.check(correctIndex), isTrue);
              expect(
                a.answer.check((correctIndex + 1) % options.length),
                isFalse,
              );
            case SetAnswer(:final choices, :final correct):
              expect(choices.toSet().containsAll(correct), isTrue);
              expect(choices.length, greaterThan(correct.length));
              expect(a.answer.check(correct.toList().reversed.toSet()), isTrue);
              expect(
                a.answer.check({...correct}..remove(correct.first)),
                isFalse,
              );
            case NumberAnswer(:final fields):
              expect(a.answer.check([for (final f in fields) f.value]), isTrue);
              expect(
                a.answer.check([for (final f in fields) f.value + 1]),
                isFalse,
              );
            case OrderAnswer(:final correct):
              expect(a.answer.check(correct), isTrue);
              expect(a.answer.check(correct.reversed.toList()), isFalse);
          }
        }
      }
    });
  }

  test('equivalence: only the right set covers every partition', () {
    for (final p in each(DrillType.equivalence)) {
      final rs = ranges(p.scenario);
      final n = rs.length + 2;
      switch (p.answer) {
        case NumberAnswer(:final fields):
          expect(fields.single.value, n);
        case ChoiceAnswer(:final options, :final correctIndex):
          for (final (i, o) in options.indexed) {
            final hit = {
              for (final v in ints(o))
                v < rs.first.$1
                    ? -1
                    : v > rs.last.$2
                    ? 99
                    : rs.indexWhere((r) => v >= r.$1 && v <= r.$2),
            };
            expect(
              hit.length == n,
              i == correctIndex,
              reason: '${p.scenario}\n$o',
            );
          }
        default:
          fail('unexpected');
      }
    }
  });

  test('boundary values: known cases', () {
    expect(boundaryValues([(18, 60)], threeValue: false), {17, 18, 60, 61});
    // The invalid partitions end at 17 and start at 61, so 16 and 62 count.
    expect(boundaryValues([(18, 60)], threeValue: true), {
      16,
      17,
      18,
      19,
      59,
      60,
      61,
      62,
    });
    expect(boundaryValues([(1, 5), (6, 20)], threeValue: false), {
      0,
      1,
      5,
      6,
      20,
      21,
    });
    // Straight from the definition: both neighbours of every partition edge.
    for (final p in each(DrillType.bva3)) {
      final edges = {
        for (final r in ranges(p.scenario)) ...[r.$1 - 1, r.$1, r.$2, r.$2 + 1],
      };
      final expected = {
        for (final e in edges) ...[e - 1, e, e + 1],
      };
      expect((p.answer as SetAnswer).correct, expected);
      expect(expected.every((v) => v >= 0), isTrue);
    }
    for (final p in each(DrillType.bva2)) {
      expect((p.answer as SetAnswer).correct, {
        for (final r in ranges(p.scenario)) ...[r.$1 - 1, r.$1, r.$2, r.$2 + 1],
      });
    }
  });

  test('decision tables: answers match the displayed table', () {
    for (final p in each(DrillType.decisionTable)) {
      final rows = table(p.scenario);
      if (rows.isEmpty) {
        var product = 1;
        for (final l
            in p.scenario.split('\n').where((l) => l.startsWith('- '))) {
          product *= l.endsWith('(yes or no)') ? 2 : l.split(',').length;
        }
        expect((p.answer as NumberAnswer).fields.single.value, product);
        continue;
      }
      final names = [for (final r in rows.sublist(1, rows.length - 1)) r[0]];
      int ruleOf(String text) {
        for (var c = 1; c < rows[0].length; c++) {
          if ([
            for (final (i, n) in names.indexed)
              text.contains('$n: ${rows[i + 1][c] == 'T' ? 'yes' : 'no'}'),
          ].every((x) => x)) {
            return c;
          }
        }
        fail('no rule for $text');
      }

      if (p.answer case final ChoiceAnswer a) {
        expect(a.display, rows.last[ruleOf(p.scenario.split('\n').last)]);
      } else {
        final hit = {
          for (final l
              in p.scenario.split('\n').where((l) => l.startsWith('- T')))
            ruleOf(l),
        };
        expect(
          (p.answer as NumberAnswer).fields.single.value,
          closeTo(hit.length * 100 / (rows[0].length - 1), 1e-9),
        );
      }
    }
  });

  test('state transitions: answers match the displayed table', () {
    for (final p in each(DrillType.stateTransition)) {
      final rows = table(p.scenario);
      final next = {
        for (final r in rows.skip(1))
          for (var c = 1; c < r.length; c++)
            if (r[c] != '–') '${r[0]}/${rows[0][c]}': r[c],
      };
      String? walk(List<String> events, [Set<String>? hit]) {
        String? s = rows[1][0];
        for (final e in events) {
          final key = '$s/$e';
          s = next[key];
          if (s == null) return null;
          hit?.add(key);
        }
        return s;
      }

      if (p.answer case final ChoiceAnswer a) {
        final end = walk(
          p.scenario.split('Event sequence: ').last.split(' → '),
        );
        expect(a.display, end == null ? 'Invalid' : 'Valid, ends in $end');
      } else {
        final v = (p.answer as NumberAnswer).fields.single.value;
        if (p.question.startsWith('How many')) {
          expect(v, next.length);
        } else {
          final hit = <String>{};
          for (final m in RegExp(
            r'^- T\d+: (.+)$',
            multiLine: true,
          ).allMatches(p.scenario)) {
            expect(walk(m[1]!.split(' → '), hit), isNotNull);
          }
          expect(v, closeTo(hit.length * 100 / next.length, 1e-9));
        }
      }
    }
  });

  group('statement and branch coverage', () {
    (int, int) solve(List<Node> p) {
      final r = solveCoverage(p);
      expect(r.feasible, isTrue);
      return (r.statementTests.length, r.branchTests.length);
    }

    const a = Stmt(90, 'A'), b = Stmt(91, 'B'), c = Stmt(92, 'C');
    test('known cases', () {
      expect(
        solve([
          const If(1, 'x', true, 10, [a]),
        ]),
        (1, 2),
      );
      expect(
        solve([
          const If(1, 'x', true, 10, [a], [b]),
        ]),
        (2, 2),
      );
      expect(
        solve([
          const If(1, 'x', true, 10, [a]),
          const If(2, 'y', true, 5, [b]),
        ]),
        (1, 2),
      );
      expect(
        solve([
          const If(1, 'x', true, 10, [
            a,
            If(2, 'y', true, 5, [b]),
          ]),
        ]),
        (1, 3),
      );
      expect(
        solve([
          const If(
            1,
            'x',
            true,
            10,
            [a],
            [
              If(2, 'x', true, 5, [b], [c]),
            ],
          ),
        ]),
        (3, 3),
      );
      // Conditions that exclude each other need separate tests.
      expect(
        solve([
          const If(1, 'x', true, 20, [a]),
          const If(2, 'x', false, 10, [b]),
        ]),
        (2, 2),
      );
    });

    test('dead code is reported as infeasible', () {
      expect(
        solveCoverage([
          const If(1, 'x', true, 20, [
            If(2, 'x', false, 10, [a]),
          ]),
        ]).feasible,
        isFalse,
      );
    });

    test('branch needs at least as many tests; each takes under 50 ms', () {
      final watch = Stopwatch();
      for (final d in Difficulty.values) {
        for (var s = 0; s < seeds; s++) {
          watch
            ..reset()
            ..start();
          final p = generateDrill(DrillType.codeCoverage, d, s);
          if (s > 20) expect(watch.elapsedMilliseconds, lessThan(50));
          final f = (p.answer as NumberAnswer).fields;
          expect(f[1].value, greaterThanOrEqualTo(f[0].value));
          expect(f[1].value, greaterThanOrEqualTo(2));
        }
      }
    });
  });

  test('three-point: formula holds, at most one decimal', () {
    for (final p in each(DrillType.threePoint)) {
      final v = [for (final r in table(p.scenario).skip(1)) int.parse(r[1])];
      final f = (p.answer as NumberAnswer).fields;
      expect(f[0].value, closeTo((v[0] + 4 * v[1] + v[2]) / 6, 1e-9));
      expect(f[1].value, closeTo((v[2] - v[0]) / 6, 1e-9));
      expect(f[0].value * 10 % 1, closeTo(0, 1e-9));
    }
  });

  test('ratio: recomputed from the text', () {
    for (final p in each(DrillType.ratio)) {
      final n = ints(p.scenario);
      final got = (p.answer as NumberAnswer).fields.single.value;
      expect(
        got,
        p.scenario.contains('total budget')
            ? n[2] * n[1] / (n[0] + n[1])
            : n[2] * n[1] / n[0],
      );
    }
  });

  group('prioritisation', () {
    test('known case: a prerequisite is pulled forward', () {
      expect(
        executionOrder(const [
          PrioritisedCase('A', 1, ['D']),
          PrioritisedCase('B', 2, []),
          PrioritisedCase('C', 3, []),
          PrioritisedCase('D', 4, []),
        ]),
        ['D', 'A', 'B', 'C'],
      );
    });

    test('is the best of all valid orders, by brute force', () {
      Iterable<List<String>> permutations(List<String> items) sync* {
        if (items.isEmpty) yield [];
        for (final i in items) {
          for (final rest in permutations([...items]..remove(i))) {
            yield [i, ...rest];
          }
        }
      }

      for (final d in Difficulty.values) {
        for (var s = 0; s < 40; s++) {
          final p = generateDrill(DrillType.prioritisation, d, s);
          final rows = table(p.scenario).skip(1).toList();
          final byPriority = [...rows]..sort((a, b) => a[1].compareTo(b[1]));
          String key(List<String> o) =>
              byPriority.map((r) => o.indexOf(r[0])).join();
          final best = permutations([for (final r in rows) r[0]])
              .where(
                (o) => rows.every(
                  (r) => r[2] == '–' || o.indexOf(r[2]) < o.indexOf(r[0]),
                ),
              )
              .reduce((a, b) => key(a).compareTo(key(b)) <= 0 ? a : b);
          expect((p.answer as OrderAnswer).correct, best, reason: p.scenario);
        }
      }
    });
  });

  test('coverage percent: recomputed from the text', () {
    for (final p in each(DrillType.coveragePercent)) {
      final n = ints(p.scenario);
      final covered = n.length == 2 ? n[1] : n[1] + n[2] - n[3];
      expect(covered, inInclusiveRange(1, n[0]));
      expect(
        (p.answer as NumberAnswer).fields.single.value,
        closeTo(covered * 100 / n[0], 1e-9),
      );
    }
  });
}
