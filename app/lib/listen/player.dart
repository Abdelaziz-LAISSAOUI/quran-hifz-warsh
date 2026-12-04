// Listen to Yassin Al-Jazairi recite (Warsh 'an Nafi') from the surah
// recordings bundled in assets/audio (tools/cut_audio.py): offline.
//
// Each surah plays whole, as recorded, so the recitation flows from one ayah
// to the next; the ayah times (assets/audio-cuts.tsv) are only used to start
// from an ayah, to know which ayah is being recited, and to repeat it (1, 2,
// 3 times or forever) before going on. At a surah's end the next one starts,
// turning the page.

import 'dart:async';

import 'package:flutter/services.dart' show rootBundle;
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

import '../layout.dart';

class ListenPlayer extends ChangeNotifier {
  final Mushaf mushaf;

  /// An ayah starts being recited (to reveal it, or to show its page).
  void Function(PageLayout page, int ayahIndex)? onAyahStart;

  ListenPlayer(this.mushaf) {
    _subs.add(_audio.playerStateStream.listen(_onState));
    for (final p in mushaf.pages) {
      for (var i = 0; i < p.ayahs.length; i++) {
        _where[_key(p.ayahs[i].surah, p.ayahs[i].number)] = (p, i);
      }
    }
  }

  final _audio = AudioPlayer();
  final _subs = <StreamSubscription>[];
  Timer? _watch;

  /// Per surah, each ayah's [start, end) in its recording, in ms.
  Map<int, List<(int, int)>>? _times;
  final _where = <int, (PageLayout, int)>{};
  static int _key(int surah, int ayah) => surah * 1000 + ayah;

  /// The ayah being recited: shown in the bar, highlighted on the page.
  PageLayout? page;
  int? ayahIndex;
  bool get active => page != null;

  /// Times each ayah is played: 1, 2, 3, or 0 for again and again.
  int repeat = 1;
  int _played = 0; // times the current ayah has been heard through

  int? _surah; // the recording loaded
  bool _seeking = false; // a repeat's jump back, not yet done
  int _generation = 0;

  bool get playing => _audio.playing;
  Ayah? get ayah => page?.ayahs[ayahIndex!];

  /// The current ayah's place in its recording.
  (int, int) get _span => _times![ayah!.surah]![ayah!.number - 1];

  /// Where in the current ayah.
  Duration get position {
    if (!active || _times == null) return Duration.zero;
    final (s, e) = _span;
    final at = _audio.position.inMilliseconds.clamp(s, e) - s;
    return Duration(milliseconds: at);
  }

  /// How long the current ayah is.
  Duration get duration {
    if (!active || _times == null) return Duration.zero;
    final (s, e) = _span;
    return Duration(milliseconds: e - s);
  }

  Stream<Duration> get positionStream =>
      _audio.positionStream.map((_) => position);

  Future<void> _loadTimes() async {
    if (_times != null) return;
    final text = await rootBundle.loadString('assets/audio-cuts.tsv');
    final times = <int, List<(int, int)>>{};
    for (final line in text.split('\n')) {
      final f = line.split('\t');
      if (f.length < 4) continue;
      (times[int.parse(f[0])] ??= []).add((int.parse(f[2]), int.parse(f[3])));
    }
    _times = times;
  }

  /// Start reciting from [ayahIndex] of [page].
  Future<void> select(
    PageLayout page,
    int ayahIndex, {
    bool play = true,
  }) async {
    _played = 0;
    await _loadTimes();
    final a = page.ayahs[ayahIndex];
    await _goTo(a.surah, a.number, play: play);
  }

  Future<void> _goTo(int surah, int ayah, {required bool play}) async {
    final gen = ++_generation;
    final where = _where[_key(surah, ayah)];
    if (where == null) return stop();
    _setAyah(where.$1, where.$2);
    if (_surah != surah) {
      _surah = null;
      try {
        await _audio.setAsset(
          'assets/audio/${surah.toString().padLeft(3, '0')}.opus',
        );
      } catch (e) {
        debugPrint('listen: cannot load surah $surah: $e');
        if (gen == _generation) stop();
        return;
      }
      if (gen != _generation) return;
      _surah = surah;
    }
    await _audio.seek(Duration(milliseconds: _times![surah]![ayah - 1].$1));
    if (gen != _generation) return;
    if (play) {
      _startWatch();
      unawaited(_audio.play());
    }
    notifyListeners();
  }

