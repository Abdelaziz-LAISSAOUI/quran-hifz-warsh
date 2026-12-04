import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/painting.dart' show Rect;
import 'package:hifz/layout.dart';
import 'package:hifz/recite/follow.dart';
import 'package:hifz/recite/lines.dart';
import 'package:hifz/recite/mel.dart';
import 'package:hifz/recite/model.dart';
import 'package:hifz/recite/reference.dart';

void main() {
  final fixture = jsonDecode(
    File('test/fixtures/tajweed.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final reference = Reference.parse(
    File('assets/reference-warsh.json').readAsStringSync(),
  );

  test('log-mel matches faster_whisper', () {
    final x = Float32List.fromList([
      for (var n = 0; n < 8000; n++)
        0.5 * math.sin(2 * math.pi * 440 * n / 16000) +
            0.1 * math.sin(2 * math.pi * 3000 * n / 16000) +
            0.05 * math.sin(2 * math.pi * 7 * n * n / 16000 / 16000 * 1000),
    ]);
    final m = logMel(x);
    expect([nMels, m.frames], fixture['shape']);
    final want = (fixture['mel'] as List).cast<num>();
    var worst = 0.0;
    for (var i = 0; i < want.length; i++) {
      worst = math.max(worst, (m.data[i] - want[i]).abs());
    }
    expect(worst, lessThan(1e-3));
  });

  test('keepFrames keeps the first frames of every mel row', () {
    final mel = Float32List.fromList([
      for (var i = 0; i < nMels * 4; i++) i.toDouble(),
    ]);
    final k = keepFrames(mel, 4, 2);
    expect(k.length, nMels * 2);
    expect(k.sublist(0, 4), [0, 1, 4, 5]);
  });

  test('reference covers every ayah, in the model vocabulary', () {
    expect(reference.symbols.length, 42);
    final vocab = reference.symbols.join();
    for (final (s, n) in [(1, 1), (2, 282), (24, 11), (53, 50), (114, 6)]) {
      final a = reference.of(s, n)!;
      expect(a.script, isNotEmpty);
      expect(a.spans.length, a.words.length);
      expect(a.script.split('').every(vocab.contains), isTrue);
    }
  });

  group('follow', () {
    final a24 = reference.of(2, 4)!;
    final a25 = reference.of(2, 5)!;
    final heard = (fixture['heard_2_4'] as Map).cast<String, String>();

    List<ExpectedWord> wordsOf(AyahRef a, int ayahIndex, [int from = 0]) => [
      for (var w = from; w < a.words.length; w++)
        ExpectedWord(
          ayahIndex,
          w,
          a.words[w],
          a.script.substring(a.spans[w].$1, a.spans[w].$2),
          ayahEnd: w == a.words.length - 1,
        ),
    ];
    final expected = [...wordsOf(a24, 0), ...wordsOf(a25, 1)];
    final n24 = a24.words.length;

    // 20 symbols a second
    HeardScript said(String s) =>
        HeardScript(s, [for (var k = 0; k < s.length; k++) k * 0.05]);
    String part(AyahRef a, int from, [int? to]) => a.script.substring(
      a.spans[from].$1,
      a.spans[(to ?? a.words.length) - 1].$2,
    );

    test('professional reciters: the ayah is settled at the pause', () {
      for (final h in heard.values) {
        final r = follow(expected, said(h), atPause: true);
        expect(r.settled, n24, reason: '${r.errors}');
        expect(r.mistakes, isEmpty, reason: '${r.errors}');
        expect(r.cutAt, isNotNull);
      }
    });

    test('a basmala or the isti\'adha before the ayah is ignored', () {
      final basmala = reference.of(1, 1)!.script;
      final r = follow(
        expected,
        said(basmala + heard.values.first),
        atPause: true,
      );
      expect(r.settled, n24);
      expect(r.mistakes, isEmpty);
    });

    test('mid-recitation, the word being said is not settled yet', () {
      final r = follow(expected, said(part(a24, 0, 5)), atPause: false);
      expect(r.settled, 4);
      expect(r.mistakes, isEmpty);
      final p = follow(expected, said(part(a24, 0, 5)), atPause: true);
      expect(p.settled, 5);
    });

    test('lines go on into the next ayah', () {
      final h = a24.script + part(a25, 0, 3);
      final r = follow(expected, said(h), atPause: true);
      expect(r.settled, n24 + 3);
      expect(r.mistakes, isEmpty);
    });

    test('a skipped word is reported once the recitation goes on', () {
      // drop word 8 (قَبْلِكَ)
      final (s, e) = a24.spans[8];
      final h = a24.script.substring(0, s) + a24.script.substring(e);
      final r = follow(expected, said(h), atPause: false);
      expect(r.mistakes, [8]);
    });

    test('a changed word is reported', () {
      // word 3 said as word 9 of the next ayah
      final h = part(a24, 0, 3) + part(a25, 0, 3) + part(a24, 4);
      final r = follow(expected, said(h), atPause: true);
      expect(r.mistakes, [3]);
    });

    test('a wrong word just before a pause waits for what comes next', () {
      final wrong = reference
          .of(114, 1)!
          .script; // قُلْ أَعُوذُ بِرَبِّ النَّاسِ
      final r = follow(expected, said(part(a24, 0, 4) + wrong), atPause: true);
      expect(r.settled, 4);
      expect(r.mistakes, isEmpty);
      // the audio is cut after word 3: the wrong words stay, then the
      // recitation goes on without the missing word 4
      final rest = wordsOf(a24, 0, 4);
      final next = follow(rest, said(wrong + part(a24, 5, 9)), atPause: true);
      expect(next.mistakes, [0]);
      // or the reciter corrects themselves: no mistake
      final fixed = follow(rest, said(wrong + part(a24, 4, 9)), atPause: true);
      expect(fixed.mistakes, isEmpty);
      expect(fixed.settled, 5);
    });

    test('a pausal ending is forgiven', () {
      final h = a24.script.substring(0, a24.script.length - 1);
      final r = follow(expected, said(h), atPause: true);
      expect(r.settled, n24);
      expect(r.mistakes, isEmpty);
    });

    test('the audio is cut between the settled words and the next', () {
      final first = part(a24, 0, 3);
      final h = '$first${part(a24, 3, 5)}';
      final r = follow(expected, said(h), atPause: false);
      expect(r.settled, 4);
      final cut = r.cutAt!;
      final end4 = part(a24, 0, 4).length;
      expect(cut, greaterThan((end4 - 2) * 0.05));
      expect(cut, lessThan((end4 + 1) * 0.05));
      expect(
        follow(expected, said(a24.script), atPause: true).cutAt,
        double.infinity,
      );
    });

    group('strictness', () {
      // word 9 (وَبِلَااخِرَتِ), mid-ayah: change harakat in it
      final (s9, e9) = a24.spans[9];
      final w9 = a24.script.substring(s9, e9);
      String withWord9(String w) =>
          a24.script.substring(0, s9) + w + a24.script.substring(e9);
      String swapVowels(String w, int count) {
        const vowels = {'َ': 'ُ', 'ِ': 'َ', 'ُ': 'ِ'};
        final b = StringBuffer();
        var left = count;
        for (final c in w.split('')) {
          if (left > 0 && vowels.containsKey(c)) {
            b.write(vowels[c]);
            left--;
          } else {
            b.write(c);
          }
        }
        return b.toString();
      }

      List<int> mistakes(String h, Strictness s, {List<double>? probs}) =>
          follow(
            expected,
            HeardScript(h, [
              for (var k = 0; k < h.length; k++) k * 0.05,
            ], probs),
            atPause: true,
            strictness: s,
          ).mistakes;

      test('one changed harakah: only strict', () {
        final h = withWord9(swapVowels(w9, 1));
        expect(mistakes(h, Strictness.lenient), isEmpty);
        expect(mistakes(h, Strictness.balanced), isEmpty);
        expect(mistakes(h, Strictness.strict), [9]);
      });

      test('two changed harakat (kataba / kutiba): balanced and strict', () {
        final h = withWord9(swapVowels(w9, 2));
        expect(mistakes(h, Strictness.lenient), isEmpty);
        expect(mistakes(h, Strictness.balanced), [9]);
        expect(mistakes(h, Strictness.strict), [9]);
      });

      test('a sound the model was unsure of is forgiven', () {
        final h = withWord9(swapVowels(w9, 1));
        final sure = [for (var k = 0; k < h.length; k++) 0.98];
        final unsure = [...sure];
        // the changed harakah is the first one that differs
        for (var k = 0; k < h.length; k++) {
          if (h[k] != a24.script[k]) {
            unsure[k] = 0.4;
            break;
          }
        }
        expect(mistakes(h, Strictness.strict, probs: sure), [9]);
        expect(mistakes(h, Strictness.strict, probs: unsure), isEmpty);
      });

      test('an added wa: balanced and strict', () {
        final h = withWord9('وَ$w9');
        expect(mistakes(h, Strictness.balanced), isNotEmpty);
        expect(mistakes(h, Strictness.strict), isNotEmpty);
      });

      test('tajweed is not memorization: a missed ikhfa or qalqalah', () {
        // the reference of 2:4 has a ghunna (ں) and a qalqalah (ڇ)
        expect(a24.script, contains('ں'));
        expect(a24.script, contains('ڇ'));
        final plain = a24.script.replaceAll('ں', 'ن').replaceAll('ڇ', '');
        expect(mistakes(plain, Strictness.strict), isEmpty);
      });

      test('the reason: what was heard and each difference', () {
        final r = follow(
          expected,
          said(withWord9(swapVowels(w9, 2))),
          atPause: true,
          strictness: Strictness.balanced,
        );
        final why = r.why[9]!;
        expect(why.heard, isNotEmpty);
        expect(why.edits.length, 2);
        expect(why.edits.every((e) => e.kind == EditKind.changed), isTrue);
        // read in order: the first changed harakah of the word comes first
        expect(why.edits.first.expected, 'َ');
        expect(why.edits.first.heard, 'ُ');
      });

      test('the ending of the ayah at a pause is forgiven, even strict', () {
        final h = a24.script.substring(0, a24.script.length - 2);
        expect(mistakes(h, Strictness.strict), isEmpty);
      });
    });

    test('nothing heard settles nothing', () {
      final r = follow(expected, said(''), atPause: true);
      expect(r.settled, 0);
      expect(r.cutAt, isNull);
    });
  });

  test('every line of an ayah gets its words, in order', () {
    final mushaf = jsonDecode(File('assets/layout.json').readAsStringSync());
    // page 3 (index 2): 2:6 sits on lines 1 and 2
    final p = (mushaf['pages'] as List)[2] as Map<String, dynamic>;
    final chunks = <Chunk>[];
    final ayahs = <Ayah>[];
    for (final a in p['ayahs'] as List) {
      final ids = <int>[];
      for (final s in a[2] as List) {
        final c = Chunk(
          chunks.length,
          ayahs.length,
          s[0] as int,
          Rect.fromLTRB(
            (s[1] as num).toDouble(),
            0,
            (s[2] as num).toDouble(),
            1,
          ),
        );
        chunks.add(c);
        ids.add(c.id);
      }
      ayahs.add(Ayah(a[0] as int, a[1] as int, ids));
    }
    final page = PageLayout(2, '', ayahs, chunks);
    for (final a in ayahs) {
      final words = reference.of(a.surah, a.number)!.words;
      final needed = wordsNeededPerChunk(page, a, words);
      expect(needed.length, a.chunkIds.length);
      expect(needed.last, words.length);
      for (var k = 1; k < needed.length; k++) {
        expect(needed[k], greaterThanOrEqualTo(needed[k - 1]));
      }
      expect(chunkOfWord(needed, 0), 0);
      expect(chunkOfWord(needed, words.length - 1), needed.length - 1);
    }
  });

  test('ctcDecode collapses repeats and drops blanks', () {
    // classes: blank, a, b; frames: a a blank a b b
    List<double> f(int c) => [
      for (var k = 0; k < 3; k++) k == c ? math.log(0.9) : math.log(0.05),
    ];
    final lp = [...f(1), ...f(1), ...f(0), ...f(1), ...f(2), ...f(2)];
    final h = ctcDecode(lp, 3, ['a', 'b'], step: 0.02, offset: -0.4);
    expect(h.script, 'aab');
    expect(h.times.first, closeTo(0.01 - 0.4, 1e-9));
    expect(h.probs.first, closeTo(0.9, 1e-9));
  });

  test('splitPieces cuts long audio at a quiet point', () {
    const sr = 16000;
    final x = Float32List(70 * sr);
    for (var i = 0; i < x.length; i++) {
      x[i] = 0.3 * math.sin(i / 7);
    }
    // a breath (silence) at 25 s
    x.fillRange(25 * sr, 25 * sr + sr ~/ 2, 0);
    final p = splitPieces(x);
    expect(p.first.$1, 0);
    expect(p.last.$2, x.length);
    for (final (s, e) in p) {
      expect(e - s, lessThanOrEqualTo(maxPiece));
    }
    expect(p.first.$2, inInclusiveRange(25 * sr, 25 * sr + sr ~/ 2));
    expect(splitPieces(Float32List(sr)), [(0, sr)]);
  });
}
