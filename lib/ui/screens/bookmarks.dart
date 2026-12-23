import 'package:material_ui/material_ui.dart';

import '../../logic/models.dart';
import '../app_scope.dart';
import '../widgets/common.dart';
import 'question_detail.dart';
import 'session.dart';

class BookmarksScreen extends StatelessWidget {
  const BookmarksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final questions = AppScope.of(context).bookmarkedQuestions;
    return Scaffold(
      appBar: AppBar(title: const Text('Bookmarks')),
      body: questions.isEmpty
          ? const EmptyState(
              title: 'No bookmarks yet',
              message: 'Tap the bookmark icon on any question to keep it here.',
            )
          : PageBody(
              children: [
                for (final q in questions)
                  Panel(
                    onTap: () => push<void>(
                      context,
                      QuestionDetail(
                        question: q,
                        order: [for (final o in q.options) o.id],
                        neutral: true,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          q.stem.split('\n').first,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Tag('Chapter ${q.chapter}'),
                      ],
                    ),
                  ),
              ],
            ),
      bottomNavigationBar: questions.isEmpty
          ? null
          : ActionBar(
              children: [
                FilledButton(
                  onPressed: () => push<void>(
                    context,
                    SessionScreen(
                      title: 'Practice',
                      mode: AnswerMode.practice,
                      questions: questions,
                    ),
                  ),
                  child: const Text('Practise all bookmarks'),
                ),
              ],
            ),
    );
  }
}
