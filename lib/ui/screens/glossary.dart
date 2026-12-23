import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/models.dart';
import '../../logic/rng.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';

class GlossaryScreen extends StatefulWidget {
  const GlossaryScreen({super.key});

  @override
  State<GlossaryScreen> createState() => _GlossaryScreenState();
}

class _GlossaryScreenState extends State<GlossaryScreen> {
  String query = '';
  int? chapter;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final byId = {for (final t in state.glossary) t.id: t};
    final q = query.trim().toLowerCase();
    final inScope = state.glossary
        .where((t) => chapter == null || t.chapter == chapter)
        .toList();
    final terms =
        inScope
            .where(
              (t) =>
                  q.isEmpty ||
                  t.term.toLowerCase().contains(q) ||
                  t.definition.toLowerCase().contains(q),
            )
            .toList()
          ..sort(
            (a, b) => a.term.toLowerCase().compareTo(b.term.toLowerCase()),
          );
    return Scaffold(
      appBar: AppBar(title: const Text('Glossary')),
      body: PageBody(
        children: [
          TextField(
            onChanged: (v) => setState(() => query = v),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'Search terms',
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in [null, 1, 2, 3, 4, 5, 6])
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(c == null ? 'All' : 'Ch $c'),
                  selected: c == chapter,
                  onSelected: (_) => setState(() => chapter = c),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (terms.isEmpty)
            const EmptyState(
              title: 'No terms found',
              message: 'Try a shorter word.',
            ),
          for (final t in terms)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.term,
                          style: context.text.titleSmall!.copyWith(
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Text('Ch ${t.chapter}', style: context.text.bodySmall),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(t.definition),
                  if (t.seeAlso.isNotEmpty)
                    Text(
                      'See also: ${t.seeAlso.map((s) => byId[s]!.term).join(', ')}',
                      style: context.text.bodySmall,
                    ),
                ],
              ),
            ),
        ],
      ),
      bottomNavigationBar: ActionBar(
        children: [
          FilledButton(
            onPressed: () =>
                push<void>(context, FlashcardsScreen(terms: inScope)),
            child: const Text('Study as flashcards'),
          ),
        ],
      ),
    );
  }
}

/// Up to 20 cards: due ones first, then new ones.
class FlashcardsScreen extends StatefulWidget {
  const FlashcardsScreen({super.key, required this.terms});
  final List<GlossaryTerm> terms;

  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen> {
  late final List<GlossaryTerm> cards;
  int index = 0;
  int known = 0;
  bool back = false;

  @override
  void initState() {
    super.initState();
    final state = AppScope.read(context);
    final now = state.now.millisecondsSinceEpoch;
    final mixed = Rng(state.newSeed()).shuffled(widget.terms);
    cards = [
      ...mixed.where((t) => (state.flashcards[t.id]?.dueAt ?? now + 1) <= now),
      ...mixed.where((t) => !state.flashcards.containsKey(t.id)),
    ].take(20).toList();
  }

  void grade(bool knew) {
    AppScope.read(context).recordFlashcard(cards[index].id, knew);
    setState(() {
      if (knew) known++;
      index++;
      back = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (cards.isEmpty || index == cards.length) {
      return Scaffold(
        appBar: AppBar(title: const Text('Flashcards')),
        body: EmptyState(
          title: cards.isEmpty
              ? 'No cards due'
              : 'You knew $known of ${cards.length}',
          message: cards.isEmpty
              ? 'You have seen every card here. Come back tomorrow.'
              : 'Cards you missed come back tomorrow.',
          action: 'Done',
          onAction: () => Navigator.pop(context),
        ),
      );
    }
    final card = cards[index];
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): () =>
            setState(() => back = !back),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(title: Text('${index + 1}/${cards.length}')),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.all(gutter),
                child: _FlipCard(
                  key: ValueKey(card.id),
                  back: back,
                  onTap: () => setState(() => back = !back),
                  frontText: card.term,
                  backText: card.definition,
                ),
              ),
            ),
          ),
          bottomNavigationBar: ActionBar(
            children: back
                ? [
                    OutlinedButton(
                      onPressed: () => grade(false),
                      child: const Text('Didn’t know'),
                    ),
                    FilledButton(
                      onPressed: () => grade(true),
                      child: const Text('Knew it'),
                    ),
                  ]
                : [
                    FilledButton(
                      onPressed: () => setState(() => back = true),
                      child: const Text('Show definition'),
                    ),
                  ],
          ),
        ),
      ),
    );
  }
}

class _FlipCard extends StatelessWidget {
  const _FlipCard({
    super.key,
    required this.back,
    required this.onTap,
    required this.frontText,
    required this.backText,
  });
  final bool back;
  final VoidCallback onTap;
  final String frontText;
  final String backText;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: back ? 1 : 0),
    duration: Duration(milliseconds: context.reduceMotion ? 0 : 320),
    curve: Curves.easeInOut,
    builder: (context, t, _) {
      final showBack = t > .5;
      return Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, .001)
          ..rotateY((showBack ? t - 1 : t) * pi),
        child: Semantics(
          button: true,
          hint: showBack ? 'Show term' : 'Show definition',
          child: Material(
            color: context.c.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: context.c.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 260),
                width: double.infinity,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(24),
                child: Text(
                  showBack ? backText : frontText,
                  textAlign: TextAlign.center,
                  style: showBack
                      ? context.text.bodyLarge!.copyWith(fontSize: 18)
                      : context.text.headlineSmall,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
