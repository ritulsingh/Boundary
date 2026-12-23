import 'package:material_ui/material_ui.dart';

import '../../logic/models.dart';
import '../../logic/scoring.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'lesson.dart';
import 'practice.dart';
import 'question_detail.dart';

enum _Filter { all, wrong, flagged, unanswered }

class MockResults extends StatefulWidget {
  const MockResults({super.key, required this.mockId});
  final String mockId;

  @override
  State<MockResults> createState() => _MockResultsState();
}

class _MockResultsState extends State<MockResults> {
  _Filter filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final config = state.config;
    final m = state.mock(widget.mockId);
    if (m == null) {
      return const Scaffold(
        body: EmptyState(title: 'This exam is no longer available'),
      );
    }
    final questions = state.mockQuestions(m);
    final result = scoreMock(questions, m.answers, config.passMark);
    final passed = m.passed!;
    final margin = m.score! - config.passMark;
    final color = passed ? context.c.correct : context.c.wrong;
    final weak = {
      for (final e in result.byChapter.entries)
        if (e.value.ratio < config.passRatio) e.key,
    };
    final byTopic = <String, int>{};
    for (final q in questions) {
      if (m.answers[q.id] != q.correct) {
        byTopic[q.topic] = (byTopic[q.topic] ?? 0) + 1;
      }
    }
    final missed = byTopic.entries.toList()
      ..sort(
        (a, b) => a.value == b.value
            ? a.key.compareTo(b.key)
            : b.value.compareTo(a.value),
      );
    bool matches(Question q, _Filter f) => switch (f) {
      _Filter.all => true,
      _Filter.wrong =>
        m.answers.containsKey(q.id) && m.answers[q.id] != q.correct,
      _Filter.flagged => m.flagged.contains(q.id),
      _Filter.unanswered => !m.answers.containsKey(q.id),
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Mock results')),
      body: PageBody(
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ProgressRing(
                      value: m.score! / config.questionCount,
                      size: 104,
                      color: color,
                      child: Text(
                        '${m.score}/${config.questionCount}',
                        style: context.text.titleLarge!.copyWith(
                          fontFeatures: tabular,
                        ),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Icon(
                                passed ? Icons.check_circle : Icons.cancel,
                                color: color,
                              ),
                              Text(
                                passed ? 'Pass' : 'Fail',
                                style: context.text.headlineSmall!.copyWith(
                                  color: color,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            margin == 0
                                ? 'Exactly the pass mark of ${config.passMark}'
                                : '${margin.abs()} ${margin > 0 ? 'above' : 'below'} the pass mark of ${config.passMark}',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  m.submitReason == SubmitReason.timeout
                      ? 'Time ran out, so the exam was submitted for you.'
                      : 'Time used: ${duration(m.submittedAt! - m.startedAt)} of ${config.minutesFor(m.timeMode)} min',
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          const SectionTitle('By chapter'),
          for (final c in state.bank.chapters)
            if (result.byChapter[c.id] case final Tally t)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${c.id}. ${c.title}',
                            style: context.text.labelMedium,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (weak.contains(c.id)) ...[
                          Tag(
                            'Weak',
                            color: context.c.wrong,
                            icon: Icons.priority_high,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          '${t.correct}/${t.total}',
                          style: context.text.labelMedium!.copyWith(
                            fontFeatures: tabular,
                          ),
                        ),
                      ],
                    ),
                    ExcludeSemantics(
                      child: MasteryBar(
                        value: t.ratio,
                        mark: config.passRatio,
                        color: weak.contains(c.id)
                            ? context.c.wrong
                            : context.c.correct,
                      ),
                    ),
                  ],
                ),
              ),
          const SectionTitle('By knowledge level'),
          Wrap(
            spacing: 24,
            runSpacing: 8,
            children: [
              for (final k in [1, 2, 3])
                if (result.byKLevel[k] case final Tally t)
                  Text(
                    'K$k ${const ['Remember', 'Understand', 'Apply'][k - 1]}: ${t.correct}/${t.total}',
                    style: context.text.bodyMedium!.copyWith(
                      fontFeatures: tabular,
                    ),
                  ),
            ],
          ),
          if (missed.isNotEmpty) ...[
            const SectionTitle('Study these again'),
            for (final e in missed.take(5))
              LinkPanel(
                icon: Icons.menu_book_outlined,
                color: context.c.chapter(int.parse(e.key[0])),
                title: '${e.key} ${state.bank.topicTitle(e.key)}',
                subtitle: '${plural(e.value, 'question')} missed',
                onTap: () => push<void>(context, LessonScreen(topic: e.key)),
              ),
          ],
          const SectionTitle('Your answers'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in _Filter.values)
                ChoiceChip(
                  label: Text(
                    '${const ['All', 'Wrong', 'Flagged', 'Unanswered'][f.index]} ${questions.where((q) => matches(q, f)).length}',
                  ),
                  selected: f == filter,
                  onSelected: (_) => setState(() => filter = f),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (!questions.any((q) => matches(q, filter)))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No questions here.',
                style: context.text.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
          for (final q in questions)
            if (matches(q, filter))
              QuestionRow(
                question: q,
                order: m.optionOrder[q.id]!,
                chosen: m.answers[q.id],
                flagged: m.flagged.contains(q.id),
              ),
        ],
      ),
      bottomNavigationBar: ActionBar(
        children: [
          OutlinedButton(
            onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
            child: const Text('Back'),
          ),
          if (weak.isNotEmpty)
            FilledButton(
              onPressed: () => showSetup(context, chapters: weak),
              child: const Text('Weak chapters'),
            ),
        ],
      ),
    );
  }
}
