// Turns content/*.txt into the JSON the app ships.
//
//   dart run tool/build_content.dart
//
// Bump content/version.txt whenever content changes. Question IDs are
// permanent: keep the ID when rewording, use a new ID when the meaning changes.
import 'dart:convert';
import 'dart:io';

import 'package:boundary/logic/content_validator.dart';
import 'package:boundary/logic/models.dart';

const chapters = {
  1: (
    'Fundamentals of testing',
    [
      'What is testing?',
      'Why is testing necessary?',
      'Testing principles',
      'Test activities, testware and test roles',
      'Essential skills and good practices',
    ],
  ),
  2: (
    'Testing throughout the software development lifecycle',
    [
      'Testing in the context of a lifecycle',
      'Test levels and test types',
      'Maintenance testing',
    ],
  ),
  3: (
    'Static testing',
    ['Static testing basics', 'Feedback and review process'],
  ),
  4: (
    'Test analysis and design',
    [
      'Test techniques overview',
      'Black-box test techniques',
      'White-box test techniques',
      'Experience-based test techniques',
      'Collaboration-based test approaches',
    ],
  ),
  5: (
    'Managing the test activities',
    [
      'Test planning',
      'Risk management',
      'Test monitoring, control and completion',
      'Configuration management',
      'Defect management',
    ],
  ),
  6: (
    'Test tools',
    ['Tool support for testing', 'Benefits and risks of test automation'],
  ),
};

Never fail(String message) {
  stderr.writeln(message);
  exit(1);
}

/// See content/README.md for the format.
Map<String, dynamic> parseQuestion(String block) {
  final lines = block.trimRight().split('\n');
  final head = lines.first.split(RegExp(r'\s+'));
  final id = head.length > 1 ? head[1] : lines.first;
  if (head.length < 5) {
    fail('$id: header needs topic, ID, objective, K-level, difficulty');
  }
  final stem = <String>[];
  final wrong = <(String, String)>[];
  String? right, explanation, reviewer;
  for (final line in lines.skip(1)) {
    if (line.startsWith('= ')) {
      right = line.substring(2).trim();
    } else if (line.startsWith('- ') && right != null) {
      final cut = line.indexOf(' ~ ');
      if (cut < 0) fail('$id: wrong option without " ~ why wrong"');
      wrong.add((
        line.substring(2, cut).trim(),
        line.substring(cut + 3).trim(),
      ));
    } else if (line.startsWith('> ')) {
      explanation = line.substring(2).trim();
    } else if (line.startsWith('@ ')) {
      reviewer = line.substring(2).trim();
    } else if (right == null) {
      stem.add(line);
    } else if (line.trim().isNotEmpty) {
      fail('$id: unexpected line "$line"');
    }
  }
  if (right == null || wrong.length != 3 || explanation == null) {
    fail('$id: needs one "=", three "-" and one ">" line');
  }
  // The right answer's letter depends only on the permanent ID, so stored
  // answers stay valid across rebuilds.
  final slot = id.codeUnits.fold(0, (a, b) => a * 31 + b & 0xFFFF) % 4;
  final texts = <(String, String?)>[...wrong]..insert(slot, (right, null));
  return {
    'id': id,
    'chapter': int.parse(head[0].split('.').first),
    'topic': head[0],
    'learningObjective': head[2],
    'kLevel': int.parse(head[3].substring(1)),
    'stem': stem.join('\n').trim(),
    'options': [
      for (final (i, t) in texts.indexed)
        {'id': 'abcd'[i], 'text': t.$1, if (t.$2 != null) 'whyWrong': t.$2},
    ],
    'correct': 'abcd'[slot],
    'explanation': explanation,
    'difficulty': int.parse(head[4].substring(1)),
    if (head.length > 5) 'tags': head[5].split(','),
    if (reviewer != null && reviewer.isNotEmpty) 'reviewedBy': reviewer,
  };
}

/// Splits a file at lines starting with "# " and parses each header.
Iterable<(List<String>, List<String>)> blocks(File f) sync* {
  for (final block in '\n${f.readAsStringSync()}'.split('\n# ').skip(1)) {
    final lines = block.trimRight().split('\n');
    yield (lines.first.split(' | '), lines.skip(1).toList());
  }
}

/// Explainers by topic, in the order of the file.
Map<String, List<Map<String, dynamic>>> parseExplainers(File f) {
  final found = <String, List<Map<String, dynamic>>>{};
  for (final (head, lines) in blocks(f)) {
    if (head.length != 2) fail('Explainer ${head.first}: "objective | title"');
    (found[head[0].substring(0, 3)] ??= []).add({
      'objective': head[0],
      'title': head[1],
      'scenes': [
        for (final line in lines.where((l) => l.trim().isNotEmpty))
          if (RegExp(r'^([a-z]+) (.+) ~ (.+)$').firstMatch(line) case final m?)
            {'kind': m[1], 'source': m[2], 'caption': m[3]}
          else
            fail('Explainer ${head.first}: bad scene "$line"'),
      ],
    });
  }
  return found;
}

