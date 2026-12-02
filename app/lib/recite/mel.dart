// Whisper's 80-bin log-mel spectrogram, the input of the tajweed-v2 model.
//
// A port of faster_whisper's FeatureExtractor called with padding=0 (what the
// model was trained on): 25 ms Hann windows every 10 ms, reflect-padded,
// Slaney mel filters, log10, clamped to 8 below the max, scaled (x + 4) / 4.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:fftea/fftea.dart';

const sampleRate = 16000;
const nFft = 400;
const hopLength = 160;
const nMels = 80;
const _nBins = nFft ~/ 2 + 1; // 201

final Float64List _window = Float64List.fromList([
  for (var i = 0; i < nFft; i++) 0.5 - 0.5 * math.cos(2 * math.pi * i / nFft),
]);

/// [nMels][_nBins] row-major.
final Float64List _filters = _melFilters();

Float64List _melFilters() {
  const minMel = 0.0, maxMel = 45.245640471924965;
  const fSp = 200.0 / 3, minLogHz = 1000.0, minLogMel = minLogHz / fSp;
  final logStep = math.log(6.4) / 27.0;
  final freqs = List<double>.generate(nMels + 2, (i) {
    final mel = minMel + (maxMel - minMel) * i / (nMels + 1);
    return mel >= minLogMel
        ? minLogHz * math.exp(logStep * (mel - minLogMel))
        : fSp * mel;
  });
  final w = Float64List(nMels * _nBins);
  for (var m = 0; m < nMels; m++) {
    final enorm = 2.0 / (freqs[m + 2] - freqs[m]);
    for (var k = 0; k < _nBins; k++) {
      final f = k * sampleRate / nFft;
      final lower = (f - freqs[m]) / (freqs[m + 1] - freqs[m]);
      final upper = (freqs[m + 2] - f) / (freqs[m + 2] - freqs[m + 1]);
      w[m * _nBins + k] = math.max(0.0, math.min(lower, upper)) * enorm;
    }
  }
  return w;
}

/// Log-mel of 16 kHz mono [audio]: [nMels * frames] mel-major (the model's
/// [80, frames] layout), with frames = audio.length ~/ hopLength.
({Float32List data, int frames}) logMel(Float32List audio) {
  final n = audio.length;
  const pad = nFft ~/ 2;
  // reflect padding (numpy 'reflect': the edge sample is not repeated)
  double at(int i) {
    var j = i - pad;
    if (j < 0) j = -j;
    if (j >= n) j = 2 * (n - 1) - j;
    return audio[j];
  }

  final frames = n ~/ hopLength; // 1 + n ~/ hop frames, minus the last one
  final out = Float32List(nMels * frames);
  final fft = FFT(nFft);
  final buf = Float64List(nFft);
  final power = Float64List(_nBins);
  var maxLog = double.negativeInfinity;
  for (var t = 0; t < frames; t++) {
    final start = t * hopLength;
    for (var i = 0; i < nFft; i++) {
      buf[i] = at(start + i) * _window[i];
    }
    final spec = fft.realFft(buf);
    for (var k = 0; k < _nBins; k++) {
      final c = spec[k];
      power[k] = c.x * c.x + c.y * c.y;
    }
    for (var m = 0; m < nMels; m++) {
      var s = 0.0;
      final row = m * _nBins;
      for (var k = 0; k < _nBins; k++) {
        s += _filters[row + k] * power[k];
      }
      final v = math.log(math.max(s, 1e-10)) / math.ln10;
      out[m * frames + t] = v;
      if (v > maxLog) maxLog = v;
    }
  }
  final floor = maxLog - 8.0;
  for (var i = 0; i < out.length; i++) {
    out[i] = (math.max(out[i], floor) + 4.0) / 4.0;
  }
  return (data: out, frames: frames);
}

/// The first [keep] frames of a mel-major [nMels * frames] spectrogram.
Float32List keepFrames(Float32List mel, int frames, int keep) {
  if (keep == frames) return mel;
  final out = Float32List(nMels * keep);
  for (var m = 0; m < nMels; m++) {
    out.setRange(m * keep, (m + 1) * keep, mel, m * frames);
  }
  return out;
}
