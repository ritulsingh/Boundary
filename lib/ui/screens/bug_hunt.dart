import 'package:material_ui/material_ui.dart';

import '../../logic/games/boundary_game.dart';
import '../../logic/games/game.dart';
import '../../logic/games/guild.dart';
import '../../logic/games/rule_machine.dart';
import '../../logic/games/sort_game.dart';
import '../../logic/games/state_maze.dart';
import '../../logic/games/term_match.dart';
import '../../logic/games/ticket_machine.dart';
import '../../logic/models.dart';
import '../../logic/practice.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/game.dart';
import '../widgets/hero.dart';
import 'boundary_game.dart';
import 'briefing.dart';
import 'city.dart';
import 'lesson.dart';
import 'rule_machine.dart';
import 'session.dart';
import 'sort_game.dart';
import 'state_maze.dart';
import 'term_match.dart';

class MiniGame {
  const MiniGame(
    this.icon,
    this.color,
    this.title,
    this.detail,
    this.levels,
    this.screen,
  );
  final IconData icon;

  /// Number of the chapter whose colour it wears.
  final int color;
  final String title, detail;
  final List<String> levels;
  final Widget screen;

  String starsText(BuildContext context) {
    final state = AppScope.of(context);
    final won = levels.fold(0, (sum, id) => sum + (state.game(id)?.stars ?? 0));
    return '$won of ${levels.length * 3} stars';
  }
}

final games = [
  const MiniGame(
    Icons.location_city,
    5,
    'Bug City',
    'Walk around, test a machine, report the bug',
    [ticketMachineId],
    CityScreen(),
  ),
  MiniGame(
    Icons.straighten,
    4,
    'Break the Boundary',
    'Hit the bugs at the edges',
    [for (final l in BoundaryLevel.values) l.id],
    const BoundaryLevels(),
  ),
  MiniGame(Icons.swipe, 1, 'Bug or not?', 'Swipe cards onto the right pile', [
    for (final l in sortLevels) l.id,
  ], const SortLevels()),
  MiniGame(Icons.route, 2, 'State Maze', 'Find a way through every state', [
    for (final l in MazeLevel.values) l.id,
  ], const MazeLevels()),
  MiniGame(
    Icons.toggle_on_outlined,
    5,
    'Rule Machine',
    'Flip switches, read decision tables',
    [for (final l in RuleLevel.values) l.id],
    const RuleLevels(),
  ),
  MiniGame(
    Icons.bolt,
    3,
    'Term Match',
    'Words and meanings, against the clock',
    [for (final l in termLevels) l.id],
    const TermLevels(),
  ),
];

/// The mini-games side by side, to start one without opening the map.
class GameStrip extends StatelessWidget {
  const GameStrip({super.key});

