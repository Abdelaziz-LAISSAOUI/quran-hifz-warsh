// Did the reciter say the right words? Compares the script the model heard
// with the ayah's expected script.
//
// This judges memorization, not tajweed: repeated symbols are collapsed first,
// so madd lengths (ااا vs ااااا) and held sounds don't count as mistakes.
// The alignment is free at both ends of what was heard, so a basmala or
// isti'adha before the ayah, or the start of the next one, is ignored.

import 'dart:math' as math;
import 'dart:typed_data';

import 'reference.dart';

class WordCheck {
  final String word;
  final int length; // collapsed symbols expected
  final int errors; // edits charged to this word

  const WordCheck(this.word, this.length, this.errors);

  /// A word counts as missed when about half of it is wrong (at least 2
  /// edits, so a single misheard sound or a pausal ending is forgiven).
  bool get missed => length > 0 && errors >= math.max(2, (length / 2).ceil());
}

class RecitationCheck {
  /// Edit distance / expected length, on collapsed scripts (0 = perfect).
  final double errorRate;
  final List<WordCheck> words;

  const RecitationCheck(this.errorRate, this.words);

  static const maxErrorRate = 0.25;

  List<WordCheck> get missed => [for (final w in words) if (w.missed) w];
  bool get passed => errorRate <= maxErrorRate && missed.isEmpty;
}

/// Consecutive duplicates removed; [owner] gets each kept symbol's word.
String _collapse(String s, [List<int>? owner, List<int>? wordOf]) {
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && s.codeUnitAt(i) == s.codeUnitAt(i - 1)) continue;
    b.writeCharCode(s.codeUnitAt(i));
    if (owner != null) owner.add(wordOf![i]);
  }
  return b.toString();
}

RecitationCheck compareRecitation(AyahRef ref, String heard) {
  // word index of every symbol of the expected script
  final wordOf = List<int>.filled(ref.script.length, 0);
  var w = 0;
  for (var i = 0; i < ref.script.length; i++) {
    while (w + 1 < ref.spans.length && i >= ref.spans[w].$2) {
      w++;
    }
    wordOf[i] = w;
  }
  final owner = <int>[];
  final e = _collapse(ref.script, owner, wordOf);
  final h = _collapse(heard);
  final n = e.length, m = h.length;

  // Levenshtein, free leading and trailing gaps in what was heard
  final cols = m + 1;
  final d = Int32List((n + 1) * cols);
  for (var i = 1; i <= n; i++) {
    d[i * cols] = i;
  }
  for (var i = 1; i <= n; i++) {
    final ec = e.codeUnitAt(i - 1);
    for (var j = 1; j <= m; j++) {
      final sub = d[(i - 1) * cols + j - 1] + (ec == h.codeUnitAt(j - 1) ? 0 : 1);
      final del = d[(i - 1) * cols + j] + 1;
      final ins = d[i * cols + j - 1] + 1;
      d[i * cols + j] = math.min(sub, math.min(del, ins));
    }
  }
  var jEnd = 0;
  for (var j = 1; j <= m; j++) {
    if (d[n * cols + j] < d[n * cols + jEnd]) jEnd = j;
  }
  final distance = d[n * cols + jEnd];

  // walk back to charge each edit to a word
  final errors = List<int>.filled(ref.words.length, 0);
  var i = n, j = jEnd;
  while (i > 0) {
    final here = d[i * cols + j];
    if (j > 0) {
      final same = e.codeUnitAt(i - 1) == h.codeUnitAt(j - 1);
      if (here == d[(i - 1) * cols + j - 1] + (same ? 0 : 1)) {
        if (!same) errors[owner[i - 1]]++;
        i--;
        j--;
        continue;
      }
    }
    if (here == d[(i - 1) * cols + j] + 1) {
      errors[owner[i - 1]]++; // expected symbol not said
      i--;
    } else {
      errors[owner[i - 1]]++; // extra symbol said inside this word
      j--;
    }
  }

  final lengths = List<int>.filled(ref.words.length, 0);
  for (final o in owner) {
    lengths[o]++;
  }
  return RecitationCheck(
    n == 0 ? 0 : distance / n,
    [
      for (var k = 0; k < ref.words.length; k++)
        WordCheck(ref.words[k], lengths[k], errors[k]),
    ],
  );
}
