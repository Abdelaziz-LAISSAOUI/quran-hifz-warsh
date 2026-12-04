// The player bar: which ayah, where in it, and the controls.

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import '../layout.dart';
import 'player.dart';

class ListenBar extends StatefulWidget {
  final ListenPlayer player;
  final Mushaf mushaf;

  const ListenBar({super.key, required this.player, required this.mushaf});

  @override
  State<ListenBar> createState() => _ListenBarState();
}

class _ListenBarState extends State<ListenBar> {
  double? _dragging; // slider value while the thumb is held, in ms

  static String _time(Duration d) {
    final s = d.inSeconds;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final t = S.of(context);
    final p = widget.player;
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: p,
      builder: (context, _) {
        final ayah = p.ayah;
        if (ayah == null) return const SizedBox.shrink();
        final surah = widget.mushaf.surahs[ayah.surah - 1];
        return Material(
          elevation: 3,
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 4, 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Icon(Icons.headphones, size: 18, color: scheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${surah.nameAr} · ${t.ayahNumber(ayah.number)}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15),
                      ),
                    ),
                    Text(
                      t.reciterName,
                      style: TextStyle(color: scheme.outline, fontSize: 12),
                    ),
                    IconButton(
                      tooltip: t.listenStop,
                      icon: const Icon(Icons.close),
                      onPressed: p.stop,
                    ),
                  ],
                ),
                _slider(),
                _buttons(t, scheme),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _slider() {
    final p = widget.player;
    return StreamBuilder<Duration>(
      stream: p.positionStream,
      builder: (context, snap) {
        final total = p.duration.inMilliseconds.toDouble();
        final at = (snap.data ?? p.position).inMilliseconds.toDouble();
        final value = (_dragging ?? at).clamp(0.0, total > 0 ? total : 1.0);
        return Row(
          children: [
            SizedBox(
              width: 36,
              child: Text(
                _time(Duration(milliseconds: value.round())),
                style: const TextStyle(fontSize: 12),
              ),
            ),
            Expanded(
              child: Slider(
                value: value.toDouble(),
                max: total > 0 ? total : 1.0,
                onChanged: total > 0
                    ? (v) => setState(() => _dragging = v)
                    : null,
                onChangeEnd: (v) {
                  p.seekTo(Duration(milliseconds: v.round()));
                  setState(() => _dragging = null);
                },
              ),
            ),
            SizedBox(
              width: 40,
              child: Text(
                _time(p.duration),
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buttons(S t, ColorScheme scheme) {
    final p = widget.player;
    final repeatLabel = switch (p.repeat) {
      0 => '∞',
      final n => '×$n',
    };
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // repeat: tap to go 1 → 2 → 3 → forever
        TextButton.icon(
          onPressed: p.cycleRepeat,
          icon: Icon(p.repeat == 1 ? Icons.repeat : Icons.repeat_on),
          label: Text(repeatLabel, style: const TextStyle(fontSize: 16)),
          style: TextButton.styleFrom(
            foregroundColor: p.repeat == 1 ? scheme.outline : scheme.primary,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(56, 40),
          ),
        ),
        IconButton(
          tooltip: t.previousAyah,
          icon: const Icon(Icons.skip_previous),
          onPressed: () => p.skip(-1),
        ),
        IconButton(
          tooltip: t.back5,
          icon: const Icon(Icons.replay_5),
          onPressed: () => p.seekBy(const Duration(seconds: -5)),
        ),
        IconButton.filled(
          tooltip: p.playing ? t.pause : t.play,
          iconSize: 30,
          icon: Icon(p.playing ? Icons.pause : Icons.play_arrow),
          onPressed: p.toggle,
        ),
        IconButton(
          tooltip: t.forward5,
          icon: const Icon(Icons.forward_5),
          onPressed: () => p.seekBy(const Duration(seconds: 5)),
        ),
        IconButton(
          tooltip: t.nextAyah,
          icon: const Icon(Icons.skip_next),
          onPressed: () => p.skip(1),
        ),
      ],
    );
  }
}
