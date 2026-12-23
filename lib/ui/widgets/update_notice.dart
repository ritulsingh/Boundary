import 'package:material_ui/material_ui.dart';

import '../../data/app_updater.dart';
import 'common.dart';

/// Where a new version of the app stands, on top of the Home screen.
class UpdateNotice extends StatelessWidget {
  const UpdateNotice(this.updater, {super.key});
  final AppUpdater updater;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: updater,
    builder: (context, _) {
      final version = updater.version;
      if (version == null) return const SizedBox.shrink();
      final (text, action, onAction) = switch (updater.phase) {
        UpdatePhase.available => (
          'Version $version is out. The download is about 40 MB.',
          'Download',
          updater.download,
        ),
        UpdatePhase.downloading => (
          'Downloading version $version: ${(updater.progress * 10).floor() * 10}%',
          null,
          null,
        ),
        UpdatePhase.ready => (
          'Version $version is ready. Installing it closes the app.',
          'Install',
          updater.install,
        ),
        UpdatePhase.failed => (
          'The update to version $version did not work.',
          'Try again',
          updater.download,
        ),
      };
      return Padding(
        padding: const EdgeInsets.fromLTRB(gutter, 8, gutter, 0),
        child: Notice(
          text,
          icon: Icons.system_update_outlined,
          action: action,
          onAction: onAction,
        ),
      );
    },
  );
}
