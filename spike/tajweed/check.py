#!/usr/bin/env python3
"""Run tajweed-v2 on one recorded ayah and compare it with the Warsh mushaf text.

  python check.py recordings/2-4.wav 2:4               # Warsh (default), remarks in English
  python check.py recordings/2-4.wav 2:4 --lang ar     # remarks in Arabic
  python check.py clip.mp3 112:1 --hafs                # Hafs, any audio format (ffmpeg converts)

Ayah numbers follow the app's layout.json (the Hafs/Kufi count, same as the Warsh text file).
"""
import argparse, json, os, subprocess, sys, time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, 'vendor'))  # the model repo's code (read before use)

import Levenshtein  # noqa: E402
import imam, warsh  # noqa: E402
from inference import hear  # noqa: E402


def load_audio(path):
    """any audio file → 16 kHz mono float32"""
    raw = subprocess.run(['ffmpeg', '-hide_banner', '-loglevel', 'error', '-i', path, '-f', 's16le', '-ac', '1',
                          '-ar', '16000', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, '<i2').astype(np.float32) / 32768


def warsh_words(surah, ayah):
    q = json.load(open(os.path.join(HERE, 'text/ara-quranwarsh.json')))['quran']
    text = next(v['text'] for v in q if v['chapter'] == surah and v['verse'] == ayah)
    from quran_transcript import Aya
    hafs = Aya(surah, ayah).get().uthmani.split(' ')
    return text, warsh.verse(surah, ayah, text, hafs).split(' ')


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('audio')
    ap.add_argument('ref', help='surah:ayah, e.g. 2:4')
    ap.add_argument('--hafs', action='store_true', help='judge as Hafs instead of Warsh')
    ap.add_argument('--lang', default='en', choices=['ar', 'en', 'fr'])
    a = ap.parse_args()
    surah, ayah = map(int, a.ref.split(':'))
    riwaya = 'hafs' if a.hafs else 'warsh'

    x = load_audio(a.audio)
    print(f'audio: {len(x) / 16000:.1f} s')
    if len(x) > 30 * 16000:
        print('  ⚠ longer than 30 s: the model only takes one ayah / phrase at a time; split it')

    if riwaya == 'warsh':
        mushaf, words = warsh_words(surah, ayah)
    else:
        from quran_transcript import Aya
        mushaf = Aya(surah, ayah).get().uthmani
        words = mushaf.split(' ')
    print(f'mushaf ({riwaya}) {surah}:{ayah}: {mushaf}')

    t0 = time.time()
    heard, probs, times = hear(x, riwaya)
    dt = time.time() - t0
    ref = imam.recited(words, heard, riwaya=riwaya)
    per = Levenshtein.distance(ref.phonemes, heard) / max(1, len(ref.phonemes))

    print(f'expected: {ref.phonemes}')
    print(f'heard:    {heard}')
    print(f'phoneme error rate vs the mushaf: {per:.1%}   (model ran in {dt * 1000:.0f} ms)')
    if ref.stops:
        print(f'stops detected after words: {[ref.words[i] for i in ref.ends[:-1]]}')
    print()
    ok = 0
    for w in imam.listen(ref, heard, heard_probs=probs, min_prob=0.3, min_prob_jali=0.7, langs=(a.lang,),
                         heard_times=times):
        ok += w['ok']
        madd = ' '.join(f"[{m['name'][a.lang]}: {m['heard']}]" for m in w['madd'])
        notes = ' | '.join(n['msg'][a.lang] for n in w['notes'])
        print(f"{w['word']:>16}  {'ok' if w['ok'] else '✗ '}  {madd}  {notes}")
    print(f'\n{ok}/{len(ref.words)} words without remarks')


if __name__ == '__main__':
    main()
