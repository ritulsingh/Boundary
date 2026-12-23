// Asset transformer: Flutter runs this on questions.json and lessons.json
// during every build, so content that breaks the rules stops the build.
import 'dart:convert';
import 'dart:io';

import 'package:boundary/logic/content_validator.dart';
import 'package:boundary/logic/models.dart';

void main(List<String> args) {
  String arg(String name) => args
      .firstWhere((a) => a.startsWith('--$name='))
      .substring(name.length + 3);
  final text = File(arg('input')).readAsStringSync();
  final config = ExamConfig.fromJson(
    jsonDecode(File('assets/content/exam.config.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  List<String> problems;
  try {
    final json = jsonDecode(text) as Map<String, dynamic>;
    problems = json.containsKey('lessons')
        ? validateLessons(json, config.objectives)
        : validateQuestions(
            json,
            config.chapterMinimums,
            objectives: config.objectives,
          );
  } on FormatException catch (e) {
    problems = ['Not valid JSON: ${e.message}'];
  }
  if (problems.isNotEmpty) {
    stderr.writeln('Invalid content:\n${problems.join('\n')}');
    exit(1);
  }
  File(arg('output')).writeAsStringSync(text);
}
