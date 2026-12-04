// Page layout model, loaded from assets/layout.json (built by tools/build_data.py).
//
// All coordinates are normalized (0..1) relative to the page image, which is
// stretched to the 1488x2207 aspect ratio the masks were computed on.

import 'dart:convert';
import 'dart:ui';

import 'package:flutter/services.dart' show rootBundle;

class Surah {
  final int number;
  final String nameAr;
  final String nameEn;
  final int ayahCount;
  final int firstPage; // 0-based page index

  Surah(this.number, this.nameAr, this.nameEn, this.ayahCount, this.firstPage);
}

/// One horizontal piece of an ayah on a single line, cut again at each waqf:
/// the smallest thing we hide/reveal.
class Chunk {
  final int id; // index in reading order on the page
  final int ayahIndex; // index into PageLayout.ayahs
  final int line; // 1-based line number
  final Rect rect; // normalized cover rectangle
  final int part; // index into Ayah.parts: which stretch between waqfs

  Chunk(this.id, this.ayahIndex, this.line, this.rect, [this.part = 0]);
}

class Ayah {
  final int surah;
  final int number;
  final List<int> chunkIds;

  /// The ayah's stretches between waqfs (the ص over a word), in reading
  /// order: chunk ids, together making up [chunkIds].
  final List<List<int>> parts;

  /// For each part but the last, the index of the word it ends with.
  final List<int> waqfWords;

  Ayah(
    this.surah,
    this.number,
    this.chunkIds, [
    List<List<int>>? parts,
    this.waqfWords = const [],
  ]) : parts = parts ?? [chunkIds];
}

class PageLayout {
  final int index; // 0-based
  final String image; // asset file name
  final List<Ayah> ayahs;
  final List<Chunk> chunks;

  PageLayout(this.index, this.image, this.ayahs, this.chunks);

  int get number => index + 1; // printed page number
}

class Mushaf {
  final double aspect; // width / height
  final List<Surah> surahs;
  final List<PageLayout> pages;

  Mushaf(this.aspect, this.surahs, this.pages);

  static Future<Mushaf> load() async {
    final j = jsonDecode(await rootBundle.loadString('assets/layout.json'));
    final aspect = (j['aspect'][0] as num) / (j['aspect'][1] as num);
    final surahs = [
      for (final s in j['surahs'])
        Surah(s['n'], s['ar'], s['en'], s['ayahs'], s['page']),
    ];
    final pages = <PageLayout>[];
    final rawPages = j['pages'] as List;
    for (var p = 0; p < rawPages.length; p++) {
      pages.add(_parsePage(p, rawPages[p]));
    }
    return Mushaf(aspect.toDouble(), surahs, pages);
  }

  static PageLayout _parsePage(int index, Map<String, dynamic> p) {
    // Vertical extent of each text line.
    final lines = <int, (double, double)>{};
    for (final l in p['lines']) {
      lines[l[0] as int] = ((l[1] as num).toDouble(), (l[2] as num).toDouble());
    }
    // Make covers of consecutive lines meet halfway, so a hidden page reads as
    // solid blocks instead of thin stripes with text peeking through.
    const pad = 0.004;
    final cover = <int, (double, double)>{};
    lines.forEach((k, v) {
      final prev = lines[k - 1], next = lines[k + 1];
      final top = prev != null ? (prev.$2 + v.$1) / 2 : v.$1 - pad;
      final bottom = next != null ? (v.$2 + next.$1) / 2 : v.$2 + pad;
      cover[k] = (
        top < v.$1 ? top : v.$1 - pad,
        bottom > v.$2 ? bottom : v.$2 + pad,
      );
    });

    final ayahs = <Ayah>[];
    final chunks = <Chunk>[];
    for (final a in p['ayahs']) {
      final ids = <int>[];
      final parts = <List<int>>[[]];
      final waqfWords = <int>[];
      final cuts = a.length > 3 ? a[3] as List : const [];
      var next = 0; // next cut
      void add(int line, double left, double right) {
        final (top, bottom) = cover[line]!;
        final rect = Rect.fromLTRB(left, top, right, bottom);
        final c = Chunk(
          chunks.length,
          ayahs.length,
          line,
          rect,
          parts.length - 1,
        );
        chunks.add(c);
        ids.add(c.id);
        parts.last.add(c.id);
      }

      // Lines read right to left: each cut ends a piece at its x.
      const eps = 0.004;
      for (final s in a[2]) {
        final line = s[0] as int;
        final left = (s[1] as num).toDouble();
        var right = (s[2] as num).toDouble();
        while (next < cuts.length && cuts[next][1] == line) {
          final x = (cuts[next][2] as num).toDouble();
          final word = cuts[next][0] as int;
          next++;
          if (x <= left + eps) {
            if (right - left > eps) add(line, left, right);
            right = left;
          } else if (x < right - eps) {
            add(line, x, right);
            right = x;
          }
          if (parts.last.isEmpty) {
            // nothing since the last waqf: the two are one
            if (waqfWords.isNotEmpty) waqfWords.last = word;
          } else {
            parts.add([]);
            waqfWords.add(word);
          }
        }
        if (right - left > eps) add(line, left, right);
      }
      if (parts.length > 1 && parts.last.isEmpty) {
        // a waqf at the very end of the ayah's text
        parts.removeLast();
        waqfWords.removeLast();
      }
      ayahs.add(Ayah(a[0], a[1], ids, parts, waqfWords));
    }
    return PageLayout(index, p['img'], ayahs, chunks);
  }

  Surah surahOf(PageLayout page) => surahs[page.ayahs.first.surah - 1];
}
