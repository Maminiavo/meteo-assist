import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../data/cities.dart';
import '../models/weather.dart';
import '../settings/strings.dart';
import 'cache_service.dart';

class WeatherService {
  static const _timeout = Duration(seconds: 12);

  Future<List<City>> searchCity(String query) async {
    final uri = Uri.https('geocoding-api.open-meteo.com', '/v1/search',
        {'name': query, 'count': '8', 'language': 'fr'});
    final r = await http.get(uri).timeout(_timeout);
    if (r.statusCode != 200) throw Exception('Recherche impossible');
    final j = jsonDecode(r.body);
    return ((j['results'] ?? []) as List).map((e) => City.fromGeo(e)).toList();
  }

  /// Prévisions en ligne. Sans connexion, renvoie les prévisions enregistrées
  /// (Weather.cachedAt non nul). L'arrière-plan passe allowCache: false.
  Future<Weather> forecast(City c, {bool allowCache = true}) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '${c.lat}',
      'longitude': '${c.lon}',
      'current': 'temperature_2m,relative_humidity_2m,apparent_temperature,'
          'precipitation,weather_code,wind_speed_10m,wind_direction_10m,'
          'wind_gusts_10m,surface_pressure,is_day,cloud_cover',
      'hourly': 'temperature_2m,precipitation_probability,weather_code,visibility,'
          'wind_gusts_10m,precipitation,cape,cloud_cover',
      'daily': 'weather_code,temperature_2m_max,temperature_2m_min,'
          'precipitation_sum,precipitation_probability_max,uv_index_max,'
          'sunrise,sunset',
      'timezone': 'auto',
      'forecast_days': '7',
    });
    try {
      final r = await http.get(uri).timeout(_timeout);
      if (r.statusCode != 200) throw Exception('Prévisions indisponibles');
      final raw = jsonDecode(r.body) as Map<String, dynamic>;
      final w = Weather.fromJson(raw);
      WeatherCache.save(c, raw); // enregistrement sans attendre
      return w;
    } catch (_) {
      if (allowCache) {
        final cw = await cached(c);
        if (cw != null) return cw;
      }
      rethrow;
    }
  }

  /// Prévisions enregistrées pour ce lieu, ou null.
  Future<Weather?> cached(City c) async {
    final e = await WeatherCache.load(c);
    if (e == null) return null;
    try {
      return Weather.fromJson(e.data, cachedAt: e.at);
    } catch (_) {
      return null;
    }
  }

  /// Position GPS du téléphone, convertie en nom de lieu.
  /// Lève un message (String) lisible si la position est impossible.
  Future<City> currentCity() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw tr('gps_off');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      throw tr('gps_denied');
    }
    final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 15)));

    var name = 'Ma position';
    var parent = '';
    try {
      final uri = Uri.https('api.bigdatacloud.net', '/data/reverse-geocode-client', {
        'latitude': '${p.latitude}',
        'longitude': '${p.longitude}',
        'localityLanguage': 'fr',
      });
      final r = await http.get(uri).timeout(const Duration(seconds: 8));
      final j = jsonDecode(r.body);
      final loc = (j['locality'] ?? '') as String;
      final city = (j['city'] ?? '') as String;
      if (loc.isNotEmpty) {
        name = loc;
      } else if (city.isNotEmpty) {
        name = city;
      }
    } catch (_) {}

    // Sans internet : on prend le lieu connu le plus proche (moins de 28 km).
    if (name == 'Ma position') {
      City? best;
      var bd = 0.0;
      for (final k in kCities) {
        final dx = k.lat - p.latitude, dy = k.lon - p.longitude;
        final d = dx * dx + dy * dy;
        if (best == null || d < bd) {
          best = k;
          bd = d;
        }
      }
      if (best != null && bd < 0.0625) {
        name = best.name;
        parent = best.parent;
      }
    }
    return City(name, '', p.latitude, p.longitude, parent);
  }
}