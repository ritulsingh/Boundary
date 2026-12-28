import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../logic/games/term_match.dart';
import '../../logic/models.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/game.dart';
import '../widgets/question_view.dart';
import 'boundary_game.dart';

/// Extended exam time stretches the game's clock by the same share.
int _seconds(BuildContext context, TermLevel level) {
  final state = AppScope.read(context);
  return level.seconds *
      state.config.minutesFor(state.settings.timeMode) ~/
      state.config.durationMinutes;
}

class TermLevels extends StatelessWidget {
  const TermLevels({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Term Match')),
    body: PageBody(
      children: [
        Text(
          'Read the meaning, tap the word. The clock only runs while you think, not while you read the answer.',
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: 16),
        for (final (i, l) in termLevels.indexed)
          LevelPanel(
            number: i + 1,
            title: l.title,
            detail:
                '${l.chapters.length > 2 ? 'All chapters' : 'Chapters ${l.chapters.join(' and ')}'}. '
                '$termRounds words in ${_seconds(context, l)} seconds.',
            stars: AppScope.of(context).game(l.id)?.stars ?? 0,
            onTap: () => push<void>(context, TermScreen(level: l)),
          ),
      ],
    ),
  );
}

class TermScreen extends StatefulWidget {
  const TermScreen({super.key, required this.level, this.seed});
  final TermLevel level;
  final int? seed;

  @override
  State<TermScreen> createState() => _TermScreenState();
}

class _TermScreenState extends State<TermScreen> with GameRounds {
  late final List<TermRound> rounds;
  late final Timer _ticker;
  late int left = _seconds(context, widget.level);
  String? picked;

  @override
  String get gameId => widget.level.id;
  @override
  String get gameTitle => 'Term Match';
  @override
  int get roundCount => rounds.length;
  @override
  Widget again() => TermScreen(level: widget.level);

  @override
  void initState() {
    super.initState();
    final state = AppScope.read(context);
    rounds = termGame(
      widget.level,
      state.glossary,
      widget.seed ?? state.newSeed(),
    );
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (isOver || checked) return;
      setState(() => left--);
      if (left <= 0) endGame();
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  void nextRound() {
    picked = null;
    super.nextRound();
  }

  @override
  Widget build(BuildContext context) {
    if (isOver) {
      final missed = [
        for (final (i, r) in rounds.indexed)
          if (!results[i]) r.answer,
      ];
      return end(
        'words',
        children: [
          if (missed.isNotEmpty) ...[
            const SectionTitle('Look at these again'),
            for (final t in missed) _TermPanel(t),
          ],
        ],
      );
    }
    final r = rounds[index];
    return Scaffold(
      appBar: gameBar(
        'Word',
        actions: [
          Text(
            clock(left * 1000),
            semanticsLabel: 'Time left ${clock(left * 1000)}',
            style: context.text.titleMedium!.copyWith(
              fontFeatures: tabular,
              color: left <= 15 ? context.c.wrong : null,
            ),
          ),
          const SizedBox(width: gutter),
        ],
      ),
      body: PageBody(
        controller: scroll,
        children: [
          ExcludeSemantics(
            child: MasteryBar(
              value: left / _seconds(context, widget.level),
              height: 6,
              color: left <= 15 ? context.c.wrong : null,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            constraints: const BoxConstraints(minHeight: 130),
            alignment: Alignment.center,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: context.c.hero,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Text(
              r.answer.definition,
              textAlign: TextAlign.center,
              style: context.text.titleMedium!.copyWith(
                color: context.c.onHero,
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (final (i, t) in r.choices.indexed)
            OptionTile(
              letter: String.fromCharCode(65 + i),
              text: t.term,
              look: !checked
                  ? OptionLook.normal
                  : t.id == r.answer.id
                  ? OptionLook.correct
                  : t.id == picked
                  ? OptionLook.wrongPick
                  : OptionLook.dimmed,
              onTap: checked
                  ? null
                  : () {
                      picked = t.id;
                      answer(t.id == r.answer.id);
                    },
            ),
          if (checked && !results.last)
            Padding(
              key: verdictKey,
              padding: const EdgeInsets.only(top: 4),
              child: _TermPanel(
                r.choices.firstWhere((t) => t.id == picked),
                label: 'What you picked means',
              ),
            ),
        ],
      ),
      bottomNavigationBar: checked
          ? ActionBar(children: [nextButton('word')])
          : null,
    );
  }
}

class _TermPanel extends StatelessWidget {
  const _TermPanel(this.term, {this.label});
  final GlossaryTerm term;
  final String? label;

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null) Text(label!, style: context.text.bodySmall),
        Text(term.term, style: context.text.titleSmall),
        const SizedBox(height: 4),
        Text(term.definition, style: context.text.bodySmall),
      ],
    ),
  );
}