  void _setAyah(PageLayout page, int ayahIndex) {
    final changed = this.page != page || this.ayahIndex != ayahIndex;
    this.page = page;
    this.ayahIndex = ayahIndex;
    if (changed) {
      onAyahStart?.call(page, ayahIndex);
      notifyListeners();
    }
  }

  /// Follows the recitation: which ayah, and the end of the current one.
  void _startWatch() {
    _watch?.cancel();
    _watch = Timer.periodic(const Duration(milliseconds: 40), (_) => _tick());
  }

  void _tick() {
    if (!active || !_audio.playing || _surah == null || _seeking) return;
    if (ayah!.surah != _surah) return; // a new surah is loading
    final times = _times![_surah!]!;
    final at = _audio.position.inMilliseconds;
    final (start, end) = _span;
    if (at >= start && at < end) return;
    if (at >= end && at < end + 1500) {
      // the ayah has just ended: again, or on to the next one
      _played++;
      if (repeat == 0 || _played < repeat) {
        _seeking = true;
        _audio
            .seek(Duration(milliseconds: start))
            .whenComplete(() => _seeking = false);
        return;
      }
      _played = 0;
      final next = ayah!.number + 1;
      if (next > times.length) {
        _nextSurah();
        return;
      }
      final w = _where[_key(_surah!, next)]!;
      _setAyah(w.$1, w.$2);
      return;
    }
    // moved by a seek: find the ayah being heard
    for (var i = 0; i < times.length; i++) {
      if (at < times[i].$2) {
        final w = _where[_key(_surah!, i + 1)]!;
        _played = 0;
        _setAyah(w.$1, w.$2);
        return;
      }
    }
    _nextSurah();
  }

  void _nextSurah() {
    if (_surah == null) return;
    if (_surah! >= 114) {
      _audio.pause();
      notifyListeners();
      return;
    }
    _goTo(_surah! + 1, 1, play: true);
  }

  void _onState(PlayerState s) {
    if (s.processingState == ProcessingState.completed && active) {
      _nextSurah();
    }
    notifyListeners();
  }

  void toggle() {
    if (!active || _times == null) return;
    if (_audio.playing) {
      _audio.pause();
    } else {
      final (s, e) = _span;
      final at = _audio.position.inMilliseconds;
      if (at < s || at >= e) _audio.seek(Duration(milliseconds: s));
      _startWatch();
      _audio.play();
    }
  }

  /// ±[d] in the recording (may go into the ayah before or after).
  void seekBy(Duration d) {
    if (!active || _times == null || _surah == null) return;
    final times = _times![_surah!]!;
    final at = (_audio.position + d).inMilliseconds.clamp(
      times.first.$1,
      times.last.$2 - 1,
    );
    _audio.seek(Duration(milliseconds: at));
    if (!_audio.playing) _tickPaused(at);
  }

  /// While paused the watch does not run: follow a seek by hand.
  void _tickPaused(int at) {
    final times = _times![_surah!]!;
    for (var i = 0; i < times.length; i++) {
      if (at < times[i].$2) {
        final w = _where[_key(_surah!, i + 1)]!;
        _played = 0;
        _setAyah(w.$1, w.$2);
        return;
      }
    }
  }

  /// To [d] into the current ayah.
  void seekTo(Duration d) {
    if (!active || _times == null) return;
    _audio.seek(Duration(milliseconds: _span.$1 + d.inMilliseconds));
  }

  /// Next (+1) or previous (-1) ayah. Back goes to the ayah's start first
  /// when more than 3 s in.
  void skip(int step) {
    if (!active || _times == null) return;
    if (step < 0 && position > const Duration(seconds: 3)) {
      seekTo(Duration.zero);
      return;
    }
    final p = page!;
    var i = ayahIndex! + step;
    var pg = p;
    if (i < 0) {
      if (p.index == 0) return;
      pg = mushaf.pages[p.index - 1];
      i = pg.ayahs.length - 1;
    } else if (i >= p.ayahs.length) {
      if (p.index + 1 >= mushaf.pages.length) return;
      pg = mushaf.pages[p.index + 1];
      i = 0;
    }
    _played = 0;
    final a = pg.ayahs[i];
    _goTo(a.surah, a.number, play: _audio.playing);
  }

  /// 1 → 2 → 3 → forever → 1.
  void cycleRepeat() {
    repeat = switch (repeat) {
      1 => 2,
      2 => 3,
      3 => 0,
      _ => 1,
    };
    _played = 0;
    notifyListeners();
  }

  void stop() {
    _generation++;
    _watch?.cancel();
    _audio.pause();
    page = null;
    ayahIndex = null;
    _played = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    _watch?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    _audio.dispose();
    super.dispose();
  }
}
