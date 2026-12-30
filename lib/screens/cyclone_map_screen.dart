import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/cyclone_fcm_service.dart';

class CycloneMapScreen extends StatefulWidget {
  const CycloneMapScreen({super.key});

  @override
  State<CycloneMapScreen> createState() => _CycloneMapScreenState();
}

class _CycloneMapScreenState extends State<CycloneMapScreen> {
  late Future<CycloneBulletin> _future;

  @override
  void initState() {
    super.initState();
    _future = CycloneFcmService.fetchActiveCyclone();
  }

  Color _alertColor(String level) {
    switch (level.toLowerCase()) {
      case 'red':
        return Colors.red.shade700;
      case 'orange':
        return Colors.orange.shade800;
      default:
        return Colors.green.shade700;
    }
  }

  @override
  Widget build(BuildContext context) {
    final osmUrl = [
      'https:/',
      'tile.openstreetmap.org',
      '{z}',
      '{x}',
      '{y}.png',
    ].join('/');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Suivi Cyclonique (GDACS)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() {
              _future = CycloneFcmService.fetchActiveCyclone();
            }),
          ),
        ],
      ),
      body: FutureBuilder<CycloneBulletin>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final bulletin = snap.data ?? const CycloneBulletin(active: false);
          final center = bulletin.active
              ? LatLng(bulletin.lat, bulletin.lon)
              : const LatLng(-18.8792, 47.5079); // Madagascar par défaut

          return Column(
            children: [
              // Bandeau d'information
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                color: bulletin.active
                    ? _alertColor(bulletin.alertLevel)
                    : Colors.blueGrey.shade700,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bulletin.active
                          ? '⚠️ ${bulletin.title} (Niveau : ${bulletin.alertLevel})'
                          : 'Aucun cyclone actif signalé près de Madagascar',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Source : GDACS / CMRS La Réunion. Consultez toujours les avis officiels de Météo Madagascar et du BNGRC.',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
              // Carte interactive
              Expanded(
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: bulletin.active ? 5.0 : 5.5,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: osmUrl,
                      userAgentPackageName: 'com.example.meteo_assist',
                    ),
                    if (bulletin.active)
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: center,
                            width: 48,
                            height: 48,
                            child: Icon(
                              Icons.cyclone,
                              color: _alertColor(bulletin.alertLevel),
                              size: 40,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
