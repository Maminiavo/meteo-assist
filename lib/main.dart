import 'dart:async';
import 'dart:ui' show PlatformDispatcher;
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/home_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/cyclone_fcm_service.dart';
import 'services/notification_service.dart';
import 'settings/app_settings.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.I.load();
  // La présentation ne s'affiche qu'à la toute première ouverture.
  final prefs = await SharedPreferences.getInstance();
  final showIntro = !(prefs.getBool('intro_seen') ?? false);

  // Démarre l'interface immédiatement (100 % fonctionnel en mode avion)
  runApp(MeteoApp(showIntro: showIntro));

  // Initialise Firebase et les notifications en arrière-plan sans bloquer l'écran
  if (!kIsWeb) {
    unawaited(_initBackgroundServices());
  }
}

Future<void> _initBackgroundServices() async {
  try {
    await CycloneFcmService.initFcm().timeout(const Duration(seconds: 5));
    // Active Crashlytics une fois Firebase initialisé
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (_) {
    // Hors ligne : Firebase se synchronisera automatiquement dès le retour d'Internet.
  }
  try {
    await setupNotifications();
  } catch (_) {}
}

class MeteoApp extends StatelessWidget {
  final bool showIntro;
  const MeteoApp({super.key, required this.showIntro});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppSettings.I,
    builder: (context, _) => MaterialApp(
      title: 'Météo Assist',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(AppSettings.I.textScale)),
        child: child!,
      ),
      home: showIntro ? const WelcomeScreen() : const HomeScreen(),
    ),
  );
}
