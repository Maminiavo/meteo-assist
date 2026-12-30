import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/weather.dart';

class CachedForecast {
  final Map<String, dynamic> data;
  final DateTime at;
  const CachedForecast(this.data, this.at);
}

/// Enregistre sur le téléphone les prévisions des 3 prochains jours
/// pour les 6 derniers lieux consultés, afin de les lire sans internet.
class WeatherCache {
  static const _max = 6;

  static Map<String, dynamic> _trim(Map<String, dynamic> raw) {
    Map<String, dynamic> cut(dynamic m, int n) => <String, dynamic>{
      for (final e in (m as Map).entries)
        e.key as String: e.value is List ? (e.value as List).take(n).toList() : e.value,
    };
    final out = Map<String, dynamic>.from(raw);
    out['hourly'] = cut(raw['hourly'], 72); // 3 jours x 24 h
    out['daily'] = cut(raw['daily'], 3);
    return out;
  }

  static Map<String, dynamic> _all(SharedPreferences p) {
    try {
      return Map<String, dynamic>.from(jsonDecode(p.getString('wcache') ?? '{}'));
    } catch (_) {
      return {};
    }
  }

  static Future<void> save(City c, Map<String, dynamic> raw) async {
    final p = await SharedPreferences.getInstance();
    final all = _all(p);
    all['${c.lat.toStringAsFixed(2)},${c.lon.toStringAsFixed(2)}'] = {
      'lat': c.lat,
      'lon': c.lon,
      'at': DateTime.now().toIso8601String(),
      'data': _trim(raw),
    };
    while (all.length > _max) {
      final oldest = all.entries
          .reduce((a, b) =>
      (a.value['at'] as String).compareTo(b.value['at'] as String) <= 0 ? a : b)
          .key;
      all.remove(oldest);
    }
    await p.setString('wcache', jsonEncode(all));
  }

  /// Retrouve le lieu enregistré le plus proche (moins de 10 km environ),
  /// pour tolérer les petites variations de position GPS.
  static Future<CachedForecast?> load(City c) async {
    final p = await SharedPreferences.getInstance();
    Map<String, dynamic>? best;
    var bd = 0.01; // (0,1 degré) au carré
    for (final v in _all(p).values) {
      final dx = (v['lat'] as num).toDouble() - c.lat;
      final dy = (v['lon'] as num).toDouble() - c.lon;
      final d = dx * dx + dy * dy;
      if (d < bd) {
        bd = d;
        best = Map<String, dynamic>.from(v);
      }
    }
    if (best == null) return null;
    return CachedForecast(
        Map<String, dynamic>.from(best['data']), DateTime.parse(best['at']));
  }
}