// Recite to reveal: listens while the reciter goes on, and reveals each line
// of the page once its words have been said right.
//
// The audio since the last pause is checked at every breath, and every few
// seconds during a long stretch without one; what the model hears is
// followed word by word (follow.dart). With detectMistakes on, a wrong word
// (as strict as the reciter chose) either stops the session on it, showing
// the right word, or is marked in red as the recitation goes on
// (stopOnMistake). Off, lines just open as they are recited.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../layout.dart';
import '../memorize.dart';
import 'follow.dart';
import 'lines.dart';
import 'mel.dart' show sampleRate;
import 'model.dart';
import 'recorder.dart';
import 'reference.dart';

export 'follow.dart' show Strictness;

// Reciter's choices, saved by main.dart.

/// Point out wrong words (false: recite to reveal only).
final detectMistakes = ValueNotifier<bool>(true);

/// How wrong a word must be to count as a mistake.
final mistakeStrictness = ValueNotifier<Strictness>(Strictness.lenient);

/// Stop on a mistake (true) or mark it and go on.
final stopOnMistake = ValueNotifier<bool>(true);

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

enum ReciteState { off, preparing, listening, mistake, error }

enum ReciteError { model, permission, failed }

/// A wrong word: the one the session stopped on, or the last one marked.
class ReciteMistake {
  final String surahName;
  final int ayah;

  /// The word as printed, and the one after it, to show as a correction.
  final String word;
  final String? next;

  /// Why: what the model heard of the word, and how it differs.
  final WordDiff why;

  const ReciteMistake(
    this.surahName,
    this.ayah,
    this.word,
    this.next,
    this.why,
  );
}

class ReciteSession extends ChangeNotifier {
  final Mushaf mushaf;
  final MemorizeController memo;

  /// The page was recited to its end: turn to the next one.
  final VoidCallback onPageDone;

  ReciteSession({
    required this.mushaf,
    required this.memo,
    required this.onPageDone,
  }) {
    memo.addListener(_onMemoChanged);
  }

  /// Made on the first start: opening the recorder has a cost.
  ReciteRecorder get recorder => _recorder ??= ReciteRecorder();
  ReciteRecorder? _recorder;
  ReciteEngine? _engine;

  ReciteState state = ReciteState.off;
  ReciteError? error;

  /// Stopped on this one (state mistake), or the last one marked while
  /// going on.
  ReciteMistake? mistake;

  /// The ayah being recited, for the listening bar.
  int? ayahNumber;

  bool get active => state != ReciteState.off;

  PageLayout? _page;

  // Where the reciter is: the audio in the recorder starts at this word.
  int _ayahIndex = 0, _word = 0;

  /// Words of each ayah of the page, and the words each chunk needs.
  final _words = <int, AyahRef?>{};
  final _needed = <int, List<int>>{};

  bool _busy = false, _again = false;
  int _generation = 0; // bumped whenever the audio or position is reset
  int _speechSinceCheck = 0; // 100 ms windows
  bool _selfChange = false;
  bool _pageDone = false; // waiting for the reader to turn the page
  int _revealedCount = 0;
  Timer? _idle;

  static const _checkEvery = 30; // 3 s of speech without a pause
  static const _maxAudio = 25 * sampleRate;
  static const _idleStop = Duration(minutes: 2);

  // ---- control ----

  Future<void> start(PageLayout page) async {
    if (active) return;
    _setState(ReciteState.preparing);
    try {
      _engine ??= await ReciteEngine.instance;
    } catch (e) {
      debugPrint('recite: model failed to load: $e');
      return _fail(ReciteError.model);
    }
    if (state != ReciteState.preparing) return; // stopped meanwhile
    _setPage(page);
    if (!await recorder.start()) return _fail(ReciteError.permission);
    if (state != ReciteState.preparing) {
      await recorder.stop();
      return;
    }
    recorder.onPause = () => _check();
    recorder.onSpeech = _onSpeech;
    _armIdle();
    _setState(ReciteState.listening);
  }

  Future<void> stop() async {
    if (!active) return;
    _generation++;
    _idle?.cancel();
    _recorder?.onPause = _recorder?.onSpeech = null;
    _setState(ReciteState.off);
    mistake = null;
    error = null;
    await _recorder?.stop();
  }

  /// Go on after a mistake, from the word that was wrong.
  void resume() {
    if (state != ReciteState.mistake) return;
    mistake = null;
    _resetAudio();
    _setState(ReciteState.listening);
  }

  /// The reader turned the page.
  void pageChanged(PageLayout page) {
    if (!active || page.index == _page?.index) return;
    _setPage(page);
    mistake = null;
    if (state == ReciteState.mistake) _setState(ReciteState.listening);
    notifyListeners();
  }

