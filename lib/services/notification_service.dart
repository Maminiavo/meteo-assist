import 'dart:convert';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';
import '../models/weather.dart';
import '../settings/app_settings.dart';
import '../settings/strings.dart';
import 'weather_service.dart';

final _plugin = FlutterLocalNotificationsPlugin();

Future<void> _initPlugin() async {
  try {
    await _plugin.initialize(
        settings: const InitializationSettings(
            android: AndroidInitializationSettings('@drawable/ic_stat_meteo')));
  } catch (_) {
    // Icône de notification absente : on prend l'icône de l'application.
    await _plugin.initialize(
        settings: const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher')));
  }
}

NotificationDetails _details(String body, {bool urgent = false}) => NotificationDetails(
  android: AndroidNotificationDetails(
    urgent ? 'meteo_alertes' : 'meteo_info',
    urgent ? 'Alertes météo' : 'Météo du jour',
    channelDescription: 'Notifications météo',
    importance: urgent ? Importance.max : Importance.high,
    priority: Priority.high,
    styleInformation: BigTextStyleInformation(body),
  ),
);

Future<void> _show(int id, String title, String body, {bool urgent = false}) =>
    _plugin.show(
        id: id, title: title, body: body, notificationDetails: _details(body, urgent: urgent));

/// Notification immédiate (utilisée pour confirmer l'activation).
Future<void> showInfo(String title, String body) async {
  await _initPlugin();
  await _show(1, title, body);
}

/// Demande l'autorisation d'afficher des notifications (Android 13 et plus).
Future<bool> ensureNotificationPermission() async {
  final a = _plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  return await a?.requestNotificationsPermission() ?? true;
}

Future<void> _register() {
  final m = AppSettings.I.refreshMinutes < 15 ? 15 : AppSettings.I.refreshMinutes;
  return Workmanager().registerPeriodicTask(
    'meteo-check',
    'meteoCheck',
    frequency: Duration(minutes: m),
    constraints: Constraints(networkType: NetworkType.connected),
  );
}

/// À appeler quand la fréquence change dans les paramètres.
Future<void> rescheduleBackground() async {
  await Workmanager().cancelByUniqueName('meteo-check');
  await _register();
}

/// À appeler au démarrage : permission + actualisation en arrière-plan.
Future<void> setupNotifications() async {
  await _initPlugin();
  await ensureNotificationPermission();
  await Workmanager().initialize(callbackDispatcher);
  await _register();
}

/// Mémorise le dernier lieu affiché : c'est le lieu principal des notifications.
Future<void> saveLastCity(City c) async {
  final p = await SharedPreferences.getInstance();
  await p.setString('last_city', jsonEncode(c.toJson()));
}

// ---------------------------------------------------------------------------
// Notifications programmées à l'avance : l'alarme du système les affiche à
// l'heure prévue, même si l'application est fermée.
// Numéros : lieu principal 1001 à 1013 ; lieux surveillés 3000 + 100 x rang.
// ---------------------------------------------------------------------------

tz.TZDateTime _tz(DateTime local) {
  final u = local.toUtc();
  return tz.TZDateTime.utc(u.year, u.month, u.day, u.hour, u.minute, u.second);
}

String _fmt(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')} '
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

Future<void> _at(int id, DateTime when, String title, String body, List<String> log,
    {bool urgent = false}) async {
  await _plugin.zonedSchedule(
    id: id,
    title: title,
    body: body,
    scheduledDate: _tz(when),
    notificationDetails: _details(body, urgent: urgent),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
  );
  log.add('${_fmt(when)} : $title');
}

Future<void> _cancelPlace(int base) async {
  for (final k in [1, 2, 3, 11, 12, 13]) {
    await _plugin.cancel(id: base + k);
  }
}

Future<void> _planPlace(AppSettings s, SharedPreferences p, List<String> log, City city,
    Weather w, int base, {required bool main}) async {
  await _cancelPlace(base);
  if (!s.notifEnabled) return;
  final now = DateTime.now();
  final tag = main ? '' : ' · ${city.name}';

  // Résumé du matin : programmé pour chacun des 3 prochains jours (lieu principal)
  if (main && s.morning) {
    for (var i = 0; i < 3 && i < w.days.length; i++) {
      final d = w.days[i];
      final when = DateTime(d.date.year, d.date.month, d.date.day, s.morningHour, s.morningMinute);
      if (when.isBefore(now.add(const Duration(minutes: 1)))) continue;
      await _at(
        base + 1 + i,
        when,
        tr('n_morning_t', {'city': city.name}),
        tr('n_morning_day', {
          'label': Weather.dayLabel(d),
          'min': s.t(d.tMin),
          'max': s.t(d.tMax),
          'prob': d.rainProb,
        }),
        log,
      );
    }
  }

  // Événement prévu : on prévient 45 minutes avant, une seule fois par événement.
  Future<void> event(int id, DateTime at, String title, String body,
      {bool urgent = false, String? stamp}) async {
    if (at.isBefore(now.add(const Duration(minutes: 5)))) return;
    final key = 'sched_$id';
    final st = stamp ?? at.toIso8601String();
    var when = at.subtract(const Duration(minutes: 45));
    if (when.isBefore(now.add(const Duration(minutes: 1)))) {
      if (p.getString(key) == st) return; // déjà annoncé
      when = now.add(const Duration(minutes: 1));
    }
    if (!urgent && s.quiet && (when.hour >= 21 || when.hour < 6)) return; // heures calmes
    await p.setString(key, st);
    await _at(id, when, title, body, log, urgent: urgent);
  }

  final next48 = w.hours.take(48);
  if (s.alertRain) {
    final r = next48.where((h) => h.rainProb >= 60).firstOrNull;
    if (r != null) {
      await event(base + 11, r.time, tr('n_rain_t', {'city': city.name}),
          tr('n_rain', {'p': r.rainProb, 'when': tr('around', {'h': r.time.hour})}));
    }
  }
  if (s.alertStorm) {
    final st = next48.where((h) => h.stormy).firstOrNull;
    if (st != null) {
      await event(base + 12, st.time, tr('n_storm_t', {'city': city.name}),
          tr('n_storm', {'when': tr('around', {'h': st.time.hour})}),
          urgent: true);
    }
  }
  final hz = w.hazard;
  if (hz != null) {
    final allowed = switch (hz.kind) {
      'rain' => s.alertRain,
      'wind' => s.alertWind,
      _ => s.alertCyclone,
    };
    if (allowed) {
      final at = hz.when ?? now.add(const Duration(minutes: 10));
      final body = hz.when != null
          ? tr('n_hz_soon', {'what': hz.title, 'h': hz.when!.hour})
          : hz.text;
      final stamp = hz.when?.toIso8601String() ?? '${now.year}-${now.month}-${now.day}|${hz.title}';
      await event(base + 13, at, '${hz.title}$tag', body,
          urgent: hz.level == Level.alerte, stamp: stamp);
    }
  }
}

Future<Weather?> _forecastFor(City c, bool useNetwork) async {
  final svc = WeatherService();
  if (useNetwork) {
    try {
      return await svc.forecast(c, allowCache: false);
    } catch (_) {}
  }
  return svc.cached(c);
}

/// Reprogramme toutes les notifications (lieu principal et lieux surveillés).
/// [reload] : à utiliser seulement en arrière-plan (autre processus).
Future<void> refreshSchedules(
    {bool useNetwork = true, bool watchedOnly = false, bool reload = false}) async {
  final s = AppSettings.I;
  if (reload) await s.load(reload: true);
  await _initPlugin();
  final p = await SharedPreferences.getInstance();
  final log = <String>[];

  if (!s.notifEnabled) {
    await _cancelPlace(1000);
    for (var k = 0; k < 5; k++) {
      await _cancelPlace(3000 + 100 * k);
    }
    await p.setString('sched_log', 'Notifications désactivées');
    return;
  }

  City? mainCity;
  final raw = p.getString('last_city');
  if (raw != null) mainCity = City.fromJson(jsonDecode(raw));

  if (!watchedOnly && mainCity != null) {
    final w = await _forecastFor(mainCity, useNetwork);
    if (w != null) await _planPlace(s, p, log, mainCity, w, 1000, main: true);
  }
  for (var k = 0; k < 5; k++) {
    final base = 3000 + 100 * k;
    if (k >= s.watched.length) {
      await _cancelPlace(base);
      continue;
    }
    final c = s.watched[k];
    if (mainCity != null && c.name == mainCity.name && c.lat == mainCity.lat) {
      await _cancelPlace(base);
      continue;
    }
    final w = await _forecastFor(c, useNetwork);
    if (w != null) await _planPlace(s, p, log, c, w, base, main: false);
  }
  if (!watchedOnly) await p.setString('sched_log', log.join('\n'));
}

/// Après une mise à jour réussie du lieu affiché.
Future<void> planMain(City c, Weather w) async {
  try {
    final p = await SharedPreferences.getInstance();
    await _initPlugin();
    final log = <String>[];
    await _planPlace(AppSettings.I, p, log, c, w, 1000, main: true);
    await p.setString('sched_log', log.join('\n'));
  } catch (_) {}
}

Future<void> refreshWatchedSchedules() async {
  try {
    await refreshSchedules(watchedOnly: true);
  } catch (_) {}
}

/// Quand un réglage change : on reprogramme avec les prévisions déjà enregistrées.
Future<void> rescheduleFromCache() async {
  try {
    await refreshSchedules(useNetwork: false);
  } catch (_) {}
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    try {
      await refreshSchedules(reload: true);
    } catch (_) {}
    return true;
  });
}