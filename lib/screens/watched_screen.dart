import 'package:material_ui/material_ui.dart';
import '../models/weather.dart';
import '../settings/app_settings.dart';
import '../settings/strings.dart';
import 'city_picker.dart';

class WatchedScreen extends StatelessWidget {
  const WatchedScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppSettings.I,
    builder: (context, _) {
      final s = AppSettings.I;
      return Scaffold(
        appBar: AppBar(title: Text(tr('watched_title'))),
        body: ListView(children: [
          Padding(
              padding: const EdgeInsets.all(16), child: Text(tr('watched_info'))),
          if (s.watched.isEmpty)
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(tr('watched_empty'))),
          for (final c in s.watched)
            ListTile(
              leading: const Icon(Icons.location_on_outlined),
              title: Text(c.name),
              subtitle: c.parent.isEmpty ? null : Text(c.parent),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => s.update(() => s.watched = s.watched
                    .where((x) => !(x.name == c.name && x.lat == c.lat))
                    .toList()),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton.icon(
              icon: const Icon(Icons.add_location_alt_outlined),
              label: Text(tr('watched_add')),
              onPressed: () async {
                if (s.watched.length >= 5) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(tr('watched_max'))));
                  return;
                }
                final r = await showModalBottomSheet<Object>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => const CityPicker(allowGps: false));
                if (r is City &&
                    !s.watched.any((x) => x.name == r.name && x.lat == r.lat)) {
                  s.update(() => s.watched = [...s.watched, r]);
                }
              },
            ),
          ),
        ]),
      );
    },
  );
}