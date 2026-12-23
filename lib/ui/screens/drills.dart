import 'package:material_ui/material_ui.dart';

import '../../logic/drills/drill.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/md_text.dart';
import '../widgets/question_view.dart';

class DrillsScreen extends StatelessWidget {
  const DrillsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Calculation drills')),
      body: PageBody(
        children: [
          Text(
            'Fresh calculation problems, each with a worked solution.',
            style: context.text.bodySmall,
          ),
          const SizedBox(height: 14),
          for (final t in DrillType.values)
            Panel(
              onTap: () => setup(context, t),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.title,
                          style: context.text.titleSmall!.copyWith(
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(t.subtitle, style: context.text.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    switch (state.drillAccuracy(t)) {
                      null => 'New',
                      final v => percent(v),
                    },
                    semanticsLabel: switch (state.drillAccuracy(t)) {
                      null => 'Not tried yet',
                      final v => '${percent(v)} correct recently',
                    },
                    style: context.text.labelMedium!.copyWith(
                      fontFeatures: tabular,
                    ),
                  ),
                  Icon(Icons.chevron_right, color: context.c.inkMuted),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static Future<void> setup(BuildContext context, DrillType type) async {
    var difficulty = Difficulty.easy;
    int? length = 5;
    final go = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(type.title, style: context.text.titleLarge),
              const SizedBox(height: 16),
              Text('Difficulty', style: context.text.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final d in Difficulty.values)
                    ChoiceChip(
                      label: Text(d.label),
                      selected: d == difficulty,
                      onSelected: (_) => set(() => difficulty = d),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Number of problems', style: context.text.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final l in [5, 10, null])
                    ChoiceChip(
                      label: Text(l == null ? 'Endless' : '$l'),
                      selected: l == length,
                      onSelected: (_) => set(() => length = l),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Start'),
              ),
            ],
          ),
        ),
      ),
    );
    if (go == true && context.mounted) {
      await push<void>(
        context,
        DrillScreen(type: type, difficulty: difficulty, length: length),
      );
    }
  }
}

class DrillScreen extends StatefulWidget {
  const DrillScreen({
    super.key,
    required this.type,
    required this.difficulty,
    required this.length,
    this.seed,
  });
  final DrillType type;
  final Difficulty difficulty;

  /// Null means endless.
  final int? length;

  /// First problem's seed; random when null.
  final int? seed;

  @override
  State<DrillScreen> createState() => _DrillScreenState();
}

class _DrillScreenState extends State<DrillScreen> {
  final _watch = Stopwatch()..start();
  final _scroll = ScrollController();
  final _result = GlobalKey();
  late Difficulty difficulty = widget.difficulty;
  late int seed;
  late DrillProblem problem;
  List<TextEditingController> fields = [];
  Object? response;
  bool checked = false;
  bool finished = false;
  final results = <bool>[];

  @override
  void initState() {
    super.initState();
    _load(widget.seed ?? AppScope.read(context).newSeed());
  }

  void _load(int newSeed) {
    seed = newSeed;
    problem = generateDrill(widget.type, difficulty, seed);
    for (final f in fields) {
      f.dispose();
    }
    fields = [
      if (problem.answer case NumberAnswer(fields: final list))
        for (final _ in list) TextEditingController(),
    ];
    response = null;
    checked = false;
    _watch.reset();
  }

