import 'package:boundary/logic/games/boundary_game.dart';
import 'package:boundary/logic/games/rule_machine.dart';
import 'package:boundary/logic/games/sort_game.dart';
import 'package:boundary/logic/games/state_maze.dart';
import 'package:boundary/logic/games/term_match.dart';
import 'package:boundary/logic/models.dart';
import 'package:boundary/ui/app.dart';
import 'package:boundary/ui/screens/boundary_game.dart';
import 'package:boundary/ui/screens/bug_hunt.dart';
import 'package:boundary/ui/screens/rule_machine.dart';
import 'package:boundary/ui/screens/session.dart';
import 'package:boundary/ui/screens/sort_game.dart';
import 'package:boundary/ui/screens/state_maze.dart';
import 'package:boundary/ui/screens/term_match.dart';
import 'package:boundary/ui/widgets/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'harness.dart';

void main() {
  testWidgets('map: opens from Home, a boss waits for its lessons', (
    tester,
  ) async {
    size(tester, 390, 6000);
    final s = await makeState(tester);
    await tester.pumpWidget(BoundaryApp(state: s));
    await tester.tap(find.text('Bug Hunt'));
    await tester.pumpAndSettle();
    expect(find.text('Bug Spotter'), findsOneWidget);
    expect(
      find.text('Read 5 more lessons in this world to fight it'),
      findsNWidgets(3),
    );
    await tester.tap(find.text('Boss: Myth Moth'));
    await tester.pumpAndSettle();
    expect(find.byType(SessionScreen), findsNothing);
    for (final t in bank.chapter(1).topics) {
      s.finishLesson(t.id, 1000);
    }
    await tester.pumpAndSettle();
    await tester.tap(find.text('Boss: Myth Moth'));
    await tester.pumpAndSettle();
    expect(find.text('7 more hits to beat it'), findsOneWidget);
    expect(find.text('15:00'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  for (final (right, stars) in [(10, 3), (6, 0)]) {
    testWidgets('boss: $right right gives $stars stars', (tester) async {
      size(tester, 390, 4000);
      final s = await makeState(tester);
      final qs = bank.inChapter(4).take(10).toList();
      await tester.pumpWidget(
        wrap(
          s,
          SessionScreen(
            title: 'Edge Beetle',
            mode: AnswerMode.practice,
            boss: 4,
            questions: qs,
          ),
        ),
      );
      for (final (i, q) in qs.indexed) {
        final o = q.options.firstWhere(
          (o) => (o.id == q.correct) == (i < right),
        );
        await tester.tap(find.text(o.text, findRichText: true).first);
        await tester.pump();
        await tester.tap(find.text('Check'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(i < 9 ? 'Next' : 'See summary'));
        await tester.pumpAndSettle();
      }
      expect(s.game('boss-4')!.stars, stars);
      expect(s.game('boss-4')!.right, right);
      expect(
        find.text(
          stars > 0 ? 'You beat the Edge Beetle!' : 'The Edge Beetle got away',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Fight again'),
        stars == 3 ? findsNothing : findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('boss: time stops for the explanation, then runs out', (
    tester,
  ) async {
    size(tester, 390, 4000);
    final s = await makeState(tester);
    final qs = bank.inChapter(4).take(10).toList();
    await tester.pumpWidget(
      wrap(
        s,
        SessionScreen(
          title: 'Edge Beetle',
          mode: AnswerMode.practice,
          boss: 4,
          questions: qs,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('14:59'), findsOneWidget);
    final right = qs.first.options.firstWhere((o) => o.id == qs.first.correct);
    await tester.tap(find.text(right.text, findRichText: true).first);
    await tester.pump();
    await tester.tap(find.text('Check'));
    await tester.pump(const Duration(minutes: 20));
    expect(find.text('14:59'), findsOneWidget);
    expect(find.text('6 more hits to beat it'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 898; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(find.text('The Edge Beetle got away'), findsOneWidget);
    expect(s.game('boss-4')!.right, 1);
  });

  testWidgets('Break the Boundary: win every level, points count once', (
    tester,
  ) async {
    size(tester, 390, 1600);
    final s = await makeState(tester);
    for (final level in BoundaryLevel.values) {
      for (var time = 0; time < 2; time++) {
        final before = s.rank.points;
        await tester.pumpWidget(
          wrap(s, BoundaryGameScreen(key: UniqueKey(), level: level, seed: 5)),
        );
        for (final r in boundaryGame(level, 5)) {
          final pick = level == BoundaryLevel.groups
              ? {for (final v in r.values) r.groupOf(v): v}.values
              : r.targets;
          for (final v in pick) {
            await tester.tap(find.text('$v'));
            await tester.pump();
          }
          await tester.tap(find.text('Run tests'));
          await tester.pumpAndSettle();
          expect(find.text('Right!'), findsOneWidget);
          await tester.tap(find.byType(FilledButton));
          await tester.pumpAndSettle();
        }
        expect(find.text('Perfect!'), findsOneWidget);
        expect(s.rank.points - before, time == 0 ? 60 : 0);
      }
    }
  });

  testWidgets('Break the Boundary: no more tests than needed, misses shown', (
    tester,
  ) async {
    size(tester, 390, 1600);
    final s = await makeState(tester);
    await tester.pumpWidget(
      wrap(s, const BoundaryGameScreen(level: BoundaryLevel.twoValue, seed: 5)),
    );
    final r = boundaryGame(BoundaryLevel.twoValue, 5).first;
    final wrong = r.values.where((v) => !r.targets.contains(v)).toList();
    final pick = [...wrong, ...r.targets].take(r.tests + 1).toList();
    for (final v in pick) {
      await tester.tap(find.text('$v'), warnIfMissed: false);
      await tester.pump();
    }
    expect(find.byIcon(Icons.my_location), findsNWidgets(r.tests));
    await tester.tap(find.text('Run tests'));
    await tester.pumpAndSettle();
    expect(find.text('Not quite'), findsOneWidget);
    expect(find.text('Missed'), findsWidgets);
    expect(find.text('Extra'), findsWidgets);
  });

  testWidgets('Bug or not?: swipe and buttons, mistakes are listed', (
    tester,
  ) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    final level = sortLevels.first;
    await tester.pumpWidget(wrap(s, SortGameScreen(level: level, seed: 5)));
    final cards = sortGame(level, 5);
    // A small move is not a decision.
    await tester.drag(find.text(cards.first.text), const Offset(50, 0));
    await tester.pumpAndSettle();
    expect(find.text('Next card'), findsNothing);
    for (final (i, c) in cards.indexed) {
      final toRight = i == 9 ? !c.right : c.right;
      if (i.isEven) {
        await tester.drag(find.text(c.text), Offset(toRight ? 200 : -200, 0));
      } else {
        await tester.tap(find.text(toRight ? level.right : level.left));
      }
      await tester.pumpAndSettle();
      expect(
        find.text(i == 9 ? 'Not quite' : 'Right!'),
        findsOneWidget,
        reason: c.text,
      );
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
    }
    expect(find.text('9 of 10 cards right'), findsOneWidget);
    expect(find.text('+40 points. 310 more to Bug Hunter'), findsOneWidget);
    expect(find.text(cards.last.text), findsOneWidget);
    expect(s.game('sort-1')!.stars, 2);
    expect(s.today.questionsAnswered, 1);
  });

  testWidgets('map with everything done', (tester) async {
    size(tester, 390, 6000);
    final s = await makeState(tester);
    for (final l in lessons.all) {
      s.finishLesson(l.topic, 1000);
    }
    for (final c in bank.chapters) {
      s.recordBoss(c.id, 10);
      s.recordBoss(c.id, 7); // a worse try changes nothing
    }
    await tester.pumpWidget(wrap(s, const BugHuntScreen()));
    expect(find.text('Beaten with 10 of 10'), findsNWidgets(6));
    expect(s.rank.points, 900);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('State Maze: won and lost, text ${scale}x', (tester) async {
      size(tester, 360, 2600);
      final s = await makeState(tester);
      for (final level in MazeLevel.values) {
        await tester.pumpWidget(
          wrap(
            s,
            MazeScreen(key: UniqueKey(), level: level, seed: 5),
            scale: scale,
          ),
        );
        for (final (i, r) in mazeGame(level, 5).indexed) {
          // The second round is lost by repeating one event.
          final events = i == 1 ? List.filled(r.moves, 0) : r.solution;
          for (final e in events) {
            await tester.tap(
              find.widgetWithText(OutlinedButton, r.machine.events[e]),
            );
            await tester.pump();
          }
          await tester.pumpAndSettle();
          expect(
            find.text(i == 1 ? 'Not quite' : 'Right!'),
            findsOneWidget,
            reason: '$level $i',
          );
          await tester.tap(find.byType(FilledButton));
          await tester.pumpAndSettle();
        }
        expect(s.game(level.id)!.right, 2);
        expect(find.text('2 of 3 rounds right'), findsOneWidget);
      }
    });

    testWidgets('Rule Machine: every level, text ${scale}x', (tester) async {
      size(tester, 360, 2600);
      final s = await makeState(tester);
      for (final level in RuleLevel.values) {
        await tester.pumpWidget(
          wrap(
            s,
            RuleScreen(key: UniqueKey(), level: level, seed: 5),
            scale: scale,
          ),
        );
        for (final (i, r) in ruleGame(level, 5).indexed) {
          if (level == RuleLevel.predict) {
            final right = r.rules[r.ruleFor(r.switches)!].result;
            final pick = i == 0 ? (right + 1) % r.results.length : right;
            await tester.tap(find.text(r.results[pick]).last);
          } else if (i > 0) {
            final goal = r.combinations.firstWhere(r.checkSwitches);
            for (final (c, on) in goal.indexed) {
              if (on != r.switches[c]) {
                await tester.tap(find.byType(Switch).at(c));
              }
            }
          }
          await tester.pump();
          await tester.tap(find.text('Pull the lever'));
          await tester.pumpAndSettle();
          expect(
            find.text(i == 0 ? 'Not quite' : 'Right!'),
            findsOneWidget,
            reason: '$level $i',
          );
          await tester.tap(find.byType(FilledButton));
          await tester.pumpAndSettle();
        }
        expect(s.game(level.id)!.stars, 2);
      }
    });
  }

  testWidgets('Term Match: right, wrong, and out of time', (tester) async {
    size(tester, 390, 2000);
    final s = await makeState(tester);
    final level = termLevels.first;
    await tester.pumpWidget(wrap(s, TermScreen(level: level, seed: 5)));
    final rounds = termGame(level, glossary, 5);
    await tester.tap(find.text(rounds[0].answer.term));
    // No time is lost while the answer is on screen.
    await tester.pump(const Duration(minutes: 5));
    expect(find.text('02:00'), findsOneWidget);
    await tester.tap(find.text('Next word'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('01:59'), findsOneWidget);
    final wrong = rounds[1].choices.firstWhere(
      (t) => t.id != rounds[1].answer.id,
    );
    await tester.tap(find.text(wrong.term));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('What you picked means'), findsOneWidget);
    expect(find.text(wrong.definition), findsOneWidget);
    await tester.tap(find.text('Next word'));
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();
    expect(find.text('1 of 10 words right'), findsOneWidget);
    expect(s.game(level.id)!.right, 1);
    expect(s.today.questionsAnswered, 1);
  });

  testWidgets('home: the next task shows once, games start from there', (
    tester,
  ) async {
    size(tester, 390, 4000);
    final s = await makeState(tester);
    await tester.pumpWidget(BoundaryApp(state: s));
    final next = s.plan.firstWhere((t) => !t.isDone);
    expect(next.kind.name, 'lessons');
    expect(find.text('Read lesson'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^Read \d+ lesson')), findsNothing);
    expect(find.text('0 of ${s.plan.length} done'), findsOneWidget);
    await tester.tap(find.text('Bug or not?'));
    await tester.pumpAndSettle();
    expect(find.byType(SortLevels), findsOneWidget);
  });

  testWidgets(
    'game end: says what the next star takes, confetti when perfect',
    (tester) async {
      size(tester, 390, 844);
      final s = await makeState(tester);
      for (final (right, hint) in [
        (0, '4 right gets you 2 stars'),
        (4, '5 right gets you 3 stars'),
        (5, null),
      ]) {
        await tester.pumpWidget(
          wrap(
            s,
            GameEnd(
              key: ValueKey(right),
              title: 'Rule Machine',
              right: right,
              total: 5,
              what: 'rounds',
              before: s.rank,
              onAgain: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        final shown = find.textContaining('right gets you');
        expect(shown, hint == null ? findsNothing : findsOneWidget);
        if (hint != null) expect(tester.widget<Text>(shown).data, hint);
        expect(
          tester.widget<Celebration>(find.byType(Celebration)).on,
          right == 5,
        );
      }
    },
  );
}
