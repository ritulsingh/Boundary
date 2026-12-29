import 'package:material_ui/material_ui.dart';

import '../../logic/models.dart';
import '../app_scope.dart';
import '../screens/explainer.dart';
import '../screens/lesson.dart';
import '../theme.dart';
import 'buddy.dart';
import 'common.dart';
import 'md_text.dart';

enum OptionLook { normal, selected, correct, wrongPick, dimmed }

class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.letter,
    required this.text,
    required this.look,
    this.onTap,
    this.note,
  });
  final String letter;
  final String text;
  final OptionLook look;

  /// Null once the answer is locked.
  final VoidCallback? onTap;

  /// Shown under the option after checking.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (Color? accent, IconData? icon, String? word) = switch (look) {
      OptionLook.selected => (c.primary, null, null),
      OptionLook.correct => (c.correct, Icons.check_circle, 'Correct'),
      OptionLook.wrongPick => (c.wrong, Icons.cancel, 'Your answer'),
      _ => (null, null, null),
    };
    final selected =
        look == OptionLook.selected || look == OptionLook.wrongPick;
    final calm = context.calm;
    final edge = accent ?? c.line;
    final body = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: calm ? (selected ? accent : null) : edge,
            borderRadius: BorderRadius.circular(calm ? 17 : 12),
          ),
          child: Text(
            letter,
            style: context.text.titleSmall!.copyWith(
              color: calm
                  ? (selected ? c.bg : accent ?? c.inkMuted)
                  : accent == null
                  ? c.ink
                  : c.surface,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: MdText(
                  text,
                  style: context.text.bodyLarge!.copyWith(
                    fontSize: 18,
                    height: 1.4,
                    fontWeight: calm ? FontWeight.w500 : FontWeight.w700,
                  ),
                ),
              ),
              if (word != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 18, color: accent),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          word,
                          style: context.text.labelMedium!.copyWith(
                            color: accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (note != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    note!,
                    style: context.text.bodySmall!.copyWith(color: c.ink),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    final tile = Material(
      color: accent == null ? c.surface : c.tint(accent),
      shape: calm
          ? Border(top: BorderSide(color: c.line))
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: edge, width: 2),
            ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        focusColor: c.primary.withValues(alpha: .16),
        child: Padding(
          padding: calm
              ? const EdgeInsets.symmetric(horizontal: 6, vertical: 13)
              : const EdgeInsets.all(12),
          child: body,
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: calm ? 0 : 15),
      child: MergeSemantics(
        child: Semantics(
          inMutuallyExclusiveGroup: true,
          checked: selected,
          enabled: onTap != null,
          child: Opacity(
            opacity: look == OptionLook.dimmed ? .6 : 1,
            child: calm
                ? tile
                : DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(color: edge, offset: const Offset(0, 4)),
                      ],
                    ),
                    child: tile,
                  ),
          ),
        ),
      ),
    );
  }
}

/// Stem and options. With [reveal], also marks right and wrong.
class QuestionView extends StatelessWidget {
  const QuestionView({
    super.key,
    required this.question,
    required this.order,
    this.chosen,
    this.reveal = false,
    this.onSelect,
  });
  final Question question;

  /// Option IDs in display order. Letters always run A to D.
  final List<String> order;
  final String? chosen;
  final bool reveal;
  final ValueChanged<String>? onSelect;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Stem(question.stem),
      SizedBox(height: context.calm ? 22 : 18),
      for (final (i, id) in order.indexed)
        OptionTile(
          letter: 'ABCD'[i],
          text: question.option(id).text,
          look: !reveal
              ? (id == chosen ? OptionLook.selected : OptionLook.normal)
              : id == question.correct
              ? OptionLook.correct
              : id == chosen
              ? OptionLook.wrongPick
              : OptionLook.dimmed,
          onTap: reveal || onSelect == null ? null : () => onSelect!(id),
        ),
    ],
  );
}

/// The question itself. In the game look the agent asks it.
class _Stem extends StatelessWidget {
  const _Stem(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    // Lists, tables and code need the full width and quieter letters.
    final plain = text.length <= 220 && !text.contains('\n');
    if (context.calm) {
      return MdText(
        text,
        style: plain
            ? context.text.headlineSmall!.copyWith(fontSize: 26, height: 1.2)
            : context.text.bodyLarge!.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
      );
    }
    final asks =
        plain &&
        text.length <= 150 &&
        MediaQuery.textScalerOf(context).scale(10) <= 13;
    final bubble = Container(
      width: asks ? null : double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      decoration: BoxDecoration(
        color: context.c.surface,
        borderRadius: BorderRadius.circular(24)
            .copyWith(bottomLeft: Radius.circular(asks ? 6 : 24)),
      ),
      child: MdText(
        text,
        style: plain
            ? context.text.titleLarge!.copyWith(
                fontSize: 21,
                fontWeight: FontWeight.w500,
              )
            : context.text.bodyLarge!.copyWith(
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
      ),
    );
    if (!asks) return bubble;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const Buddy(),
        const SizedBox(width: 10),
        Expanded(child: bubble),
      ],
    );
  }
}

/// Why the right answer is right, why each other option is wrong, and where it
/// is in the syllabus.
class ExplanationPanel extends StatelessWidget {
  const ExplanationPanel({
    super.key,
    required this.question,
    required this.order,
    this.chosen,
    this.focusNode,
  });
  final Question question;
  final List<String> order;
  final String? chosen;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final right = chosen == question.correct;
    final letter = 'ABCD'[order.indexOf(question.correct)];
    final headline = chosen == null
        ? 'Not answered. The answer is $letter.'
        : right
        ? 'Correct'
        : 'Not quite. The answer is $letter.';
    final color = right ? context.c.correct : context.c.wrong;
    return Focus(
      focusNode: focusNode,
      child: Semantics(
        container: true,
        child: Panel(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: context.calm ? null : context.c.tint(color),
                padding: EdgeInsets.fromLTRB(
                  context.calm ? 0 : 16,
                  context.calm ? 16 : 12,
                  16,
                  context.calm ? 0 : 12,
                ),
                child: Semantics(
                  liveRegion: true,
                  child: Row(
                    children: [
                      Icon(
                        right ? Icons.check_circle : Icons.cancel,
                        color: color,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          headline,
                          style: context.text.titleSmall!.copyWith(
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  context.calm ? 0 : 16,
                  context.calm ? 8 : 14,
                  context.calm ? 0 : 16,
                  8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MdText(question.explanation),
                    const SizedBox(height: 16),
                    Text(
                      'Why the others are wrong',
                      style: context.text.titleSmall,
                    ),
                    for (final (i, id) in order.indexed)
                      if (id != question.correct)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 24,
                                child: Text(
                                  'ABCD'[i],
                                  style: context.text.titleSmall,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  question.option(id).whyWrong ?? '',
                                  style: context.text.bodyMedium!.copyWith(
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    const SizedBox(height: 14),
                    Text(question.reference, style: context.text.bodySmall),
                    const SizedBox(height: 4),
                    if (AppScope.read(context).lessons.explainerFor(question)
                        case final e? when !right)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: FilledButton.icon(
                          onPressed: () => push<void>(
                            context,
                            ExplainerScreen(explainers: [e]),
                          ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Show me why'),
                        ),
                      ),
                    TextButton.icon(
                      onPressed: () => openLesson(context, question),
                      icon: const Icon(Icons.menu_book_outlined, size: 18),
                      label: const Text('Read this in the lesson'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
