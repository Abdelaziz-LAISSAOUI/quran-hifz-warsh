// Records one recitation as 16 kHz mono, from a headset mic when there is one.
//
// Bluetooth earbuds: their mic only works over the headset (SCO) link, which
// the record plugin opens for us (manageBluetooth). Wired EarPods: picked
// explicitly too, so the label we show is the mic really in use.

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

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

class ReciteRecorder {
  static const _window = 1600; // 100 ms
  static const _quietWindowsToStop = 30; // 3 s of silence after speech
  static const maxDuration = Duration(minutes: 4);

  final _rec = AudioRecorder();
  final _bytes = BytesBuilder(copy: false);
  StreamSubscription<Uint8List>? _sub;
  Timer? _limit;

  /// 0..1, for a level meter.
  final level = ValueNotifier<double>(0);
  Mic mic = const Mic('', MicKind.phone);

  // silence detection
  final _pending = <double>[];
  double _noise = double.infinity;
  bool _spoke = false;
  int _quiet = 0;
  VoidCallback? _onSilence;

  /// False when the microphone permission was refused.
  Future<bool> start({VoidCallback? onSilence}) async {
    if (!await _rec.hasPermission()) return false;
    final headset = pickHeadset(await _rec.listInputDevices());
    mic = headset == null
        ? const Mic('', MicKind.phone)
        : Mic(headset.label, _kind(headset.type));
    _bytes.clear();
    _pending.clear();
    _noise = double.infinity;
    _spoke = false;
    _quiet = 0;
    _onSilence = onSilence;
    final stream = await _rec.startStream(
      RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
        device: headset,
        // the headset going away mid-recitation: carry on with the next mic
        audioRouteChange: AudioRouteChangeMode.follow,
        androidConfig: const AndroidRecordConfig(manageBluetooth: true),
      ),
    );
    _sub = stream.listen(_onData);
    _limit = Timer(maxDuration, () => _onSilence?.call());
    return true;
  }

  void _onData(Uint8List chunk) {
    _bytes.add(chunk);
    final v = ByteData.sublistView(chunk);
    for (var i = 0; i + 1 < chunk.length; i += 2) {
      _pending.add(v.getInt16(i, Endian.little) / 32768);
      if (_pending.length == _window) _endWindow();
    }
  }

  void _endWindow() {
    var s = 0.0;
    for (final x in _pending) {
      s += x * x;
    }
    _pending.clear();
    final rms = math.sqrt(s / _window);
    level.value = math.min(1, math.sqrt(rms * 10));
    _noise = math.max(0.002, math.min(_noise, rms));
    final speaking = rms > math.max(0.01, _noise * 4);
    if (speaking) {
      _spoke = true;
      _quiet = 0;
    } else if (_spoke && ++_quiet == _quietWindowsToStop) {
      _onSilence?.call();
    }
  }

  /// Stops and returns the recording as float samples.
  Future<Float32List> stop() async {
    _limit?.cancel();
    await _rec.stop();
    await _sub?.cancel();
    _sub = null;
    level.value = 0;
    final b = _bytes.takeBytes();
    final v = ByteData.sublistView(b);
    return Float32List.fromList([
      for (var i = 0; i + 1 < b.length; i += 2)
        v.getInt16(i, Endian.little) / 32768,
    ]);
  }

  Future<void> cancel() async {
    _limit?.cancel();
    await _rec.cancel();
    await _sub?.cancel();
    _sub = null;
  }

  Future<void> dispose() async {
    await cancel();
    await _rec.dispose();
    level.dispose();
  }
}
