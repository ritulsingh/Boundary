import 'package:material_ui/material_ui.dart';

import '../../logic/models.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'lesson.dart';

const guideIcons = {
  'exam': Icons.tips_and_updates_outlined,
  'cheat': Icons.fact_check_outlined,
  'pairs': Icons.compare_arrows,
};

/// All lessons in syllabus order, with what has been read so far.
class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final total = state.lessons.all.length;
    final read = state.readTopics.length;
    return PageBody(
      children: [
        Text('Learn', style: context.text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          '$read of $total lessons read. Together they cover the whole syllabus.',
          style: context.text.bodySmall,
        ),
        ExcludeSemantics(child: MasteryBar(value: read / total)),
        const SizedBox(height: 10),
        for (final c in state.bank.chapters) _ChapterCard(c),
        const SectionTitle('For the exam'),
        for (final g in state.lessons.guides)
          LinkPanel(
            icon: guideIcons[g.id] ?? Icons.article_outlined,
            title: g.title,
            subtitle: g.summary,
            onTap: () => push<void>(context, GuideScreen(guide: g)),
          ),
      ],
    );
  }
}

class _ChapterCard extends StatelessWidget {
  const _ChapterCard(this.chapter);
  final Chapter chapter;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final read = chapter.topics.where((t) => state.isRead(t.id)).length;
    final weight = state.config.chapterWeights[chapter.id]!;
    return Panel(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chapter ${chapter.id}',
                  style: context.text.labelMedium!.copyWith(
                    color: context.c.primary,
                  ),
                ),
                Semantics(
                  header: true,
                  child: Text(chapter.title, style: context.text.titleMedium),
                ),
                const SizedBox(height: 2),
                Text(
                  '$read of ${chapter.topics.length} read, '
                  '$weight of ${state.config.questionCount} exam questions',
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          for (final t in chapter.topics)
            if (state.lessons[t.id] case final lesson?)
              _LessonRow(topic: t, lesson: lesson),
        ],
      ),
    );
  }
}

class _LessonRow extends StatelessWidget {
  const _LessonRow({required this.topic, required this.lesson});
  final Topic topic;
  final Lesson lesson;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final read = state.isRead(topic.id);
    final next = state.nextLesson?.topic == topic.id;
    final m = state.analytics.topic(topic.id);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () => push<void>(context, LessonScreen(topic: topic.id)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Icon(
                  read
                      ? Icons.check_circle
                      : next
                      ? Icons.play_circle_outline
                      : Icons.circle_outlined,
                  color: read
                      ? c.correct
                      : next
                      ? c.primary
                      : c.inkMuted,
                  semanticLabel: read ? 'Read' : 'Not read yet',
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${topic.id} ${topic.title}',
                        style: context.text.titleSmall,
                      ),
                      Text(
                        '${lesson.minutes} min'
                        '${m.answers > 0 ? ', ${percent(m.accuracy)} correct so far' : ''}',
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: c.inkMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
