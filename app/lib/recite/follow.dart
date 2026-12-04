// Follows a recitation as it goes: which of the expected words have been said,
// and whether one of them was said wrong.
//
// What was heard is aligned with the words still hidden, from where the
// reciter is, across ayat. What was heard before them (a basmala, the
// isti'adha, the reciter going back over words already done) and after them
// (the word being said, or a word said wrong just before a pause: it is
// judged when the recitation goes on) is left out, at a small cost per
// symbol, less than an edit.
//
// This judges memorization, not tajweed: tajweed marks are reduced to the
// sound they colour (ikhfa ں → ن, imala → fatha, tasheel → hamza…) or
// dropped (qalqalah, sakt), and repeated symbols are collapsed, so madd
// lengths don't count. How wrong a word must be to count as a
// mistake is the reciter's choice (Strictness): each edit weighs as much as
// the model was sure of what it heard, so a sound it barely made out counts
// little, and the end of a word before a pause (waqf) is forgiven.

import 'dart:math' as math;
import 'dart:typed_data';

/// One word the reciter is expected to say.
class ExpectedWord {
  /// Index of its ayah on the page, and of the word in that ayah.
  final int ayahIndex;
  final int word;

  /// As printed in the mushaf, to show it as a correction.
  final String text;

  /// The phonetic script the model writes for it (may be empty).
  final String script;

  /// The last word of its ayah: its ending may be said as at a pause.
  final bool ayahEnd;

  const ExpectedWord(
    this.ayahIndex,
    this.word,
    this.text,
    this.script, {
    this.ayahEnd = false,
  });
}

/// What was heard: one symbol per code unit, with the time each was said
/// and how sure the model was of it (0..1; 1 when not known).
class HeardScript {
  final String script;
  final List<double> times;
  final List<double>? probs;

  const HeardScript(this.script, this.times, [this.probs]);
}

/// How wrong a word must be to count as a mistake.
enum Strictness {
  /// Half the word or more (at least 2 edits): a skipped or changed word.
  lenient,

  /// About two sounds the model is sure of: a changed harakah pair
  /// (kataba / kutiba), a dropped letter, an added wa.
  balanced,

  /// One sound the model is sure of: a single harakah.
  strict,
}

/// Tajweed marks the model writes, reduced to what a memorizer must say:
/// the sound they colour, or nothing ('').
const _plain = {
  'ں': 'ن', // noon of ikhfa
  '۾': 'م', // meem of iqlab
  '۪': 'َ', // fatha with imala / taqlil
  'ـ': 'ا', // alif with imala
  'ٲ': 'ء', // hamza with tasheel
  'ؙ': 'ُ', // damma with rawm / ikhtilas
  'ڇ': '', // qalqalah
  'ۜ': '', // sakt
};

/// The symbol a memorizer is judged on, or -1 to leave it out.
int _plainUnit(int c) {
  final p = _plain[String.fromCharCode(c)];
  if (p == null) return c;
  return p.isEmpty ? -1 : p.codeUnitAt(0);
}

enum EditKind { changed, missing, extra }

/// One difference in a word: what should have been said, what was heard.
class Edit {
  final EditKind kind;
  final String expected; // '' for extra
  final String heard; // '' for missing

  const Edit(this.kind, this.expected, this.heard);

  @override
  String toString() => '${kind.name}($expected→$heard)';
}

/// Why a word was judged wrong: what was heard of it, and the differences
/// that counted (the forgiven pausal ending left out).
class WordDiff {
  final String heard;
  final List<Edit> edits;

  const WordDiff(this.heard, this.edits);
}

/// An edit where the model heard nothing, so no confidence: this much.
const _deletionWeight = 0.7;
const _pauseGap = 0.4; // s of silence after a word: said as at a pause

class FollowResult {
  /// The first [settled] expected words are done: said, and not about to
  /// change with more audio.
  final int settled;

  /// The settled words said wrong (missed, changed or skipped), in order.
  final List<int> mistakes;

  /// Errors charged to each settled word, and their weight once the pausal
  /// ending is forgiven (for logs and tuning).
  final List<int> errors;
  final List<double> weights;

  /// For each word in [mistakes]: why.
  final Map<int, WordDiff> why;

