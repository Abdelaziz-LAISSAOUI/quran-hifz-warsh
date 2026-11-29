import 'package:material_ui/material_ui.dart';

import 'layout.dart';
import 'onboarding.dart';

class SettingsScreen extends StatelessWidget {
  final Mushaf mushaf;

  const SettingsScreen({super.key, required this.mushaf});

  void _replayIntro(BuildContext context) {
    final nav = Navigator.of(context);
    nav.push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => OnboardingScreen(mushaf: mushaf, onDone: nav.pop),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings & help')),
      body: ListView(children: [
        ListTile(
          leading: const Icon(Icons.play_circle_outline),
          title: const Text('Replay introduction'),
          subtitle: const Text('See how memorize mode works again'),
          onTap: () => _replayIntro(context),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset('assets/logo.png', width: 56, height: 56),
            ),
            const SizedBox(width: 16),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Hifz', style: Theme.of(context).textTheme.titleLarge),
              Text('Memorize the Quran on the pages you know', style: muted),
            ]),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Text(
            'Mushaf Al-Shathili, Warsh \'an Nafi\', calligraphy by '
            'Dr. Mohamed Cherifi.\n\n'
            'Page scans: github.com/neon-x-hub/mushaf-shathili\n'
            'Ayah positions: github.com/neon-x-hub/mushaf-shathili-ayah-masks',
            style: muted,
          ),
        ),
      ]),
    );
  }
}
