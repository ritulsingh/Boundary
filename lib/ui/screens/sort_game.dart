import 'package:material_ui/material_ui.dart';

import '../../logic/games/sort_game.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/game.dart';
import 'boundary_game.dart';

class SortLevels extends StatelessWidget {
  const SortLevels({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bug or not?')),
    body: PageBody(
      children: [
        Text(
          'The exam likes words that are easy to mix up. Swipe each card left or right, or use the buttons.',
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: 16),
        for (final (i, l) in sortLevels.indexed)
          LevelPanel(
            number: i + 1,
            title: l.title,
            detail: l.rule,
            stars: AppScope.of(context).game(l.id)?.stars ?? 0,
            onTap: () => push<void>(context, SortGameScreen(level: l)),
          ),
      ],
    ),
  );
}

class SortGameScreen extends StatefulWidget {
  const SortGameScreen({super.key, required this.level, this.seed});
  final SortLevel level;
  final int? seed;

  @override
  State<SortGameScreen> createState() => _SortGameScreenState();
}

class _SortGameScreenState extends State<SortGameScreen> with GameRounds {
  late final cards = sortGame(
    widget.level,
    widget.seed ?? AppScope.read(context).newSeed(),
  );

  @override
  String get gameId => widget.level.id;
  @override
  String get gameTitle => 'Bug or not?';
  @override
  int get roundCount => sortRounds;
  @override
  Widget again() => SortGameScreen(level: widget.level);

  /// How far the card is dragged to the side.
  double drag = 0;

  /// The chosen pile, true for right. Null until the card is sorted.
  bool? choice;

  SortCard get card => cards[index];

  int get row {
    var n = 0;
    for (final r in results.reversed) {
      if (!r) break;
      n++;
    }
    return n;
  }

  void sort(bool toRight) {
    drag = 0;
    choice = toRight;
    answer(toRight == card.right);
  }

  @override
  void nextRound() {
    choice = null;
    super.nextRound();
  }

  @override
  Widget build(BuildContext context) {
    final level = widget.level;
    if (isOver) {
      return end(
        'cards',
        children: [
          if (results.contains(false)) ...[
            const SectionTitle('Look at these again'),
            for (final (i, c) in cards.indexed)
              if (!results[i])
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(c.text, style: context.text.titleSmall),
                      const SizedBox(height: 4),
                      Text(
                        '${c.right ? level.right : level.left}: ${c.why}',
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
          ],
        ],
      );
    }
    final choice = this.choice;
    return Scaffold(
      appBar: gameBar('Card'),
      body: PageBody(
        controller: scroll,
        children: [
          ExcludeSemantics(
            child: MasteryBar(value: results.length / cards.length, height: 4),
          ),
          const SizedBox(height: 8),
          Text(
            row >= 2 ? '$row in a row!' : level.title,
            style: context.text.titleSmall!.copyWith(color: context.c.primary),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            excludeFromSemantics: true,
            onHorizontalDragUpdate: choice != null
                ? null
                : (d) => setState(() => drag += d.delta.dx),
            onHorizontalDragEnd: choice != null
                ? null
                : (d) {
                    final speed = d.primaryVelocity ?? 0;
                    if (drag.abs() > 90 ||
                        speed.abs() > 600 && speed.sign == drag.sign) {
                      sort(drag > 0);
                    } else {
                      setState(() => drag = 0);
                    }
                  },
            onHorizontalDragCancel: () => setState(() => drag = 0),
            child: Transform.translate(
              offset: Offset(drag, 0),
              child: Transform.rotate(
                angle: drag / 1600,
                child: _Card(
                  text: card.text,
                  pile: drag.abs() < 24
                      ? null
                      : drag > 0
                      ? level.right
                      : level.left,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (choice != null)
            Verdict(
              key: verdictKey,
              right: results.last,
              lines: [
                if (!results.last)
                  'It belongs to “${card.right ? level.right : level.left}”.',
                card.why,
              ],
            )
          else
            Text(
              level.rule,
              textAlign: TextAlign.center,
              style: context.text.bodySmall,
            ),
        ],
      ),
      bottomNavigationBar: ActionBar(
        children: choice != null
            ? [nextButton('card')]
            : [
                for (final toRight in [false, true])
                  OutlinedButton(
                    onPressed: () => sort(toRight),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        children: [
                          if (!toRight) const Icon(Icons.arrow_back, size: 20),
                          const SizedBox(width: 6),
                          Text(toRight ? level.right : level.left),
                          const SizedBox(width: 6),
                          if (toRight)
                            const Icon(Icons.arrow_forward, size: 20),
                        ],
                      ),
                    ),
                  ),
              ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.text, required this.pile});
  final String text;

  /// The pile it would land on if it were dropped now.
  final String? pile;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 220),
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: context.c.surface,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: pile == null ? context.c.line : context.c.primary,
        width: 2,
      ),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(text, textAlign: TextAlign.center, style: context.text.titleLarge),
        const SizedBox(height: 12),
        // Keeps its place, so the card does not jump while it is dragged.
        Text(
          pile ?? '',
          style: context.text.titleSmall!.copyWith(color: context.c.primary),
        ),
      ],
    ),
  );
}