  @override
  Widget build(BuildContext context) {
    if (context.calm) {
      return LinkGroup([
        for (final g in games)
          LinkPanel(
            icon: g.icon,
            title: g.title,
            subtitle: g.starsText(context),
            onTap: () => push<void>(context, g.screen),
          ),
      ]);
    }
    final scale = MediaQuery.textScalerOf(context).scale(10) / 10;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, g) in games.indexed) ...[
              if (i > 0) const SizedBox(width: 12),
              SizedBox(width: 136 * scale.clamp(1, 1.6), child: _GameCard(g)),
            ],
          ],
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard(this.game);
  final MiniGame game;

  @override
  Widget build(BuildContext context) {
    final color = BColors.fill(game.color);
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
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
          child: MergeSemantics(
            child: Semantics(
              button: true,
              child: InkWell(
                onTap: () => push<void>(context, game.screen),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(game.icon, size: 36, color: Colors.white),
                      const SizedBox(height: 12),
                      Text(
                        game.title,
                        style: context.text.titleMedium!.copyWith(
                          fontSize: 18,
                          height: 1.15,
                          color: Colors.white,
                        ),
                      ),
                      const Spacer(),
                      const SizedBox(height: 6),
                      Text(
                        game.starsText(context),
                        style: context.text.bodySmall!.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Leads to the map from Home and Practice.
class BugHuntCard extends StatelessWidget {
  const BugHuntCard({super.key});

  @override
  Widget build(BuildContext context) {
    final rank = AppScope.of(context).rank;
    return Panel(
      onTap: () => push<void>(context, const BugHuntScreen()),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          if (!context.calm) ...[
            BugPicture(color: BColors.fill(4), size: 64),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bug Hunt',
                  style: context.text.titleSmall!.copyWith(fontSize: 16),
                ),
                const SizedBox(height: 2),
                Text(
                  rank.points == 0
                      ? 'Mini-games and a boss bug in every chapter'
                      : '${rank.title}, ${rank.points} points',
                  style: context.text.bodySmall,
                ),
                const SizedBox(height: 4),
                ExcludeSemantics(
                  child: MasteryBar(
                    value: rank.progress,
                    height: 6,
                    color: context.c.chapter(4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right, color: context.c.inkMuted),
        ],
      ),
    );
  }
}

/// Rank, mini-games and the map: one world per chapter, a boss at its end.
class BugHuntScreen extends StatelessWidget {
  const BugHuntScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final next = state.nextLesson?.topic;
    return Scaffold(
      appBar: AppBar(title: const Text('Bug Hunt')),
      body: PageBody(
        children: [
          const _RankCard(),
          const SectionTitle('Mini-games'),
          LinkGroup([
            for (final g in games)
              LinkPanel(
                icon: g.icon,
                color: context.c.chapter(g.color),
                title: g.title,
                subtitle: '${g.detail}\n${g.starsText(context)}',
                onTap: () => push<void>(context, g.screen),
              ),
          ]),
          for (final c in state.bank.chapters) _World(c, nextTopic: next),
        ],
      ),
    );
  }
}

class _RankCard extends StatelessWidget {
  const _RankCard();

  @override
  Widget build(BuildContext context) {
    final rank = AppScope.of(context).rank;
    final c = context.c;
    return HeroSurface(
      value: rank.progress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      guildName,
                      style: context.text.labelMedium!.copyWith(
                        color: c.onHeroMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      rank.title,
                      style: context.text.headlineSmall!.copyWith(
                        color: c.onHero,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      guildStory,
                      style: context.text.bodySmall!.copyWith(
                        color: c.onHeroMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              context.calm
                  ? const SizedBox.shrink()
                  : const AgentPicture(size: 108),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            rank.nextTitle == null
                ? '${rank.points} points. You reached the top rank.'
                : '${rank.points} points, ${rank.toNext} more to ${rank.nextTitle}',
            style: context.text.bodySmall!.copyWith(color: c.onHeroMuted),
          ),
          const SizedBox(height: 6),
          Text(
            'You get points the first time you answer a question right, and for stars.',
            style: context.text.bodySmall!.copyWith(color: c.onHeroMuted),
          ),
        ],
      ),
    );
  }
}

class _World extends StatelessWidget {
  const _World(this.chapter, {required this.nextTopic});
  final Chapter chapter;
  final String? nextTopic;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final color = context.c.chapter(chapter.id);
    final left = state.lessonsLeftIn(chapter.id);
    final boss = state.game(bossId(chapter.id));
    final beaten = (boss?.stars ?? 0) > 0;
    final name = bossNames[chapter.id]!;
    // The road winds, except where large text needs the width.
    final winds = MediaQuery.textScalerOf(context).scale(10) <= 14;
    double middle(int i) =>
        32 + (winds ? const [0.0, 24.0, 40.0, 24.0][i % 4] : 0.0);
    final count = chapter.topics.length + 1;
    Widget stop(
      int i, {
      required Widget mark,
      required String title,
      required String detail,
      Widget? below,
      bool next = false,
      VoidCallback? onTap,
    }) => _Stop(
      from: i == 0 ? null : middle(i - 1),
      at: middle(i),
      to: i == count - 1 ? null : middle(i + 1),
      mark: mark,
      title: title,
      detail: detail,
      below: below,
      next: next,
      onTap: onTap,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle('World ${chapter.id}: ${chapter.title}'),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              for (final (i, t) in chapter.topics.indexed)
                stop(
                  i,
                  mark: _Mark(
                    icon: state.isRead(t.id) ? Icons.check : Icons.menu_book,
                    color: color,
                    filled: state.isRead(t.id),
                  ),
                  title: '${t.id} ${t.title}',
                  detail: state.isRead(t.id)
                      ? 'Lesson done'
                      : t.id == nextTopic
                      ? 'Your next lesson'
                      : 'Lesson',
                  next: t.id == nextTopic,
                  onTap: () => push<void>(context, LessonScreen(topic: t.id)),
                ),
              stop(
                count - 1,
                mark: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    BugPicture(
                      color: left > 0 ? context.c.line : color,
                      size: 56,
                      beaten: beaten,
                    ),
                    if (left > 0)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.c.surface,
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: Icon(
                            Icons.lock,
                            size: 18,
                            color: context.c.inkMuted,
                          ),
                        ),
                      ),
                  ],
                ),
                title: 'Boss: $name',
                detail: left > 0
                    ? 'Read ${plural(left, 'more lesson')} in this world to fight it'
                    : beaten
                    ? 'Beaten with ${boss!.right} of ${boss.total}'
                    : boss != null
                    ? 'Best try: ${boss.right} of ${boss.total}. You need $bossHealth'
                    : 'Get $bossHealth of $bossQuestions right to beat it',
                below: boss == null ? null : Stars(boss.stars),
                onTap: left > 0
                    ? null
                    : () => push<void>(
                        context,
                        BriefingScreen(chapter: chapter.id),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Opens a boss fight with fresh questions of the chapter.
void startBoss(BuildContext context, int chapter, {bool replace = false}) {
  final state = AppScope.read(context);
  final route = pageRoute<void>(
    context,
    SessionScreen(
      title: bossNames[chapter]!,
      mode: AnswerMode.practice,
      boss: chapter,
      questions: buildSession(
        state.bank.inChapter(chapter).toList(),
        state.stats,
        bossQuestions,
        state.newSeed(),
      ),
    ),
  );
  replace
      ? Navigator.pushReplacement(context, route)
      : Navigator.push(context, route);
}

class _Mark extends StatelessWidget {
  const _Mark({required this.icon, required this.color, this.filled = false});
  final IconData icon;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: filled ? color : context.c.surface,
        border: Border.all(color: color, width: 2.5),
      ),
      child: Icon(icon, size: 22, color: filled ? context.c.surface : color),
    ),
  );
}

class _Stop extends StatelessWidget {
  const _Stop({
    required this.from,
    required this.at,
    required this.to,
    required this.mark,
    required this.title,
    required this.detail,
    required this.below,
    required this.next,
    required this.onTap,
  });
  final double? from, to;
  final double at;
  final Widget mark;
  final String title, detail;
  final Widget? below;
  final bool next;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = CustomPaint(
      painter: RoadPainter(from, at, to, context.c.line),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 76),
        child: Row(
          children: [
            SizedBox(width: at - 28),
            SizedBox(width: 56, child: mark),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.text.titleSmall),
                    Text(
                      detail,
                      style: context.text.bodySmall!.copyWith(
                        color: next ? context.c.primary : null,
                        fontWeight: next ? FontWeight.w600 : null,
                      ),
                    ),
                    ?below,
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
        ),
      ),
    );
    if (onTap == null) return MergeSemantics(child: row);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(onTap: onTap, child: row),
      ),
    );
  }
}
