import 'package:material_ui/material_ui.dart';
import '../settings/app_settings.dart';
import '../settings/strings.dart';

enum Level { ok, vigilance, alerte }

class Advice {
  final Level level;
  final String text;
  const Advice(this.level, this.text);
}

/// Risque météo prévu dans les 72 prochaines heures (vent, pluie).
/// kind : 'wind', 'cyclone' ou 'rain'.
class Hazard {
  final Level level;
  final String kind, title, text;
  final DateTime? when; // moment prévu de l'événement, s'il est connu
  const Hazard(this.level, this.kind, this.title, this.text, [this.when]);
}

class City {
  final String name, country, parent;
  final double lat, lon;
  const City(this.name, this.country, this.lat, this.lon, [this.parent = '']);

  factory City.fromGeo(Map<String, dynamic> j) => City(
    j['name'],
    j['country'] ?? '',
    (j['latitude'] as num).toDouble(),
    (j['longitude'] as num).toDouble(),
    (j['admin1'] ?? '') as String,
  );

  factory City.fromJson(Map<String, dynamic> j) =>
      City(j['name'], j['country'], j['lat'], j['lon'], j['parent'] ?? '');

  Map<String, dynamic> toJson() => {
    'name': name,
    'country': country,
    'lat': lat,
    'lon': lon,
    'parent': parent
  };
}

class HourForecast {
  final DateTime time;
  final double temp, gust, rainMm, cape;
  final int code, rainProb;
  const HourForecast(
      this.time, this.temp, this.code, this.rainProb, this.gust, this.rainMm, [this.cape = 0]);

  /// Orage annoncé par le modèle, ou forte pluie dans une atmosphère très instable (CAPE).
  bool get stormy => code >= 95 || (cape >= 1500 && (code == 65 || code == 82));
}

class DayForecast {
  final DateTime date;
  final int code, rainProb;
  final double tMax, tMin, rain;
  const DayForecast(
      this.date, this.code, this.tMax, this.tMin, this.rain, this.rainProb);
}

String whenLabel(DateTime t) {
  final now = DateTime.now();
  final diff = DateTime(t.year, t.month, t.day)
      .difference(DateTime(now.year, now.month, now.day))
      .inDays;
  final day = diff == 0
      ? tr('today_lc')
      : diff == 1
      ? tr('tomorrow_lc')
      : tr('dl${t.weekday}');
  return '$day ${tr('around', {'h': t.hour})}';
}

class Weather {
  final double temp, feels, humidity, wind, gust, pressure, visibilityKm, uv, rain;
  final int code, windDir;
  final bool isDay;
  final DateTime sunrise, sunset, updated;
  final List<HourForecast> hours; // jusqu'à 72 h
  final List<DayForecast> days;
  final double cloud; // nébulosité en %, -1 si inconnue
  final DateTime? cachedAt; // non nul = prévisions enregistrées (hors connexion)

  const Weather({
    required this.temp,
    required this.feels,
    required this.humidity,
    required this.wind,
    required this.gust,
    required this.pressure,
    required this.visibilityKm,
    required this.uv,
    required this.rain,
    required this.code,
    required this.windDir,
    required this.isDay,
    required this.sunrise,
    required this.sunset,
    required this.updated,
    required this.hours,
    required this.days,
    this.cloud = -1,
    this.cachedAt,
  });