  /// Where the audio can be cut so it starts after the settled words, in
  /// seconds; null when nothing is settled, infinity to drop it all.
  final double? cutAt;

  const FollowResult(
    this.settled,
    this.mistakes,
    this.errors,
    this.cutAt, [
    this.weights = const [],
    this.why = const {},
  ]);
}

// Costs, in tenths: an edit, and a symbol heard before or after the words.
const _edit = 10, _leading = 3, _trailing = 5;

/// Lenient: a word counts as wrong when about half of it is (at least 2
/// edits, so a single misheard sound or a pausal ending is forgiven).
bool isMistake(int length, int errors) =>
    length > 0 && errors >= math.max(2, (length / 2).ceil());

bool _wrong(Strictness s, int length, int errors, double weight) =>
    switch (s) {
      Strictness.lenient => isMistake(length, errors),
      Strictness.balanced => weight >= 1.4,
      Strictness.strict => weight >= 0.75,
    };

/// Aligns [heard] with [words]. [atPause]: the audio ends in a pause, so the
/// reciter stopped at the end of a word and every word reached is settled;
/// otherwise the last word reached may still be under way.
FollowResult follow(
  List<ExpectedWord> words,
  HeardScript heard, {
  required bool atPause,
  Strictness strictness = Strictness.lenient,
}) {
  // expected script, collapsed, with the word owning each symbol
  final owner = <int>[];
  final eb = StringBuffer();
  var last = -1;
  final wordEnd = List<int>.filled(words.length, 0); // end in collapsed e
  for (var w = 0; w < words.length; w++) {
    final s = words[w].script;
    for (var k = 0; k < s.length; k++) {
      final c = _plainUnit(s.codeUnitAt(k));
      if (c < 0 || c == last) continue;
      eb.writeCharCode(c);
      owner.add(w);
      last = c;
    }
    wordEnd[w] = owner.length;
  }
  // heard, collapsed: first and last time of each kept symbol, and how sure
  final hb = StringBuffer();
  final hStart = <double>[], hEnd = <double>[], hProb = <double>[];
  final probs = heard.probs;
  last = -1;
  for (var k = 0; k < heard.script.length; k++) {
    final c = _plainUnit(heard.script.codeUnitAt(k));
    if (c < 0) continue;
    final t = k < heard.times.length ? heard.times[k] : 0.0;
    final p = probs != null && k < probs.length ? probs[k] : 1.0;
    if (c == last) {
      hEnd[hEnd.length - 1] = t;
      hProb[hProb.length - 1] = math.max(hProb.last, p);
      continue;
    }
    hb.writeCharCode(c);
    hStart.add(t);
    hEnd.add(t);
    hProb.add(p);
    last = c;
  }
  final e = eb.toString(), h = hb.toString();
  final n = e.length, m = h.length;
  if (m == 0 || words.isEmpty) return const FollowResult(0, [], [], null);

  // Levenshtein; what was heard before the words costs little (row 0)
  final cols = m + 1;
  final d = Int32List((n + 1) * cols);
  for (var j = 1; j <= m; j++) {
    d[j] = j * _leading;
  }
  for (var i = 1; i <= n; i++) {
    d[i * cols] = i * _edit;
    final ec = e.codeUnitAt(i - 1);
    for (var j = 1; j <= m; j++) {
      final sub =
          d[(i - 1) * cols + j - 1] + (ec == h.codeUnitAt(j - 1) ? 0 : _edit);
      final del = d[(i - 1) * cols + j] + _edit;
      final ins = d[i * cols + j - 1] + _edit;
      d[i * cols + j] = math.min(sub, math.min(del, ins));
    }
  }

  // Where the recitation got to. At a pause only word ends are allowed.
  final ends = atPause
      ? {0, for (final x in wordEnd) x}.toList()
      : [for (var i = 0; i <= n; i++) i];
  var iEnd = 0, jEnd = m;
  var best = double.infinity;
  for (final i in ends) {
    for (var j = 0; j <= m; j++) {
      // ties go to the most progress
      final score = d[i * cols + j] + _trailing * (m - j) - 1e-6 * i;
      if (score < best) {
        best = score;
        iEnd = i;
        jEnd = j;
      }
    }
  }

  // walk back: charge each edit to a word, note where each word was heard
  final errors = List<int>.filled(words.length, 0);
  // word, symbol in e, weight, inserted, the edit
  final edits = <(int, int, double, bool, Edit)>[];
  final lastHeard = List<int>.filled(words.length, -1); // collapsed h index
  final firstHeard = List<int>.filled(words.length, -1);
  var i = iEnd, j = jEnd;
  while (i > 0) {
    final here = d[i * cols + j];
    final w = owner[i - 1];
    if (j > 0) {
      final same = e.codeUnitAt(i - 1) == h.codeUnitAt(j - 1);
      if (here == d[(i - 1) * cols + j - 1] + (same ? 0 : _edit)) {
        if (!same) {
          errors[w]++;
          edits.add((
            w,
            i - 1,
            hProb[j - 1],
            false,
            Edit(EditKind.changed, e[i - 1], h[j - 1]),
          ));
        }
        if (lastHeard[w] < 0) lastHeard[w] = j - 1;
        firstHeard[w] = j - 1;
        i--;
        j--;
        continue;
      }
    }
    if (here == d[(i - 1) * cols + j] + _edit) {
      errors[w]++; // expected symbol not said
      edits.add((
        w,
        i - 1,
        _deletionWeight,
        false,
        Edit(EditKind.missing, e[i - 1], ''),
      ));
      i--;
    } else {
      errors[w]++; // extra symbol said inside this word
      edits.add((
        w,
        i - 1,
        hProb[j - 1],
        true,
        Edit(EditKind.extra, '', h[j - 1]),
      ));
      if (lastHeard[w] < 0) lastHeard[w] = j - 1;
      firstHeard[w] = j - 1;
      j--;
    }
  }

  // Said as at a pause: the ayah's last word, or one followed by silence.
  // Its last two sounds may change (a dropped harakah or tanween, an alif
  // for a fatha tanween): forgiven, with at most one extra sound after it.
  bool pausal(int w) {
    if (words[w].ayahEnd) return true;
    final jw = lastHeard[w];
    if (jw < 0) return false;
    if (jw + 1 >= m) return atPause;
    return hStart[jw + 1] - hEnd[jw] >= _pauseGap;
  }

  final weights = List<double>.filled(words.length, 0);
  final insertedAtEnd = List<int>.filled(words.length, 0);
  final counted = <int, List<Edit>>{};
  // edits were found walking back: go through them in reading order
  for (final (w, at, weight, inserted, edit) in edits.reversed) {
    final inEnding = at >= wordEnd[w] - 2 && pausal(w);
    if (inEnding && !inserted) continue;
    if (inEnding && at == wordEnd[w] - 1 && insertedAtEnd[w]++ == 0) continue;
    weights[w] += weight;
    counted.putIfAbsent(w, () => []).add(edit);
  }

  // words reached in full
  var complete = 0;
  while (complete < words.length && wordEnd[complete] <= iEnd) {
    complete++;
  }
  var settled = complete;
  if (!atPause && complete < words.length) {
    // the last word reached may still change with more audio
    settled = math.max(0, complete - 1);
  }

  final mistakes = <int>[];
  for (var w = 0; w < settled; w++) {
    final len = (w == 0 ? wordEnd[w] : wordEnd[w] - wordEnd[w - 1]);
    if (_wrong(strictness, len, errors[w], weights[w])) mistakes.add(w);
  }

  // cut the audio after the last settled word that was heard
  double? cutAt;
  if (settled > 0) {
    var jw = -1;
    for (var w = settled - 1; w >= 0 && jw < 0; w--) {
      jw = lastHeard[w];
    }
    if (jw >= 0) {
      cutAt = jw + 1 < m
          ? math.max(0, (hEnd[jw] + hStart[jw + 1]) / 2)
          : double.infinity;
    }
  }

  return FollowResult(
    settled,
    mistakes,
    errors.sublist(0, settled),
    cutAt,
    weights.sublist(0, settled),
    {
      for (final w in mistakes)
        w: WordDiff(
          firstHeard[w] < 0 ? '' : h.substring(firstHeard[w], lastHeard[w] + 1),
          counted[w] ?? const [],
        ),
    },
  );
}
