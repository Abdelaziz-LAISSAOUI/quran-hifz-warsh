// Recite-to-reveal: listen to one ayah, check the words, reveal it if right.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../i18n.dart';
import 'compare.dart';
import 'model.dart';
import 'recorder.dart';
import 'reference.dart';

/// The model and the reference, loaded once on first use.
class ReciteEngine {
  final Reference reference;
  final TajweedModel model;

  ReciteEngine._(this.reference, this.model);

  static Future<ReciteEngine>? _instance;

  static Future<ReciteEngine> get instance =>
      _instance ??= _load().catchError((Object e) {
        _instance = null; // let the next try load again
        throw e;
      });

  static Future<ReciteEngine> _load() async {
    final reference = await Reference.load();
    final model = await TajweedModel.load(reference.symbols);
    return ReciteEngine._(reference, model);
  }
}

enum ReciteOutcome { passed, reveal }

/// Opens the recite sheet for one ayah; resolves to what the caller should do.
Future<ReciteOutcome?> showReciteSheet(
  BuildContext context, {
  required int surah,
  required int ayah,
  required String title,
}) => showModalBottomSheet<ReciteOutcome>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => ReciteSheet(surah: surah, ayah: ayah, title: title),
);

enum _Stage { preparing, listening, checking, passed, failed, error }

class ReciteSheet extends StatefulWidget {
  final int surah;
  final int ayah;
  final String title;

  const ReciteSheet({
    super.key,
    required this.surah,
    required this.ayah,
    required this.title,
  });

  @override
  State<ReciteSheet> createState() => _ReciteSheetState();
}

class _ReciteSheetState extends State<ReciteSheet> {
  final _recorder = ReciteRecorder();
  _Stage _stage = _Stage.preparing;
  String Function(S)? _error;
  RecitationCheck? _check;
  ReciteEngine? _engine;
  AyahRef? _ref;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  @override
  void dispose() {
    _recorder.dispose();
    super.dispose();
  }

  void _fail(String Function(S) message) {
    if (mounted) {
      setState(() {
        _stage = _Stage.error;
        _error = message;
      });
    }
  }

  Future<void> _begin() async {
    setState(() {
      _stage = _Stage.preparing;
      _check = null;
    });
    try {
      _engine ??= await ReciteEngine.instance;
    } catch (e) {
      debugPrint('recite: model failed to load: $e');
      return _fail((t) => t.reciteModelError);
    }
    _ref = _engine!.reference.of(widget.surah, widget.ayah);
    if (_ref == null || _ref!.script.isEmpty) {
      return _fail((t) => t.reciteNoReference);
    }
    if (!mounted) return;
    final ok = await _recorder.start(onSilence: _finish);
    if (!ok) return _fail((t) => t.reciteNoPermission);
    if (mounted) setState(() => _stage = _Stage.listening);
  }

  Future<void> _finish() async {
    if (_stage != _Stage.listening) return;
    setState(() => _stage = _Stage.checking);
    final audio = await _recorder.stop();
    if (audio.length < 16000 / 2) return _fail((t) => t.reciteNothingHeard);
    final heard = await _engine!.model.hear(audio);
    if (!mounted) return;
    if (heard.script.isEmpty) return _fail((t) => t.reciteNothingHeard);
    final check = compareRecitation(_ref!, heard.script);
    setState(() {
      _check = check;
      _stage = check.passed ? _Stage.passed : _Stage.failed;
    });
    if (check.passed) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) Navigator.of(context).pop(ReciteOutcome.passed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 20),
              ...switch (_stage) {
                _Stage.preparing => [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(t.recitePreparing),
                ],
                _Stage.listening => _listening(t, scheme),
                _Stage.checking => [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(t.reciteChecking),
                ],
                _Stage.passed => [
                  Icon(Icons.check_circle, size: 72, color: scheme.primary),
                  const SizedBox(height: 8),
                  Text(t.recitePassed, style: const TextStyle(fontSize: 18)),
                ],
                _Stage.failed => _failed(t, scheme),
                _Stage.error => [
                  Icon(Icons.error_outline, size: 48, color: scheme.error),
                  const SizedBox(height: 8),
                  Text(_error!(t), textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(onPressed: _begin, child: Text(t.tryAgain)),
                ],
              },
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _listening(S t, ColorScheme scheme) {
    final mic = _recorder.mic;
    return [
      ValueListenableBuilder(
        valueListenable: _recorder.level,
        builder: (context, level, _) => Container(
          width: 96,
          height: 96,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.primaryContainer,
            border: Border.all(
              color: scheme.primary,
              width: 2 + 14 * level, // breathes with the voice
            ),
          ),
          child: Icon(Icons.mic, size: 40, color: scheme.primary),
        ),
      ),
      const SizedBox(height: 12),
      Text(t.reciteListening, style: const TextStyle(fontSize: 16)),
      const SizedBox(height: 6),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            switch (mic.kind) {
              MicKind.bluetooth => Icons.bluetooth_audio,
              MicKind.wired => Icons.headset_mic,
              MicKind.usb => Icons.usb,
              MicKind.phone => Icons.smartphone,
            },
            size: 18,
            color: scheme.outline,
          ),
          const SizedBox(width: 6),
          Text(
            mic.kind == MicKind.phone ? t.phoneMic : mic.label,
            style: TextStyle(color: scheme.outline),
          ),
        ],
      ),
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: _finish,
        icon: const Icon(Icons.stop),
        label: Text(t.reciteDone),
      ),
    ];
  }

  List<Widget> _failed(S t, ColorScheme scheme) {
    final c = _check!;
    final missed = c.missed;
    final accuracy = ((1 - c.errorRate).clamp(0.0, 1.0) * 100).round();
    return [
      Icon(Icons.replay, size: 48, color: scheme.error),
      const SizedBox(height: 8),
      Text(
        missed.isEmpty ? t.reciteNotRight(accuracy) : t.reciteMissed,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 16),
      ),
      if (missed.isNotEmpty) ...[
        const SizedBox(height: 12),
        Directionality(
          textDirection: TextDirection.rtl,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final w in missed)
                Chip(
                  label: Text(w.word, style: const TextStyle(fontSize: 20)),
                  backgroundColor: scheme.errorContainer,
                  side: BorderSide.none,
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 20),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(ReciteOutcome.reveal),
            child: Text(t.reciteShowAyah),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: _begin,
            icon: const Icon(Icons.mic),
            label: Text(t.tryAgain),
          ),
        ],
      ),
    ];
  }
}
