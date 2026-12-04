import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'i18n.dart';
import 'layout.dart';
import 'onboarding.dart';
import 'recite/session.dart';

class SettingsScreen extends StatelessWidget {
  final Mushaf mushaf;

  const SettingsScreen({super.key, required this.mushaf});

  void _replayIntro(BuildContext context) {
    final nav = Navigator.of(context);
    nav.push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => OnboardingScreen(mushaf: mushaf, onDone: nav.pop),
      ),
    );
  }

  Future<void> _open(String url) =>
      launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) {
    final t = S.of(context);
    final muted = Theme.of(context).textTheme.bodySmall;
    return Scaffold(
      appBar: AppBar(title: Text(t.settings)),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.translate),
            title: Text(t.language),
            trailing: ValueListenableBuilder(
              valueListenable: appLanguage,
              builder: (context, lang, _) => SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'ar', label: Text('العربية')),
                  ButtonSegment(value: 'en', label: Text('English')),
                ],
                selected: {lang},
                onSelectionChanged: (s) => appLanguage.value = s.first,
              ),
            ),
          ),
          const Divider(),
          ValueListenableBuilder(
            valueListenable: detectMistakes,
            builder: (context, detect, _) => SwitchListTile(
              secondary: const Icon(Icons.record_voice_over_outlined),
              title: Text(t.detectMistakes),
              subtitle: Text(
                detect ? t.detectMistakesOn : t.detectMistakesOff,
              ),
              value: detect,
              onChanged: (v) => detectMistakes.value = v,
            ),
          ),
          ListenableBuilder(
            listenable: Listenable.merge([
              detectMistakes,
              mistakeStrictness,
              stopOnMistake,
            ]),
            builder: (context, _) {
              if (!detectMistakes.value) return const SizedBox.shrink();
              final level = mistakeStrictness.value;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      72,
                      8,
                      16,
                      4,
                    ),
                    child: Text(
                      t.strictness,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      72,
                      0,
                      16,
                      0,
                    ),
                    child: SegmentedButton<Strictness>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: Strictness.lenient,
                          label: Text(t.strictLenient),
                        ),
                        ButtonSegment(
                          value: Strictness.balanced,
                          label: Text(t.strictBalanced),
                        ),
                        ButtonSegment(
                          value: Strictness.strict,
                          label: Text(t.strictStrict),
                        ),
                      ],
                      selected: {level},
                      onSelectionChanged: (s) =>
                          mistakeStrictness.value = s.first,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      72,
                      6,
                      16,
                      8,
                    ),
                    child: Text(t.strictnessSub(level.index), style: muted),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      72,
                      8,
                      16,
                      0,
                    ),
                    child: Text(
                      t.onMistake,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  RadioGroup<bool>(
                    groupValue: stopOnMistake.value,
                    onChanged: (v) => stopOnMistake.value = v ?? true,
                    child: Column(
                      children: [
                        RadioListTile<bool>(
                          contentPadding: const EdgeInsetsDirectional.only(
                            start: 56,
                            end: 16,
                          ),
                          value: true,
                          title: Text(t.onMistakeStop),
                          subtitle: Text(t.onMistakeStopSub),
                        ),
                        RadioListTile<bool>(
                          contentPadding: const EdgeInsetsDirectional.only(
                            start: 56,
                            end: 16,
                          ),
                          value: false,
                          title: Text(t.onMistakeMark),
                          subtitle: Text(t.onMistakeMarkSub),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.play_circle_outline),
            title: Text(t.replayIntro),
            subtitle: Text(t.replayIntroSub),
            onTap: () => _replayIntro(context),
          ),
          ListTile(
            leading: const Icon(Icons.code),
            title: Text(t.sourceCode),
            subtitle: const Text(
              'Abdelaziz-LAISSAOUI/quran-hifz-warsh',
              textDirection: TextDirection.ltr,
            ),
            trailing: const Icon(Icons.open_in_new, size: 20),
            onTap: () => _open(repoUrl),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.asset('assets/logo.png', width: 56, height: 56),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.appName,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(t.tagline, style: muted),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(t.credits, style: muted),
          ),
          _Link(
            t.pageScans,
            'https://github.com/neon-x-hub/mushaf-shathili',
            _open,
          ),
          _Link(
            t.ayahPositions,
            'https://github.com/neon-x-hub/mushaf-shathili-ayah-masks',
            _open,
          ),
          _Link(
            t.recitationModel,
            'https://huggingface.co/Hisnlabs/tajweed-v2',
            _open,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Link extends StatelessWidget {
  final String label;
  final String url;
  final Future<void> Function(String) open;

  const _Link(this.label, this.url, this.open);

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall;
    return InkWell(
      onTap: () => open(url),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: muted?.copyWith(fontWeight: FontWeight.w600)),
            Text(
              url.replaceFirst('https://', ''),
              textDirection: TextDirection.ltr,
              style: muted?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
