import 'package:material_ui/material_ui.dart';

import '../../logic/games/boundary_game.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/game.dart';

class BoundaryLevels extends StatelessWidget {
  const BoundaryLevels({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Break the Boundary')),
    body: PageBody(
      children: [
        Text(
          'Every rule has edges, and that is where bugs like to hide. Pick the values that find them. You only get as many tests as you need.',
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: 16),
        for (final l in BoundaryLevel.values)
          LevelPanel(
            number: l.index + 1,
            title: l.title,
            detail: '${l.technique}. ${l.rule}',
            stars: AppScope.of(context).game(l.id)?.stars ?? 0,
            onTap: () => push<void>(context, BoundaryGameScreen(level: l)),
          ),
      ],
    ),
  );
}

class LevelPanel extends StatelessWidget {
  const LevelPanel({
    super.key,
    required this.number,
    required this.title,
    required this.detail,
    required this.stars,
    required this.onTap,
  });
  final int number, stars;
  final String title, detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Level $number',
              style: context.text.labelMedium!.copyWith(
                color: context.c.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
            Stars(stars),
          ],
        ),
        const SizedBox(height: 4),
        Text(title, style: context.text.titleMedium),
        const SizedBox(height: 2),
        Text(detail, style: context.text.bodySmall),
      ],
    ),
  );
}

class BoundaryGameScreen extends StatefulWidget {
  const BoundaryGameScreen({super.key, required this.level, this.seed});
  final BoundaryLevel level;
  final int? seed;

  @override
  State<BoundaryGameScreen> createState() => _BoundaryGameScreenState();
}

class _BoundaryGameScreenState extends State<BoundaryGameScreen>
    with GameRounds {
  late final rounds = boundaryGame(
    widget.level,
    widget.seed ?? AppScope.read(context).newSeed(),
  );
  Set<int> picked = {};

  @override
  String get gameId => widget.level.id;
  @override
  String get gameTitle => 'Break the Boundary';
  @override
  int get roundCount => boundaryRounds;
  @override
  Widget again() => BoundaryGameScreen(level: widget.level);

  BoundaryRound get round => rounds[index];

  @override
  void nextRound() {
    picked = {};
    super.nextRound();
  }

  @override
  Widget build(BuildContext context) {
    if (isOver) return end('rounds');
    final left = round.tests - picked.length;
    return Scaffold(
      appBar: gameBar('Round'),
      body: PageBody(
        controller: scroll,
        children: [
          Notice(widget.level.rule, icon: Icons.lightbulb_outline),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(round.text, style: context.text.titleMedium),
                const SizedBox(height: 10),
                for (final (i, r) in round.ranges.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '${round.outcomes[i]}: ${r.$1} to ${r.$2}',
                      style: context.text.titleSmall!.copyWith(
                        fontFeatures: tabular,
                      ),
                    ),
                  ),
                Text(
                  'Everything else is not allowed. Whole numbers only.',
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          Semantics(
            liveRegion: true,
            child: Text(
              checked
                  ? 'Your tests'
                  : left == 0
                  ? 'All tests placed. Run them!'
                  : 'Tap where you want to test: ${plural(left, 'test')} left',
              style: context.text.titleSmall,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final v in round.values)
                _Tile(
                  value: v,
                  look: _look(v),
                  onTap: checked || (left == 0 && !picked.contains(v))
                      ? null
                      : () => setState(
                          () => picked = picked.contains(v)
                              ? ({...picked}..remove(v))
                              : {...picked, v},
                        ),
                ),
            ],
          ),
          if (checked) ...[
            const SizedBox(height: 16),
            Verdict(
              key: verdictKey,
              right: results.last,
              lines: results.last && widget.level != BoundaryLevel.groups
                  ? const ['You squashed every bug at the edges.']
                  : round.explain(picked),
            ),
          ],
        ],
      ),
      bottomNavigationBar: ActionBar(
        children: [
          checked
              ? nextButton('round')
              : FilledButton(
                  onPressed: left == 0
                      ? () => answer(round.check(picked))
                      : null,
                  child: const Text('Run tests'),
                ),
        ],
      ),
    );
  }

  _TileLook _look(int v) {
    final on = picked.contains(v);
    if (!checked) return on ? _TileLook.picked : _TileLook.normal;
    if (on) {
      return round.isUseful(v, picked) ? _TileLook.hit : _TileLook.wasted;
    }
    return widget.level != BoundaryLevel.groups && round.targets.contains(v)
        ? _TileLook.missed
        : _TileLook.normal;
  }
}

enum _TileLook { normal, picked, hit, wasted, missed }

class _Tile extends StatelessWidget {
  const _Tile({required this.value, required this.look, required this.onTap});
  final int value;
  final _TileLook look;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (Color? color, IconData? icon, String word) = switch (look) {
      _TileLook.normal => (null, null, ''),
      _TileLook.picked => (c.primary, Icons.my_location, ''),
      _TileLook.hit => (c.correct, Icons.bug_report, 'Hit'),
      _TileLook.wasted => (c.wrong, Icons.close, 'Extra'),
      _TileLook.missed => (c.flag, Icons.bug_report_outlined, 'Missed'),
    };
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: onTap != null,
        selected: look != _TileLook.normal && look != _TileLook.missed,
        child: Material(
          color: color == null ? c.surface : c.tint(color),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: color ?? c.line,
              width: color == null ? 1 : 2,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 76, minHeight: 74),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$value',
                      style: context.text.titleMedium!.copyWith(
                        fontFeatures: tabular,
                      ),
                    ),
                    if (icon != null) Icon(icon, size: 18, color: color),
                    if (word.isNotEmpty)
                      Text(
                        word,
                        style: context.text.labelSmall!.copyWith(color: color),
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
