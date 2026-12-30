import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'cyclone_fcm_service.dart';

class UpdateService {
  // Numéro de version actuel de l'application (à incrémenter à chaque nouvelle release)
  static const String currentVersion = '1.0.2';

  static Future<void> checkForUpdate(BuildContext context) async {
    // La mise à jour APK ne concerne que l'application mobile Android
    if (kIsWeb) return;

    try {
      final url = '${CycloneFcmService.workerBaseUrl}/version';
      final resp = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 6));

      if (resp.statusCode != 200) return;

      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final latestVersion = (data['version'] ?? '').toString().trim();
      final notes = (data['nouveautes'] ?? 'Améliorations et corrections.').toString();
      final mandatory = data['obligatoire'] == true;

      if (latestVersion.isNotEmpty && _isNewer(latestVersion, currentVersion)) {
        if (!context.mounted) return;
        _showUpdateDialog(context, latestVersion, notes, mandatory);
      }
    } catch (_) {
      // Hors ligne ou délai dépassé : on ignore silencieusement sans gêner l'utilisateur
    }
  }

  /// Compare deux versions au format X.Y.Z (ex: 1.0.2 > 1.0.1)
  static bool _isNewer(String remote, String local) {
    final rParts = remote.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final lParts = local.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    for (int i = 0; i < 3; i++) {
      final r = i < rParts.length ? rParts[i] : 0;
      final l = i < lParts.length ? lParts[i] : 0;
      if (r > l) return true;
      if (r < l) return false;
    }
    return false;
  }

  static void _showUpdateDialog(
      BuildContext context,
      String version,
      String notes,
      bool mandatory,
      ) {
    showDialog(
      context: context,
      barrierDismissible: !mandatory,
      builder: (ctx) => PopScope(
        canPop: !mandatory,
        child: AlertDialog(
          title: Text('🚀 Mise à jour disponible (v$version)'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Une nouvelle version de Météo Assist est prête :',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(notes),
            ],
          ),
          actions: [
            if (!mandatory)
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Plus tard'),
              ),
            FilledButton.icon(
              icon: const Icon(Icons.download),
              label: const Text('Télécharger'),
              onPressed: () async {
                // Ouvre directement ta page web de téléchargement Cloudflare
                final pageUri = Uri.parse(CycloneFcmService.workerBaseUrl);
                await launchUrl(pageUri, mode: LaunchMode.externalApplication);
                if (!mandatory && ctx.mounted) {
                  Navigator.pop(ctx);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
