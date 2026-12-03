// Which words of an ayah sit on which of its lines (chunks) on the page.
//
// The page layout only gives each line's width, so the words are spread over
// the ayah's chunks in proportion to their printed length: a word belongs to
// the chunk its middle falls in.

import '../layout.dart';

/// Letters only (no harakat or Quranic marks), the best guess of how wide a
/// word is printed.
int _printedLength(String word) {
  var n = 0;
  for (final r in word.runes) {
    final isMark =
        (r >= 0x064B && r <= 0x065F) ||
        r == 0x0670 ||
        (r >= 0x06D6 && r <= 0x06ED) ||
        (r >= 0x08D3 && r <= 0x08FF);
    if (!isMark) n++;
  }
  return n;
}

/// For each chunk of [ayah], how many of its [words] must be said before the
/// chunk can be shown (its last word, counted from 1).
List<int> wordsNeededPerChunk(PageLayout page, Ayah ayah, List<String> words) {
  final chunks = [for (final id in ayah.chunkIds) page.chunks[id]];
  if (words.isEmpty) return [for (final _ in chunks) 0];
  final widths = [for (final c in chunks) c.rect.width];
  final totalWidth = widths.fold(0.0, (a, b) => a + b);
  final lengths = [for (final w in words) _printedLength(w) + 1];
  final totalLength = lengths.fold(0, (a, b) => a + b);

  // chunk of each word: the one its middle falls in
  final chunkOf = <int>[];
  var before = 0;
  for (final l in lengths) {
    final middle = (before + l / 2) / totalLength * totalWidth;
    var k = 0, edge = widths[0];
    while (k + 1 < widths.length && middle > edge) {
      edge += widths[++k];
    }
    chunkOf.add(k);
    before += l;
  }

  final needed = <int>[];
  for (var k = 0; k < chunks.length; k++) {
    var n = needed.isEmpty ? 1 : needed.last; // a chunk without words
    for (var w = 0; w < words.length; w++) {
      if (chunkOf[w] == k) n = w + 1;
    }
    needed.add(n);
  }
  needed[needed.length - 1] = words.length; // the ayah's end, with its number
  return needed;
}

/// The chunk of [ayah] that word [word] (from 0) is on.
int chunkOfWord(List<int> needed, int word) {
  for (var k = 0; k < needed.length; k++) {
    if (word < needed[k]) return k;
  }
  return needed.length - 1;
}