  factory Weather.fromJson(Map<String, dynamic> j, {DateTime? cachedAt}) {
    final c = j['current'];
    final d = j['daily'];
    final h = j['hourly'];
    double n(dynamic v) => (v as num?)?.toDouble() ?? 0;
    int i0(dynamic v) => (v as num?)?.toInt() ?? 0;
    String two(int v) => v.toString().padLeft(2, '0');
    double capeAt(int i) {
      final a = h['cape'] as List?; // absent des anciennes copies enregistrées
      return a == null || i >= a.length ? 0.0 : n(a[i]);
    }
    double cloudAt(int i) {
      final a = h['cloud_cover'] as List?;
      return a == null || i >= a.length || a[i] == null ? -1.0 : n(a[i]);
    }
    final now = DateTime.now();
    final live = cachedAt == null;

    // Données enregistrées : on repart de l'heure actuelle du téléphone.
    final ht = h['time'] as List;
    final nowKey = live
        ? (c['time'] as String).substring(0, 13)
        : '${now.year}-${two(now.month)}-${two(now.day)}T${two(now.hour)}';
    var start = ht.indexWhere((t) => (t as String).startsWith(nowKey));
    if (start < 0) start = 0;
    final end = start + 72 > ht.length ? ht.length : start + 72;

    final dt = d['time'] as List;
    var d0 = 0;
    if (!live) {
      final today = '${now.year}-${two(now.month)}-${two(now.day)}';
      d0 = dt.indexWhere((t) => (t as String).compareTo(today) >= 0);
      if (d0 < 0) d0 = 0;
    }
    final sunrise = DateTime.parse(d['sunrise'][d0]);
    final sunset = DateTime.parse(d['sunset'][d0]);

    return Weather(
      temp: n(live ? c['temperature_2m'] : h['temperature_2m'][start]),
      feels: n(c['apparent_temperature']),
      humidity: n(c['relative_humidity_2m']),
      wind: n(c['wind_speed_10m']),
      gust: n(live ? c['wind_gusts_10m'] : h['wind_gusts_10m'][start]),
      pressure: n(c['surface_pressure']),
      visibilityKm: n(h['visibility'][start]) / 1000,
      uv: n(d['uv_index_max'][d0]),
      rain: n(live ? c['precipitation'] : h['precipitation'][start]),
      code: i0(live ? c['weather_code'] : h['weather_code'][start]),
      windDir: i0(c['wind_direction_10m']),
      isDay: live ? i0(c['is_day']) == 1 : now.isAfter(sunrise) && now.isBefore(sunset),
      cloud: live ? ((c['cloud_cover'] as num?)?.toDouble() ?? -1) : cloudAt(start),
      sunrise: sunrise,
      sunset: sunset,
      updated: cachedAt ?? now,
      cachedAt: cachedAt,
      hours: [
        for (var i = start; i < end; i++)
          HourForecast(
              DateTime.parse(ht[i]),
              n(h['temperature_2m'][i]),
              i0(h['weather_code'][i]),
              i0(h['precipitation_probability'][i]),
              n(h['wind_gusts_10m'][i]),
              n(h['precipitation'][i]),
              capeAt(i)),
      ],
      days: [
        for (var i = d0; i < dt.length; i++)
          DayForecast(
              DateTime.parse(dt[i]),
              i0(d['weather_code'][i]),
              n(d['temperature_2m_max'][i]),
              n(d['temperature_2m_min'][i]),
              n(d['precipitation_sum'][i]),
              i0(d['precipitation_probability_max'][i])),
      ],
    );
  }

  double get tMax => days.first.tMax;
  double get tMin => days.first.tMin;
  double get capeNow => hours.isEmpty ? 0 : hours.first.cape;
  int get pop => hours.isEmpty ? 0 : hours.first.rainProb;
  double get rainNow => hours.isEmpty ? rain : (rain > hours.first.rainMm ? rain : hours.first.rainMm);

  /// Famille de ciel actuelle (voir [skyKeyFor]) ; le texte est tr('c_<clé>').
  String get skyKey => skyKeyFor(
    code: code,
    pop: pop,
    cloud: cloud,
    rainMm: rainNow,
    cape: capeNow,
    wind: wind,
    gust: gust,
    visKm: visibilityKm,
    humidity: humidity,
    isDay: isDay,
  );

  String get label => tr('c_$skyKey');
  bool get isStorm => _stormKeys.contains(skyKey);
  bool get showSun => skyKey == 'sunny' || skyKey == 'mostly_sunny';
  IconData get icon => skyIcon(skyKey);
  int get effectCode => effectCodeFor(skyKey);

  static const _stormKeys = {
    'thunder', 'thunder_h', 'thunder_scattered', 'thunder_isolated', 'thundershower', 'thunder_rain_l',
  };

