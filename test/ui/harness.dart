// ignore_for_file: implementation_imports
import 'dart:convert';
import 'dart:io';

import 'package:boundary/data/progress_store.dart';
import 'package:boundary/logic/models.dart';
import 'package:boundary/state/app_state.dart';
import 'package:boundary/ui/app_scope.dart';
import 'package:boundary/ui/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sembast/sembast_memory.dart';

Map<String, dynamic> read(String n) =>
    jsonDecode(File('assets/content/$n').readAsStringSync())
        as Map<String, dynamic>;

final config = ExamConfig.fromJson(read('exam.config.json'));
final bank = QuestionBank.fromJson(read('questions.json'));
final glossary = [
  for (final t in read('glossary.json')['terms'] as List)
    GlossaryTerm.fromJson((t as Map).cast()),
];

final lessons = Lessons.fromJson(read('lessons.json'));

var now = DateTime(2027, 1, 10, 9);

Future<AppState> makeState(WidgetTester tester, {bool onboarded = true}) async {
  now = DateTime(2027, 1, 10, 9);
  PackageInfo.setMockInitialValues(
    appName: 'Boundary',
    packageName: 'b',
    version: '0.1.0',
    buildNumber: '1',
    buildSignature: '',
  );
  disableSembastCooperator(); // its yield timers would outlive the test
  return (await tester.runAsync(() async {
    final store = await ProgressStore.open(
      () => newDatabaseFactoryMemory().openDatabase('t'),
    );
    final s = AppState(
      config: config,
      bank: bank,
      glossary: glossary,
      lessons: lessons,
      store: store,
      data: await store.load(),
      clock: () => now,
    );
    await s.start();
    if (onboarded) {
      s.updateSettings(const Settings(onboardingDone: true, tourDone: true));
    }
    return s;
  }))!;
}

void size(WidgetTester tester, double w, double h) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(w, h);
  addTearDown(tester.view.reset);
}

/// Three days of mixed answers plus mocks, for screens that need data.
void addHistory(AppState s) {
  for (final (i, q) in bank.questions.indexed) {
    if (i % 2 == 0) {
      s.recordAnswer(
        question: q,
        chosen: i % 6 == 0 ? (q.correct == 'a' ? 'b' : 'a') : q.correct,
        mode: AnswerMode.practice,
        sessionId: 's',
        msSpent: 9000,
      );
    }
  }
  for (final good in [18, 27, 33]) {
    final m = s.startMock(TimeMode.standard);
    for (final id in m.questionIds.take(good)) {
      s.answerMock(id, bank.byId[id]!.correct);
    }
    s.toggleFlag(m.questionIds.last);
    now = now.add(const Duration(minutes: 48));
    s.submitMock(SubmitReason.user);
    now = now.add(const Duration(days: 1));
  }
  s.finishLesson('1.1', 300000);
  s.finishLesson('1.2', 300000);
  s.toggleBookmark(bank.questions.first.id);
}

Widget wrap(
  AppState s,
  Widget screen, {
  Brightness brightness = Brightness.light,
  AppStyle style = AppStyle.map,
  double scale = 1,
}) => AppScope(
  state: s,
  child: MaterialApp(
    theme: buildTheme(brightness, style),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: screen,
      ),
    ),
  ),
);

/// Runs a screen past its transitions. pumpAndSettle would never return on
/// screens with a ticking timer.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}
