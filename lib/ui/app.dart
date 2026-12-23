import 'package:material_ui/material_ui.dart';

import '../state/app_state.dart';
import 'app_scope.dart';
import 'screens/onboarding.dart';
import 'screens/shell.dart';
import 'theme.dart';

class BoundaryApp extends StatelessWidget {
  const BoundaryApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) => AppScope(
    state: state,
    child: Builder(
      builder: (context) {
        final settings = AppScope.of(context).settings;
        return MaterialApp(
          title: 'Boundary',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: switch (settings.theme) {
            'light' => ThemeMode.light,
            'dark' => ThemeMode.dark,
            _ => ThemeMode.system,
          },
          home: settings.onboardingDone ? const Shell() : const Onboarding(),
        );
      },
    ),
  );
}
