import 'package:material_ui/material_ui.dart';

import '../../logic/games/game.dart';
import '../../logic/games/guild.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/game.dart';
import '../widgets/hero.dart';
import 'bug_hunt.dart';

/// Who the boss is, what beats it, and the rules of the fight.
class BriefingScreen extends StatelessWidget {
  const BriefingScreen({super.key, required this.chapter});
  final int chapter;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final c = context.c;
    final (trouble, answer) = bossStories[chapter]!;
    final minutes =
        state.config.minutesFor(state.settings.timeMode) *
        bossQuestions /
        state.config.questionCount;
    return Scaffold(
      appBar: AppBar(title: const Text('Your mission')),
      body: PageBody(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
            decoration: BoxDecoration(
              color: c.tint(c.chapter(chapter)),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const AgentPicture(size: 112),
                BugPicture(color: c.chapter(chapter), size: 128),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(bossNames[chapter]!, style: context.text.headlineSmall),
          Text(
            'World $chapter: ${state.bank.chapter(chapter).title}',
            style: context.text.bodySmall,
          ),
          const SizedBox(height: 12),
          Text(trouble, style: context.text.bodyLarge),
          const SizedBox(height: 12),
          Notice(answer, icon: Icons.shield_outlined),
          Panel(
            child: Column(
              children: [
                for (final (icon, text) in [
                  (
                    Icons.quiz_outlined,
                    '$bossQuestions questions. Every right answer is a hit',
                  ),
                  (Icons.bolt, '$bossHealth hits beat the boss'),
                  (
                    Icons.timer_outlined,
                    '${minutes.ceil()} minutes. The clock stops while you read an explanation',
                  ),
                ])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Icon(icon, size: 22, color: c.primary),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(text, style: context.text.labelMedium),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: ActionBar(
        children: [
          FilledButton(
            onPressed: () => startBoss(context, chapter, replace: true),
            child: const Text('Start the fight'),
          ),
        ],
      ),
    );
  }
}
