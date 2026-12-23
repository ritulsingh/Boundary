import 'package:material_ui/material_ui.dart';

import '../../logic/analytics.dart';
import '../../logic/models.dart';
import '../../logic/practice.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'drills.dart';
import 'glossary.dart';
import 'home.dart';
import 'session.dart';

class PracticeScreen extends StatelessWidget {
  const PracticeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final a = state.analytics;
    final due = state.dueQuestions.length;
    return PageBody(
      children: [
        Text('Practice', style: context.text.headlineSmall),
        const SizedBox(height: 12),
        LinkPanel(
          icon: Icons.replay,
          title: due == 0
              ? 'Nothing due for review'
              : 'Review ${plural(due, 'question')}',
          subtitle: due == 0
              ? 'Questions you miss come back here.'
              : 'Questions you missed, back at the right time.',
          onTap: due == 0 ? null : () => startReview(context),
        ),
        LinkPanel(
          icon: Icons.shuffle,
          title: 'Mixed practice',
          subtitle: 'Questions from every chapter',
          onTap: () => showSetup(context),
        ),
        LinkPanel(
          icon: Icons.calculate_outlined,
          title: 'Calculation drills',
          subtitle: 'Fresh problems with worked solutions',
          onTap: () => push<void>(context, const DrillsScreen()),
        ),
        LinkPanel(
          icon: Icons.style_outlined,
          title: 'Terms and flashcards',
          subtitle: '${state.glossary.length} terms from the syllabus',
          onTap: () => push<void>(context, const GlossaryScreen()),
        ),
        const SectionTitle('By chapter'),
        for (final c in state.bank.chapters)
          Panel(
            onTap: () => push<void>(context, ChapterScreen(chapter: c)),
            child: _Stats(
              title: '${c.id}. ${c.title}',
              questions: state.bank.inChapter(c.id),
              mastery: a.chapter(c.id),
            ),
          ),
      ],
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({
    required this.title,
    required this.questions,
    required this.mastery,
  });
  final String title;
  final List<Question> questions;
  final Mastery mastery;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final seen = state.analytics.seenIn(questions);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.text.titleSmall!.copyWith(fontSize: 16)),
        const SizedBox(height: 4),
        Text(
          '$seen of ${questions.length} answered'
          '${mastery.answers > 0 ? ', ${percent(mastery.accuracy)} correct' : ''}',
          style: context.text.bodySmall,
        ),
        const SizedBox(height: 8),
        MasteryBar(
          value: mastery.enoughData ? mastery.value : 0,
          mark: state.config.passRatio,
          label: 'Mastery',
        ),
        const SizedBox(height: 4),
        Text(
          mastery.enoughData
              ? 'Mastery ${mastery.percent}%'
              : 'Mastery: not enough data',
          style: context.text.bodySmall,
        ),
      ],
    );
  }
}

class ChapterScreen extends StatelessWidget {
  const ChapterScreen({super.key, required this.chapter});
  final Chapter chapter;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('Chapter ${chapter.id}')),
      body: PageBody(
        children: [
          Text(chapter.title, style: context.text.headlineSmall),
          const SizedBox(height: 16),
          for (final t in chapter.topics)
            Panel(
              onTap: () => showSetup(context, chapter: chapter.id, topic: t.id),
              child: _Stats(
                title: '${t.id} ${t.title}',
                questions: state.bank.questions
                    .where((q) => q.topic == t.id)
                    .toList(),
                mastery: state.analytics.topic(t.id),
              ),
            ),
        ],
      ),
      bottomNavigationBar: ActionBar(
        children: [
          FilledButton(
            onPressed: () => showSetup(context, chapter: chapter.id),
            child: const Text('Practise this chapter'),
          ),
        ],
      ),
    );
  }
}

