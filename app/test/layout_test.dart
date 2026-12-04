import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/layout.dart';
import 'package:hifz/memorize.dart';
import 'package:hifz/recite/lines.dart';
import 'package:hifz/recite/reference.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('layout loads all pages and ayahs', () async {
    final m = await Mushaf.load();
    expect(m.pages.length, 606);
    expect(m.surahs.length, 114);
    expect(m.pages.fold<int>(0, (n, p) => n + p.ayahs.length), 6236);
    for (final p in m.pages) {
      for (final c in p.chunks) {
        expect(c.rect.left, lessThan(c.rect.right));
        expect(c.rect.top, lessThan(c.rect.bottom));
      }
    }
  });

  test('ayah and waqf reveal modes, undo', () async {
    final m = await Mushaf.load();
    final page = m.pages[96]; // first ayah spans 3 lines
    final c = MemorizeController();
    final first = page.ayahs.first.chunkIds;
    expect(first.length, greaterThan(1));

    c.revealNext(page);
    expect(c.of(page).revealed, first.toSet());

    c.undo(page);
    c.setMode(RevealMode.waqf);
    c.revealNext(page);
    expect(c.of(page).revealed, page.ayahs.first.parts.first.toSet());

    c.showAll(page);
    expect(c.isComplete(page), isTrue);
    expect(c.revealNext(page), isFalse);
  });

  test('waqf mode: 2:7 goes in three stretches, cut at its ص', () async {
    final m = await Mushaf.load();
    final page = m.pages[2];
    final a = page.ayahs[1];
    expect((a.surah, a.number), (2, 7));
    // خَتَمَ ... سَمْعِهِمْۖ | وَعَلَيٰٓ ... غِشَٰوَةࣱۖ | وَلَهُمْ عَذَابٌ عَظِيمࣱ
    expect(a.waqfWords, [5, 8]);
    expect(a.parts.length, 3);
    final firstEnd = page.chunks[a.parts.first.last];
    expect(firstEnd.line, 2);
    expect(firstEnd.rect.left, closeTo(0.159, 0.001));

    final c = MemorizeController(mode: RevealMode.waqf);
    c.revealNext(page); // 2:6, a single stretch
    expect(c.nextUnit(page), a.parts[0]);
    c.revealNext(page);
    expect(c.nextUnit(page), a.parts[1]);
  });

  test('every waqf is a ص word, and parts cover the ayah in order', () async {
    final m = await Mushaf.load();
    final ref = Reference.parse(
      File('assets/reference-warsh.json').readAsStringSync(),
    );
    var waqfs = 0;
    for (final p in m.pages) {
      for (final a in p.ayahs) {
        expect(a.parts.expand((x) => x).toList(), a.chunkIds);
        expect(a.waqfWords.length, a.parts.length - 1);
        final words = ref.of(a.surah, a.number)!.words;
        for (var k = 0; k < a.waqfWords.length; k++) {
          final w = a.waqfWords[k];
          expect(
            words[w].endsWith('\u06d6'),
            isTrue,
            reason: '${a.surah}:${a.number}',
          );
          if (k > 0) expect(w, greaterThan(a.waqfWords[k - 1]));
          expect(w, lessThan(words.length - 1));
        }
        for (final id in a.chunkIds) {
          expect(p.chunks[id].part, a.parts.indexWhere((x) => x.contains(id)));
        }
        // recite to reveal: each stretch opens exactly at its waqf word
        final needed = wordsNeededPerChunk(p, a, words);
        expect(needed.last, words.length);
        for (var k = 0; k < a.waqfWords.length; k++) {
          expect(
            needed[a.chunkIds.indexOf(a.parts[k].last)],
            a.waqfWords[k] + 1,
          );
        }
        for (var k = 1; k < needed.length; k++) {
          expect(needed[k], greaterThanOrEqualTo(needed[k - 1]));
        }
        waqfs += a.waqfWords.length;
      }
    }
    expect(waqfs, greaterThan(4800));
  });
}
