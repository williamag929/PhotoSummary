import 'package:flutter/material.dart';

import 'app/theme.dart';

void main() => runApp(const ServiceVisitsApp());

class ServiceVisitsApp extends StatelessWidget {
  const ServiceVisitsApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Service Visits',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Builder(builder: (context) => Text('Hoy', style: Theme.of(context).textTheme.displayLarge)),
        ),
      ),
    ),
  );
}
