// Which words of an ayah sit on which of its lines (chunks) on the page.
//
// The page layout gives each piece's width and where the waqfs are, so the
// words between two waqfs are spread over the pieces in proportion to their
// printed length: a word belongs to the piece its middle falls in.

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
///
/// Where the ayah's waqfs are known, each stretch between two of them is
/// exact: only the words inside one stretch are spread over its chunks.
List<int> wordsNeededPerChunk(PageLayout page, Ayah ayah, List<String> words) {
  if (words.isEmpty) return [for (final _ in ayah.chunkIds) 0];
  final needed = <int>[];
  var start = 0;
  for (var p = 0; p < ayah.parts.length; p++) {
    final end = p < ayah.waqfWords.length
        ? (ayah.waqfWords[p] + 1).clamp(start, words.length)
        : words.length;
    needed.addAll(_spread(page, ayah.parts[p], words, start, end));
    start = end;
  }
  return needed;
}

/// Words [start, end) spread over [chunkIds]: for each chunk, the words
/// (counted from the ayah's first, from 1) needed to show it.
List<int> _spread(
  PageLayout page,
  List<int> chunkIds,
  List<String> words,
  int start,
  int end,
) {
  final widths = [for (final id in chunkIds) page.chunks[id].rect.width];
  if (end <= start) return [for (final _ in widths) end];
  final totalWidth = widths.fold(0.0, (a, b) => a + b);
  final lengths = [
    for (var w = start; w < end; w++) _printedLength(words[w]) + 1,
  ];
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
  for (var k = 0; k < widths.length; k++) {
    var n = needed.isEmpty ? start + 1 : needed.last; // a chunk without words
    for (var w = 0; w < lengths.length; w++) {
      if (chunkOf[w] == k) n = start + w + 1;
    }
    needed.add(n);
  }
  needed[needed.length - 1] = end; // the stretch's end: its waqf or the ayah's
  return needed;
}

/// The chunk of [ayah] that word [word] (from 0) is on.
int chunkOfWord(List<int> needed, int word) {
  for (var k = 0; k < needed.length; k++) {
    if (word < needed[k]) return k;
  }
  return needed.length - 1;
}
