import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/progress.dart';
import '../../logic/models.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'onboarding.dart';

Future<void> exportProgress(BuildContext context) async {
  final state = AppScope.read(context);
  final box = context.findRenderObject() as RenderBox?;
  try {
    final file = XFile.fromData(
      utf8.encode(state.exportJson()),
      mimeType: 'application/json',
      name: state.exportFileName,
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [file],
        fileNameOverrides: [state.exportFileName],
        // iPad needs an anchor for the share sheet.
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  } catch (_) {
    if (context.mounted) toast(context, 'Could not export. Try again.');
  }
}

Future<void> importProgress(BuildContext context) async {
  final state = AppScope.read(context);
  final ProgressData incoming;
  try {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Boundary backup',
          extensions: ['json'],
          mimeTypes: ['application/json'],
          uniformTypeIdentifiers: ['public.json'],
        ),
      ],
    );
    if (file == null) return;
    final Object? json;
    try {
      json = jsonDecode(await file.readAsString());
    } on FormatException {
      throw const ImportException(
        'This file is not a Boundary backup. Nothing was changed.',
      );
    }
    incoming = parseExport(json);
  } on ImportException catch (e) {
    if (context.mounted) toast(context, e.message);
    return;
  } catch (_) {
    if (context.mounted) {
      toast(context, 'Could not read this file. Nothing was changed.');
    }
    return;
  }
  if (!context.mounted) return;
  final times = [for (final e in incoming.events.values) e.at]..sort();
  String day(int ms) =>
      MaterialLocalizations.of(context)
          .formatMediumDate(DateTime.fromMillisecondsSinceEpoch(ms));
  final range = times.isEmpty
      ? ''
      : ' from ${day(times.first)} to ${day(times.last)}';
  final answers = incoming.events.values.where((e) => e.chosen != null).length;
  final scored = incoming.mocks.values.where((m) => m.isScored).length;
  final merge = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Import progress'),
      content: Text(
        'This backup has ${plural(answers, 'answer')} and ${plural(scored, 'mock exam')}$range.\n\n'
        'Merge adds it to what is on this device. Replace deletes what is here first.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: context.c.wrong),
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Replace'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Merge'),
        ),
      ],
    ),
  );
  if (merge == null) return;
  await state.importProgress(incoming, merge: merge);
  if (context.mounted) toast(context, 'Progress imported');
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final s = state.settings;
    final update = state.updateSettings;
    Widget choice<T>(
      String title,
      T value,
      Map<T, String> options,
      ValueChanged<T> onChanged,
    ) => Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.text.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in options.entries)
                ChoiceChip(
                  label: Text(e.value),
                  selected: e.key == value,
                  onSelected: (_) => onChanged(e.key),
                ),
            ],
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: PageBody(
        children: [
          Text('Exam date', style: context.text.titleSmall),
          const SizedBox(height: 8),
          ExamDatePicker(settings: s, onChanged: update),
          const SizedBox(height: 18),
          choice('Daily goal', s.dailyGoal, const {
            10: '10 questions',
            20: '20 questions',
            40: '40 questions',
          }, (v) => update(s.copyWith(dailyGoal: v))),
          choice('Exam time', s.timeMode, {
            TimeMode.standard: '${state.config.durationMinutes} min',
            TimeMode.extended:
                '${state.config.extendedDurationMinutes} min (non-native)',
          }, (v) => update(s.copyWith(timeMode: v))),
          choice('Theme', s.theme, const {
            'system': 'System',
            'light': 'Light',
            'dark': 'Dark',
          }, (v) => update(s.copyWith(theme: v))),
          choice('Show explanations', s.explanationsAlways, const {
            true: 'Always',
            false: 'Only when wrong',
          }, (v) => update(s.copyWith(explanationsAlways: v))),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Sound and vibration on answer'),
            value: s.soundAndHaptics,
            onChanged: (v) => update(s.copyWith(soundAndHaptics: v)),
          ),
          const SectionTitle('Your progress'),
          Text(
            'Everything stays on this device. Export a file to back it up or move it to another one.',
            style: context.text.bodySmall,
          ),
          const SizedBox(height: 12),
          Builder(
            builder: (context) => OutlinedButton(
              onPressed: () => exportProgress(context),
              child: const Text('Export progress'),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => importProgress(context),
            child: const Text('Import progress'),
          ),
          const SizedBox(height: 10),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.c.wrong),
            onPressed: () => _reset(context),
            child: const Text('Reset all progress'),
          ),
          const SectionTitle('About'),
          FutureBuilder(
            future: PackageInfo.fromPlatform(),
            builder: (_, info) => Text(
              'App ${info.data?.version ?? '–'}\n'
              'Questions ${state.bank.contentVersion}\n'
              'Syllabus CTFL v${state.bank.syllabusVersion}',
              style: context.text.bodySmall,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'No personal data leaves this device.',
            style: context.text.bodySmall,
          ),
          const SizedBox(height: 10),
          Text(disclaimer, style: context.text.bodySmall),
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

  Future<void> _reset(BuildContext context) async {
    final state = AppScope.read(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => const _ResetDialog(),
    );
    if (ok != true || !context.mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    await state.resetAll();
  }
}

class _ResetDialog extends StatefulWidget {
  const _ResetDialog();

  @override
  State<_ResetDialog> createState() => _ResetDialogState();
}

class _ResetDialogState extends State<_ResetDialog> {
  String typed = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Reset all progress?'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'This deletes every answer, mock exam, bookmark and setting on this device. It cannot be undone. Type RESET to confirm.',
        ),
        const SizedBox(height: 12),
        TextField(
          autocorrect: false,
          textCapitalization: TextCapitalization.characters,
          onChanged: (v) => setState(() => typed = v),
          decoration: const InputDecoration(labelText: 'RESET'),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: context.c.wrong,
          foregroundColor: context.c.bg,
        ),
        onPressed: typed.trim() == 'RESET'
            ? () => Navigator.pop(context, true)
            : null,
        child: const Text('Reset'),
      ),
    ],
  );
}
