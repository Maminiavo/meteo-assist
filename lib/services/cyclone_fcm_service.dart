import 'dart:async';
import 'dart:convert';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;
import 'notification_service.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

class CycloneBulletin {
  final bool active;
  final String id;
  final String title;
  final String name;
  final String alertLevel;
  final double lat;
  final double lon;
  final String updatedAt;

  const CycloneBulletin({
    required this.active,
    this.id = '',
    this.title = '',
    this.name = '',
    this.alertLevel = 'Green',
    this.lat = -18.9,
    this.lon = 47.5,
    this.updatedAt = '',
  });

  factory CycloneBulletin.fromJson(Map<String, dynamic> j) => CycloneBulletin(
    active: j['active'] == true,
    id: (j['id'] ?? '').toString(),
    title: (j['title'] ?? '').toString(),
    name: (j['name'] ?? '').toString(),
    alertLevel: (j['alertLevel'] ?? 'Green').toString(),
    lat: (j['lat'] as num?)?.toDouble() ?? -18.9,
    lon: (j['lon'] as num?)?.toDouble() ?? 47.5,
    updatedAt: (j['updatedAt'] ?? '').toString(),
  );
}

class CycloneFcmService {
  static String get workerBaseUrl => [
    'https:/',
    'meteo-relais.mada-meteo.workers.dev',
  ].join('/');

  static Future<void> initFcm() async {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    // Sans await : Firebase met l'abonnement en file d'attente si le téléphone est hors ligne
    unawaited(messaging.subscribeToTopic('cyclone_madagascar'));

    // Affichage en bannière quand l'application est ouverte
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final notif = message.notification;
      if (notif != null) {
        showInfo(notif.title ?? 'Bulletin Cyclonique', notif.body ?? '');
      }
    });
  }

  static Future<CycloneBulletin> fetchActiveCyclone() async {
    try {
      final r = await http
          .get(Uri.parse('$workerBaseUrl/cyclone'))
          .timeout(const Duration(seconds: 10));
      if (r.statusCode == 200) {
        return CycloneBulletin.fromJson(jsonDecode(r.body));
      }
    } catch (_) {}
    return const CycloneBulletin(active: false);
  }
}
