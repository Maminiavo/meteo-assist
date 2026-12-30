import 'package:material_ui/material_ui.dart';
import '../models/weather.dart';
import '../services/notification_service.dart';
import '../settings/app_settings.dart';
import '../settings/strings.dart';
import 'city_picker.dart';
import 'cyclone_guide_screen.dart';
import 'watched_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AppSettings.I,
    builder: (context, _) => _page(context),
  );

  Widget _section(BuildContext c, String title) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
    child: Text(title,
        style: Theme.of(c)
            .textTheme
            .titleSmall
            ?.copyWith(color: Theme.of(c).colorScheme.primary)),
  );

  Widget _seg(String label, String value, Map<String, String> options,
      void Function(String) onChange) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            for (final e in options.entries)
              ButtonSegment(value: e.key, label: Text(e.value)),
          ],
          selected: {value},
          onSelectionChanged: (v) => onChange(v.first),
        ),
      ]),
    );
  }

  Future<bool> _confirm(BuildContext c, String msg) async =>
      await showDialog<bool>(
        context: c,
        builder: (ctx) => AlertDialog(
          content: Text(msg),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('confirm'))),
          ],
        ),
      ) ??
          false;

  /// Demande l'autorisation puis envoie une notification de confirmation.
  Future<void> _enableNotifications(BuildContext c) async {
    final m = ScaffoldMessenger.of(c);
    try {
      if (!await ensureNotificationPermission()) {
        m.showSnackBar(SnackBar(content: Text(tr('n_denied'))));
        return;
      }
      await showInfo(tr('n_on_t'), tr('n_on'));
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(tr('n_fail', {'e': e}))));
    }
  }

  Widget _page(BuildContext context) {
    final s = AppSettings.I;
    final on = s.notifEnabled;
    String two(int n) => n.toString().padLeft(2, '0');

    return Scaffold(
      appBar: AppBar(title: Text(tr('set_title'))),
      body: ListView(children: [
        // ---- 1. Unités ----
        _section(context, tr('sec_units')),
        _seg(tr('u_temp'), s.tempUnit, {'c': '°C', 'f': '°F'},
                (v) => s.update(() => s.tempUnit = v)),
        _seg(tr('u_wind'), s.windUnit, {'kmh': 'km/h', 'ms': 'm/s', 'kn': tr('u_kn')},
                (v) => s.update(() => s.windUnit = v)),
        _seg(tr('u_pressure'), s.pressureUnit, {'hpa': 'hPa', 'mmhg': 'mmHg'},
                (v) => s.update(() => s.pressureUnit = v)),
        _seg(tr('u_rain'), s.rainUnit, {'mm': 'mm', 'in': 'in'},
                (v) => s.update(() => s.rainUnit = v)),
        _seg(tr('u_time'), s.hour24 ? '24' : '12', {'24': '24 h', '12': '12 h'},
                (v) => s.update(() => s.hour24 = v == '24')),

        // ---- 2. Notifications ----
        _section(context, tr('sec_notif')),
        SwitchListTile(
          title: Text(tr('n_enable')),
          value: on,
          onChanged: (v) async {
            await s.update(() => s.notifEnabled = v);
            if (v && context.mounted) await _enableNotifications(context);
          },
        ),
        SwitchListTile(
          title: Text(tr('n_morning_sw')),
          value: s.morning,
          onChanged: on ? (v) => s.update(() => s.morning = v) : null,
        ),
        ListTile(
          enabled: on && s.morning,
          title: Text(tr('n_morning_time')),
          trailing: Text('${two(s.morningHour)}:${two(s.morningMinute)}'),
          onTap: () async {
            final t = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(hour: s.morningHour, minute: s.morningMinute));
            if (t != null) {
              s.update(() {
                s.morningHour = t.hour;
                s.morningMinute = t.minute;
              });
            }
          },
        ),
        SwitchListTile(
          title: Text(tr('n_alert_rain')),
          value: s.alertRain,
          onChanged: on ? (v) => s.update(() => s.alertRain = v) : null,
        ),
        SwitchListTile(
          title: Text(tr('n_alert_storm')),
          value: s.alertStorm,
          onChanged: on ? (v) => s.update(() => s.alertStorm = v) : null,
        ),
        SwitchListTile(
          title: Text(tr('n_alert_wind')),
          value: s.alertWind,
          onChanged: on ? (v) => s.update(() => s.alertWind = v) : null,
        ),
        SwitchListTile(
          title: Text(tr('n_alert_cyc')),
          value: s.alertCyclone,
          onChanged: on ? (v) => s.update(() => s.alertCyclone = v) : null,
        ),
        SwitchListTile(
          title: Text(tr('n_quiet')),
          subtitle: Text(tr('n_quiet_sub')),
          value: s.quiet,
          onChanged: on ? (v) => s.update(() => s.quiet = v) : null,
        ),

        // ---- 3. Localisation ----
        _section(context, tr('sec_loc')),
        SwitchListTile(
          title: Text(tr('l_gps')),
          value: s.startupGps,
          onChanged: (v) => s.update(() => s.startupGps = v),
        ),
        ListTile(
          title: Text(tr('l_default')),
          subtitle: Text(s.defaultCity.name),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            final r = await showModalBottomSheet<Object>(
                context: context,
                isScrollControlled: true,
                builder: (_) => const CityPicker(allowGps: false));
            if (r is City) s.update(() => s.defaultCity = r);
          },
        ),
        _seg(tr('l_refresh'), '${s.refreshMinutes}',
            {'15': '15 min', '30': '30 min', '60': '1 h'}, (v) async {
              await s.update(() => s.refreshMinutes = int.parse(v));
              try {
                await rescheduleBackground();
              } catch (_) {}
            }),
        ListTile(
          title: Text(tr('l_watched')),
          subtitle: Text(tr('l_watched_sub', {'n': s.watched.length})),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const WatchedScreen())),
        ),

        // ---- 5. Affichage ----
        _section(context, tr('sec_display')),
        _seg(tr('lang'), s.lang, {'fr': 'Français', 'en': 'English', 'mg': 'Malagasy'},
                (v) => s.update(() => s.lang = v)),
        _seg(tr('text_size'), '${s.textScale}',
            {'0.9': 'S', '1.0': 'M', '1.15': 'L', '1.3': 'XL'},
                (v) => s.update(() => s.textScale = double.parse(v))),
        _section(context, tr('sec_help')),
        ListTile(
          leading: const Icon(Icons.cyclone),
          title: Text(tr('guide')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const CycloneGuideScreen())),
        ),

        // ---- 6. Données ----
        _section(context, tr('sec_data')),
        ListTile(
          leading: const Icon(Icons.privacy_tip_outlined),
          title: Text(tr('privacy')),
          onTap: () => showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(tr('privacy')),
              content: Text(tr('privacy_text')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))
              ],
            ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.restart_alt),
          title: Text(tr('reset')),
          onTap: () async {
            if (await _confirm(context, tr('reset_confirm'))) await s.reset();
          },
        ),
        ListTile(
          leading: const Icon(Icons.delete_outline),
          title: Text(tr('clear_data')),
          onTap: () async {
            if (await _confirm(context, tr('clear_confirm'))) await s.clearAll();
          },
        ),

        // ---- 4. À propos ----
        _section(context, tr('about')),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: Text(tr('about')),
          subtitle: const Text('Météo Assist · 1.0.2'),
          onTap: () => showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Météo Assist'),
              content: Text('Version 1.0.2\n\n${tr('about_text')}'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))
              ],
            ),
          ),
        ),
        const SizedBox(height: 32),
      ]),
    );
  }
}