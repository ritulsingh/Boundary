import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../logic/drills/drill.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';

const disclaimer =
    'Boundary is an independent study aid. It is not affiliated with or endorsed by ISTQB®. '
    'ISTQB® is a registered trademark of the International Software Testing Qualifications Board.';

const _projectUrl = 'https://github.com/ritulsingh/Boundary';

/// Why the app exists, in the words of its maker. Shown on first launch and on
/// the About page.
class WhyIMadeThis extends StatelessWidget {
  const WhyIMadeThis({super.key});

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const IconBadge(Icons.favorite_outline),
        const SizedBox(height: 14),
        for (final (i, text) in const [
          'A friend of mine is going to take the CTFL exam. I made Boundary to help them pass.',
          'I wanted one place to learn the whole syllabus in easy words, practise it, and see when you are ready.',
          'My hope: if you study with this app, the real exam feels easy. Good luck!',
        ].indexed) ...[
          if (i > 0) const SizedBox(height: 12),
          Text(text, style: context.text.bodyLarge),
        ],
      ],
    ),
  );
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final config = state.config;
    final objectives = {
      for (final l in state.lessons.all)
        for (final s in l.sections) s.objective,
    }.length;
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: PageBody(
        children: [
          const SizedBox(height: 8),
          const Align(alignment: Alignment.centerLeft, child: Logo(size: 28)),
          const SectionTitle('Why I made this app'),
          const WhyIMadeThis(),
          const SectionTitle('What is inside'),
          _Facts([
            (
              Icons.menu_book_outlined,
              '${state.lessons.all.length} lessons for all $objectives learning objectives of the syllabus',
            ),
            (
              Icons.quiz_outlined,
              '${state.bank.questions.length} questions that explain every answer',
            ),
            (
              Icons.timer_outlined,
              'Mock exams with ${config.questionCount} questions, like the real one',
            ),
            (
              Icons.calculate_outlined,
              '${DrillType.values.length} kinds of calculation drills',
            ),
            (Icons.style_outlined, '${state.glossary.length} terms to learn'),
          ]),
          const SectionTitle('Good to know'),
          const _Facts([
            (
              Icons.fact_check_outlined,
              'The lessons and questions were written with the help of AI. No certified tester has checked them yet, so there may be mistakes. Use the official syllabus and sample exams too.',
            ),
            (
              Icons.lock_outline,
              'It works offline and needs no account. Your progress stays on this device. The Android app goes online only to get new versions of itself.',
            ),
          ]),
          LinkPanel(
            icon: Icons.flag_outlined,
            title: 'Found a mistake?',
            subtitle: 'Tell me on the project page on GitHub',
            onTap: () => launchUrl(
              Uri.parse(_projectUrl),
              mode: LaunchMode.externalApplication,
            ),
          ),
          const SizedBox(height: 8),
          Text(disclaimer, style: context.text.bodySmall),
          const SizedBox(height: 12),
          FutureBuilder(
            future: PackageInfo.fromPlatform(),
            builder: (_, info) => Text(
              'App ${info.data?.version ?? '–'}\n'
              'Questions ${state.bank.contentVersion}\n'
              'Syllabus CTFL v${state.bank.syllabusVersion}',
              style: context.text.bodySmall,
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => showLicensePage(
                context: context,
                applicationName: 'Boundary',
              ),
              child: const Text('Open-source licences'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Facts extends StatelessWidget {
  const _Facts(this.facts);
  final List<(IconData, String)> facts;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 2),
    child: Column(
      children: [
        for (final (icon, text) in facts)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 22, color: context.c.primary),
                const SizedBox(width: 14),
                Expanded(child: Text(text, style: context.text.bodyMedium)),
              ],
            ),
          ),
      ],
    ),
  );
}
