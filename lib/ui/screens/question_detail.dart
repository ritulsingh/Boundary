import 'package:material_ui/material_ui.dart';

import '../../logic/models.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/question_view.dart';
import 'session.dart';

/// A question with its answer and explanation shown.
class QuestionDetail extends StatelessWidget {
  const QuestionDetail({
    super.key,
    required this.question,
    required this.order,
    this.chosen,
    this.neutral = false,
  });
  final Question question;
  final List<String> order;
  final String? chosen;

  /// Opened from bookmarks: there is no attempt to comment on.
  final bool neutral;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final marked = state.isBookmarked(question.id);
    return Scaffold(
      appBar: AppBar(
        title: Text(question.reference),
        actions: [
          IconButton(
            icon: Icon(marked ? Icons.bookmark : Icons.bookmark_border),
            tooltip: marked ? 'Remove bookmark' : 'Bookmark',
            onPressed: () => state.toggleBookmark(question.id),
          ),
        ],
      ),
      body: PageBody(
        children: [
          QuestionView(
            question: question,
            order: order,
            chosen: chosen,
            reveal: true,
          ),
          const SizedBox(height: 8),
          ExplanationPanel(
            question: question,
            order: order,
            chosen: neutral ? question.correct : chosen,
          ),
          ReportLink(question: question),
        ],
      ),
    );
  }
}

/// One line in a summary or review list.
class QuestionRow extends StatelessWidget {
  const QuestionRow({
    super.key,
    required this.question,
    required this.order,
    this.chosen,
    this.flagged = false,
  });
  final Question question;
  final List<String> order;
  final String? chosen;
  final bool flagged;

  @override
  Widget build(BuildContext context) {
    final right = chosen == question.correct;
    final (icon, color, word) = chosen == null
        ? (Icons.remove_circle_outline, context.c.inkMuted, 'Unanswered')
        : right
        ? (Icons.check_circle, context.c.correct, 'Right')
        : (Icons.cancel, context.c.wrong, 'Wrong');
    return Panel(
      padding: const EdgeInsets.all(12),
      onTap: () => push<void>(
        context,
        QuestionDetail(question: question, order: order, chosen: chosen),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  question.stem.split('\n').first,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyMedium!.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 10,
                  children: [
                    Text(
                      word,
                      style: context.text.labelMedium!.copyWith(color: color),
                    ),
                    Text(
                      'Topic ${question.topic}',
                      style: context.text.bodySmall,
                    ),
                    if (flagged)
                      Text(
                        'Flagged',
                        style: context.text.labelMedium!.copyWith(
                          color: context.c.flag,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: context.c.inkMuted),
        ],
      ),
    );
  }
}