Map<String, dynamic> parseLesson(List<String> head, List<String> lines) {
  if (head.length != 2) fail('Lesson ${head.first}: needs "topic | summary"');
  final sections = <Map<String, dynamic>>[];
  final keyPoints = <String>[];
  final body = <String>[];
  void close() {
    if (sections.isNotEmpty) sections.last['body'] = body.join('\n').trim();
    body.clear();
  }

  for (final line in lines) {
    if (line.startsWith('## ')) {
      close();
      final m = RegExp(r'^## FL-(\d\.\d\.\d) K([123]) \| (.+)$')
          .firstMatch(line);
      if (m == null) fail('Lesson ${head.first}: bad section "$line"');
      sections.add({
        'objective': m[1],
        'kLevel': int.parse(m[2]!),
        'title': m[3],
      });
    } else if (line.startsWith('+ ')) {
      keyPoints.add(line.substring(2).trim());
    } else {
      body.add(line);
    }
  }
  close();
  return {
    'topic': head[0],
    'summary': head[1].trim(),
    'sections': sections,
    'keyPoints': keyPoints,
  };
}

String slug(String term) =>
    term.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-');

void main() {
  final version = File('content/version.txt').readAsStringSync().trim();
  final config = ExamConfig.fromJson(
    jsonDecode(File('assets/content/exam.config.json').readAsStringSync())
        as Map<String, dynamic>,
  );
  final files =
      Directory('content/questions')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.txt'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final questions = {
    'contentVersion': version,
    'syllabusVersion': config.syllabusVersion,
    'chapters': [
      for (final e in chapters.entries)
        {
          'id': e.key,
          'title': e.value.$1,
          'topics': [
            for (final (i, t) in e.value.$2.indexed)
              {'id': '${e.key}.${i + 1}', 'title': t},
          ],
        },
    ],
    'questions': [
      for (final f in files)
        for (final block in '\n${f.readAsStringSync()}'.split('\n# ').skip(1))
          parseQuestion(block),
    ],
  };
  final glossary = {
    'contentVersion': version,
    'terms': [
      for (final line in File(
        'content/glossary.txt',
      ).readAsLinesSync().where((l) => l.trim().isNotEmpty))
        if (line.split(' | ') case [
          final chapter,
          final term,
          final definition,
          ...final see,
        ])
          {
            'id': slug(term),
            'term': term,
            'definition': definition.trim(),
            'chapter': int.parse(chapter),
            if (see.isNotEmpty)
              'seeAlso': [for (final s in see.first.split(';')) slug(s.trim())],
          }
        else
          fail('Bad glossary line: $line'),
    ],
  };
  final explainers = parseExplainers(File('content/lessons/explainers.txt'));
  final lessons = {
    'contentVersion': version,
    'lessons': [
      for (var c = 1; c <= chapters.length; c++)
        for (final (head, body) in blocks(File('content/lessons/ch$c.txt')))
          {
            ...parseLesson(head, body),
            'explainers': ?explainers.remove(head[0]),
          },
    ],
    'guides': [
      for (final (head, body) in blocks(File('content/lessons/guides.txt')))
        {
          'id': head[0],
          'title': head[1],
          'summary': head[2],
          'body': body.join('\n').trim(),
        },
    ],
  };
  final problems = [
    for (final topic in explainers.keys) 'Explainer: no lesson $topic',
    ...validateQuestions(
      questions,
      config.chapterMinimums,
      objectives: config.objectives,
    ),
    ...validateGlossary(glossary),
    ...validateLessons(lessons, config.objectives),
  ];
  if (problems.isNotEmpty) fail(problems.join('\n'));
  File('assets/content/questions.json')
      .writeAsStringSync(jsonEncode(questions));
  File('assets/content/glossary.json').writeAsStringSync(jsonEncode(glossary));

  File('assets/content/lessons.json').writeAsStringSync(jsonEncode(lessons));

  final bank = QuestionBank.fromJson(questions);
  final longest = bank.questions.where((q) {
    final n = q.option(q.correct).text.length;
    return q.options.every((o) => o.id == q.correct || o.text.length < n);
  }).toList();
  final letters = {
    for (final l in 'abcd'.split(''))
      l: bank.questions.where((q) => q.correct == l).length,
  };
  stdout.writeln(
    'Built ${bank.questions.length} questions and ${(glossary['terms'] as List).length} terms, version $version.\n'
    '${(lessons['lessons'] as List).length} lessons, ${Lessons.fromJson(lessons).all.fold(0, (s, l) => s + l.minutes)} minutes of reading.\n'
    'Reviewed by a human: ${bank.questions.where((q) => q.reviewedBy != null).length}.\n'
    'Right answer is the single longest option in ${longest.length}. Letters: $letters\n'
    '${longest.map((q) => q.id).join(' ')}',
  );
}
