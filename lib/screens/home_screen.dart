import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/weather.dart';
import '../services/notification_service.dart';
import '../services/weather_service.dart';
import '../settings/app_settings.dart';
import '../settings/strings.dart';
import '../theme.dart';
import '../widgets/sun_arc.dart';
import '../widgets/weather_effects.dart';
import 'city_picker.dart';
import 'settings_screen.dart';
import 'cyclone_map_screen.dart';
import '../services/update_service.dart';


class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  static const _rainBlue = Color(0xFF8CCBFF);
  final _service = WeatherService();
  final _s = AppSettings.I;
  late City _city = _s.defaultCity;
  bool _gps = false, _loading = true, _updating = false, _watchedPlanned = false;
  Weather? _weather;
  String? _error;
  Timer? _timer, _planTimer;
  int _every = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _s.addListener(_onSettings);
    _startTimer();
    _s.startupGps ? _locate() : _fetch();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UpdateService.checkForUpdate(context);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _s.removeListener(_onSettings);
    _timer?.cancel();
    _planTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _startTimer() {
    _every = _s.refreshMinutes;
    _timer?.cancel();
    _timer = Timer.periodic(Duration(minutes: _every), (_) => _refresh());
  }

  void _onSettings() {
    if (_s.refreshMinutes != _every) _startTimer();
    // les réglages de notification ont pu changer : on reprogramme (sans réseau)
    _planTimer?.cancel();
    _planTimer = Timer(const Duration(seconds: 1), () => rescheduleFromCache());
    if (mounted) setState(() {});
  }

  Future<void> _refresh() => _gps ? _locate(silent: true) : _fetch();

  Future<void> _locate({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final c = await _service.currentCity();
      _gps = true;
      _city = c;
    } catch (e) {
      if (!silent) {
        _gps = false;
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(e is String ? e : tr('gps_fail'))));
        }
      }
    }
    await _fetch();
  }

  Future<void> _fetch() async {
    if (mounted) setState(() => _updating = true);
    try {
      await _fetchInner();
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _fetchInner() async {
    // Affiche tout de suite les prévisions enregistrées, puis met à jour.
    if (_weather == null) {
      final cw = await _service.cached(_city);
      if (cw != null && mounted) {
        setState(() {
          _weather = cw;
          _loading = false;
        });
      }
    }
    try {
      final w = await _service.forecast(_city);
      saveLastCity(_city);
      planMain(_city, w); // notifications programmées : elles partent même application fermée
      if (!_watchedPlanned) {
        _watchedPlanned = true;
        refreshWatchedSchedules();
      }
      if (!mounted) return;
      setState(() {
        _weather = w;
        _error = null;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = tr('no_data');
        _loading = false;
      });
    }
  }

  Future<void> _goTo(City c) async {
    setState(() {
      _gps = false;
      _city = c;
      _weather = null;
      _loading = true;
    });
    await _fetch();
  }

  Future<void> _pick({bool focus = false}) async {
    final r = await showModalBottomSheet<Object>(
        context: context,
        isScrollControlled: true,
        builder: (_) => CityPicker(autofocus: focus));
    if (r == 'gps') {
      await _locate();
    } else if (r is City) {
      await _goTo(r);
    }
  }

  Color _levelColor(Level l) => switch (l) {
    Level.ok => Palette.ok,
    Level.vigilance => Palette.alerte,
    Level.alerte => Palette.danger,
  };

  @override
  Widget build(BuildContext context) {
    final w = _weather;
    final sky = w == null ? skyColors(3, true) : skyColors(w.code, w.isDay);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 600),
      decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sky)),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          title: InkWell(
            onTap: () => _pick(),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(_gps ? Icons.my_location : Icons.location_on, size: 20),
              const SizedBox(width: 6),
              Flexible(child: Text(_city.name, overflow: TextOverflow.ellipsis)),
              const Icon(Icons.arrow_drop_down),
            ]),
          ),
          actions: [
            IconButton(
                tooltip: tr('search'),
                icon: const Icon(Icons.search),
                onPressed: () => _pick(focus: true)),
            IconButton(
                tooltip: tr('settings'),
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const SettingsScreen()))),
            IconButton(
                tooltip: 'Suivi cyclonique',
                icon: const Icon(Icons.cyclone),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const CycloneMapScreen()))),
          ],
        ),
        body: _loading && w == null
            ? const Center(child: CircularProgressIndicator())
            : w == null
            ? Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off, size: 56),
              const SizedBox(height: 16),
              Text(_error ?? tr('no_data'), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: _refresh, child: Text(tr('retry'))),
            ]),
          ),
        )
            : Stack(children: [
          Positioned.fill(child: RainOverlay(code: w.effectCode)),
          RefreshIndicator(onRefresh: _refresh, child: _content(w)),
        ]),
      ),
    );
  }

  Widget _card(Widget child) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 16),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
        color: Colors.black.withAlpha(60), borderRadius: BorderRadius.circular(16)),
    child: child,
  );

  Widget _banner(Color color, String title, String text) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
        color: Colors.black.withAlpha(90),
        border: Border(left: BorderSide(color: color, width: 5))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (title.isNotEmpty)
        Text(title,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(color: color, fontWeight: FontWeight.w700)),
      Text(text, style: Theme.of(context).textTheme.bodyLarge),
    ]),
  );

  Widget _content(Weather w) {
    final t = Theme.of(context).textTheme;
    final adv = w.advice;
    final hz = w.hazard;
    final hours = w.hours.take(24).toList();
    final d0 = w.days.first;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        if (_updating)
          const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator(minHeight: 2)),
        if (_s.watched.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final c in _s.watched)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(label: Text(c.name), onPressed: () => _goTo(c)),
                ),
            ]),
          ),
        if (w.cachedAt != null && !_updating)
          _banner(
              Palette.alerte,
              '',
              tr('offline_banner', {
                'd': '${w.cachedAt!.day.toString().padLeft(2, '0')}/${w.cachedAt!.month.toString().padLeft(2, '0')}',
                't': _s.hm(w.cachedAt!),
              })),
        if (_error != null)
          Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_error!, style: const TextStyle(color: Palette.alerte))),
        Row(children: [
          Text(_s.t(w.temp),
              style: GoogleFonts.bricolageGrotesque(
                  fontSize: 88, fontWeight: FontWeight.w700, height: 1)),
          const Spacer(),
          SunHalo(active: w.showSun, child: Icon(w.icon, size: 64)),
        ]),
        if (_city.parent.isNotEmpty)
          Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(_city.parent, style: t.bodyMedium)),
        const SizedBox(height: 8),
        Text(w.label, style: t.titleLarge),
        Text(
            '${tr('feels')} ${_s.t(w.feels)} · ${tr('max')} ${_s.t(d0.tMax)} · ${tr('min')} ${_s.t(d0.tMin)}',
            style: t.bodyLarge),
        if (hz != null) _banner(_levelColor(hz.level), hz.title, hz.text),
        if (adv.level != Level.ok || hz == null)
          _banner(_levelColor(adv.level), '', adv.text),
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('hours_title'), style: t.titleMedium),
          const SizedBox(height: 12),
          SizedBox(
            height: 128,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (var i = 0; i < hours.length; i++)
                SizedBox(
                  width: 62,
                  child: Column(children: [
                    Text(i == 0 ? tr('now') : _s.hourLabel(hours[i].time),
                        style: t.bodySmall),
                    const SizedBox(height: 8),
                    Icon(Weather.iconFor(hours[i].code,
                        hours[i].time.hour >= 6 && hours[i].time.hour < 18)),
                    const SizedBox(height: 8),
                    Text(_s.t(hours[i].temp), style: t.titleSmall),
                    Text(hours[i].rainProb > 0 ? '${hours[i].rainProb} %' : '',
                        style: t.bodySmall?.copyWith(color: _rainBlue)),
                    Text(hours[i].rainMm >= 0.2 ? _s.rainAmt(hours[i].rainMm) : '',
                        style: t.bodySmall?.copyWith(color: _rainBlue, fontSize: 10)),
                  ]),
                ),
            ]),
          ),
        ])),
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('days_title'), style: t.titleMedium),
          const SizedBox(height: 8),
          for (var i = 0; i < w.days.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                SizedBox(
                    width: 92,
                    child: Text(i == 0 ? tr('today') : tr('d${w.days[i].date.weekday}'),
                        style: t.bodyLarge)),
                Icon(Weather.iconFor(w.days[i].code), size: 22),
                const SizedBox(width: 8),
                Expanded(
                    child: Text('${w.days[i].rainProb} %',
                        style: t.bodyMedium?.copyWith(color: _rainBlue))),
                Text(_s.t(w.days[i].tMin),
                    style: t.bodyLarge?.copyWith(color: Colors.white70)),
                const SizedBox(width: 14),
                Text(_s.t(w.days[i].tMax), style: t.titleSmall),
              ]),
            ),
        ])),
        _card(GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 2.2,
          children: [
            _tile(Icons.water_drop_outlined, tr('precip'), _s.rainAmt(d0.rain)),
            _tile(Icons.opacity, tr('humidity'), '${w.humidity.round()} %'),
            _tile(Icons.air, tr('wind'),
                '${_s.wind(w.wind)} ${w.windDirLabel} (${tr('gusts')} ${_s.wind(w.gust)})'),
            _tile(Icons.wb_sunny_outlined, tr('uv'), '${w.uv.round()} · ${w.uvLabel}'),
            _tile(Icons.speed, tr('pressure'), _s.pressure(w.pressure)),
            _tile(Icons.visibility_outlined, tr('visibility'),
                '${w.visibilityKm.toStringAsFixed(w.visibilityKm < 10 ? 1 : 0)} km'),
          ],
        )),
        _card(SunArcCard(sunrise: w.sunrise, sunset: w.sunset, fmt: _s.hm)),
        const SizedBox(height: 16),
        Center(
            child: Text(
                '${tr('updated')} ${_s.hm(w.updated)} · ${tr('source')}\n${tr('disclaimer')}',
                textAlign: TextAlign.center,
                style: t.bodySmall)),
      ],
    );
  }

  Widget _tile(IconData icon, String label, String value) {
    final t = Theme.of(context).textTheme;
    return Row(children: [
      Icon(icon, size: 26, color: Colors.white70),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: t.bodySmall),
              Text(value, style: t.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
            ]),
      ),
    ]);
  }
}