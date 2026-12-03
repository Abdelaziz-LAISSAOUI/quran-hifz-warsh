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
// Like compare.dart this judges memorization, not tajweed: repeated symbols
// are collapsed first, so madd lengths don't count.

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

  const ExpectedWord(this.ayahIndex, this.word, this.text, this.script);
}

/// What was heard: one symbol per code unit, with the time each was said.
class HeardScript {
  final String script;
  final List<double> times;

  const HeardScript(this.script, this.times);
}

class FollowResult {
  /// The first [settled] expected words are done: said, and not about to
  /// change with more audio.
  final int settled;

  /// The settled words said wrong (missed, changed or skipped), in order.
  final List<int> mistakes;

  /// Errors charged to each settled word (for logs and tuning).
  final List<int> errors;

  /// Where the audio can be cut so it starts after the settled words, in
  /// seconds; null when nothing is settled, infinity to drop it all.
  final double? cutAt;

  const FollowResult(this.settled, this.mistakes, this.errors, this.cutAt);
}

// Costs, in tenths: an edit, and a symbol heard before or after the words.
const _edit = 10, _leading = 3, _trailing = 5;

/// A word counts as wrong when about half of it is (at least 2 edits, so a
/// single misheard sound or a pausal ending is forgiven).
bool isMistake(int length, int errors) =>
    length > 0 && errors >= math.max(2, (length / 2).ceil());

/// Aligns [heard] with [words]. [atPause]: the audio ends in a pause, so the
/// reciter stopped at the end of a word and every word reached is settled;
/// otherwise the last word reached may still be under way.
FollowResult follow(
  List<ExpectedWord> words,
  HeardScript heard, {
  required bool atPause,
}) {
  // expected script, collapsed, with the word owning each symbol
  final owner = <int>[];
  final eb = StringBuffer();
  var last = -1;
  final wordEnd = List<int>.filled(words.length, 0); // end in collapsed e
  for (var w = 0; w < words.length; w++) {
    final s = words[w].script;
    for (var k = 0; k < s.length; k++) {
      final c = s.codeUnitAt(k);
      if (c == last) continue;
      eb.writeCharCode(c);
      owner.add(w);
      last = c;
    }
    wordEnd[w] = owner.length;
  }
  // heard, collapsed: first and last time of each kept symbol
  final hb = StringBuffer();
  final hStart = <double>[], hEnd = <double>[];
  last = -1;
  for (var k = 0; k < heard.script.length; k++) {
    final c = heard.script.codeUnitAt(k);
    final t = k < heard.times.length ? heard.times[k] : 0.0;
    if (c == last) {
      hEnd[hEnd.length - 1] = t;
      continue;
    }
    hb.writeCharCode(c);
    hStart.add(t);
    hEnd.add(t);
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
  final lastHeard = List<int>.filled(words.length, -1); // collapsed h index
  var i = iEnd, j = jEnd;
  while (i > 0) {
    final here = d[i * cols + j];
    final w = owner[i - 1];
    if (j > 0) {
      final same = e.codeUnitAt(i - 1) == h.codeUnitAt(j - 1);
      if (here == d[(i - 1) * cols + j - 1] + (same ? 0 : _edit)) {
        if (!same) errors[w]++;
        if (lastHeard[w] < 0) lastHeard[w] = j - 1;
        i--;
        j--;
        continue;
      }
    }
    if (here == d[(i - 1) * cols + j] + _edit) {
      errors[w]++; // expected symbol not said
      i--;
    } else {
      errors[w]++; // extra symbol said inside this word
      if (lastHeard[w] < 0) lastHeard[w] = j - 1;
      j--;
    }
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
    if (isMistake(len, errors[w])) mistakes.add(w);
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

  return FollowResult(settled, mistakes, errors.sublist(0, settled), cutAt);
}
