"""Check that every ayah recording says that ayah.

Hears each clip with the recitation model (tajweed-v2, Warsh) and compares
what it heard with the ayah's expected phonetic script
(data/reference-warsh.json), and with its neighbours' to tell an off-by-one.
Clips may be in any format ffmpeg reads (SSSAAA.opus, SSSAAA.mp3, ...).

  spike/tajweed/.venv/bin/python tools/check_audio.py app/assets/audio
    -> data/audio-check.tsv   surah ayah duration score best_neighbour
       score: 0..1 similarity to the ayah (1 = identical script)

A surah's first ayah is expected with the basmala before it.
"""
import json, subprocess, sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'spike/tajweed/vendor'))
import Levenshtein  # noqa: E402

REF = json.load(open(ROOT / 'data/reference-warsh.json'))
SCRIPT = {(a[0], a[1]): a[3] for a in REF['ayahs']}
KEYS = [(a[0], a[1]) for a in REF['ayahs']]
WINDOW = 25 * 16000  # the model takes at most 30 s


def load(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', str(path), '-f', 's16le', '-ac', '1', '-ar', '16000', '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, '<i2').astype(np.float32) / 32768


def split(x):
    """Pieces of at most WINDOW, cut at the quietest moment near each limit."""
    out = []
    while len(x) > WINDOW:
        frame = 1600  # 0.1 s
        lo = WINDOW // 2
        energy = [float(np.mean(x[i:i + frame] ** 2)) for i in range(lo, WINDOW - frame, frame)]
        cut = lo + int(np.argmin(energy)) * frame + frame // 2
        out.append(x[:cut])
        x = x[cut:]
    out.append(x)
    return out


_sessions = {}


def check(job):
    import inference
    if not _sessions:  # one model per process, not one per call
        make = inference.ort.InferenceSession

        def cached(*a, **k):
            if 'm' not in _sessions:
                _sessions['m'] = make(*a, **k)
            return _sessions['m']
        inference.ort.InferenceSession = cached
    hear = inference.hear
    folder, (s, a) = job
    x = load(next(Path(folder).glob(f'{s:03d}{a:03d}.*')))
    heard = ''.join(hear(p, 'warsh')[0] for p in split(x))
    expected = SCRIPT[(s, a)]
    if a == 1 and s not in (1, 9):  # the clip starts with the basmala
        expected = SCRIPT[(1, 1)] + expected
    score = Levenshtein.ratio(heard, expected)
    i = KEYS.index((s, a))
    others = [k for k in (KEYS[i - 1] if i else None, KEYS[i + 1] if i + 1 < len(KEYS) else None) if k]
    other = max((Levenshtein.ratio(heard, SCRIPT[k]), k) for k in others)
    return s, a, len(x) / 16000, score, other


if __name__ == '__main__':
    folder = sys.argv[1]
    keys = KEYS if len(sys.argv) < 3 else [tuple(map(int, k.split(':'))) for k in sys.argv[2:]]
    out = []
    with Pool() as pool:
        for n, (s, a, dur, score, (os_, ok)) in enumerate(pool.imap(check, [(folder, k) for k in keys], chunksize=4)):
            out.append(f'{s}\t{a}\t{dur:.1f}\t{score:.3f}\t{ok[0]}:{ok[1]}={os_:.3f}')
            if score < 0.75 or os_ > score:
                print('suspect', out[-1], flush=True)
            if n % 500 == 0:
                print(n, 'checked', flush=True)
    if len(sys.argv) < 3:
        (ROOT / 'data/audio-check.tsv').write_text('\n'.join(out) + '\n')
    else:
        print('\n'.join(out))
