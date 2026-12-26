import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'logic/app_state.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'services/hearing.dart';
import 'services/speech.dart';
import 'services/tutor.dart';
import 'theme.dart';

class ParlaApp extends StatelessWidget {
  const ParlaApp({
    super.key,
    required this.state,
    required this.speech,
    required this.hearing,
    this.tutorOverride,
  });

  final AppState state;
  final Speech speech;
  final Hearing hearing;
  final Tutor? tutorOverride;

  @override
  Widget build(BuildContext context) => AppScope(
    state: state,
    speech: speech,
    hearing: hearing,
    tutorOverride: tutorOverride,
    child: Builder(
      builder: (context) {
        final app = context.app;
        return MaterialApp(
          title: 'Parla',
          debugShowCheckedModeBanner: false,
          locale: const Locale('tr'),
          supportedLocales: const [Locale('tr')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: switch (app.appearance) {
            AppearanceMode.system => ThemeMode.system,
            AppearanceMode.light => ThemeMode.light,
            AppearanceMode.dark => ThemeMode.dark,
          },
          home: app.onboarded ? const HomeShell() : const OnboardingScreen(),
        );
      },
    ),
  );
}