  @override
  void dispose() {
    memo.removeListener(_onMemoChanged);
    _idle?.cancel();
    _generation++;
    _recorder?.dispose();
    super.dispose();
  }

  // ---- position ----

  void _setPage(PageLayout page) {
    _page = page;
    _pageDone = false;
    _words.clear();
    _needed.clear();
    _syncToPage();
  }

  /// Start at the first line still hidden.
  void _syncToPage() {
    final page = _page!;
    _revealedCount = memo.of(page).revealed.length;
    final chunk = memo.firstHidden(page);
    if (chunk == null) {
      _ayahIndex = page.ayahs.length;
      _word = 0;
    } else {
      _ayahIndex = chunk.ayahIndex;
      final k = page.ayahs[_ayahIndex].chunkIds.indexOf(chunk.id);
      _word = k == 0 ? 0 : _neededFor(_ayahIndex)[k - 1];
    }
    _updateAyahNumber();
    _resetAudio();
  }

  void _updateAyahNumber() {
    final page = _page!;
    ayahNumber = _ayahIndex < page.ayahs.length
        ? page.ayahs[_ayahIndex].number
        : null;
  }

  void _resetAudio() {
    _generation++;
    _speechSinceCheck = 0;
    recorder.samples.clear();
  }

  /// A tap, undo or "hide all" on the page: listen from the new position.
  void _onMemoChanged() {
    if (_selfChange || !active || _page == null) return;
    final count = memo.of(_page!).revealed.length;
    if (count == _revealedCount) return;
    _syncToPage();
    if (state == ReciteState.mistake) {
      mistake = null;
      _setState(ReciteState.listening);
    }
    notifyListeners();
  }

  AyahRef? _refOf(int ayahIndex) => _words.putIfAbsent(ayahIndex, () {
    final a = _page!.ayahs[ayahIndex];
    return _engine!.reference.of(a.surah, a.number);
  });

  List<int> _neededFor(int ayahIndex) => _needed.putIfAbsent(ayahIndex, () {
    final page = _page!;
    final words = _refOf(ayahIndex)?.words ?? const <String>[];
    return wordsNeededPerChunk(page, page.ayahs[ayahIndex], words);
  });

  /// The words still to say on this page, from the current position.
  List<ExpectedWord> _expected({int maxSymbols = 1 << 30}) {
    final page = _page!;
    final out = <ExpectedWord>[];
    var symbols = 0;
    for (var a = _ayahIndex; a < page.ayahs.length; a++) {
      final ref = _refOf(a);
      if (ref == null) continue;
      for (var w = a == _ayahIndex ? _word : 0; w < ref.words.length; w++) {
        final (s, e) = ref.script.isEmpty ? (0, 0) : ref.spans[w];
        out.add(
          ExpectedWord(
            a,
            w,
            ref.words[w],
            ref.script.substring(s, e),
            ayahEnd: w == ref.words.length - 1,
          ),
        );
        symbols += e - s;
        if (symbols > maxSymbols) return out;
      }
    }
    return out;
  }

  // ---- listening ----

  void _armIdle() {
    _idle?.cancel();
    _idle = Timer(_idleStop, stop);
  }

  void _onSpeech() {
    _armIdle();
    if (++_speechSinceCheck >= _checkEvery) _check();
  }

  Future<void> _check() async {
    if (state != ReciteState.listening) return;
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    _speechSinceCheck = 0;
    try {
      await _checkOnce();
    } catch (e, st) {
      debugPrint('recite: check failed: $e\n$st');
      _fail(ReciteError.failed);
    } finally {
      _busy = false;
    }
    if (_again && state == ReciteState.listening) {
      _again = false;
      unawaited(_check());
    }
  }