  /// Choisit le ciel à afficher, comme les grandes applications météo.
  /// - code : code météo OMM (WMO) du modèle ;
  /// - pop : probabilité de précipitation (%), avec le vocabulaire du NWS :
  ///   20 % faible risque, 30 à 50 % risque / épars, 60 à 70 % probable / nombreux ;
  /// - cloud : nébulosité (%), convertie en huitièmes (oktas) ;
  /// - rainMm : pluie de l'heure ; faible < 2,5 mm/h, modérée jusqu'à 7,6 mm/h,
  ///   forte au-delà (violente > 50 mm/h) ;
  /// - cape : énergie convective (J/kg), instable à partir de 1500 (seuil indicatif).
  static String skyKeyFor({
    required int code,
    int pop = 0,
    double cloud = -1,
    double rainMm = -1,
    double cape = 0,
    double wind = 0,
    double gust = 0,
    double visKm = 99,
    double humidity = 0,
    bool isDay = true,
  }) {
    final windy = wind >= 40 || gust >= 65; // vent fort : 6 Beaufort et plus
    final unstable = cape >= 1500;
    final rainCode = (code >= 51 && code <= 67) || (code >= 80 && code <= 82);

    // 1. Orages
    if (code >= 96) return 'thunder_h'; // avec grêle
    if (code == 95) return pop >= 60 ? 'thunder' : pop >= 30 ? 'thunder_scattered' : 'thunder_isolated';
    if (rainCode && unstable) {
      if (code == 65 || code == 82) return 'thunder';
      if (code == 61 || code == 80 || code <= 57) return 'thunder_rain_l';
      return 'thundershower';
    }

    // 2. Pluie et averses (la bruine est classée en pluie faible)
    if (rainCode) {
      if (windy) return 'wind_rain';
      if (code >= 80) {
        if (pop < 30) return 'chance_showers';
        if (pop < 60) return 'scattered_showers';
        return code == 80 ? 'showers_l' : code == 81 ? 'showers' : 'showers_h';
      }
      if (code <= 57 || code == 61) return 'rain_l';
      final known = rainMm >= 0;
      if (code == 63) return known && rainMm < 2.5 ? 'rain_lm' : 'rain';
      if (code == 65) return known && rainMm < 7.6 ? 'rain_mh' : 'rain_h';
      return 'rain'; // pluie verglaçante (66, 67)
    }

    // 3. Visibilité réduite
    if (code == 45 || code == 48 || visKm < 1) return 'fog';
    if (visKm < 5) return 'mist';

    // 4. Neige
    if ((code >= 71 && code <= 77) || code == 85 || code == 86) return 'snow';

    // 5. Vent par temps sec
    if (windy) return 'windy';

    // 6. Ciel sec mais pluie ou orage possibles
    if (unstable && pop >= 30) return 'thunder_chance';
    if (pop >= 60) return 'probable_showers';
    if (pop >= 30) return 'chance_showers';

    // 7. Nébulosité en huitièmes
    final oktas = cloud >= 0
        ? (cloud / 12.5).round()
        : (code == 0 ? 0 : code == 1 ? 2 : code == 2 ? 4 : 8);
    if (oktas == 0) return isDay ? 'sunny' : 'clear_night';
    if (oktas <= 2) return isDay ? 'mostly_sunny' : 'mostly_clear_night';
    if (oktas <= 5) return 'partly';
    if (oktas == 6) return 'mostly_cloudy';
    return 'cloudy';
  }

  static IconData skyIcon(String key) {
    if (key.startsWith('thunder')) return Icons.thunderstorm;
    switch (key) {
      case 'sunny':
      case 'mostly_sunny':
        return Icons.wb_sunny;
      case 'clear_night':
      case 'mostly_clear_night':
        return Icons.nightlight_round;
      case 'partly':
        return Icons.cloud_queue;
      case 'mostly_cloudy':
      case 'cloudy':
        return Icons.cloud;
      case 'fog':
      case 'mist':
        return Icons.foggy;
      case 'windy':
      case 'wind_rain':
        return Icons.air;
      case 'snow':
        return Icons.ac_unit;
      case 'showers':
      case 'showers_h':
      case 'scattered_showers':
        return Icons.umbrella;
      default:
        return Icons.water_drop;
    }
  }

  /// Code utilisé par l'animation de pluie : 95 orage, 82 forte, 63 pluie, 53 faible.
  static int effectCodeFor(String key) {
    if (key.startsWith('thunder') && key != 'thunder_chance') return 95;
    switch (key) {
      case 'rain_h':
      case 'rain_mh':
      case 'showers_h':
        return 82;
      case 'rain':
      case 'rain_lm':
      case 'showers':
      case 'wind_rain':
        return 63;
      case 'rain_l':
      case 'showers_l':
      case 'scattered_showers':
        return 53;
      default:
        return 3;
    }
  }

  /// Ciel d'une journée ou d'un code météo (sans nébulosité ni intensité connues).
  static String labelFor(int code, {int pop = 0, double cape = 0, bool isDay = true}) =>
      tr('c_${skyKeyFor(code: code, pop: pop, cape: cape, isDay: isDay)}');

