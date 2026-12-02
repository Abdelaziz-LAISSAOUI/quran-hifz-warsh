import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/recite/compare.dart';
import 'package:hifz/recite/mel.dart';
import 'package:hifz/recite/model.dart';
import 'package:hifz/recite/reference.dart';

void main() {
  final fixture =
      jsonDecode(File('test/fixtures/tajweed.json').readAsStringSync())
          as Map<String, dynamic>;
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

  group('compareRecitation', () {
    final a24 = reference.of(2, 4)!;
    final heard = (fixture['heard_2_4'] as Map).cast<String, String>();

    test('professional reciters pass', () {
      for (final h in heard.values) {
        final c = compareRecitation(a24, h);
        expect(c.passed, isTrue, reason: '${c.errorRate} ${c.missed}');
        expect(c.errorRate, lessThan(0.05));
      }
    });

    test('a basmala before the ayah is ignored', () {
      final basmala = reference.of(1, 1)!.script;
      final c = compareRecitation(a24, basmala + heard.values.first);
      expect(c.passed, isTrue);
    });

    test('the wrong ayah fails', () {
      final c = compareRecitation(reference.of(2, 5)!, heard.values.first);
      expect(c.passed, isFalse);
      expect(c.errorRate, greaterThan(0.5));
    });

    test('a skipped word is reported', () {
      // drop قَبْلِكَ (word 8) from what was "heard"
      final (s, e) = a24.spans[8];
      final h = a24.script.substring(0, s) + a24.script.substring(e);
      final c = compareRecitation(a24, h);
      expect(c.passed, isFalse);
      expect(c.missed.map((w) => w.word), [a24.words[8]]);
    });

    test('a pausal ending is forgiven', () {
      final h = a24.script.substring(0, a24.script.length - 1);
      expect(compareRecitation(a24, h).passed, isTrue);
    });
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
