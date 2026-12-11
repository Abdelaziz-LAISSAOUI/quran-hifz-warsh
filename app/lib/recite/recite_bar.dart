// While reciting: a slim row in the dock below the page (listening, or an
// error), and a card that rises above the dock only to show a mistake. The
// page stays visible so lines can open as they are recited.

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import 'recorder.dart';
import 'session.dart';

class ReciteBar extends StatelessWidget {
  final ReciteSession session;

  /// false: the slim row that takes the dock's place while reciting.
  /// true: the card that rises above the dock to show a mistake, and is
  /// empty otherwise.
  final bool card;

  const ReciteBar({super.key, required this.session, this.card = false});

  @override
  Widget build(BuildContext context) {
    final t = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
      child: card ? _card(t, scheme) : _dock(t, scheme),
    );
  }

  Widget _dock(S t, ColorScheme scheme) => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 8, 4),
    child: switch (session.state) {
      ReciteState.off => const SizedBox.shrink(),
      ReciteState.preparing => _row([
        const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(t.recitePreparing)),
        _stop(t),
      ]),
      // stopped on a mistake: the card above says what and how to go on
      ReciteState.listening || ReciteState.mistake => _listeningRow(t, scheme),
      ReciteState.error => _row([
        Icon(Icons.error_outline, color: scheme.error),
        const SizedBox(width: 12),
        Expanded(
          child: Text(switch (session.error) {
            ReciteError.model => t.reciteModelError,
            ReciteError.permission => t.reciteNoPermission,
            _ => t.reciteFailed,
          }),
        ),
        TextButton(onPressed: session.stop, child: Text(t.close)),
      ]),
    },
  );

  Widget _card(S t, ColorScheme scheme) {
    final isMistake = session.state == ReciteState.mistake;
    final last = session.mistake;
    final Widget? body = isMistake
        ? _mistake(t, scheme)
        : session.state == ReciteState.listening && last != null
        ? _lastMistake(t, scheme, last)
        : null;
    if (body == null) return const SizedBox.shrink();
    return Material(
      elevation: 6,
      color: isMistake ? scheme.errorContainer : scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 200),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 8, 8),
          child: body,
        ),
      ),
    );
  }

  Widget _row(List<Widget> children) => Row(children: children);

  Widget _stop(S t) => IconButton.filledTonal(
    tooltip: t.reciteStop,
    icon: const Icon(Icons.stop),
    onPressed: session.stop,
  );

  /// What the model heard of the word, and each difference that counted.
  Widget _why(S t, ReciteMistake m, Color color, {double size = 14}) {
    final reasons = [for (final e in m.why.edits.take(3)) t.editReason(e)];
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: m.why.heard.isEmpty
                ? t.reciteHeardNothing
                : t.reciteHeard(m.why.heard),
            style: TextStyle(fontSize: size + 2),
          ),
          if (reasons.isNotEmpty) TextSpan(text: '  ·  ${reasons.join('، ')}'),
        ],
      ),
      style: TextStyle(color: color, fontSize: size),
    );
  }

  /// Marking and going on: the last mistake stays in view, with its reason.
  Widget _lastMistake(S t, ColorScheme scheme, ReciteMistake last) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        t.reciteLastMistake(
          last.next == null ? last.word : '${last.word} ${last.next} …',
        ),
        style: TextStyle(color: scheme.error, fontSize: 16),
      ),
      _why(t, last, scheme.error, size: 13),
    ],
  );

  Widget _listeningRow(S t, ColorScheme scheme) {
    final mic = session.recorder.mic;
    return _row([
      ValueListenableBuilder(
        valueListenable: session.recorder.level,
        builder: (context, level, _) => Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.primaryContainer,
            border: Border.all(
              color: scheme.primary,
              width: 1.5 + 6 * level, // breathes with the voice
            ),
          ),
          child: Icon(Icons.mic, size: 22, color: scheme.primary),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              t.reciteListening(session.ayahNumber),
              style: const TextStyle(fontSize: 15),
            ),
            Row(
              children: [
                Icon(
                  switch (mic.kind) {
                    MicKind.bluetooth => Icons.bluetooth_audio,
                    MicKind.wired => Icons.headset_mic,
                    MicKind.usb => Icons.usb,
                    MicKind.phone => Icons.smartphone,
                  },
                  size: 14,
                  color: scheme.outline,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    mic.kind == MicKind.phone ? t.phoneMic : mic.label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: scheme.outline, fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      _stop(t),
    ]);
  }

  Widget _mistake(S t, ColorScheme scheme) {
    final m = session.mistake!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t.reciteMistake(m.surahName, m.ayah),
          style: TextStyle(color: scheme.onErrorContainer),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                m.next == null ? m.word : '${m.word}  ${m.next} …',
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontSize: 24,
                  color: scheme.onErrorContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _why(t, m, scheme.onErrorContainer),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton.icon(
              icon: const Icon(Icons.stop),
              label: Text(t.reciteStop),
              style: TextButton.styleFrom(
                foregroundColor: scheme.onErrorContainer,
              ),
              onPressed: session.stop,
            ),
            const SizedBox(width: 4),
            FilledButton.icon(
              onPressed: session.resume,
              icon: const Icon(Icons.mic),
              label: Text(t.reciteContinue),
            ),
          ],
        ),
      ],
    );
  }
}
