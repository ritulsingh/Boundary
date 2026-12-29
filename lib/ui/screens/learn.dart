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
        Text(
          '$read of $total lessons read. Together they cover the whole syllabus.',
          style: context.text.bodySmall,
        ),
        const SizedBox(height: 14),
        if (next == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: HeroCard(
              label: 'All lessons read',
              title: 'Time for mock exams',
              detail: 'Come back to any lesson when a question goes wrong.',
              action: 'Go to mock exam',
              onAction: () => Shell.goTo(context, Shell.mockTab),
            ),
          ),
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
        LinkGroup([
          for (final g in state.lessons.guides)
            LinkPanel(
              icon: guideIcons[g.id] ?? Icons.article_outlined,
              title: g.title,
              subtitle: g.summary,
              onTap: () => push<void>(context, GuideScreen(guide: g)),
            ),
        ]),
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
    final calm = context.calm;
    final done = read == chapter.topics.length;
    final ink = calm ? context.c.ink : Colors.white;
    final header = MergeSemantics(
      child: Semantics(
        button: true,
        expanded: open,
        child: InkWell(
          onTap: onToggle,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: calm ? 0 : 14,
              vertical: 14,
            ),
            child: Row(
              children: [
                if (!calm) ...[
                  ExcludeSemantics(
                    child: Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: done
                            ? context.c.accent
                            : const Color(0x38FFFFFF),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: FittedBox(
                        child: done
                            ? const Icon(
                                Icons.check_rounded,
                                color: Color(0xFF5B3F00),
                              )
                            : Text(
                                '${chapter.id}',
                                style: context.text.titleLarge!.copyWith(
                                  color: ink,
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        chapter.title,
                        semanticsLabel:
                            'Chapter ${chapter.id}, ${chapter.title}',
                        style: context.text.titleMedium!.copyWith(
                          fontSize: 19,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$weight of ${state.config.questionCount} exam questions',
                        style: context.text.bodySmall!.copyWith(
                          color: calm ? null : ink,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (calm && done)
                  Icon(
                    Icons.check,
                    color: context.c.correct,
                    semanticLabel: 'All lessons read',
                  )
                else
                  Text(
                    '$read/${chapter.topics.length}',
                    semanticsLabel:
                        '$read of ${chapter.topics.length} lessons read',
                    style: context.text.titleSmall!.copyWith(
                      color: calm ? context.c.inkMuted : ink,
                      fontFeatures: tabular,
                    ),
                  ),
                const SizedBox(width: 4),
                Icon(
                  open ? Icons.expand_less : Icons.expand_more,
                  color: calm ? context.c.inkMuted : ink,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final card = AnimatedSize(
      duration: context.reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (open)
            for (final t in chapter.topics)
              if (state.lessons[t.id] case final lesson?)
                _LessonRow(topic: t, lesson: lesson),
          if (open) const SizedBox(height: 10),
        ],
      ),
    );
    if (calm) return Panel(padding: EdgeInsets.zero, child: card);
    final color = BColors.fill(chapter.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Color.lerp(color, Colors.black, .25)!,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: card,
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
    final calm = context.calm;
    // In the game look a row lies on its chapter's colour. The next lesson
    // lies on white.
    final ink = calm
        ? (next ? c.primary : c.ink)
        : next
        ? Color.lerp(BColors.fill(lesson.chapter), Colors.black, .35)!
        : Colors.white;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: calm ? 0 : 8),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: Material(
            color: !calm && next ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(calm ? 0 : 16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => push<void>(context, LessonScreen(topic: topic.id)),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  calm ? 20 : 12,
                  9,
                  calm ? 0 : 12,
                  9,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${topic.id} ${topic.title}',
                            style: context.text.titleSmall!.copyWith(
                              color: ink,
                              fontWeight: calm && !next
                                  ? FontWeight.w500
                                  : null,
                            ),
                          ),
                          Text(
                            '${lesson.minutes} min'
                            '${m.answers > 0 ? ', ${percent(m.accuracy)} correct so far' : ''}',
                            style: context.text.bodySmall!.copyWith(
                              color: calm ? null : ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      read
                          ? Icons.check_rounded
                          : next
                          ? Icons.play_arrow_rounded
                          : Icons.chevron_right,
                      color: calm && !next ? c.inkMuted : ink,
                      semanticLabel: read ? 'Read' : 'Not read yet',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
