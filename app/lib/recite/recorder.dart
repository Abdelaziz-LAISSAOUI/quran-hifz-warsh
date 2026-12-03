// Listens continuously as 16 kHz mono, from a headset mic when there is one,
// and tells when the reciter pauses (a breath, a waqf).
//
// Bluetooth earbuds: their mic only works over the headset (SCO) link, which
// the record plugin opens for us (manageBluetooth). Wired EarPods: picked
// explicitly too, so the label we show is the mic really in use.

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

import 'mel.dart' show sampleRate;

enum MicKind { bluetooth, wired, usb, phone }

class Mic {
  final String label;
  final MicKind kind;

  const Mic(this.label, this.kind);
}

/// The headset to record from, if any: Bluetooth > wired > USB.
InputDevice? pickHeadset(List<InputDevice> devices) {
  const order = [
    InputDeviceType.bluetoothSco,
    InputDeviceType.bluetoothLe,
    InputDeviceType.wiredHeadset,
    InputDeviceType.usb,
  ];
  for (final t in order) {
    for (final d in devices) {
      if (d.type == t) return d;
    }
  }
  return null;
}

MicKind _kind(InputDeviceType t) => switch (t) {
  InputDeviceType.bluetoothSco ||
  InputDeviceType.bluetoothLe ||
  InputDeviceType.bluetoothA2dp => MicKind.bluetooth,
  InputDeviceType.wiredHeadset => MicKind.wired,
  InputDeviceType.usb => MicKind.usb,
  _ => MicKind.phone,
};

/// A growing buffer of float samples that can drop its start.
class Samples {
  Float32List _data = Float32List(sampleRate * 30);
  int _start = 0, _end = 0;

  int get length => _end - _start;

  void add(double x) {
    if (_end == _data.length) {
      final live = length;
      final grown = Float32List(math.max(_data.length, live * 2));
      grown.setRange(0, live, _data, _start);
      _data = grown;
      _start = 0;
      _end = live;
    }
    _data[_end++] = x;
  }

  /// A copy of the samples.
  Float32List copy() => Float32List.fromList(
    Float32List.sublistView(_data, _start, _end),
  );

  void dropFront(int n) => _start = math.min(_end, _start + n);

  void clear() => _start = _end = 0;
}

class ReciteRecorder {
  static const _window = sampleRate ~/ 10; // 100 ms
  static const _quietWindowsForPause = 6; // a breath: 0.6 s

  final _rec = AudioRecorder();
  StreamSubscription<Uint8List>? _sub;

  /// What was heard since the last [Samples.clear] / [Samples.dropFront].
  final samples = Samples();

  /// 0..1, for a level meter.
  final level = ValueNotifier<double>(0);
  Mic mic = const Mic('', MicKind.phone);

  // pause detection
  final _pending = Float32List(_window);
  int _filled = 0;
  double _noise = double.infinity;
  bool _spoke = false;
  int _quiet = 0;

  /// Called when the reciter stops for a breath after speaking.
  VoidCallback? onPause;

  /// Called every 100 ms of speech.
  VoidCallback? onSpeech;

  /// True while quiet after speech (the audio so far ends in a pause).
  bool get paused => !_spoke || _quiet >= _quietWindowsForPause;

  bool get recording => _sub != null;

  /// False when the microphone permission was refused.
  Future<bool> start() async {
    if (!await _rec.hasPermission()) return false;
    final headset = pickHeadset(await _rec.listInputDevices());
    mic = headset == null
        ? const Mic('', MicKind.phone)
        : Mic(headset.label, _kind(headset.type));
    samples.clear();
    _filled = 0;
    _noise = double.infinity;
    _spoke = false;
    _quiet = 0;
    final stream = await _rec.startStream(
      RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: sampleRate,
        numChannels: 1,
        device: headset,
        // the headset going away mid-recitation: carry on with the next mic
        audioRouteChange: AudioRouteChangeMode.follow,
        androidConfig: const AndroidRecordConfig(manageBluetooth: true),
      ),
    );
    _sub = stream.listen(_onData);
    return true;
  }

  void _onData(Uint8List chunk) {
    final v = ByteData.sublistView(chunk);
    for (var i = 0; i + 1 < chunk.length; i += 2) {
      final x = v.getInt16(i, Endian.little) / 32768;
      samples.add(x);
      _pending[_filled++] = x;
      if (_filled == _window) _endWindow();
    }
  }

  void _endWindow() {
    _filled = 0;
    var s = 0.0;
    for (final x in _pending) {
      s += x * x;
    }
    final rms = math.sqrt(s / _window);
    level.value = math.min(1, math.sqrt(rms * 10));
    // the noise floor: the quietest moment so far, slowly forgotten
    _noise = math.max(0.002, math.min(_noise * 1.002, rms));
    final speaking = rms > math.max(0.01, _noise * 4);
    if (speaking) {
      _spoke = true;
      _quiet = 0;
      onSpeech?.call();
    } else if (_spoke && ++_quiet == _quietWindowsForPause) {
      onPause?.call();
    }
  }

  Future<void> stop() async {
    final sub = _sub;
    _sub = null;
    level.value = 0;
    try {
      await _rec.stop();
    } catch (e) {
      debugPrint('recite: recorder stop failed: $e');
    }
    await sub?.cancel();
    samples.clear();
  }

  Future<void> dispose() async {
    await stop();
    await _rec.dispose();
    level.dispose();
  }
}
