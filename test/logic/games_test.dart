import 'dart:convert';
import 'dart:io';

import 'package:boundary/logic/drills/partition_drills.dart';
import 'package:boundary/logic/games/boundary_game.dart';
import 'package:boundary/logic/games/game.dart';
import 'package:boundary/logic/games/rule_machine.dart';
import 'package:boundary/logic/games/sort_game.dart';
import 'package:boundary/logic/games/state_maze.dart';
import 'package:boundary/logic/games/term_match.dart';
import 'package:boundary/logic/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  test('stars and boss health follow the exam pass mark', () {
    expect(
      [
        for (final n in [5, 6, 7, 8, 9, 10]) starsFor(n, 10),
      ],
      [
        0, 0, 1, 2, 2, 3, //
      ],
    );
    expect(
      [
        for (final n in [2, 3, 4, 5]) starsFor(n, 5),
      ],
      [0, 0, 2, 3],
    );
    expect(bossHealth, 7);
    expect(bossNames.keys, [for (final c in makeBank().chapters) c.id]);
  });

  test('points count a question once, harder ones more', () {
    final bank = makeBank();
    QuestionStat stat(String id, int right) =>
        QuestionStat(questionId: id, attempts: 9, correct: right);
    final q = bank.questions.firstWhere((q) => q.kLevel == 3);
    expect(pointsFor(bank, {q.id: stat(q.id, 0)}, const []), 0);
    expect(pointsFor(bank, {q.id: stat(q.id, 1)}, const []), 30);
    expect(pointsFor(bank, {q.id: stat(q.id, 9)}, const []), 30);
    expect(
      pointsFor(bank, const {}, const [
        GameBest('boss-1', 2, 8, 10, 0),
        GameBest('sort-1', 3, 10, 10, 0),
      ]),
      160,
    );
  });

  test('ranks rise from the first to the last', () {
    const max = 6460;
    var level = 0;
    final seen = <String>{};
    for (var p = 0; p <= max; p += 10) {
      final r = Rank.of(p, max);
      expect(r.level, greaterThanOrEqualTo(level));
      expect(r.progress, inInclusiveRange(0, 1));
      if (r.nextTitle != null) {
        expect(r.toNext, greaterThan(0));
        expect(Rank.of(p + r.toNext, max).level, r.level + 1);
      }
      level = r.level;
      seen.add(r.title);
    }
    expect(seen.length, 6);
    expect(Rank.of(max, max).title, 'Test Master');
  });

  test('every boundary round is fair', () {
    for (final level in BoundaryLevel.values) {
      for (var seed = 0; seed < 400; seed++) {
        final rounds = boundaryGame(level, seed);
        expect(rounds.length, boundaryRounds);
        expect(rounds.map((r) => r.text).toSet().length, boundaryRounds);
        for (final r in rounds) {
          expect(r.values.first, greaterThanOrEqualTo(0));
          expect(r.values.toSet().length, r.values.length);
          expect(r.values.length, inInclusiveRange(r.tests + 2, 14));
          expect(r.outcomes.length, r.ranges.length);
          if (level == BoundaryLevel.groups) {
            final one = <int, int>{for (final v in r.values) r.groupOf(v): v};
            expect(one.length, r.groupCount);
            final pick = one.values.toSet();
            expect(r.check(pick), isTrue);
            expect(pick.every((v) => r.isUseful(v, pick)), isTrue);
            // Two in one group leave another one out.
            final spare = r.values.firstWhere((v) => !pick.contains(v));
            final bad = {...pick, spare}
              ..remove(one[(r.groupOf(spare) + 1) % r.groupCount]);
            expect(r.check(bad), isFalse);
            expect(r.explain(bad).length, 3);
          } else {
            expect(r.values.toSet().containsAll(r.targets), isTrue);
            expect(r.check(r.targets), isTrue);
            expect(r.check({...r.targets}..remove(r.targets.first)), isFalse);
          }
        }
      }
    }
  });

  test('the syllabus example: 18 to 65', () {
    expect(boundaryValues([(18, 65)], threeValue: false), {17, 18, 65, 66});
    expect(boundaryValues([(18, 65)], threeValue: true), {
      16, 17, 18, 19, 64, 65, 66, 67, //
    });
  });

  test('sort cards: both piles, no repeats, always explained', () {
    final all = [for (final l in sortLevels) ...l.cards];
    expect(all.map((c) => c.text).toSet().length, all.length);
    for (final l in sortLevels) {
      expect(l.cards.length, greaterThanOrEqualTo(sortRounds));
      expect(l.cards.where((c) => c.right).length, l.cards.length ~/ 2);
      expect(l.cards.every((c) => c.why.length > 20), isTrue);
      expect(sortGame(l, 1).toSet().length, sortRounds);
      expect(sortGame(l, 1), isNot(sortGame(l, 2)));
    }
  });

  test('state machines are sound and every maze can be won', () {
    for (final m in stateMachines) {
      expect(m.next.length, m.states.length);
      expect(m.next.every((r) => r.length == m.events.length), isTrue);
      expect(m.events.length, lessThanOrEqualTo(4));
      for (final level in MazeLevel.values) {
        for (var s = 0; s < m.states.length; s++) {
          final r = MazeRound(level, m, s);
          expect(r.covered(r.solution), r.goal, reason: '${m.name} $level $s');
          expect(
            r.covered(r.solution.sublist(0, r.solution.length - 1)),
            lessThan(r.goal),
          );
          expect(r.solution.length, lessThanOrEqualTo(20));
        }
      }
    }
    // The door of lesson 4.2: close, lock, unlock, open uses all four ways.
    final door = stateMachines.firstWhere((m) => m.name.contains('door'));
    expect(MazeRound(MazeLevel.valid, door, 0).solution, [1, 2, 3, 0]);
    expect(MazeRound(MazeLevel.all, door, 0).goal, 12);
    expect(MazeRound(MazeLevel.all, door, 0).covered([0, 0, 0]), 1);
    expect(MazeRound(MazeLevel.valid, door, 0).covered([0, 1]), 1);
  });

  test('decision tables: one rule each, one gap, start is no answer', () {
    for (final level in RuleLevel.values) {
      for (var seed = 0; seed < 400; seed++) {
        final rounds = ruleGame(level, seed);
        expect(rounds.length, ruleRounds);
        for (final r in rounds) {
          var gaps = 0;
          for (final c in r.combinations) {
            final hits = r.rules.where((x) => x.matches(c)).length;
            expect(hits, lessThanOrEqualTo(1));
            if (hits == 0) gaps++;
          }
          expect(gaps, level == RuleLevel.gap ? 1 : 0);
          expect(r.rules.every((x) => x.result < r.results.length), isTrue);
          expect(r.explain(r.switches), isNotEmpty);
          if (level != RuleLevel.predict) {
            expect(r.checkSwitches(r.switches), isFalse);
            expect(r.combinations.where(r.checkSwitches), isNotEmpty);
          }
          // The text names one matching column, so only one may be right.
          expect(
            r.rules.where((x) => x.result == r.wanted).length,
            level == RuleLevel.gap ? anything : greaterThan(0),
          );
        }
      }
    }
  });

  test('term match: ten different words with four choices each', () {
    final glossary = [
      for (final t
          in (jsonDecode(
                File('assets/content/glossary.json').readAsStringSync(),
              ) as Map)['terms']
              as List)
        GlossaryTerm.fromJson((t as Map).cast()),
    ];
    for (final level in termLevels) {
      for (var seed = 0; seed < 100; seed++) {
        final rounds = termGame(level, glossary, seed);
        expect(rounds.map((r) => r.answer.id).toSet().length, termRounds);
        for (final r in rounds) {
          expect(r.choices.map((t) => t.id).toSet().length, 4);
          expect(r.choices, contains(r.answer));
          expect(level.chapters, contains(r.answer.chapter));
        }
      }
    }
  });
}