  static String dayLabel(DayForecast d) => labelFor(d.code, pop: d.rainProb);

  static IconData iconFor(int code, [bool day = true]) {
    if (code == 0) return day ? Icons.wb_sunny : Icons.nightlight_round;
    if (code <= 2) return Icons.cloud_queue;
    if (code == 3) return Icons.cloud;
    if (code <= 48) return Icons.foggy;
    if (code <= 67) return Icons.water_drop;
    if (code <= 77) return Icons.ac_unit;
    if (code <= 82) return Icons.umbrella;
    return Icons.thunderstorm;
  }

  String get windDirLabel {
    const p = ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
    return p[((windDir + 22.5) / 45).floor() % 8];
  }

  String get uvLabel {
    if (uv < 3) return tr('uv_low');
    if (uv < 6) return tr('uv_mod');
    if (uv < 8) return tr('uv_high');
    if (uv < 11) return tr('uv_vhigh');
    return tr('uv_ext');
  }

  /// Risque vent / pluie sur 72 h. Seuils indicatifs calculés depuis le
  /// modèle de prévision : ce ne sont PAS des avis officiels.
  Hazard? get hazard {
    if (hours.isEmpty) return null;
    final s = AppSettings.I;
    var top = hours.first;
    for (final h in hours) {
      if (h.gust > top.gust) top = h;
    }
    double sum(int a, int b) =>
        hours.skip(a).take(b - a).fold(0.0, (x, h) => x + h.rainMm);
    final r24 = [sum(0, 24), sum(24, 48), sum(48, 72)].reduce((a, b) => a > b ? a : b);
    final p = {'g': s.wind(top.gust), 'when': whenLabel(top.time), 'r': s.rainAmt(r24)};

    Hazard? windH;
    if (top.gust >= 118) {
      windH = Hazard(Level.alerte, 'cyclone', tr('hz_cyc_t'), tr('hz_cyc', p), top.time);
    } else if (top.gust >= 89) {
      windH = Hazard(Level.alerte, 'cyclone', tr('hz_storm_t'), tr('hz_storm', p), top.time);
    } else if (top.gust >= 63) {
      windH = Hazard(Level.vigilance, 'wind', tr('hz_wind_t'), tr('hz_wind', p), top.time);
    }

    Hazard? rainH;
    if (r24 >= 100) {
      rainH = Hazard(Level.alerte, 'rain', tr('hz_torr_t'), tr('hz_torr', p));
    } else if (r24 >= 50) {
      rainH = Hazard(Level.vigilance, 'rain', tr('hz_rain_t'), tr('hz_rain', p));
    }

    // Averse très forte sur une seule heure, même si le cumul de 24 h reste modeste
    final burst = hours.take(12).fold<HourForecast?>(null, (m, h) => m == null || h.rainMm > m.rainMm ? h : m);
    if (burst != null && burst.rainMm >= 10) {
      final pb = {'r': s.rainAmt(burst.rainMm), 'when': whenLabel(burst.time)};
      final burstH = burst.rainMm >= 25
          ? Hazard(Level.alerte, 'rain', tr('hz_burst2_t'), tr('hz_burst', pb), burst.time)
          : Hazard(Level.vigilance, 'rain', tr('hz_burst_t'), tr('hz_burst', pb), burst.time);
      if (rainH == null || burstH.level.index >= rainH.level.index) rainH = burstH;
    }

    if (windH != null && (rainH == null || windH.level.index >= rainH.level.index)) {
      return windH;
    }
    return rainH;
  }

  /// Conseil sur les conditions actuelles.
  Advice get advice {
    final next = hours.take(12).map((e) => e.rainProb);
    final maxProb = next.isEmpty ? 0 : next.reduce((a, b) => a > b ? a : b);
    if (code >= 95 || isStorm || wind >= 60 || gust >= 90) {
      return Advice(Level.alerte, tr('adv_storm'));
    }
    if (maxProb >= 70 || rain >= 5) return Advice(Level.vigilance, tr('adv_rain'));
    if (temp >= 32 || feels >= 35) return Advice(Level.vigilance, tr('adv_heat'));
    if (uv >= 8) return Advice(Level.vigilance, tr('adv_uv'));
    return Advice(Level.ok, tr('adv_ok'));
  }
}