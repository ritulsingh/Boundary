import 'package:material_ui/material_ui.dart';

import '../../logic/models.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'lesson.dart';
import 'shell.dart';

const guideIcons = {
  'exam': Icons.tips_and_updates_outlined,
  'cheat': Icons.fact_check_outlined,
  'pairs': Icons.compare_arrows,
};

/// All lessons in syllabus order, with what has been read so far.
class LearnScreen extends StatefulWidget {
  const LearnScreen({super.key});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  /// Chapters opened or closed by hand. Otherwise only the current one is open.
  final _manual = <int, bool>{};

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final total = state.lessons.all.length;
    final read = state.readTopics.length;
    final next = state.nextLesson;
    return PageBody(
      children: [
        Text('Learn', style: context.text.headlineSmall),
        const SizedBox(height: 4),
        Text(
          '$read of $total lessons read. Together they cover the whole syllabus.',
          style: context.text.bodySmall,
        ),
        const SizedBox(height: 14),
        HeroCard(
          label: next == null
              ? 'All lessons read'
              : read == 0
              ? 'First lesson'
              : 'Next lesson',
          title: next == null
              ? 'Time for mock exams'
              : '${next.topic} ${state.bank.topicTitle(next.topic)}',
          detail: next == null
              ? 'Come back to any lesson when a question goes wrong.'
              : '${next.minutes} min',
          ring: read / total,
          ringText: percent(read / total),
          action: next == null ? 'Go to mock exam' : 'Read lesson',
          onAction: () => next == null
              ? Shell.goTo(context, Shell.mockTab)
              : push<void>(context, LessonScreen(topic: next.topic)),
        ),
        const SectionTitle('Chapters'),
        for (final c in state.bank.chapters)
          () {
            final open = _manual[c.id] ?? c.id == (next?.chapter ?? 1);
            return _ChapterCard(
              c,
              open: open,
              onToggle: () => setState(() => _manual[c.id] = !open),
            );
          }(),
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
  const _ChapterCard(
    this.chapter, {
    required this.open,
    required this.onToggle,
  });
  final Chapter chapter;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final read = chapter.topics.where((t) => state.isRead(t.id)).length;
    final weight = state.config.chapterWeights[chapter.id]!;
    final color = context.c.chapter(chapter.id);
    return Panel(
      padding: EdgeInsets.zero,
      child: AnimatedSize(
        duration: context.reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MergeSemantics(
              child: Semantics(
                button: true,
                expanded: open,
                child: InkWell(
                  onTap: onToggle,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            ChapterBadge(chapter.id),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    chapter.title,
                                    semanticsLabel:
                                        'Chapter ${chapter.id}, ${chapter.title}',
                                    style: context.text.titleSmall!.copyWith(
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$read of ${chapter.topics.length} read · '
                                    '$weight of ${state.config.questionCount} exam questions',
                                    style: context.text.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              open ? Icons.expand_less : Icons.expand_more,
                              color: context.c.inkMuted,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        ExcludeSemantics(
                          child: MasteryBar(
                            value: read / chapter.topics.length,
                            color: color,
                            height: 5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (open)
              for (final t in chapter.topics)
                if (state.lessons[t.id] case final lesson?)
                  _LessonRow(topic: t, lesson: lesson),
            if (open) const SizedBox(height: 6),
          ],
        ),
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