  Future<void> _checkOnce() async {
    if (_pageDone) return;
    final generation = _generation;
    final atPause = recorder.paused;
    final audio = recorder.samples.copy();
    if (audio.length < sampleRate ~/ 4) return;

    final sw = Stopwatch()..start();
    final heard = await _engine!.model.hear(audio);
    if (generation != _generation || state != ReciteState.listening) return;
    // what was heard is a few seconds long: look a bit further than that
    final expected = _expected(maxSymbols: heard.script.length * 2 + 60);
    final detect = detectMistakes.value;
    final r = follow(
      expected,
      HeardScript(heard.script, heard.times, heard.probs),
      atPause: atPause,
      strictness: mistakeStrictness.value,
    );
    debugPrint(
      'recite: ${(audio.length / sampleRate).toStringAsFixed(1)} s '
      'in ${sw.elapsedMilliseconds} ms, pause=$atPause, '
      'settled ${r.settled}/${expected.length}, errors ${r.errors}, '
      'weights ${[for (final w in r.weights) w.toStringAsFixed(2)]}, '
      '${mistakeStrictness.value.name} mistakes ${r.mistakes}'
      '${[for (final m in r.mistakes) ' ${expected[m].text}: heard ${r.why[m]!.heard} ${r.why[m]!.edits}'].join()}',
    );

    final page = _page!;
    final stops = stopOnMistake.value;
    final mistakes = detect ? r.mistakes : const <int>[];
    final firstMistake = mistakes.isEmpty ? null : mistakes.first;

    if (firstMistake != null && stops) {
      // show what was said right, then stop on the wrong word
      _revealUpTo(expected, firstMistake);
      final w = expected[firstMistake];
      _markMistake(w);
      _ayahIndex = w.ayahIndex;
      _word = w.word;
      _updateAyahNumber();
      mistake = _mistakeAt(expected, firstMistake, r);
      recorder.samples.clear();
      _generation++;
      _setState(ReciteState.mistake);
      return;
    }

    for (final m in mistakes) {
      _markMistake(expected[m]);
    }
    if (mistakes.isNotEmpty) mistake = _mistakeAt(expected, mistakes.last, r);
    _revealUpTo(expected, r.settled);

    // At a pause (or when the audio grows long), move on: the audio is cut
    // after the settled words and the position follows.
    final long = audio.length > _maxAudio;
    if (r.settled > 0 && r.cutAt != null && (atPause || long)) {
      final cut = r.cutAt!.isInfinite
          ? audio.length
          : (r.cutAt! * sampleRate).round().clamp(0, audio.length);
      recorder.samples.dropFront(cut);
      if (r.settled < expected.length) {
        _ayahIndex = expected[r.settled].ayahIndex;
        _word = expected[r.settled].word;
      } else {
        _ayahIndex = page.ayahs.length;
        _word = 0;
      }
      _updateAyahNumber();
      _generation++;
    } else if (long) {
      // nothing recognised for a long time: keep the last few seconds only
      recorder.samples.dropFront(audio.length - 10 * sampleRate);
      _generation++;
    }
    notifyListeners();

    if (memo.isComplete(page) || _ayahIndex >= page.ayahs.length) {
      _pageDone = true;
      _selfReveal(() => memo.showAll(page));
      if (page.index + 1 < mushaf.pages.length) {
        onPageDone(); // the reader turns the page and calls pageChanged
      } else {
        await stop();
      }
    }
  }

  ReciteMistake _mistakeAt(List<ExpectedWord> expected, int m, FollowResult r) {
    final w = expected[m];
    final a = _page!.ayahs[w.ayahIndex];
    final next = m + 1 < expected.length ? expected[m + 1] : null;
    return ReciteMistake(
      mushaf.surahs[a.surah - 1].nameAr,
      a.number,
      w.text,
      next?.ayahIndex == w.ayahIndex ? next!.text : null,
      r.why[m]!,
    );
  }

  /// Reveals every chunk whose words are among the first [count] expected.
  void _revealUpTo(List<ExpectedWord> expected, int count) {
    if (count == 0) return;
    final page = _page!;
    final revealed = memo.of(page).revealed;
    final ids = <int>[];
    // whole ayat before the last one reached
    final lastAyah = expected[count - 1].ayahIndex;
    final saidInLast = expected[count - 1].word + 1;
    for (var a = _ayahIndex; a <= lastAyah; a++) {
      final chunkIds = page.ayahs[a].chunkIds;
      final needed = _neededFor(a);
      for (var k = 0; k < chunkIds.length; k++) {
        final done = a < lastAyah || needed[k] <= saidInLast;
        if (done && !revealed.contains(chunkIds[k])) ids.add(chunkIds[k]);
      }
    }
    if (ids.isNotEmpty) _selfReveal(() => memo.reveal(page, ids));
  }

  void _markMistake(ExpectedWord w) {
    final page = _page!;
    final k = chunkOfWord(_neededFor(w.ayahIndex), w.word);
    final id = page.ayahs[w.ayahIndex].chunkIds[k];
    _selfReveal(() => memo.reveal(page, [id], mistake: true));
  }

  void _selfReveal(VoidCallback f) {
    _selfChange = true;
    try {
      f();
    } finally {
      _selfChange = false;
      if (_page != null) _revealedCount = memo.of(_page!).revealed.length;
    }
  }

  void _fail(ReciteError e) {
    error = e;
    _idle?.cancel();
    _generation++;
    _recorder?.onPause = _recorder?.onSpeech = null;
    unawaited(_recorder?.stop());
    _setState(ReciteState.error);
  }

  void _setState(ReciteState s) {
    state = s;
    notifyListeners();
  }
}
