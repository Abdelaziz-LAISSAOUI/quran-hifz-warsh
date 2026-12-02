// The Warsh reference: for every ayah, the phonetic script the model should
// write and where each word sits in it (assets/reference-warsh.json, built by
// spike/tajweed/build_reference.py).

import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/services.dart' show rootBundle;

class AyahRef {
  final int surah;
  final int ayah;

  /// Words as printed in the Warsh mushaf.
  final List<String> words;

  /// Expected phonetic script (one UTF-16 code unit per symbol).
  final String script;

  /// Per word: its [start, end) in [script].
  final List<(int, int)> spans;

  const AyahRef(this.surah, this.ayah, this.words, this.script, this.spans);
}

class Reference {
  /// The model's output symbols: output index i + 1 is symbols[i] (0 = blank).
  final List<String> symbols;
  final Map<int, AyahRef> _ayahs;

  Reference(this.symbols, this._ayahs);

  AyahRef? of(int surah, int ayah) => _ayahs[surah * 1000 + ayah];

  static Future<Reference> load() async {
    final text = await rootBundle.loadString('assets/reference-warsh.json');
    return Isolate.run(() => parse(text));
  }

  static Reference parse(String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    final ayahs = <int, AyahRef>{};
    for (final a in j['ayahs'] as List) {
      final s = a[0] as int, n = a[1] as int;
      ayahs[s * 1000 + n] = AyahRef(
        s,
        n,
        (a[2] as List).cast<String>(),
        a[3] as String,
        [for (final p in a[4] as List) (p[0] as int, p[1] as int)],
      );
    }
    return Reference((j['symbols'] as List).cast<String>(), ayahs);
  }
}
