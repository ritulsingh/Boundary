import 'dart:ui' show CheckedState, SemanticsAction, Tristate;

import 'package:boundary/data/app_updater.dart';
import 'package:boundary/logic/drills/drill.dart';
import 'package:boundary/logic/models.dart';
import 'package:boundary/state/app_state.dart';
import 'package:boundary/ui/app.dart';
import 'package:boundary/ui/screens/about.dart';
import 'package:boundary/ui/screens/bookmarks.dart';
import 'package:boundary/ui/screens/drills.dart';
import 'package:boundary/ui/screens/glossary.dart';
import 'package:boundary/ui/screens/lesson.dart';
import 'package:boundary/ui/screens/mock_exam.dart';
import 'package:boundary/ui/screens/mock_results.dart';
import 'package:boundary/ui/screens/question_detail.dart';
import 'package:boundary/ui/screens/session.dart';
import 'package:boundary/ui/screens/settings.dart';
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'harness.dart';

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
      for (final g in lessons.guides)
        'guide ${g.id}': (_) => GuideScreen(guide: g),
      'glossary': (_) => const GlossaryScreen(),
      'flashcards': (_) => FlashcardsScreen(terms: glossary),
      'bookmarks': (_) => const BookmarksScreen(),
      'settings': (_) => const SettingsScreen(),
      'about': (_) => const AboutScreen(),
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
        for (final b in Brightness.values) {
          await tester.pumpWidget(wrap(s, screen, brightness: b));
          await settle(tester);
          await checkA11y(tester);
        }
        await tester.pumpWidget(wrap(s, screen, scale: 2));
        await settle(tester);
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pumpWidget(wrap(s, screen));
        await settle(tester);
        handle.dispose();
      });
    }

    testWidgets('every part of every lesson', (tester) async {
      final handle = tester.ensureSemantics();
      final s = await makeState(tester);
      size(tester, 360, 740);
      for (final l in lessons.all) {
        for (final (b, scale) in [
          (Brightness.light, 1.0),
          (Brightness.dark, 1.0),
          (Brightness.light, 2.0),
        ]) {
          await tester.pumpWidget(
            wrap(
              s,
              LessonScreen(key: UniqueKey(), topic: l.topic),
              brightness: b,
              scale: scale,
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

    testWidgets('first launch: intro, setup and tour', (tester) async {
      final handle = tester.ensureSemantics();
      final s = await makeState(tester);
      for (final (theme, scale) in [
        ('light', 1.0),
        ('dark', 1.0),
        ('light', 2.0),
      ]) {
        size(tester, 360, 740);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        s.updateSettings(Settings(theme: theme));
        await tester.pumpWidget(BoundaryApp(key: UniqueKey(), state: s));
        for (final next in [
          for (var i = 0; i < 4; i++) 'Continue',
          'Show me around',
          for (var i = 0; i < 6; i++) 'Next',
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

    for (final empty in [true, false]) {
      testWidgets('all tabs, ${empty ? 'empty' : 'with history'}', (
        tester,
      ) async {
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
            s.settings.copyWith(theme: theme, examDate: '2027-02-01'),
          );
          await tester.pumpWidget(BoundaryApp(key: ValueKey(theme), state: s));
          for (final tab in ['Home', 'Learn', 'Practice', 'Mock', 'Progress']) {
            await tester.tap(
              find.descendant(
                of: find.byType(NavigationBar),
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
              of: find.byType(NavigationBar),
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
      });
    }
  });
}
