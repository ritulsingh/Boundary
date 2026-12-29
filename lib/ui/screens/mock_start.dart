import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../logic/models.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/tour.dart';
import 'lesson.dart';
import 'mock_exam.dart';
import 'about.dart';
import 'onboarding.dart';

class MockStartScreen extends StatefulWidget {
  const MockStartScreen({super.key});

  @override
  State<MockStartScreen> createState() => _MockStartScreenState();
}

class _MockStartScreenState extends State<MockStartScreen> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (AppScope.read(context).openMock != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final config = state.config;
    final open = state.openMock;
    if (open != null) {
      return PageBody(
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Exam in progress', style: context.text.titleMedium),
                const SizedBox(height: 6),
                Text(
                  '${open.answers.length} of ${open.questionIds.length} answered. '
                  '${clock(open.endsAt - state.now.millisecondsSinceEpoch)} left, and the clock is running.',
                  style: context.text.bodyMedium!.copyWith(
                    fontFeatures: tabular,
                  ),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: () => push<void>(context, const MockExamScreen()),
            child: const Text('Resume'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () async {
              if (await confirm(
                context,
                title: 'Abandon this exam?',
                message:
                    'It will not be scored, and your answers will not count.',
                action: 'Abandon',
                danger: true,
              )) {
                state.abandonMock();
              }
            },
            child: const Text('Abandon'),
          ),
        ],
      );
    }
    final settings = state.settings;
    return PageBody(
      children: [
        HeroSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              () {
                final facts = [
                  _Fact('${config.questionCount}', 'questions'),
                  _Fact('${config.minutesFor(settings.timeMode)}', 'minutes'),
                  _Fact('${config.passMark}', 'right to pass'),
                ];
                return context.calm
                    ? Column(children: facts)
                    : Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: 12,
                        runSpacing: 12,
                        children: facts,
                      );
              }(),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () {
                  state.startMock(settings.timeMode);
                  push<void>(context, const MockExamScreen());
                },
                child: const Text('Start exam'),
              ),
            ],
          ),
        ),
        const SectionTitle('Exam time'),
        ChoiceList<TimeMode>(
          value: settings.timeMode,
          options: {
            TimeMode.standard: '${config.durationMinutes} minutes',
            TimeMode.extended:
                '${config.extendedDurationMinutes} minutes (non-native language)',
          },
          onChanged: (v) =>
              state.updateSettings(settings.copyWith(timeMode: v)),
        ),
        const SectionTitle('Good to know'),
        const Tip(
          'mock',
          'Stuck on a question during the exam? Flag it, go on, and come back to it before you submit.',
        ),
        Panel(
          child: Column(
            children: [
              for (final (icon, rule) in const [
                (
                  Icons.timer_outlined,
                  'The clock never stops, even if you close the app',
                ),
                (
                  Icons.edit_outlined,
                  'Wrong answers cost no points, so answer everything',
                ),
                (
                  Icons.visibility_outlined,
                  'Results and explanations come at the end',
                ),
                (
                  Icons.balance,
                  'Chapters and difficulty are mixed like in the real exam',
                ),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Icon(icon, size: 22, color: context.c.primary),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(rule, style: context.text.labelMedium),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (state.lessons.guide('exam') case final guide?)
          LinkPanel(
            icon: Icons.tips_and_updates_outlined,
            title: guide.title,
            subtitle: 'Read this before your first mock',
            onTap: () => push<void>(context, GuideScreen(guide: guide)),
          ),
        if (config.sampleExamUrl.isNotEmpty) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => launchUrl(
              Uri.parse(config.sampleExamUrl),
              mode: LaunchMode.externalApplication,
            ),
            icon: const Icon(Icons.open_in_new, size: 18),
            label: const Text('Find the official sample exams on istqb.org'),
          ),
        ],
        const SizedBox(height: 16),
        Text(disclaimer, style: context.text.bodySmall!.copyWith(fontSize: 13)),
      ],
    );
  }
}

/// A number of the exam and what it counts.
class _Fact extends StatelessWidget {
  const _Fact(this.number, this.what);
  final String number, what;

  @override
  Widget build(BuildContext context) {
    final big = Text(
      number,
      style: context.text.displaySmall!.copyWith(
        fontSize: context.calm ? 54 : 42,
        height: 1.1,
        color: context.c.onHero,
        fontWeight: context.calm ? FontWeight.w500 : null,
      ),
    );
    if (context.calm) {
      return MergeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: context.c.line)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 84),
                child: big,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  what,
                  style: context.text.bodyLarge!.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          big,
          Text(
            what,
            style: context.text.labelMedium!.copyWith(
              color: context.c.onHeroMuted,
            ),
          ),
        ],
      ),
    );
  }
}
