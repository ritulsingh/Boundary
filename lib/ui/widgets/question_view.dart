import 'package:material_ui/material_ui.dart';

import '../../logic/models.dart';
import '../app_scope.dart';
import '../screens/explainer.dart';
import '../screens/lesson.dart';
import '../theme.dart';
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: MergeSemantics(
        child: Semantics(
          inMutuallyExclusiveGroup: true,
          checked: selected,
          enabled: onTap != null,
          child: Opacity(
            opacity: look == OptionLook.dimmed ? .6 : 1,
            child: Material(
              color: accent == null ? c.surface : c.tint(accent),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: accent ?? c.line,
                  width: accent == null ? 1 : 2,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                focusColor: c.primary.withValues(alpha: .16),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        constraints: const BoxConstraints(
                          minWidth: 30,
                          minHeight: 30,
                        ),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(color: accent ?? c.inkMuted),
                        ),
                        child: Text(
                          letter,
                          style: context.text.labelMedium!.copyWith(
                            fontWeight: FontWeight.w700,
                            color: accent == null ? c.inkMuted : c.bg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: MdText(
                                text,
                                style: context.text.bodyLarge,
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
                                        style: context.text.labelMedium!
                                            .copyWith(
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
                                  style: context.text.bodySmall!.copyWith(
                                    color: c.ink,
                                  ),
                                ),
                              ),
                          ],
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
      MdText(
        question.stem,
        style: context.text.bodyLarge!.copyWith(
          fontSize: 19,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 20),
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
                color: context.c.tint(color),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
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
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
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
