import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/weather.dart';
import 'strings.dart';

/// Réglages de l'application (enregistrés sur le téléphone).
/// L'arrière-plan tourne dans un autre "isolate" : il recharge les mêmes
/// réglages depuis SharedPreferences.
class AppSettings extends ChangeNotifier {
  static final AppSettings I = AppSettings();

  String tempUnit = 'c', windUnit = 'kmh', pressureUnit = 'hpa', rainUnit = 'mm', lang = 'fr';
  bool hour24 = true,
      notifEnabled = true,
      morning = true,
      alertRain = true,
      alertStorm = true,
      alertWind = true,
      alertCyclone = true,
      quiet = true,
      startupGps = true;
  int morningHour = 6, morningMinute = 30, refreshMinutes = 15;
  double textScale = 1.0;
  City defaultCity = const City('Antananarivo', 'Madagascar', -18.9137, 47.5361);
  List<City> watched = [];

  Map<String, dynamic> toJson() => {
    'tempUnit': tempUnit,
    'windUnit': windUnit,
    'pressureUnit': pressureUnit,
    'rainUnit': rainUnit,
    'lang': lang,
    'hour24': hour24,
    'notifEnabled': notifEnabled,
    'morning': morning,
    'alertRain': alertRain,
    'alertStorm': alertStorm,
    'alertWind': alertWind,
    'alertCyclone': alertCyclone,
    'quiet': quiet,
    'startupGps': startupGps,
    'morningHour': morningHour,
    'morningMinute': morningMinute,
    'refreshMinutes': refreshMinutes,
    'textScale': textScale,
    'defaultCity': defaultCity.toJson(),
    'watched': watched.map((c) => c.toJson()).toList(),
  };

  void _apply(Map<String, dynamic> j) {
    tempUnit = j['tempUnit'] ?? tempUnit;
    windUnit = j['windUnit'] ?? windUnit;
    pressureUnit = j['pressureUnit'] ?? pressureUnit;
    rainUnit = j['rainUnit'] ?? rainUnit;
    lang = j['lang'] ?? lang;
    hour24 = j['hour24'] ?? hour24;
    notifEnabled = j['notifEnabled'] ?? notifEnabled;
    morning = j['morning'] ?? morning;
    alertRain = j['alertRain'] ?? alertRain;
    alertStorm = j['alertStorm'] ?? alertStorm;
    alertWind = j['alertWind'] ?? alertWind;
    alertCyclone = j['alertCyclone'] ?? alertCyclone;
    quiet = j['quiet'] ?? quiet;
    startupGps = j['startupGps'] ?? startupGps;
    morningHour = j['morningHour'] ?? morningHour;
    morningMinute = j['morningMinute'] ?? morningMinute;
    refreshMinutes = j['refreshMinutes'] ?? refreshMinutes;
    textScale = (j['textScale'] as num?)?.toDouble() ?? textScale;
    final d = j['defaultCity'];
    if (d is Map) defaultCity = City.fromJson(Map<String, dynamic>.from(d));
    final w = j['watched'];
    if (w is List) {
      watched = w.map((e) => City.fromJson(Map<String, dynamic>.from(e))).toList();
    }
  }

  Future<void> load({bool reload = false}) async {
    final p = await SharedPreferences.getInstance();
    if (reload) await p.reload();
    final raw = p.getString('settings');
    if (raw != null) {
      try {
        _apply(jsonDecode(raw));
      } catch (_) {}
    } else {
      // première ouverture : langue du téléphone si l'application la propose
      final l = PlatformDispatcher.instance.locale.languageCode;
      if (l == 'en' || l == 'mg') lang = l;
    }
    notifyListeners();
  }

  /// Applique un changement, prévient l'interface et l'enregistre.
  Future<void> update(void Function() change) async {
    change();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString('settings', jsonEncode(toJson()));
  }

  /// Remet les réglages par défaut (garde les lieux surveillés).
  Future<void> reset() => update(() {
    final w = watched;
    _apply(AppSettings().toJson());
    watched = w;
  });

  /// Efface tout : réglages, lieux surveillés, dernier lieu.
  Future<void> clearAll() async {
    final p = await SharedPreferences.getInstance();
    await p.clear();
    _apply(AppSettings().toJson());
    watched = [];
    notifyListeners();
  }

  // ---- Formatage selon les unités choisies ----
  String get tUnit => tempUnit == 'f' ? '°F' : '°C';

  String t(double c) => '${(tempUnit == 'f' ? c * 9 / 5 + 32 : c).round()}°';

  String wind(double kmh) => switch (windUnit) {
    'ms' => '${(kmh / 3.6).round()} m/s',
    'kn' => '${(kmh / 1.852).round()} ${tr('u_kn')}',
    _ => '${kmh.round()} km/h',
  };

  String pressure(double hpa) =>
      pressureUnit == 'mmhg' ? '${(hpa * 0.750062).round()} mmHg' : '${hpa.round()} hPa';

  String rainAmt(double mm) => rainUnit == 'in'
      ? '${(mm / 25.4).toStringAsFixed(2)} in'
      : '${mm.toStringAsFixed(mm < 10 ? 1 : 0)} mm';

  String hm(DateTime d) {
    final m = d.minute.toString().padLeft(2, '0');
    if (hour24) return '${d.hour.toString().padLeft(2, '0')}:$m';
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  String hourLabel(DateTime d) {
    if (hour24) return '${d.hour} h';
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h ${d.hour < 12 ? 'AM' : 'PM'}';
  }
}