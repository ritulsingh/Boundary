import 'models.dart';

/// Checks raw content JSON. Returns every problem found; empty means valid.
/// Runs in the content builder, in the asset transformer and in the tests.
List<String> validateQuestions(
  Map<String, dynamic> json,
  Map<int, int> chapterMinimums, {
  Map<String, int> objectives = const {},
}) {
  final problems = <String>[];
  final QuestionBank bank;
  try {
    bank = QuestionBank.fromJson(json);
  } catch (e) {
    return ['questions.json does not match the schema: $e'];
  }
  if (bank.contentVersion.trim().isEmpty) {
    problems.add('contentVersion is empty');
  }
  final topics = {
    for (final c in bank.chapters) c.id: {for (final t in c.topics) t.id},
  };
  final seen = <String>{};
  for (final q in bank.questions) {
    void bad(String message) => problems.add('${q.id}: $message');
    if (!seen.add(q.id)) bad('duplicate ID');
    if (!(topics[q.chapter]?.contains(q.topic) ?? false)) {
      bad('unknown topic ${q.topic} in chapter ${q.chapter}');
    }
    if (q.stem.trim().isEmpty) bad('empty stem');
    if (q.explanation.trim().isEmpty) bad('missing explanation');
    if (q.kLevel < 1 || q.kLevel > 3) bad('K-level must be 1 to 3');
    if (q.difficulty < 1 || q.difficulty > 3) bad('difficulty must be 1 to 3');
    if (q.learningObjective == null) bad('missing learning objective');
    if (!(q.learningObjective ?? q.topic)
        .replaceFirst('FL-', '')
        .startsWith(q.topic)) {
      bad(
        'learning objective ${q.learningObjective} is not in topic ${q.topic}',
      );
    }
    if (objectives.isNotEmpty && objectives[q.lo] != q.kLevel) {
      bad('${q.lo} is K${objectives[q.lo]} in the exam table');
    }
    if (q.options.map((o) => o.id).join() != 'abcd') {
      bad('options must be a, b, c, d in order');
    }
    if (q.options.map((o) => o.text.trim()).toSet().length != 4) {
      bad('options must be four different, non-empty texts');
    }
    if (!q.options.any((o) => o.id == q.correct)) {
      bad('correct value "${q.correct}" is not an option');
    }
    for (final o in q.options) {
      if (o.id != q.correct && (o.whyWrong ?? '').trim().isEmpty) {
        bad('option ${o.id} has no whyWrong');
      }
      if (RegExp(
        r'\b(all|none) of the above\b',
        caseSensitive: false,
      ).hasMatch(o.text)) {
        bad('"${o.text}" is not allowed');
      }
    }
    if (RegExp(r'\b(Which|What)\b[^.?]*\bnot\b[^.?]*\?').hasMatch(q.stem)) {
      bad('write NOT in capitals in negative stems');
    }
  }
  for (final e in chapterMinimums.entries) {
    final n = bank.inChapter(e.key).length;
    if (n < e.value) {
      problems.add('Chapter ${e.key} has $n questions, minimum is ${e.value}');
    }
  }
  return problems;
}

List<String> validateGlossary(Map<String, dynamic> json) {
  final problems = <String>[];
  final List<GlossaryTerm> terms;
  try {
    terms = [
      for (final t in json['terms'] as List)
        GlossaryTerm.fromJson((t as Map).cast<String, dynamic>()),
    ];
  } catch (e) {
    return ['glossary.json does not match the schema: $e'];
  }
  final ids = <String>{};
  for (final t in terms) {
    if (!ids.add(t.id)) problems.add('${t.id}: duplicate term');
    if (t.definition.trim().isEmpty) problems.add('${t.id}: empty definition');
    if (t.chapter < 1 || t.chapter > 6) problems.add('${t.id}: bad chapter');
  }
  for (final t in terms) {
    for (final s in t.seeAlso) {
      if (!ids.contains(s)) problems.add('${t.id}: unknown seeAlso "$s"');
    }
  }
  return problems;
}

/// Every topic needs one lesson, and every learning objective one section in
/// the lesson of its topic.
List<String> validateLessons(
  Map<String, dynamic> json,
  Map<String, int> objectives,
) {
  final problems = <String>[];
  final Lessons lessons;
  try {
    lessons = Lessons.fromJson(json);
  } catch (e) {
    return ['lessons.json does not match the schema: $e'];
  }
  final topics = {for (final o in objectives.keys) o.substring(0, 3)};
  final expected = topics.toList()..sort();
  final found = [for (final l in lessons.all) l.topic];
  if (found.join(' ') != expected.join(' ')) {
    problems.add('Lessons must cover these topics in order: $expected');
  }
  final taught = <String>{};
  for (final l in lessons.all) {
    if (l.summary.trim().isEmpty) problems.add('${l.topic}: no summary');
    if (l.keyPoints.length < 2) problems.add('${l.topic}: needs key points');
    if (l.explainers.isEmpty) problems.add('${l.topic}: needs an explainer');
    for (final e in l.explainers) {
      if (!l.sections.any((s) => s.objective == e.objective)) {
        problems.add('Explainer ${e.objective}: no such section');
      }
      if (e.scenes.length < 2) {
        problems.add('Explainer ${e.objective}: needs two scenes');
      }
      if (!e.scenes.any((s) => s.isQuestion)) {
        problems.add('Explainer ${e.objective}: needs a question');
      }
      for (final s in e.scenes) {
        final options = [if (s.isQuestion) ...s.options];
        if (s.isQuestion &&
            (options.length < 2 ||
                options.length > 4 ||
                options.where((o) => o.right).length != 1 ||
                {for (final o in options) o.text}.length != options.length)) {
          problems.add('Explainer ${e.objective}: question "${s.source}"');
        }
        if (s.caption.length < 20 || s.caption.length > 150) {
          problems.add('Explainer ${e.objective}: caption "${s.caption}"');
        }
      }
    }
    for (final s in l.sections) {
      if (!taught.add(s.objective)) {
        problems.add('${s.objective}: taught twice');
      }
      if (!s.objective.startsWith('${l.topic}.')) {
        problems.add('${s.objective}: not part of topic ${l.topic}');
      }
      if (objectives[s.objective] != s.kLevel) {
        problems.add(
          '${s.objective}: should be K${objectives[s.objective]}, not K${s.kLevel}',
        );
      }
      if (s.title.trim().isEmpty || s.body.trim().length < 100) {
        problems.add('${s.objective}: title or text is missing');
      }
    }
  }
  for (final o in objectives.keys) {
    if (!taught.contains(o)) problems.add('$o: no lesson teaches it');
  }
  for (final id in ['exam', 'cheat', 'pairs']) {
    if (lessons.guide(id) == null) problems.add('Guide "$id" is missing');
  }
  return problems;
}
