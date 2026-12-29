import 'dart:async';

import 'package:boundary/data/update_check.dart';
import 'package:boundary/data/app_updater.dart';
import 'package:boundary/data/voice.dart';
import 'package:boundary/logic/drills/drill.dart';
import 'package:boundary/logic/models.dart';
import 'package:boundary/ui/app.dart';
import 'package:boundary/ui/screens/briefing.dart';
import 'package:boundary/ui/screens/drills.dart';
import 'package:boundary/ui/screens/explainer.dart';
import 'package:boundary/ui/screens/lesson.dart';
import 'package:boundary/ui/screens/mock_exam.dart';
import 'package:boundary/ui/screens/question_detail.dart';
import 'package:boundary/ui/screens/session.dart';
import 'package:boundary/ui/screens/settings.dart';
import 'package:boundary/ui/theme.dart';
import 'package:boundary/ui/widgets/tour.dart';
import 'package:boundary/ui/widgets/world_map.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'harness.dart';

/// Says a text until [end].
class FakeVoice implements Voice {
  String? now;
  Completer<void>? _saying;

  @override
  Future<void> say(String text) {
    end();
    now = text;
    return (_saying = Completer()).future;
  }

  void end() {
    now = null;
    _saying?.complete();
    _saying = null;
  }

  @override
  Future<void> stop() async => end();
}

