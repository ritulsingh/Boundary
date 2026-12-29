import 'dart:ui' show CheckedState, SemanticsAction, Tristate;

import 'package:boundary/data/app_updater.dart';
import 'package:boundary/logic/drills/drill.dart';
import 'package:boundary/logic/games/boundary_game.dart';
import 'package:boundary/logic/games/rule_machine.dart';
import 'package:boundary/logic/games/sort_game.dart';
import 'package:boundary/logic/games/state_maze.dart';
import 'package:boundary/logic/games/term_match.dart';
import 'package:boundary/logic/models.dart';
import 'package:boundary/state/app_state.dart';
import 'package:boundary/ui/app.dart';
import 'package:boundary/ui/screens/about.dart';
import 'package:boundary/ui/screens/bookmarks.dart';
import 'package:boundary/ui/screens/boundary_game.dart';
import 'package:boundary/ui/screens/briefing.dart';
import 'package:boundary/ui/screens/bug_hunt.dart';
import 'package:boundary/ui/screens/drills.dart';
import 'package:boundary/ui/screens/explainer.dart';
import 'package:boundary/ui/screens/glossary.dart';
import 'package:boundary/ui/screens/lesson.dart';
import 'package:boundary/ui/screens/mock_exam.dart';
import 'package:boundary/ui/screens/mock_results.dart';
import 'package:boundary/ui/screens/question_detail.dart';
import 'package:boundary/ui/screens/rule_machine.dart';
import 'package:boundary/ui/screens/session.dart';
import 'package:boundary/ui/screens/settings.dart';
import 'package:boundary/ui/screens/sort_game.dart';
import 'package:boundary/ui/screens/state_maze.dart';
import 'package:boundary/ui/screens/term_match.dart';
import 'package:boundary/ui/screens/city.dart';
import 'package:boundary/ui/screens/ticket_mission.dart';
import 'package:boundary/ui/screens/victory.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:boundary/logic/games/ticket_machine.dart';
import 'package:boundary/ui/theme.dart';
import 'package:boundary/ui/widgets/bottom_tabs.dart';
import 'package:boundary/ui/widgets/game.dart';
import 'package:boundary/ui/widgets/question_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'harness.dart';

/// Every look: light, dark and large text in both styles.
final looks = [
  for (final s in AppStyle.values) ...[
    (Brightness.light, 1.0, s),
    (Brightness.dark, 1.0, s),
    (Brightness.light, 2.0, s),
  ],
];

