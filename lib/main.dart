import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'data/app_updater.dart';
import 'data/db_open.dart';
import 'data/progress_store.dart';
import 'data/update_check.dart';
import 'data/voice.dart';
import 'logic/models.dart';
import 'state/app_state.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final (file, font) in const [
      ('Fredoka', 'Fredoka'),
      ('Nunito', 'Nunito'),
      ('InstrumentSans', 'Instrument Sans'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        font,
      ], await rootBundle.loadString('assets/fonts/$file-OFL.txt'));
    }
  });
  final state = await loadApp();
  state.voice = PhoneVoice();
  final updater = state.updater = AppUpdater();
  runApp(BoundaryApp(state: state));
  // Only the Android app is handed out as a file.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    updater.look = UpdateWatcher(updater.offer).checkNow;
  }
}

Future<AppState> loadApp() async {
  Future<Map<String, dynamic>> asset(String name) async =>
      jsonDecode(await rootBundle.loadString('assets/content/$name'))
          as Map<String, dynamic>;
  final config = ExamConfig.fromJson(await asset('exam.config.json'));
  final bank = QuestionBank.fromJson(await asset('questions.json'));
  final glossary = [
    for (final t in (await asset('glossary.json'))['terms'] as List)
      GlossaryTerm.fromJson((t as Map).cast()),
  ];
  final store = await ProgressStore.open(openAppDatabase);
  final state = AppState(
    config: config,
    bank: bank,
    glossary: glossary,
    lessons: Lessons.fromJson(await asset('lessons.json')),
    store: store,
    data: await store.load(),
  );
  await state.start();
  return state;
}
