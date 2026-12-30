import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../settings/strings.dart';
import '../theme.dart';
import 'home_screen.dart';

/// Présentation en 3 pages, affichée une seule fois, à la première ouverture.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});
  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _ctrl = PageController();
  int _page = 0;
  bool _left = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_left) return;
    _left = true;
    final p = await SharedPreferences.getInstance();
    await p.setBool('intro_seen', true);
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const HomeScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final pages = <(Widget, String, String)>[
      (
      Image.asset('assets/logo.png',
          width: 112, height: 112,
          errorBuilder: (_, __, ___) => const Icon(Icons.wb_sunny, size: 80)),
      tr('intro1_t'),
      tr('intro1')
      ),
      (const Icon(Icons.notifications_active, size: 80), tr('intro2_t'), tr('intro2')),
      (const Icon(Icons.cloud_off, size: 80), tr('intro3_t'), tr('intro3')),
    ];
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: skyColors(0, true))),
        child: SafeArea(
          child: Column(children: [
            Expanded(
              child: PageView(
                controller: _ctrl,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final p in pages)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        p.$1,
                        const SizedBox(height: 24),
                        Text(p.$2,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.bricolageGrotesque(fontSize: 34, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 12),
                        Text(p.$3, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
                      ]),
                    ),
                ],
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < pages.length; i++)
                Container(
                  margin: const EdgeInsets.all(4),
                  width: i == _page ? 20 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                      color: i == _page ? Colors.white : Colors.white54,
                      borderRadius: BorderRadius.circular(4)),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                TextButton(onPressed: _finish, child: Text(tr('skip'))),
                const Spacer(),
                FilledButton(
                  onPressed: () => _page == pages.length - 1
                      ? _finish()
                      : _ctrl.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                  child: Text(_page == pages.length - 1 ? tr('start') : tr('next')),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}