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
        final style = settings.style == 'calm' ? AppStyle.calm : AppStyle.map;
        return MaterialApp(
          title: 'Boundary',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light, style),
          darkTheme: buildTheme(Brightness.dark, style),
          themeMode: switch (settings.theme) {
            'dark' => ThemeMode.dark,
            'auto' => ThemeMode.system,
            _ => ThemeMode.light,
          },
          home: settings.onboardingDone ? const Shell() : const Onboarding(),
        );
      },
    ),
  );
}
