// tajweed-v2 (Hisnlabs, Apache-2.0) on the phone: audio → phonetic script.
//
// Mirrors the model's inference.py: 0.4 s of silence around the audio,
// Whisper log-mel, an even number of frames (at most 3000 = 30 s), then CTC
// best path (argmax, repeats collapsed, blank 0 dropped). Longer recitations
// are cut at their quietest moment into pieces the model can take.

import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';

import 'mel.dart';

const modelAsset = 'assets/models/tajweed-v2-int8.onnx';
const riwayaWarsh = 1; // the model's riwaya input: 0 = Hafs, 1 = Warsh

const _lead =
    sampleRate * 4 ~/ 10; // 0.4 s: training clips start and end in silence
const _maxFrames = 3000;

/// The longest piece fed to the model: 30 s minus the silence around it.
const maxPiece = (_maxFrames * hopLength) - 2 * _lead - hopLength;

class Heard {
  /// Phonetic script, one code unit per symbol.
  final String script;

  /// Model confidence per symbol.
  final List<double> probs;

  /// Time (s from the start of the recording) of each symbol.
  final List<double> times;

  const Heard(this.script, this.probs, this.times);
}

/// CTC best path over [logprobs] ([frames * classes], natural log).
/// [step] = seconds per frame; [offset] is added to every time.
Heard ctcDecode(
  List<double> logprobs,
  int classes,
  List<String> symbols, {
  required double step,
  double offset = 0,
}) {
  final frames = logprobs.length ~/ classes;
  final b = StringBuffer();
  final probs = <double>[], times = <double>[];
  var prev = 0;
  for (var t = 0; t < frames; t++) {
    var best = 0;
    var bestV = logprobs[t * classes];
    for (var c = 1; c < classes; c++) {
      final v = logprobs[t * classes + c];
      if (v > bestV) {
        bestV = v;
        best = c;
      }
    }
    if (best != prev && best != 0) {
      b.write(symbols[best - 1]);
      probs.add(math.exp(bestV));
      times.add((t + 0.5) * step + offset);
    }
    prev = best;
  }
  return Heard(b.toString(), probs, times);
}

/// [start, end) sample ranges of at most [maxLen] samples covering [audio],
/// cut at the quietest 100 ms in the last third of each piece (a breath).
List<(int, int)> splitPieces(Float32List audio, {int maxLen = maxPiece}) {
  const win = sampleRate ~/ 10;
  final pieces = <(int, int)>[];
  var start = 0;
  while (audio.length - start > maxLen) {
    final end = start + maxLen;
    var cut = end;
    var quietest = double.infinity;
    for (var s = start + maxLen * 2 ~/ 3; s + win <= end; s += win ~/ 2) {
      var e = 0.0;
      for (var i = s; i < s + win; i++) {
        e += audio[i] * audio[i];
      }
      if (e < quietest) {
        quietest = e;
        cut = s + win ~/ 2;
      }
    }
    pieces.add((start, cut));
    start = cut;
  }
  pieces.add((start, audio.length));
  return pieces;
}

/// Model input for one piece: silence-padded log-mel, an even frame count.
({Float32List mel, int frames}) prepare(Float32List piece) {
  final padded = Float32List(piece.length + 2 * _lead)
    ..setRange(_lead, _lead + piece.length, piece);
  final m = logMel(padded);
  final keep = math.min(_maxFrames, m.frames ~/ 2 * 2);
  return (mel: keepFrames(m.data, m.frames, keep), frames: keep);
}

class TajweedModel {
  final OrtSession _session;
  final List<String> _symbols;

  TajweedModel._(this._session, this._symbols);

  static Future<TajweedModel> load(List<String> symbols) async {
    final session = await OnnxRuntime().createSessionFromAsset(modelAsset);
    return TajweedModel._(session, symbols);
  }

  /// What the model hears in 16 kHz mono [audio] (any length).
  Future<Heard> hear(Float32List audio, {int riwaya = riwayaWarsh}) async {
    final script = StringBuffer();
    final probs = <double>[], times = <double>[];
    for (final (start, end) in splitPieces(audio)) {
      final piece = Float32List.sublistView(audio, start, end);
      if (piece.length < hopLength * 4) continue;
      final input = await Isolate.run(() => prepare(piece));
      final mel = await OrtValue.fromList(input.mel, [1, nMels, input.frames]);
      final rw = await OrtValue.fromList(Int64List.fromList([riwaya]), [1]);
      try {
        final out = await _session.run({'mel': mel, 'riwaya': rw});
        final lp = out['logprobs']!;
        final classes = lp.shape.last;
        final flat = (await lp.asFlattenedList()).cast<num>();
        final data = [for (final v in flat) v.toDouble()];
        for (final v in out.values) {
          await v.dispose();
        }
        final outFrames = data.length ~/ classes;
        final paddedSec = (piece.length + 2 * _lead) / sampleRate;
        final h = ctcDecode(
          data,
          classes,
          _symbols,
          step: paddedSec / outFrames,
          offset: (start - _lead) / sampleRate,
        );
        script.write(h.script);
        probs.addAll(h.probs);
        times.addAll(h.times);
      } finally {
        await mel.dispose();
        await rw.dispose();
      }
    }
    return Heard(script.toString(), probs, times);
  }

  Future<void> close() => _session.close();
}