void main() {
  // An overflow or layout error fails the test by itself.
  group('layout and accessibility', () {
    final q = bank.byId['c4-st-004']!;
    final order = [for (final o in q.options) o.id];
    final screens = <String, Widget Function(AppState)>{
      'practice question': (_) => SessionScreen(
        title: 'Practice',
        mode: AnswerMode.practice,
        questions: [q],
      ),
      'question detail': (_) =>
          QuestionDetail(question: q, order: order, chosen: 'a'),
      'mock results': (s) =>
          MockResults(mockId: s.analytics.scoredMocks.last.id),
      'mock exam': (s) {
        if (s.openMock == null) s.startMock(TimeMode.standard);
        return const MockExamScreen();
      },
      'drill': (_) => const DrillScreen(
        type: DrillType.bva3,
        difficulty: Difficulty.exam,
        length: 5,
        seed: 4,
      ),
      'drills list': (_) => const DrillsScreen(),
      for (final topic in ['1.4', '4.2', '4.3', '5.1', '5.5'])
        'lesson $topic': (_) => LessonScreen(topic: topic),
      for (final topic in ['1.3', '4.2'])
        'explainer $topic': (_) =>
            ExplainerScreen(explainers: lessons[topic]!.explainers),
      for (final g in lessons.guides)
        'guide ${g.id}': (_) => GuideScreen(guide: g),
      'glossary': (_) => const GlossaryScreen(),
      'flashcards': (_) => FlashcardsScreen(terms: glossary),
      'bookmarks': (_) => const BookmarksScreen(),
      'settings': (_) => const SettingsScreen(),
      'about': (_) => const AboutScreen(),
      'bug hunt': (s) {
        for (final t in bank.chapter(1).topics) {
          s.finishLesson(t.id, 1000);
        }
        s.recordBoss(1, 8);
        return const BugHuntScreen();
      },
      'boundary levels': (_) => const BoundaryLevels(),
      'sort levels': (_) => const SortLevels(),
      for (final l in BoundaryLevel.values)
        'boundary game ${l.name}': (_) => BoundaryGameScreen(level: l, seed: 3),
      for (final l in sortLevels)
        'sort game ${l.id}': (_) => SortGameScreen(level: l, seed: 3),
      'maze levels': (_) => const MazeLevels(),
      'rule levels': (_) => const RuleLevels(),
      'term levels': (_) => const TermLevels(),
      for (final l in MazeLevel.values)
        'maze ${l.name}': (_) => MazeScreen(level: l, seed: 3),
      for (final l in RuleLevel.values)
        'rules ${l.name}': (_) => RuleScreen(level: l, seed: 3),
      'term match': (_) => TermScreen(level: termLevels.last, seed: 3),
      for (final c in bank.chapters)
        'briefing ${c.id}': (_) => BriefingScreen(chapter: c.id),
      'city': (_) => const CityScreen(),
      'ticket mission': (_) => const TicketMission(seed: 1),
      'victory': (_) => VictoryScreen(
        title: 'EXAM CLEARED',
        boss: 'Exam Titan',
        result: '40 of 40 right',
        note: 'This was a practice exam. The certificate comes from the real one.',
        color: BColors.dark.chapter(4),
        stars: 3,
        crown: true,
        onDone: () {},
      ),
      'boss fight': (_) => SessionScreen(
        title: 'Edge Beetle',
        mode: AnswerMode.practice,
        boss: 4,
        questions: bank.inChapter(4).take(10).toList(),
      ),
    };

    Future<void> checkA11y(WidgetTester tester) async {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      // Screen readers must announce anything tappable as a control.
      final unannounced = <String>[];
      void visit(SemanticsNode node) {
        final d = node.getSemanticsData();
        final f = d.flagsCollection;
        if (d.hasAction(SemanticsAction.tap) &&
            !f.isButton &&
            !f.isTextField &&
            !f.isLink &&
            f.isChecked == CheckedState.none &&
            f.isToggled == Tristate.none) {
          unannounced.add(d.label);
        }
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(tester.semantics.find(find.byType(View)));
      expect(unannounced, isEmpty);
    }

    for (final e in screens.entries) {
      testWidgets('${e.key}: 360px, dark, 200% text, desktop', (tester) async {
        final handle = tester.ensureSemantics();
        size(tester, 360, 740);
        final s = await makeState(tester);
        addHistory(s);
        final screen = e.value(s);
        for (final style in AppStyle.values) {
          tester.view.physicalSize = const Size(360, 740);
          for (final b in Brightness.values) {
            await tester.pumpWidget(
              wrap(s, screen, brightness: b, style: style),
            );
            await settle(tester);
            await checkA11y(tester);
          }
          await tester.pumpWidget(wrap(s, screen, scale: 2, style: style));
          await settle(tester);
          tester.view.physicalSize = const Size(1280, 800);
          await tester.pumpWidget(wrap(s, screen, style: style));
          await settle(tester);
        }
        handle.dispose();
      });
    }

    testWidgets('every part of the ticket mission', (tester) async {
      final handle = tester.ensureSemantics();
      final s = await makeState(tester);
      size(tester, 360, 740);
      final m = TicketMachine.of(1);
      for (final (b, scale, style) in looks) {
        await tester.pumpWidget(
          wrap(
            s,
            TicketMission(key: UniqueKey(), seed: 1),
            brightness: b,
            scale: scale,
            style: style,
          ),
        );
        Future<void> press(Finder f) async {
          await tester.ensureVisible(f);
          await tester.pumpAndSettle();
          await tester.tap(f);
          await tester.pumpAndSettle();
          if (scale == 1) await checkA11y(tester);
        }

        Future<void> age(int v) async {
          for (final d in '$v'.split('')) {
            final key = find.widgetWithText(OutlinedButton, d);
            await tester.scrollUntilVisible(
              key,
              80,
              scrollable: find.byType(Scrollable).first,
            );
            await press(key);
          }
          await press(find.text('Insert coin and test'));
        }

        await age(m.bug);
        await press(find.text('That is a bug'));
        await press(find.text('Write the report'));
        for (var i = 0; i < 6; i++) {
          if (i.isEven) {
            while (find.byType(OptionTile).evaluate().isEmpty) {
              await tester.drag(
                find.byType(Scrollable).first,
                const Offset(0, -80),
              );
              await tester.pump();
            }
            await press(find.byType(OptionTile).first);
          }
          await press(find.byType(FilledButton).last);
        }
        await age(m.bug);
        await press(find.text('Open it'));
        await press(find.text('Go on'));
        for (var i = 0; i < 6; i++) {
          if (i.isEven) {
            while (find.byType(OptionTile).evaluate().isEmpty) {
              await tester.drag(
                find.byType(Scrollable).first,
                const Offset(0, -80),
              );
              await tester.pump();
            }
            await press(find.byType(OptionTile).first);
          }
          await press(find.byType(FilledButton).last);
        }
        expect(find.textContaining('of 10 checks right'), findsOneWidget);
      }
      handle.dispose();
    });

    testWidgets('every part of every lesson', (tester) async {
      final handle = tester.ensureSemantics();
      final s = await makeState(tester);
      size(tester, 360, 740);
      for (final l in lessons.all) {
        for (final (b, scale, style) in looks) {
          await tester.pumpWidget(
            wrap(
              s,
              LessonScreen(key: UniqueKey(), topic: l.topic),
              brightness: b,
              scale: scale,
              style: style,
            ),
          );
          for (var i = 0; i <= l.sections.length + 1; i++) {
            await tester.pumpAndSettle();
            if (scale == 1) await checkA11y(tester);
            if (i <= l.sections.length) {
              await tester.tap(find.byType(FilledButton).last);
            }
          }
          expect(find.text('Test yourself'), findsOneWidget);
        }
      }
      handle.dispose();
    });

    testWidgets('every question in the explainers', (tester) async {
      final handle = tester.ensureSemantics();
      final s = await makeState(tester);
      size(tester, 360, 740);
      final asks = [
        for (final l in lessons.all)
          for (final e in l.explainers)
            Explainer(e.objective, e.title, [
              ...e.scenes.where((s) => s.isQuestion),
            ]),
      ];
      for (final (b, scale, style) in looks) {
        for (final e in asks) {
          await tester.pumpWidget(
            wrap(
              s,
              ExplainerScreen(key: UniqueKey(), explainers: [e]),
              brightness: b,
              scale: scale,
              style: style,
            ),
          );
          await tester.pumpAndSettle();
          if (scale == 1) await checkA11y(tester);
          await tester.ensureVisible(find.byType(OptionTile).first);
          await tester.pumpAndSettle();
          await tester.tap(find.byType(OptionTile).first);
          await tester.pumpAndSettle();
          expect(find.byType(Verdict), findsOneWidget);
          if (scale == 1) await checkA11y(tester);
        }
      }
      handle.dispose();
    });

    testWidgets('first launch: intro, setup and tour', (tester) async {
      final handle = tester.ensureSemantics();
      final s = await makeState(tester);
      for (final (b, scale, style) in looks) {
        size(tester, 360, 740);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        s.updateSettings(Settings(theme: b.name, style: style.name));
        await tester.pumpWidget(BoundaryApp(key: UniqueKey(), state: s));
        for (final next in [
          for (var i = 0; i < 5; i++) 'Continue',
          'Show me around',
          for (var i = 0; i < 7; i++) 'Next',
          'Start studying',
        ]) {
          await tester.pumpAndSettle();
          if (scale == 1) await checkA11y(tester);
          await tester.ensureVisible(find.text(next));
          await tester.pumpAndSettle();
          await tester.tap(find.text(next));
        }
        await tester.pumpAndSettle();
        expect(s.settings.tourDone, isTrue);
      }
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      handle.dispose();
    });

    for (final (empty, style) in [
      for (final e in [true, false])
        for (final s in AppStyle.values) (e, s),
    ]) {
      testWidgets(
        'all tabs, ${style.name}, ${empty ? 'empty' : 'with history'}',
        (tester) async {
          final handle = tester.ensureSemantics();
          size(tester, 360, 740);
          final s = await makeState(tester);
          if (!empty) addHistory(s);
          if (!empty) {
            s.updater = AppUpdater()
              ..version = '0.1.12'
              ..phase = UpdatePhase.ready;
          }
          for (final theme in ['light', 'dark']) {
            s.updateSettings(
              s.settings.copyWith(
                theme: theme,
                style: style.name,
                examDate: '2027-02-01',
              ),
            );
            await tester.pumpWidget(
              BoundaryApp(key: ValueKey(theme), state: s),
            );
            for (final tab in [
              'Home',
              'Learn',
              'Practice',
              'Mock',
              'Progress',
            ]) {
              await tester.tap(
                find.descendant(
                  of: find.byType(BottomTabs),
                  matching: find.text(tab),
                ),
              );
              await tester.pumpAndSettle();
              await checkA11y(tester);
            }
          }
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          for (final tab in ['Home', 'Learn', 'Practice', 'Mock', 'Progress']) {
            await tester.tap(
              find.descendant(
                of: find.byType(BottomTabs),
                matching: find.text(tab),
              ),
            );
            await tester.pumpAndSettle();
          }
          tester.platformDispatcher.clearTextScaleFactorTestValue();
          tester.view.physicalSize = const Size(1280, 800);
          await tester.pumpAndSettle();
          expect(find.byType(NavigationRail), findsOneWidget);
          handle.dispose();
        },
      );
    }
  });
}