  @override
  void dispose() {
    for (final f in fields) {
      f.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  static double? parse(String s) =>
      double.tryParse(s.trim().replaceAll(',', '.').replaceAll('%', ''));

  bool get ready => switch (problem.answer) {
    NumberAnswer() => fields.every((f) => parse(f.text) != null),
    SetAnswer() => (response as Set<int>?)?.isNotEmpty ?? false,
    ChoiceAnswer() => response != null,
    OrderAnswer(:final items) =>
      (response as List<String>?)?.length == items.length,
  };

  void check() {
    if (!ready || checked) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (problem.answer is NumberAnswer) {
      response = [for (final f in fields) parse(f.text)];
    }
    final right = problem.answer.check(response);
    AppScope.read(context).recordDrill(
      widget.type,
      difficulty,
      seed,
      right,
      _watch.elapsedMilliseconds,
    );
    setState(() {
      checked = true;
      results.add(right);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _result.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: .3,
        duration: Duration(milliseconds: context.reduceMotion ? 0 : 200),
      );
    });
  }

  void next() => setState(() {
    if (results.length == widget.length) {
      finished = true;
    } else {
      _load(AppScope.read(context).newSeed());
      _scroll.jumpTo(0);
    }
  });

  @override
  Widget build(BuildContext context) {
    final right = results.where((r) => r).length;
    if (finished) {
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Drill summary'),
        ),
        body: PageBody(
          children: [
            Text('$right/${results.length}', style: context.text.displaySmall),
            const SizedBox(height: 4),
            Text(widget.type.title),
            const SizedBox(height: 16),
            for (final (i, r) in results.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      r ? Icons.check_circle : Icons.cancel,
                      color: r ? context.c.correct : context.c.wrong,
                    ),
                    const SizedBox(width: 10),
                    Text('Problem ${i + 1}: ${r ? 'right' : 'wrong'}'),
                  ],
                ),
              ),
          ],
        ),
        bottomNavigationBar: ActionBar(
          children: [
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
            FilledButton(
              onPressed: () => setState(() {
                results.clear();
                finished = false;
                _load(AppScope.read(context).newSeed());
              }),
              child: const Text('Go again'),
            ),
          ],
        ),
      );
    }
    final number = results.length + (checked ? 0 : 1);
    final ok = checked && results.last;
    final color = ok ? context.c.correct : context.c.wrong;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'End drill',
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          widget.length == null
              ? 'Problem $number'
              : '$number/${widget.length}',
        ),
      ),
      body: PageBody(
        controller: _scroll,
        children: [
          Text(widget.type.title, style: context.text.bodySmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final d in Difficulty.values)
                ChoiceChip(
                  label: Text(d.label),
                  selected: d == difficulty,
                  onSelected: checked || d == difficulty
                      ? null
                      : (_) => setState(() {
                          difficulty = d;
                          _load(AppScope.read(context).newSeed());
                        }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          MdText(problem.scenario),
          const SizedBox(height: 18),
          Text(problem.question, style: context.text.titleMedium),
          const SizedBox(height: 14),
          _input(context),
          if (checked) ...[
            const SizedBox(height: 16),
            Panel(
              key: _result,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          ok ? Icons.check_circle : Icons.cancel,
                          color: color,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            ok
                                ? 'Correct'
                                : 'Not quite. The answer is ${problem.answer.display}',
                            style: context.text.titleSmall!.copyWith(
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text('Worked solution', style: context.text.titleSmall),
                  const SizedBox(height: 6),
                  MdText(
                    [
                      for (final (i, s) in problem.solutionSteps.indexed)
                        '${i + 1}. $s',
                    ].join('\n'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: ActionBar(
        children: [
          checked
              ? FilledButton(
                  onPressed: next,
                  child: Text(
                    results.length == widget.length
                        ? 'See summary'
                        : 'New problem',
                  ),
                )
              : FilledButton(
                  onPressed: ready ? check : null,
                  child: const Text('Check'),
                ),
        ],
      ),
    );
  }

  Widget _input(BuildContext context) => switch (problem.answer) {
    NumberAnswer(fields: final list) => Column(
      children: [
        for (final (i, f) in list.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextField(
              controller: fields[i],
              enabled: !checked,
              // Keep the next field in view: the iOS number pad has no Next.
              scrollPadding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                i == list.length - 1 ? 20 : 90,
              ),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: i == list.length - 1
                  ? TextInputAction.done
                  : TextInputAction.next,
              onChanged: (_) => setState(() {}),
              onSubmitted: i == list.length - 1 ? (_) => check() : null,
              decoration: InputDecoration(
                labelText: f.label,
                suffixText: f.unit.isEmpty ? null : f.unit,
              ),
            ),
          ),
      ],
    ),
    SetAnswer(:final choices, :final correct) => () {
      final picked = response as Set<int>? ?? const <int>{};
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final v in choices)
            FilterChip(
              // After checking, a word-free mark is not enough: use icons too.
              avatar: !checked
                  ? null
                  : correct.contains(v)
                  ? Icon(
                      Icons.check_circle,
                      color: context.c.correct,
                      semanticLabel: 'needed',
                    )
                  : picked.contains(v)
                  ? Icon(
                      Icons.cancel,
                      color: context.c.wrong,
                      semanticLabel: 'not needed',
                    )
                  : null,
              showCheckmark: !checked,
              label: Text('$v', style: const TextStyle(fontFeatures: tabular)),
              selected: picked.contains(v),
              onSelected: checked
                  ? null
                  : (on) => setState(
                      () => response = on
                          ? {...picked, v}
                          : ({...picked}..remove(v)),
                    ),
            ),
        ],
      );
    }(),
    ChoiceAnswer(:final options, :final correctIndex) => Column(
      children: [
        for (final (i, o) in options.indexed)
          OptionTile(
            letter: String.fromCharCode(65 + i),
            text: o,
            look: !checked
                ? (response == i ? OptionLook.selected : OptionLook.normal)
                : i == correctIndex
                ? OptionLook.correct
                : response == i
                ? OptionLook.wrongPick
                : OptionLook.dimmed,
            onTap: checked ? null : () => setState(() => response = i),
          ),
      ],
    ),
    OrderAnswer(:final items) => () {
      final picked = response as List<String>? ?? const <String>[];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tap the test cases in order. Tap again to remove one.',
            style: context.text.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in items)
                FilterChip(
                  showCheckmark: false,
                  label: Text(
                    picked.contains(t) ? '${picked.indexOf(t) + 1}. $t' : t,
                  ),
                  selected: picked.contains(t),
                  onSelected: checked
                      ? null
                      : (on) => setState(
                          () => response = on
                              ? [...picked, t]
                              : picked.where((x) => x != t).toList(),
                        ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Your order: ${picked.isEmpty ? '–' : picked.join(' → ')}',
            style: context.text.titleSmall,
          ),
        ],
      );
    }(),
  };
}
