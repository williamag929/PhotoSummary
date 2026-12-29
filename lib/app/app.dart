import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import '../features/settings/settings_screen.dart';
import '../features/today/today_screen.dart';
import '../services/services.dart';
import 'theme.dart';

class ServiceVisitsApp extends StatelessWidget {
  const ServiceVisitsApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) => Provider.value(
    value: services,
    child: MaterialApp(
      title: 'Service Visits',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      supportedLocales: const [Locale('en'), Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: ListenableBuilder(
        listenable: services.settings,
        // The report needs a name and an address before the first visit.
        builder: (_, _) =>
            services.settings.isReady ? const TodayScreen() : const SettingsScreen(isFirst: true),
      ),
    ),
  );
}

Future<T?> goTo<T>(BuildContext context, Widget screen) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => screen));

void say(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text, style: const TextStyle(fontSize: 17))));
