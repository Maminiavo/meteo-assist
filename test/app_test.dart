import 'package:flutter_test/flutter_test.dart';
import 'package:meteo_assist/models/weather.dart';
import 'package:meteo_assist/settings/app_settings.dart';

// Prévision minimale : une rafale (première heure) et une pluie par heure au choix.
Weather prevision({double gust = 10, List<double> rain = const [0], int code = 1, double cape = 0}) => Weather(
  temp: 24,
  feels: 25,
  humidity: 70,
  wind: 10,
  gust: 20,
  pressure: 1010,
  visibilityKm: 10,
  uv: 5,
  rain: 0,
  code: code,
  windDir: 90,
  isDay: true,
  sunrise: DateTime(2026, 1, 1, 6),
  sunset: DateTime(2026, 1, 1, 18),
  updated: DateTime(2026, 1, 1),
  hours: [
    for (var i = 0; i < rain.length; i++)
      HourForecast(DateTime.now().add(Duration(hours: i + 1)), 24, code, 10, i == 0 ? gust : 10, rain[i], cape),
  ],
  days: const [],
);

void main() {
  group('Unités', () {
    test('température', () {
      final s = AppSettings();
      expect(s.t(20), '20°');
      s.tempUnit = 'f';
      expect(s.t(20), '68°');
    });

    test('vent', () {
      final s = AppSettings();
      expect(s.wind(36), '36 km/h');
      s.windUnit = 'ms';
      expect(s.wind(36), '10 m/s');
      s.windUnit = 'kn';
      expect(s.wind(18.52), '10 nds');
    });

    test('pression et pluie', () {
      final s = AppSettings();
      expect(s.pressure(1013), '1013 hPa');
      s.pressureUnit = 'mmhg';
      expect(s.pressure(1013), '760 mmHg');
      expect(s.rainAmt(25.4), '25 mm');
      s.rainUnit = 'in';
      expect(s.rainAmt(25.4), '1.00 in');
    });
  });

  group('Seuils d\'alerte', () {
    test('rafales faibles : aucun risque', () {
      expect(prevision(gust: 50).hazard, isNull);
    });

    test('à partir de 63 km/h : vigilance vent', () {
      final h = prevision(gust: 70).hazard!;
      expect(h.kind, 'wind');
      expect(h.level, Level.vigilance);
    });

    test('à partir de 89 km/h : tempête violente', () {
      final h = prevision(gust: 95).hazard!;
      expect(h.kind, 'cyclone');
      expect(h.level, Level.alerte);
    });

    test('à partir de 118 km/h : risque cyclonique', () {
      expect(prevision(gust: 125).hazard!.title, 'Risque cyclonique');
    });

    test('cumul sur 24 h : 60 mm vigilance, 120 mm alerte', () {
      expect(prevision(rain: List.filled(12, 5.0)).hazard!.level, Level.vigilance);
      expect(prevision(rain: List.filled(12, 10.0)).hazard!.level, Level.alerte);
    });

    test('pluie intense sur une heure : 10 mm vigilance, 25 mm alerte', () {
      final v = prevision(rain: [0, 12]).hazard!;
      expect(v.title, 'Pluie intense');
      expect(v.level, Level.vigilance);
      expect(prevision(rain: [30]).hazard!.level, Level.alerte);
    });
  });

  group('Ciel : normes et vocabulaire des applications météo', () {
    String k(double cloud, {bool day = true}) => Weather.skyKeyFor(code: 1, cloud: cloud, isDay: day);

    test('nébulosité en huitièmes (oktas)', () {
      expect(k(0), 'sunny');
      expect(k(0, day: false), 'clear_night');
      expect(k(20), 'mostly_sunny');
      expect(k(50), 'partly');
      expect(k(75), 'mostly_cloudy');
      expect(k(95), 'cloudy');
    });

    test('ciel sec : probabilité de pluie (vocabulaire NWS)', () {
      expect(Weather.skyKeyFor(code: 3, pop: 20, cloud: 90), 'cloudy');
      expect(Weather.skyKeyFor(code: 3, pop: 40, cloud: 90), 'chance_showers');
      expect(Weather.skyKeyFor(code: 3, pop: 70, cloud: 90), 'probable_showers');
    });

    test('pluie : famille et intensité (mm/h)', () {
      expect(Weather.skyKeyFor(code: 61), 'rain_l');
      expect(Weather.skyKeyFor(code: 53), 'rain_l'); // la bruine est classée en pluie faible
      expect(Weather.skyKeyFor(code: 63, rainMm: 1), 'rain_lm');
      expect(Weather.skyKeyFor(code: 63, rainMm: 4), 'rain');
      expect(Weather.skyKeyFor(code: 65, rainMm: 5), 'rain_mh');
      expect(Weather.skyKeyFor(code: 65, rainMm: 12), 'rain_h');
    });

    test('averses selon la probabilité', () {
      expect(Weather.skyKeyFor(code: 81, pop: 20), 'chance_showers');
      expect(Weather.skyKeyFor(code: 81, pop: 45), 'scattered_showers');
      expect(Weather.skyKeyFor(code: 80, pop: 80), 'showers_l');
      expect(Weather.skyKeyFor(code: 81, pop: 80), 'showers');
      expect(Weather.skyKeyFor(code: 82, pop: 80), 'showers_h');
    });

    test('orages', () {
      expect(Weather.skyKeyFor(code: 95, pop: 20), 'thunder_isolated');
      expect(Weather.skyKeyFor(code: 95, pop: 45), 'thunder_scattered');
      expect(Weather.skyKeyFor(code: 95, pop: 80), 'thunder');
      expect(Weather.skyKeyFor(code: 99, pop: 80), 'thunder_h');
      expect(Weather.skyKeyFor(code: 82, pop: 80, cape: 2000), 'thunder');
      expect(Weather.skyKeyFor(code: 81, pop: 80, cape: 2000), 'thundershower');
      expect(Weather.skyKeyFor(code: 2, pop: 50, cape: 2000), 'thunder_chance');
    });

    test('vent, brouillard et brume', () {
      expect(Weather.skyKeyFor(code: 1, wind: 45), 'windy');
      expect(Weather.skyKeyFor(code: 63, wind: 45), 'wind_rain');
      expect(Weather.skyKeyFor(code: 45), 'fog');
      expect(Weather.skyKeyFor(code: 2, visKm: 3), 'mist');
    });
  });
}