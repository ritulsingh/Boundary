import 'package:material_ui/material_ui.dart';

import '../../logic/games/rule_machine.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/game.dart';
import '../widgets/question_view.dart';
import 'boundary_game.dart';

class RuleLevels extends StatelessWidget {
  const RuleLevels({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Rule Machine')),
    body: PageBody(
      children: [
        Text(
          'Each machine follows a decision table. Flip its switches and find out what it does.',
          style: context.text.bodyMedium,
        ),
        const SizedBox(height: 16),
        for (final l in RuleLevel.values)
          LevelPanel(
            number: l.index + 1,
            title: l.title,
            detail: '${l.technique}. ${l.rule}',
            stars: AppScope.of(context).game(l.id)?.stars ?? 0,
            onTap: () => push<void>(context, RuleScreen(level: l)),
          ),
      ],
    ),
  );
}

class RuleScreen extends StatefulWidget {
  const RuleScreen({super.key, required this.level, this.seed});
  final RuleLevel level;
  final int? seed;

  @override
  State<RuleScreen> createState() => _RuleScreenState();
}

class _RuleScreenState extends State<RuleScreen> with GameRounds {
  late final rounds = ruleGame(
    widget.level,
    widget.seed ?? AppScope.read(context).newSeed(),
  );
  late List<bool> switches = [...rounds.first.switches];

  /// The predicted result.
  int? guess;

  @override
  String get gameId => widget.level.id;
  @override
  String get gameTitle => 'Rule Machine';
  @override
  int get roundCount => ruleRounds;
  @override
  Widget again() => RuleScreen(level: widget.level);

  RuleRound get round => rounds[index];
  bool get predicting => widget.level == RuleLevel.predict;

  @override
  void nextRound() {
    super.nextRound();
    guess = null;
    if (!isOver) switches = [...round.switches];
  }

  @override
  Widget build(BuildContext context) {
    if (isOver) return end('rounds');
    final r = round;
    final match = checked ? r.ruleFor(switches) : null;
    final result = match == null ? null : r.rules[match].result;
    Widget mark(String text, int column) => Text(
      text,
      style: context.text.titleSmall!.copyWith(
        color: column == match ? context.c.primary : null,
        fontWeight: column == match ? FontWeight.w800 : FontWeight.w500,
      ),
    );
    return Scaffold(
      appBar: gameBar('Round'),
      body: PageBody(
        controller: scroll,
        children: [
          Notice(widget.level.rule, icon: Icons.lightbulb_outline),
          Text(r.name, style: context.text.titleLarge),
          Text(switch (widget.level) {
            RuleLevel.predict => 'What does the machine do?',
            RuleLevel.trigger => 'Wanted: ${r.results[r.wanted]}',
            RuleLevel.gap => 'Which switches have no rule?',
          }, style: context.text.titleSmall),
          const SizedBox(height: 8),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: GameTable(
              head: ['', for (var i = 1; i <= r.rules.length; i++) 'R$i'],
              rows: [
                for (final (c, name) in r.conditions.indexed)
                  GameRow(name, [
                    for (final (i, rule) in r.rules.indexed)
                      mark(switch (rule.conditions[c]) {
                        true => 'T',
                        false => 'F',
                        null => '–',
                      }, i),
                  ]),
                // The results do not help to find a gap.
                if (widget.level != RuleLevel.gap)
                  for (final (a, name) in r.results.indexed)
                    GameRow(name, marked: checked && a == result, [
                      for (final (i, rule) in r.rules.indexed)
                        mark(rule.result == a ? 'X' : '', i),
                    ]),
              ],
            ),
          ),
          Panel(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
            child: Column(
              children: [
                for (final (i, name) in r.conditions.indexed)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    title: Text(name, style: context.text.titleSmall),
                    value: switches[i],
                    onChanged: predicting || checked
                        ? null
                        : (v) => setState(() => switches[i] = v),
                  ),
              ],
            ),
          ),
          if (predicting)
            for (final (i, name) in r.results.indexed)
              OptionTile(
                letter: String.fromCharCode(65 + i),
                text: name,
                look: !checked
                    ? (guess == i ? OptionLook.selected : OptionLook.normal)
                    : i == result
                    ? OptionLook.correct
                    : guess == i
                    ? OptionLook.wrongPick
                    : OptionLook.dimmed,
                onTap: checked ? null : () => setState(() => guess = i),
              ),
          if (checked)
            Verdict(
              key: verdictKey,
              right: results.last,
              lines: r.explain(switches),
            ),
        ],
      ),
      bottomNavigationBar: ActionBar(
        children: [
          if (checked)
            nextButton('round')
          else
            FilledButton(
              onPressed: predicting && guess == null
                  ? null
                  : () => answer(
                      predicting
                          ? r.rules[r.ruleFor(switches)!].result == guess
                          : r.checkSwitches(switches),
                    ),
              child: const Text('Pull the lever'),
            ),
        ],
      ),
    );
  }
}