Future<void> showSetup(
  BuildContext context, {
  int? chapter,
  String? topic,
  Set<int>? chapters,
  PracticeFilter filter = PracticeFilter.all,
}) async {
  final start = await showModalBottomSheet<List<Question>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 720),
    builder: (_) => _SetupSheet(
      chapters: chapters ?? {?chapter},
      topics: {?topic},
      filter: filter,
    ),
  );
  if (start != null && context.mounted) {
    await push<void>(
      context,
      SessionScreen(
        title: 'Practice',
        mode: AnswerMode.practice,
        questions: start,
      ),
    );
  }
}

class _SetupSheet extends StatefulWidget {
  const _SetupSheet({
    required this.chapters,
    required this.topics,
    required this.filter,
  });
  final Set<int> chapters;
  final Set<String> topics;
  final PracticeFilter filter;

  @override
  State<_SetupSheet> createState() => _SetupSheetState();
}

class _SetupSheetState extends State<_SetupSheet> {
  late Set<int> chapters = {...widget.chapters};
  late Set<String> topics = {...widget.topics};
  late PracticeFilter filter = widget.filter;
  int? kLevel;
  int? length = 10;

  Widget _chips<T>(
    String title,
    Map<T, String> options,
    bool Function(T) selected,
    void Function(T) onTap,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 16),
      Text(title, style: context.text.titleSmall),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final e in options.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: selected(e.key),
              onSelected: (_) => setState(() => onTap(e.key)),
            ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final matches = matchQuestions(
      state.bank,
      state.stats,
      chapters: chapters,
      topics: topics,
      filter: filter,
      kLevel: kLevel,
    );
    final count = length == null || matches.length < length!
        ? matches.length
        : length!;
    final single = chapters.length == 1
        ? state.bank.chapter(chapters.first)
        : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 16),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    single != null
                        ? 'Chapter ${single.id}'
                        : chapters.isEmpty
                        ? 'All chapters'
                        : 'Chapters ${(chapters.toList()..sort()).join(', ')}',
                    style: context.text.titleLarge,
                  ),
                  if (single != null)
                    _chips<String?>(
                      'Topics',
                      {
                        null: 'Whole chapter',
                        for (final t in single.topics)
                          t.id: '${t.id} ${t.title}',
                      },
                      (t) => t == null ? topics.isEmpty : topics.contains(t),
                      (t) => t == null
                          ? topics.clear()
                          : (topics.remove(t) || topics.add(t)),
                    ),
                  if (chapters.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() {
                          chapters.clear();
                          topics.clear();
                        }),
                        child: const Text('Use all chapters'),
                      ),
                    ),
                  _chips<PracticeFilter>(
                    'Questions',
                    {for (final f in PracticeFilter.values) f: f.label},
                    (f) => f == filter,
                    (f) => filter = f,
                  ),
                  _chips<int?>(
                    'Knowledge level',
                    const {
                      null: 'Any',
                      1: 'K1 Remember',
                      2: 'K2 Understand',
                      3: 'K3 Apply',
                    },
                    (k) => k == kLevel,
                    (k) => kLevel = k,
                  ),
                  _chips<int?>(
                    'Session length',
                    const {10: '10', 20: '20', 40: '40', null: 'All matching'},
                    (l) => l == length,
                    (l) => length = l,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (matches.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: gutter),
            child: Notice(
              'No questions match these filters.',
              action: 'Clear filters',
              onAction: () => setState(() {
                filter = PracticeFilter.all;
                kLevel = null;
                topics.clear();
              }),
            ),
          ),
        ActionBar(
          children: [
            FilledButton(
              onPressed: matches.isEmpty
                  ? null
                  : () => Navigator.pop(
                      context,
                      buildSession(
                        matches,
                        state.stats,
                        length,
                        state.newSeed(),
                      ),
                    ),
              child: Text(
                matches.isEmpty
                    ? 'Start'
                    : 'Start ${plural(count, 'question')}',
              ),
            ),
          ],
        ),
      ],
    );
  }
}