void main() {
  testWidgets('tour: every step points at something on screen', (tester) async {
    for (final (w, h, style) in [
      for (final style in ['map', 'calm']) ...[
        (360.0, 640.0, style),
        (360.0, 800.0, style),
        (390.0, 844.0, style),
        (1280.0, 800.0, style),
      ],
    ]) {
      size(tester, w, h);
      final s = await makeState(tester);
      s.updateSettings(Settings(onboardingDone: true, style: style));
      await tester.pumpWidget(BoundaryApp(key: UniqueKey(), state: s));
      await tester.pumpAndSettle();
      for (var i = 1; i <= 8; i++) {
        expect(find.text('$i of 8'), findsOneWidget);
        final overlay = tester.widget<CustomPaint>(
          find.descendant(
            of: find.byType(TourOverlay),
            matching: find.byWidgetPredicate(
              (x) => x is CustomPaint && x.painter is TourDim,
            ),
          ),
        );
        final hole = (overlay.painter! as TourDim).hole;
        expect(hole, isNotNull, reason: '$style, step $i at $w');
        // The card must not cover what it explains, where there is room.
        final card = tester.getRect(
          find.descendant(
            of: find.byType(TourOverlay),
            matching: find.byType(SingleChildScrollView),
          ),
        );
        if (h > 640) {
          expect(
            card.overlaps(hole!),
            isFalse,
            reason: '$style, step $i at $w',
          );
        }
        await tester.tap(find.text(i < 8 ? 'Next' : 'Start studying'));
        await tester.pumpAndSettle();
      }
      expect(find.byType(TourOverlay), findsNothing);
      expect(s.settings.tourDone, isTrue);
      expect(find.text('Read lesson'), findsOneWidget);
    }
  });

  testWidgets('tour: skip, repeat from the menu, back button', (tester) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    s.updateSettings(const Settings(onboardingDone: true));
    await tester.pumpWidget(BoundaryApp(state: s));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip tour'));
    await tester.pumpAndSettle();
    expect(s.settings.tourDone, isTrue);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('How to use the app'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 8'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('1 of 8'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(TourOverlay), findsNothing);
  });

  testWidgets('a tip stays closed', (tester) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    await tester.pumpWidget(BoundaryApp(state: s));
    Future<void> tab(String t) async {
      await tester.tap(find.text(t).last);
      await tester.pumpAndSettle();
    }

    await tab('Mock');
    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();
    await tab('Home');
    await tab('Mock');
    expect(find.text('Got it'), findsNothing);
    expect(Settings.fromJson(s.settings.toJson()).tipsSeen, {'mock'});
  });

  testWidgets('onboarding: why, how it works, setup, tour, then Home', (
    tester,
  ) async {
    size(tester, 390, 844);
    final s = await makeState(tester, onboarded: false);
    await tester.pumpWidget(BoundaryApp(state: s));
    expect(find.text('Why I made this app'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('How Boundary works'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('Pick your style'), findsOneWidget);
    await tester.tap(find.text('Calm focus'));
    await tester.pump();
    expect(s.settings.style, 'calm');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('When is your exam?'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.tap(find.text('40 questions'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.tap(find.textContaining('75 minutes'));
    await tester.pump();
    await tester.tap(find.text('Show me around'));
    await tester.pumpAndSettle();
    expect(find.text('Start here'), findsWidgets);
    await tester.tap(find.text('Skip tour'));
    await tester.pumpAndSettle();
    expect(find.text('1.1 What is testing?'), findsOneWidget);
    expect(find.text('Read lesson'), findsOneWidget);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('About this app'));
    await tester.pumpAndSettle();
    expect(find.text('Why I made this app'), findsOneWidget);
    expect(
      (s.settings.dailyGoal, s.settings.timeMode),
      (40, TimeMode.extended),
    );
  });

  testWidgets(
    'practice: check shows answer, explanation, why wrong and reference',
    (tester) async {
      size(tester, 390, 844);
      final s = await makeState(tester);
      final q = bank.byId['c1-edf-002']!;
      final wrong = q.options.firstWhere((o) => o.id != q.correct);
      await tester.pumpWidget(
        wrap(
          s,
          SessionScreen(
            title: 'Practice',
            mode: AnswerMode.practice,
            questions: [q],
          ),
        ),
      );
      expect(find.text(q.explanation), findsNothing);
      await tester.ensureVisible(find.text(wrong.text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(wrong.text));
      await tester.pump();
      await tester.tap(find.text('Check'));
      await tester.pumpAndSettle();
      expect(find.text('Your answer', skipOffstage: false), findsOneWidget);
      expect(find.text('Correct', skipOffstage: false), findsOneWidget);
      expect(find.text(q.explanation, skipOffstage: false), findsOneWidget);
      for (final o in q.options.where((o) => o.id != q.correct)) {
        expect(find.text(o.whyWrong!, skipOffstage: false), findsOneWidget);
      }
      expect(find.text('Syllabus 1.2.3', skipOffstage: false), findsOneWidget);
      expect(s.stats[q.id]!.srsBox, 1);
      await tester.tap(find.text('See summary'));
      await tester.pumpAndSettle();
      expect(find.text('0/1'), findsOneWidget);
      expect(find.text('Redo mistakes'), findsOneWidget);
    },
  );

  testWidgets('learn: read a lesson, test yourself, plan moves on', (
    tester,
  ) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    await tester.pumpWidget(BoundaryApp(state: s));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Read lesson'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read lesson'));
    await tester.pumpAndSettle();
    expect(find.text('Lesson 1.1'), findsOneWidget);
    await tester.tap(find.text('Start lesson'));
    await tester.pumpAndSettle();
    expect(find.text('Part 1 of 2'), findsOneWidget);
    await tester.tap(find.text('Next part'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Previous'));
    await tester.pumpAndSettle();
    expect(find.text('Part 1 of 2'), findsOneWidget);
    await tester.tap(find.text('Next part'));
    await tester.pumpAndSettle();
    expect(s.readTopics, isEmpty);
    await tester.tap(find.text('Key points'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Test yourself'));
    await tester.pumpAndSettle();
    expect(s.readTopics, {'1.1'});
    expect(find.text('1/5'), findsOneWidget);
    await tester.tap(find.byTooltip('End session'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next lesson'));
    await tester.pumpAndSettle();
    expect(find.text('Lesson 1.2'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    // One lesson a day without an exam date, so questions come next.
    expect(find.text('Practise'), findsWidgets);
    await tester.tap(find.text('Learn').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('1 of 22 lessons read'), findsOneWidget);
  });

  testWidgets('watch a lesson: plays on, pauses, ends', (tester) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    final scenes = [for (final e in lessons['1.1']!.explainers) ...e.scenes]
        .where((s) => !s.isQuestion)
        .toList();
    await tester.pumpWidget(wrap(s, const LessonScreen(topic: '1.1')));
    await tester.tap(find.text('Watch it first'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(scenes[0].caption), findsOneWidget);
    // The next scene comes by itself.
    await tester.pump(scenes[0].time);
    await tester.pump();
    expect(find.text(scenes[1].caption), findsOneWidget);
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    await tester.pump(const Duration(minutes: 1));
    expect(find.text(scenes[1].caption), findsOneWidget);
    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.tap(find.text('Back'));
    await tester.pump();
    expect(find.text(scenes[1].caption), findsOneWidget);
    for (var i = 1; i < scenes.length; i++) {
      await tester.tap(find.text('Next'));
      await tester.pump();
    }
    // The question at the end waits for an answer.
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('Your turn'), findsOneWidget);
    expect(find.byTooltip('Pause'), findsNothing);
    await tester.tap(find.text('Confirmation testing'));
    await tester.pumpAndSettle();
    expect(find.text('Not quite'), findsOneWidget);
    expect(find.byTooltip('Watch again'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Start lesson'), findsOneWidget);
  });

  testWidgets('voice: waits for the end, questions, on and off', (
    tester,
  ) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    final voice = s.voice = FakeVoice();
    const a = Scene('hunt', 'One', 'The first sentence of this test.');
    const ask = Scene('ask', 'Which one? | +This | That', 'Because it is so.');
    const b = Scene('hunt', 'Two', 'The last sentence of this test.');
    await tester.pumpWidget(
      wrap(
        s,
        const ExplainerScreen(
          explainers: [
            Explainer('1.1.1', 'Test', [a, ask, b]),
          ],
        ),
      ),
    );
    expect(voice.now, a.caption);
    // The picture is over, the voice is not.
    await tester.pump(const Duration(seconds: 30));
    await tester.pump();
    expect(find.text(a.caption), findsOneWidget);
    // Pausing stops the voice, playing starts the sentence again.
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    expect(voice.now, isNull);
    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    expect(voice.now, a.caption);
    voice.end();
    await tester.pumpAndSettle();
    expect(voice.now, 'Your turn. Which one?');
    voice.end();
    await tester.pump(const Duration(minutes: 1));
    await tester.tap(find.text('This'));
    await tester.pump();
    expect(voice.now, 'Right! Because it is so.');
    // An answer plays on by itself.
    await tester.pump(const Duration(seconds: 30));
    voice.end();
    await tester.pump();
    await tester.pump();
    expect(voice.now, b.caption);
    await tester.tap(find.byTooltip('Turn the voice off'));
    await tester.pump();
    expect((voice.now, s.settings.narration), (null, false));
    expect(Settings.fromJson(s.settings.toJson()).narration, isFalse);
    await tester.tap(find.byTooltip('Turn the voice on'));
    await tester.pump();
    expect(voice.now, b.caption);
    // Leaving the screen stops it.
    await tester.pumpWidget(const SizedBox());
    expect(voice.now, isNull);
  });

  testWidgets('settings: both styles, in light and dark, nothing is lost', (
    tester,
  ) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    s.finishLesson('1.1', 1000);
    await tester.pumpWidget(BoundaryApp(state: s));
    await tester.pumpAndSettle();
    AppStyle now() => tester.element(find.byType(Scaffold).last).c.style;
    expect(now(), AppStyle.map);
    expect(find.byType(WorldMap), findsOneWidget);
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calm focus'));
    await tester.pumpAndSettle();
    expect((now(), s.settings.style), (AppStyle.calm, 'calm'));
    await tester.ensureVisible(find.text('Dark'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect((now(), s.settings.theme), (AppStyle.calm, 'dark'));
    // Saved, and unknown or missing values fall back to the map.
    expect(Settings.fromJson(s.settings.toJson()).style, 'calm');
    expect(Settings.fromJson(const {}).style, 'map');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(WorldMap), findsNothing);
    expect(find.text('1 of 22 lessons read'), findsOneWidget);
  });

  testWidgets('map: the next lesson is in sight on every phone', (
    tester,
  ) async {
    final s = await makeState(tester);
    for (final (w, h) in [(320.0, 568.0), (360.0, 640.0), (412.0, 915.0)]) {
      size(tester, w, h);
      await tester.pumpWidget(BoundaryApp(key: UniqueKey(), state: s));
      await tester.pumpAndSettle();
      final stop = find.bySemanticsLabel(RegExp('^Lesson 1.1.*next lesson'));
      final tabs = tester.getRect(find.byType(NavigationBar));
      expect(tester.getRect(stop).bottom, lessThan(tabs.top), reason: '$w');
      expect(tester.getRect(stop).top, greaterThan(56), reason: '$w');
      // It never pulls the page back from where someone has scrolled to.
      await tester.drag(find.byType(WorldMap), const Offset(0, 300));
      await tester.pumpAndSettle();
      size(tester, w, h - 40);
      await tester.pumpAndSettle();
      expect(find.text('World 1').hitTestable(), findsOneWidget);
    }
  });

  testWidgets('map: worlds, stops and a locked boss', (tester) async {
    size(tester, 390, 1200);
    final s = await makeState(tester);
    await tester.pumpWidget(BoundaryApp(state: s));
    await tester.pumpAndSettle();
    expect(find.text('World 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Next world'));
    await tester.pumpAndSettle();
    expect(find.text('World 2'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel(RegExp('^Boss: .*locked')));
    await tester.pump();
    expect(find.textContaining('more lessons in this world'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous world'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('^Lesson 1.1.*next lesson')));
    await tester.pumpAndSettle();
    expect(find.text('Start lesson'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    // The last lesson of a world leads on to the next one.
    for (final t in bank.chapter(1).topics) {
      s.finishLesson(t.id, 1000);
    }
    await tester.pumpAndSettle();
    expect(find.text('World 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous world'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('^Boss: .*ready')));
    await tester.pumpAndSettle();
    expect(find.byType(BriefingScreen), findsOneWidget);
  });

  testWidgets('one tap changes between light and dark', (tester) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    await tester.pumpWidget(BoundaryApp(state: s));
    await tester.pumpAndSettle();
    Brightness now() =>
        Theme.of(tester.element(find.byType(NavigationBar))).brightness;
    expect(now(), Brightness.light);
    await tester.tap(find.byTooltip('Dark mode'));
    await tester.pumpAndSettle();
    expect((now(), s.settings.theme), (Brightness.dark, 'dark'));
    await tester.tap(find.byTooltip('Light mode'));
    await tester.pumpAndSettle();
    expect((now(), s.settings.theme), (Brightness.light, 'light'));
  });

  testWidgets('a wrong answer can be shown', (tester) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    final q = bank.questions.firstWhere((q) => q.lo == '4.2.2');
    final other = bank.questions.firstWhere(
      (q) => lessons.explainerFor(q) == null,
    );
    final order = [for (final o in q.options) o.id];
    final wrong = order.firstWhere((id) => id != q.correct);
    for (final (question, chosen, shown) in [
      (q, q.correct, false),
      (q, wrong, true),
      (other, null, false),
    ]) {
      await tester.pumpWidget(
        wrap(
          s,
          QuestionDetail(
            key: UniqueKey(),
            question: question,
            order: order,
            chosen: chosen,
          ),
        ),
      );
      expect(
        find.text('Show me why', skipOffstage: false),
        shown ? findsOneWidget : findsNothing,
      );
      if (!shown) continue;
      await tester.ensureVisible(find.text('Show me why'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show me why'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Boundary values'), findsOneWidget);
    }
  });

  testWidgets('watch a lesson: reduced motion waits for you', (tester) async {
    size(tester, 390, 844);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final s = await makeState(tester);
    final e = lessons['1.1']!.explainers.first;
    await tester.pumpWidget(wrap(s, ExplainerScreen(explainers: [e])));
    await tester.pump(const Duration(minutes: 1));
    expect(find.text(e.scenes[0].caption), findsOneWidget);
    expect(find.byTooltip('Pause'), findsNothing);
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(find.text(e.scenes[1].caption), findsOneWidget);
  });

  testWidgets('a wrong answer leads to the right part of the lesson', (
    tester,
  ) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    final q = bank.byId['c4-st-005']!;
    await tester.pumpWidget(
      wrap(
        s,
        SessionScreen(
          title: 'Practice',
          mode: AnswerMode.practice,
          questions: [q],
        ),
      ),
    );
    final wrong = q.options.firstWhere((o) => o.id != q.correct);
    await tester.ensureVisible(find.text(wrong.text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(wrong.text));
    await tester.pump();
    await tester.tap(find.text('Check'));
    await tester.pumpAndSettle();
    final link = find.text('Read this in the lesson', skipOffstage: false);
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();
    final title = tester.getRect(find.text('State transition testing'));
    expect(title.top, inInclusiveRange(50, 400));
  });

  testWidgets('a long review queue comes in sets', (tester) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    for (final q in bank.questions.take(32)) {
      s.recordAnswer(
        question: q,
        chosen: q.correct == 'a' ? 'b' : 'a',
        mode: AnswerMode.practice,
        sessionId: 's',
        msSpent: 1000,
      );
    }
    now = now.add(const Duration(days: 1));
    await tester.pumpWidget(BoundaryApp(state: s));
    await tester.pumpAndSettle();
    expect(find.text('Review 15 questions'), findsOneWidget);
    expect(find.textContaining('32 are waiting'), findsOneWidget);
    await tester.ensureVisible(find.text('Start review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start review'));
    await tester.pumpAndSettle();

    Future<void> answerSet(int count) async {
      for (var i = 0; i < count; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
      }
    }

    // 15 done and 17 left, which is short enough for one last set.
    await answerSet(15);
    expect(find.text('Review summary'), findsOneWidget);
    expect(s.dueQuestions.length, 17);
    await tester.tap(find.text('Review 17 more'));
    await tester.pumpAndSettle();
    await answerSet(17);
    expect(find.text('Review summary'), findsOneWidget);
    expect(s.dueQuestions, isEmpty);
    expect(find.textContaining(RegExp(r'^Review \d+ more')), findsNothing);
  });

  testWidgets('practice: keyboard only', (tester) async {
    size(tester, 1200, 900);
    final s = await makeState(tester);
    await tester.pumpWidget(
      wrap(
        s,
        SessionScreen(
          title: 'Practice',
          mode: AnswerMode.practice,
          questions: bank.questions.take(2).toList(),
        ),
      ),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(s.stats.length, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    expect(s.bookmarkedQuestions.length, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('2/2'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(s.stats.length, 2);
  });

  testWidgets('mock: no feedback, warnings, auto-submit at zero', (
    tester,
  ) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    await tester.pumpWidget(BoundaryApp(state: s));
    await tester.tap(find.text('Mock'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Start exam'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Start exam'));
    await tester.pumpAndSettle();
    expect(find.text('60:00'), findsOneWidget);
    final m = s.openMock!;
    final first = bank.byId[m.questionIds.first]!;
    final target = find.text(first.option(m.optionOrder[first.id]!.first).text);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pump();
    expect(s.openMock!.answers.length, 1);
    expect(find.text('Correct'), findsNothing);
    expect(find.text('Your answer'), findsNothing);

    Future<void> jump(Duration d) async {
      now = now.add(d);
      await tester.pump(const Duration(seconds: 1));
    }

    await jump(const Duration(minutes: 49, seconds: 59));
    await jump(const Duration(seconds: 2));
    expect(find.text('10 minutes left'), findsOneWidget);
    await jump(const Duration(minutes: 5));
    expect(find.text('5 minutes left'), findsOneWidget);
    await jump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(find.text('Mock results'), findsOneWidget);
    expect(
      find.text('Time ran out, so the exam was submitted for you.'),
      findsOneWidget,
    );
    expect(s.mock(m.id)!.submitReason, SubmitReason.timeout);
  });

  testWidgets('mock: palette jumps, submit names what is open', (tester) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    s.startMock(TimeMode.standard);
    await tester.pumpWidget(wrap(s, const MockExamScreen()));
    await tester.tap(find.byTooltip('Flag for later'));
    await tester.pump();
    await tester.tap(find.byTooltip('Questions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('40'));
    await tester.pumpAndSettle();
    expect(find.text('40/40'), findsOneWidget);
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    expect(
      find.text('You have 40 unanswered and 1 flagged question.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Submit').last);
    await tester.pumpAndSettle();
    expect(find.text('0/40'), findsOneWidget);
  });

  testWidgets('the keyboard does not cover Check in a drill', (tester) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    await tester.pumpWidget(
      wrap(
        s,
        const DrillScreen(
          type: DrillType.stateTransition,
          difficulty: Difficulty.easy,
          length: 1,
          seed: 1,
        ),
      ),
    );
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final check = tester.getRect(find.widgetWithText(FilledButton, 'Check'));
    expect(check.bottom, lessThanOrEqualTo(844 - 300));
  });

  testWidgets('every drill type can be answered and shows its solution', (
    tester,
  ) async {
    size(tester, 390, 2400);
    final s = await makeState(tester);
    for (final t in DrillType.values) {
      for (final seed in [1, 2, 3]) {
        final p = generateDrill(t, Difficulty.exam, seed);
        await tester.pumpWidget(
          wrap(
            s,
            DrillScreen(
              key: ValueKey('$t$seed'),
              type: t,
              difficulty: Difficulty.exam,
              length: 1,
              seed: seed,
            ),
          ),
        );
        switch (p.answer) {
          case NumberAnswer(:final fields):
            for (final (i, f) in fields.indexed) {
              await tester.enterText(
                find.byType(TextField).at(i),
                formatNumber(f.value),
              );
            }
          case SetAnswer(:final correct):
            for (final v in correct) {
              await tester.tap(find.widgetWithText(FilterChip, '$v'));
              await tester.pump();
            }
          case ChoiceAnswer(:final options, :final correctIndex):
            await tester.tap(find.text(options[correctIndex]).last);
          case OrderAnswer(:final correct):
            for (final id in correct) {
              await tester.tap(find.widgetWithText(FilterChip, id));
              await tester.pump();
            }
        }
        await tester.pump();
        await tester.tap(find.text('Check'));
        await tester.pumpAndSettle();
        expect(
          find.text('Worked solution'),
          findsOneWidget,
          reason: '$t $seed',
        );
        expect(
          s.drillResults.last.isCorrect,
          isTrue,
          reason: '$t $seed ${p.scenario}',
        );
      }
      expect(s.drillAccuracy(t), 1);
    }
  });

  testWidgets('reset needs the word RESET', (tester) async {
    size(tester, 390, 2000);
    final s = await makeState(tester);
    addHistory(s);
    await tester.pumpWidget(wrap(s, const SettingsScreen()));
    await tester.tap(find.text('Reset all progress'));
    await tester.pumpAndSettle();
    final button = find.widgetWithText(FilledButton, 'Reset');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'RESET');
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(s.hasActivity, isFalse);
  });

  testWidgets('menu: check for updates', (tester) async {
    size(tester, 390, 844);
    final s = await makeState(tester);
    final updater = s.updater = AppUpdater();
    var answer = UpdateAnswer.latest;
    updater.look = () async {
      if (answer == UpdateAnswer.found) await updater.offer('0.1.6');
      return answer;
    };
    await tester.pumpWidget(BoundaryApp(state: s));
    Future<void> check() async {
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Check for updates'));
      await tester.pumpAndSettle();
    }

    await check();
    expect(find.text('You have the latest version, 0.1.0'), findsOneWidget);
    answer = UpdateAnswer.offline;
    await check();
    expect(find.text('Could not check. Are you online?'), findsOneWidget);
    await tester.tap(find.text('Learn').last);
    await tester.pumpAndSettle();
    answer = UpdateAnswer.found;
    await check();
    expect(find.textContaining('Version 0.1.6 is out'), findsOneWidget);
    expect(find.text('Download'), findsOneWidget);
  });
}
