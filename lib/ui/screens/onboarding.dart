import 'package:material_ui/material_ui.dart';

import '../../logic/dates.dart';
import '../../logic/models.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/style_picker.dart';
import 'about.dart';

/// First launch: why the app exists, how it works, then three settings that can
/// be skipped.
class Onboarding extends StatefulWidget {
  const Onboarding({super.key});

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  static const last = 5;
  int step = 0;

  void next() {
    if (step < last) {
      setState(() => step++);
    } else {
      finish();
    }
  }

  void finish() {
    final s = AppScope.read(context);
    s.updateSettings(
      s.settings.copyWith(
        onboardingDone: true,
        // Nothing new for someone who just started.
        tipsSeen: {...s.settings.tipsSeen, 'style'},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final settings = state.settings;
    final config = state.config;
    final (title, text, body) = switch (step) {
      0 => (
        'Why I made this app',
        'Welcome! Here is the short story before you start.',
        const WhyIMadeThis(),
      ),
      1 => (
        'How Boundary works',
        'Study for the CTFL v4.0 exam in four steps.',
        const _HowItWorks(),
      ),
      2 => (
        'Pick your style',
        'The lessons and questions are the same. You can change this in Settings any time.',
        const StylePicker(),
      ),
      3 => (
        'When is your exam?',
        'Your daily plan then fits all the lessons in on time. You can add the date later.',
        ExamDatePicker(settings: settings, onChanged: state.updateSettings),
      ),
      4 => (
        'How many questions a day?',
        '20 questions take about 20 minutes.',
        ChoiceList<int>(
          value: settings.dailyGoal,
          options: const {
            10: '10 questions',
            20: '20 questions',
            40: '40 questions',
          },
          onChanged: (v) =>
              state.updateSettings(settings.copyWith(dailyGoal: v)),
        ),
      ),
      _ => (
        'How much time will you have?',
        'You get 25% more time if you sit the exam in a language that is not your own.',
        ChoiceList<TimeMode>(
          value: settings.timeMode,
          options: {
            TimeMode.standard: '${config.durationMinutes} minutes (standard)',
            TimeMode.extended:
                '${config.extendedDurationMinutes} minutes (non-native language)',
          },
          onChanged: (v) =>
              state.updateSettings(settings.copyWith(timeMode: v)),
        ),
      ),
    };
    return Scaffold(
      body: SafeArea(
        child: PageBody(
          children: [
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Logo(size: 24),
                TextButton(onPressed: finish, child: const Text('Skip')),
              ],
            ),
            const SizedBox(height: 24),
            MasteryBar(
              value: (step + 1) / (last + 1),
              label: 'Step ${step + 1} of ${last + 1}',
            ),
            const SizedBox(height: 24),
            Semantics(
              header: true,
              child: Text(title, style: context.text.headlineSmall),
            ),
            const SizedBox(height: 8),
            Text(
              text,
              style: context.text.bodyMedium!.copyWith(
                color: context.c.inkMuted,
              ),
            ),
            const SizedBox(height: 20),
            body,
            const SizedBox(height: 28),
            if (step == 0)
              Text(
                'The lessons and questions were written with the help of AI and have not been checked by a certified tester yet. Use the official syllabus too.\n\n$disclaimer',
                style: context.text.bodySmall!.copyWith(fontSize: 13),
              ),
          ],
        ),
      ),
      bottomNavigationBar: ActionBar(
        children: [
          if (step > 0)
            OutlinedButton(
              onPressed: () => setState(() => step--),
              child: const Text('Back'),
            ),
          FilledButton(
            onPressed: next,
            child: Text(step < last ? 'Continue' : 'Show me around'),
          ),
        ],
      ),
    );
  }
}

/// The way of studying, one line per stage.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final config = state.config;
    final stages = [
      (
        Icons.menu_book_outlined,
        'Learn',
        'Read ${state.lessons.all.length} short lessons with pictures, examples and exam traps.',
      ),
      (
        Icons.quiz_outlined,
        'Practise',
        'Answer questions and see why each answer is right or wrong.',
      ),
      (
        Icons.replay,
        'Review',
        'Questions you miss come back later, until you know them.',
      ),
      (
        Icons.timer_outlined,
        'Take mock exams',
        '${config.questionCount} questions against the clock, ${config.passMark} to pass.',
      ),
    ];
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 2),
      child: Column(
        children: [
          for (final (icon, title, text) in stages)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: MergeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconBadge(icon),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: context.text.titleMedium),
                          Text(text, style: context.text.bodyMedium),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ExamDatePicker extends StatelessWidget {
  const ExamDatePicker({
    super.key,
    required this.settings,
    required this.onChanged,
  });
  final Settings settings;
  final ValueChanged<Settings> onChanged;

  @override
  Widget build(BuildContext context) {
    final date = settings.examDate;
    Future<void> pick() async {
      final now = AppScope.read(context).now;
      final current = date == null ? null : DateTime.parse(date);
      final picked = await showDatePicker(
        context: context,
        firstDate: startOfDay(now),
        lastDate: DateTime(now.year + 3),
        initialDate: current != null && !current.isBefore(startOfDay(now))
            ? current
            : startOfDay(now, 30),
      );
      if (picked != null) {
        onChanged(settings.copyWith(examDate: dayKey(picked)));
      }
    }

    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: [
        OutlinedButton.icon(
          onPressed: pick,
          icon: const Icon(Icons.event, size: 20),
          label: Text(date == null ? 'Pick a date' : formatDate(context, date)),
        ),
        date == null
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text('Not booked yet? That’s fine.'),
              )
            : TextButton(
                onPressed: () =>
                    onChanged(settings.copyWith(clearExamDate: true)),
                child: const Text('Clear date'),
              ),
      ],
    );
  }
}

String formatDate(BuildContext context, String day) =>
    MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(day));

/// A radio group of large rows.
class ChoiceList<T> extends StatelessWidget {
  const ChoiceList({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final e in options.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: MergeSemantics(
            child: Semantics(
              inMutuallyExclusiveGroup: true,
              checked: e.key == value,
              child: Material(
                color: e.key == value
                    ? context.c.tint(context.c.primary)
                    : context.c.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: e.key == value ? context.c.primary : context.c.line,
                    width: e.key == value ? 2 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => onChanged(e.key),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(e.value, style: context.text.bodyLarge),
                        ),
                        Icon(
                          e.key == value
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: e.key == value
                              ? context.c.primary
                              : context.c.inkMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
