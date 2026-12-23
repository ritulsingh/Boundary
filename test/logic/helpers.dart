import 'package:boundary/logic/models.dart';

const config = ExamConfig(
  syllabusVersion: '4.0',
  questionCount: 40,
  durationMinutes: 60,
  extendedDurationMinutes: 75,
  passMark: 26,
  chapterWeights: {1: 8, 2: 6, 3: 4, 4: 11, 5: 9, 6: 2},
);

Question makeQuestion(
  int chapter,
  String topic,
  int n, {
  int k = 1,
  int d = 2,
}) => Question(
  id: 'c$chapter-$topic-$n',
  chapter: chapter,
  topic: topic,
  kLevel: k,
  stem: 'stem',
  options: const [
    Option(id: 'a', text: 'A'),
    Option(id: 'b', text: 'B', whyWrong: 'x'),
    Option(id: 'c', text: 'C', whyWrong: 'x'),
    Option(id: 'd', text: 'D', whyWrong: 'x'),
  ],
  correct: 'a',
  explanation: 'because',
  difficulty: d,
);

/// Every chapter gets [perTopic] questions in each of its topics.
QuestionBank makeBank({int perTopic = 12, Set<int> skip = const {}}) {
  const topics = {1: 5, 2: 3, 3: 2, 4: 5, 5: 5, 6: 2};
  return QuestionBank(
    contentVersion: 'test',
    syllabusVersion: '4.0',
    chapters: [
      for (final e in topics.entries)
        Chapter(e.key, 'Chapter ${e.key}', [
          for (var t = 1; t <= e.value; t++) Topic('${e.key}.$t', 'Topic $t'),
        ]),
    ],
    questions: [
      for (final e in topics.entries)
        if (!skip.contains(e.key))
          for (var t = 1; t <= e.value; t++)
            for (var n = 0; n < perTopic; n++)
              makeQuestion(
                e.key,
                '${e.key}.$t',
                n,
                k: n % 3 + 1,
                d: n % 5 == 0
                    ? 1
                    : n % 5 == 1
                    ? 3
                    : 2,
              ),
    ],
  );
}
