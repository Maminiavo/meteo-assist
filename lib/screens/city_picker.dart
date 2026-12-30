import 'package:material_ui/material_ui.dart';
import '../data/cities.dart';
import '../models/weather.dart';
import '../services/weather_service.dart';
import '../settings/strings.dart';

/// Feuille de sélection : renvoie un [City], ou la chaîne 'gps'.
class CityPicker extends StatefulWidget {
  final bool autofocus, allowGps;
  const CityPicker({super.key, this.autofocus = false, this.allowGps = true});
  @override
  State<CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends State<CityPicker> {
  final _service = WeatherService();
  String _q = '';
  bool _busy = false;
  List<City> _online = [];

  List<City> get _local {
    final q = _q.trim().toLowerCase();
    return kCities
        .where((c) =>
    c.name.toLowerCase().contains(q) || c.parent.toLowerCase().contains(q))
        .toList();
  }

  Future<void> _searchOnline() async {
    if (_q.trim().length < 2) return;
    setState(() => _busy = true);
    try {
      _online = await _service.searchCity(_q.trim());
    } catch (_) {
      _online = [];
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height * 0.75;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: h,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              autofocus: widget.autofocus,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: tr('search_hint'),
                  border: const OutlineInputBorder()),
              onChanged: (v) => setState(() {
                _q = v;
                _online = [];
              }),
              onSubmitted: (_) => _searchOnline(),
            ),
          ),
          if (widget.allowGps) ...[
            ListTile(
              leading: const Icon(Icons.my_location),
              title: Text(tr('my_position')),
              onTap: () => Navigator.pop(context, 'gps'),
            ),
            const Divider(height: 1),
          ],
          Expanded(
            child: ListView(children: [
              for (final c in _local)
                ListTile(
                    leading: Icon(c.parent.isEmpty
                        ? Icons.location_city
                        : Icons.holiday_village_outlined),
                    title: Text(c.name),
                    subtitle: c.parent.isEmpty ? null : Text(c.parent),
                    onTap: () => Navigator.pop(context, c)),
              if (_busy)
                const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator())),
              if (_online.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(tr('other_results'))),
              for (final c in _online)
                ListTile(
                    leading: const Icon(Icons.public),
                    title: Text(c.name),
                    subtitle:
                    Text(c.parent.isEmpty ? c.country : '${c.parent}, ${c.country}'),
                    onTap: () => Navigator.pop(context, c)),
              if (_q.trim().length >= 2 && _online.isEmpty && !_busy)
                ListTile(
                    leading: const Icon(Icons.travel_explore),
                    title: Text(tr('search_world', {'q': _q.trim()})),
                    onTap: _searchOnline),
            ]),
          ),
        ]),
      ),
    );
  }
}