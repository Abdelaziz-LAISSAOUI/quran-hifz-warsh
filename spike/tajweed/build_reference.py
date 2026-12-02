#!/usr/bin/env python3
"""Build the Warsh reference the app compares a recitation against: for every ayah, the expected phonetic script
(the symbols tajweed-v2 writes) and where each word sits in it.

  python build_reference.py        → data/reference-warsh.json (+ copy in app/assets/)

Output: {"version", "riwaya", "symbols": [42 CTC symbols, index i+1 in the model's output],
         "ayahs": [[surah, ayah, [Warsh mushaf words], "expected script", [[s, e] per word]], ...]}
in mushaf order, numbered like layout.json. An ayah the phonetizer cannot read gets script "" (listed at the end).
"""
import json, os, shutil, sys, time
from concurrent.futures import ProcessPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(HERE, 'vendor'))

import re, unicodedata  # noqa: E402

import imam, warsh  # noqa: E402

# Spellings in the Warsh text that warsh.py (v2) does not read. Without these, 5 ayahs fail and 5 more get symbols
# the model never writes, so they could never match.
TEXT_FIXES = {  # the raw text (regex, escaped: the text writes ؤ as و + U+0654): token boundaries
    (44, 33): [('ࣱ اْ', 'ࣱاْ')],  # بَلَٰٓؤࣱ اْ: the silent alif is its own token
    (41, 51): [('(ٔا)(بِ)', r'\1 \2')],     # وَنَـ۪ٔابِجَانِبِهِۦ: a missing space
}
WORD_FIXES = {  # phonetizer words (after warsh.verse) → the same sounds in a spelling the phonetizer reads
    (17, 83): {'وَنَـَٔا': 'وَنَأَىٰ'},
    (41, 51): {'وَنَـَٔا': 'وَنَأَىٰ'},
    (19, 19): {'لِاَهَبَ': 'لِيَهَبَ'},          # Warsh reads it with a yāʾ
    (43, 58): {'جَدَلاَ': 'جَدَلًۢا'},           # tanween (iqlāb before بَلْ), written as a fatha on the alif
    (53, 50): {'عَادًۭا': 'عَادَ', 'ٱلُّاولَىٰ': 'لُّولَىٰ'},  # Nāfiʿ: naql + idghām of the tanween: ʿādal-lūlā
}
# امْرِئٍ: warsh.py's NFC puts the tanween before the hamza below (ىٍۭٕ), so its hamza-seat rule misses it
TANWEEN_THEN_HAMZA = re.compile('[\u064a\u0649]([\u064b-\u064d]\u06ed?)\u0655')
nfc = lambda w: unicodedata.normalize('NFC', w)


def one(v):
    s, a, text = v['chapter'], v['verse'], v['text']
    for old, new in TEXT_FIXES.get((s, a), []):
        text, n = re.subn(old, new, text)
        assert n == 1, f'{s}:{a} text fix matched {n} times'
    shown = [w for w, _ in warsh.words(text)]
    try:
        hafs = None
        if (a == 1 and s in warsh.MUQATTAAT) or (s, a) == (42, 2):
            from quran_transcript import Aya
            hafs = Aya(s, a).get().uthmani.split(' ')
        fix = {nfc(k): v for k, v in WORD_FIXES.get((s, a), {}).items()}
        words = [TANWEEN_THEN_HAMZA.sub('\u0626\\1', fix.get(nfc(w), w)) for w in warsh.verse(s, a, text, hafs).split(' ')]
        r = imam.expected(words, riwaya='warsh')
        assert len(r.spans) == len(shown), f'{len(r.spans)} spans for {len(shown)} words'
        return [s, a, shown, r.phonemes, [list(x) for x in r.spans]], None
    except Exception as e:  # noqa: BLE001
        return [s, a, shown, '', []], f'{s}:{a} {type(e).__name__}: {e}'


def main():
    verses = json.load(open(os.path.join(HERE, 'text/ara-quranwarsh.json')))['quran']
    t0 = time.time()
    with ProcessPoolExecutor() as ex:
        results = list(ex.map(one, verses, chunksize=50))
    ayahs = [r for r, _ in results]
    errors = [e for _, e in results if e]
    symbols = json.load(open(os.path.join(HERE, 'vendor/config.json')))['phonemes']
    # every symbol in the reference must be one the model can write
    extra = sorted({c for a in ayahs for c in a[3]} - set(symbols))
    out = os.path.join(ROOT, 'data/reference-warsh.json')
    with open(out, 'w') as f:
        json.dump(dict(version=1, riwaya='warsh', symbols=symbols, ayahs=ayahs), f, ensure_ascii=False,
                  separators=(',', ':'))
    shutil.copy(out, os.path.join(ROOT, 'app/assets/reference-warsh.json'))
    print(f'{len(ayahs)} ayahs in {time.time() - t0:.0f} s → {out} ({os.path.getsize(out) / 1e6:.1f} MB)')
    print(f'symbols not in the model vocabulary: {extra or "none"}')
    print(f'{len(errors)} ayahs without a reference:')
    for e in errors:
        print('  ', e)


if __name__ == '__main__':
    main()
