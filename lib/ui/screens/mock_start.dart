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
          Text('Mock exam', style: context.text.headlineSmall),
          const SizedBox(height: 12),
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
        Text('Mock exam', style: context.text.headlineSmall),
        const SizedBox(height: 12),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final rule in [
                '${config.questionCount} questions, one right answer each',
                '${config.minutesFor(settings.timeMode)} minutes, and the clock never stops',
                '${config.passMark} correct answers to pass',
                'No points lost for wrong answers, so answer everything',
                'Results and explanations only at the end',
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 3,
                        height: 18,
                        margin: const EdgeInsets.only(top: 3, right: 12),
                        color: context.c.primary,
                      ),
                      Expanded(child: Text(rule)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Text(
          'Questions are drawn like the real exam: the same number per chapter, per group of learning objectives and per knowledge level.',
          style: context.text.bodySmall,
        ),
        const SizedBox(height: 12),
        const Tip(
          'mock',
          'Stuck on a question during the exam? Flag it, go on, and come back to it before you submit.',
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
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () {
            state.startMock(settings.timeMode);
            push<void>(context, const MockExamScreen());
          },
          child: const Text('Start exam'),
        ),
        const SizedBox(height: 12),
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
