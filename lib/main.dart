import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/garden_screen.dart';

void main() =>
    runApp(GardenApp(initialStoneId: Uri.base.queryParameters['stone']));

class GardenApp extends StatelessWidget {
  const GardenApp({super.key, this.initialStoneId});

  final String? initialStoneId;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xff20372a);
    return MaterialApp(
      title: 'Сад камней',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ru'),
      supportedLocales: const [Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: ink,
          primary: ink,
          onPrimary: const Color(0xfffaf8f0),
          surface: const Color(0xfffaf8f0),
          onSurface: ink,
          onSurfaceVariant: const Color(0xff4d5b4d),
          outlineVariant: const Color(0xffd9dccf),
        ),
        scaffoldBackgroundColor: const Color(0xfff4f1e7),
        fontFamily: 'PT Sans',
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
        ),
      ),
      home: GardenScreen(initialStoneId: initialStoneId),
    );
  }
}
