"""Time Yassin Al-Jazairi's Warsh recitation by the app's ayat.

Source: the 114 surah recordings on mp3quran.net (reciter 14, Warsh 'an
Nafi') with their ayah timings. Those timings follow the Madani count of
Warsh (6214 ayat); the app follows the Kufi count of its layout (6236), and
the two divide 50 surahs differently. So each timed stretch is heard by the
recitation model (tajweed-v2) and aligned word by word with the app's text
(CTC forced alignment, free to end on any word): an ayah end the two counts
share keeps its timing, one only the app has is put in the pause between its
last word and the next.

The app plays each surah's recording whole and only seeks by these times, so
the recitation is never cut.

  python tools/cut_audio.py [surah ...]   (spike/tajweed/.venv; ~2 h for all)
    source/audio-mp3quran/SSS.mp3, tSSS.json -> data/audio-cuts.tsv
      surah ayah start_ms end_ms timed|inner
  python tools/cut_audio.py --encode      -> app/assets/audio/SSS.opus (114)
                                             app/assets/audio-cuts.tsv
  python tools/cut_audio.py --clips DIR   -> DIR/SSSAAA.opus, to check with
                                             tools/check_audio.py DIR

A surah's first ayah starts at 0, with its basmala; in Al-Fatiha the basmala
is ayah 1 and the isti'adha before it is left out.
"""
import json, subprocess, sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'spike/tajweed/vendor'))

SRC = ROOT / 'source/audio-mp3quran'
DST = ROOT / 'app/assets/audio'
REF = json.load(open(ROOT / 'data/reference-warsh.json'))
SYMBOLS = REF['symbols']
AYAHS = {}
for a in REF['ayahs']:
    AYAHS.setdefault(a[0], []).append(a)
SR = 16000
LEAD = int(SR * 0.4)
WINDOW = 25 * SR

# Timed stretches found wrong by check_audio.py: merged, so the model places
# the ayah ends inside them itself. surah -> [(first, last) timing ayah].
MERGE = {92: [(3, 6)]}

_session = None


def load(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', str(path), '-vn', '-f', 's16le', '-ac', '1', '-ar', str(SR), '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, '<i2').astype(np.float32) / 32768


def _logprobs_piece(x):
    """Model log-probabilities for at most 30 s, and seconds per frame."""
    global _session
    import onnxruntime as ort
    from faster_whisper.feature_extractor import FeatureExtractor
    meta = json.load(open(ROOT / 'spike/tajweed/vendor/config.json'))
    if _session is None:
        _session = ort.InferenceSession(str(ROOT / 'spike/tajweed/vendor/onnx/model-int8.onnx'),
                                        providers=['CPUExecutionProvider'])
    padded = np.concatenate([np.zeros(LEAD, np.float32), x, np.zeros(LEAD, np.float32)])
    mel = FeatureExtractor(feature_size=80)(padded, padding=0)
    mel = mel[:, : min(3000, mel.shape[1] // 2 * 2)]
    lp = _session.run(None, {'mel': mel[None].astype(np.float32),
                             'riwaya': np.array([meta['riwayat'].index('warsh')], np.int64)})[0][0]
    step = len(padded) / SR / lp.shape[0]
    lead = int(round(LEAD / SR / step))
    return lp[lead: lp.shape[0] - lead], step


def logprobs(x):
    """Log-probabilities for any length, pieces cut at quiet moments."""
    out, step = [], None
    while len(x):
        if len(x) > WINDOW:
            frame = 1600
            lo = WINDOW // 2
            energy = [float(np.mean(x[i:i + frame] ** 2)) for i in range(lo, WINDOW - frame, frame)]
            cut = lo + int(np.argmin(energy)) * frame + frame // 2
        else:
            cut = len(x)
        lp, step = _logprobs_piece(x[:cut])
        # pieces may come out a frame long or short: stretch to their length
        want = int(round(cut / SR / step))
        if lp.shape[0] != want and lp.shape[0] > 0:
            idx = np.minimum((np.arange(want) * lp.shape[0] / max(want, 1)).astype(int), lp.shape[0] - 1)
            lp = lp[idx]
        out.append(lp)
        x = x[cut:]
    return np.concatenate(out), step


def align(lp, tokens, word_ends, min_word):
    """CTC Viterbi of [tokens] against all frames of [lp], ending after any
    word whose index >= min_word. Returns (words taken, per token its first
    and last frame)."""
    T = lp.shape[0]
    L = len(tokens)
    ext = np.zeros(2 * L + 1, np.int64)
    ext[1::2] = tokens
    S = len(ext)
    skip = np.zeros(S, bool)  # may jump over a blank from s-2
    for s in range(3, S, 2):
        skip[s] = ext[s] != ext[s - 2]
    NEG = -1e30
    a = np.full(S, NEG)
    a[0] = lp[0, 0]
    if S > 1:
        a[1] = lp[0, ext[1]]
    back = np.zeros((T, S), np.int8)
    for t in range(1, T):
        stay = a
        one = np.concatenate([[NEG], a[:-1]])
        two = np.where(skip, np.concatenate([[NEG, NEG], a[:-2]]), NEG)
        best = np.maximum(stay, np.maximum(one, two))
        back[t] = np.where(best == stay, 0, np.where(best == one, 1, 2))
        a = best + lp[t, ext]
    # end after word k: on its last token (state 2*end-1) or the blank after it
    best_end, best_score, end_state = None, NEG, None
    for k in range(min_word, len(word_ends)):
        e = word_ends[k]  # tokens [0, e) are words up to k
        for s in (2 * e - 1, 2 * e):
            if s < S and a[s] > best_score:
                best_end, best_score, end_state = k + 1, a[s], s
    # backtrack
    first = np.full(L, -1)
    last = np.full(L, -1)
    s = end_state
    for t in range(T - 1, -1, -1):
        if s % 2 == 1:
            i = s // 2
            last[i] = max(last[i], t)
            first[i] = t
        s -= int(back[t, s])
    return best_end, first, last, best_score / T


def surah(n):
    ayahs = AYAHS[n]
    timing = json.load(open(SRC / f't{n:03d}.json'))
    x = load(SRC / f'{n:03d}.mp3')
    # the app's words, with token positions, and which word ends each ayah
    tokens, word_tok_end, ayah_word_end = [], [], []
    for a in ayahs:
        script, spans = a[3], a[4]
        for (b, e) in spans:
            tokens += [SYMBOLS.index(c) + 1 for c in script[b:e]]
            word_tok_end.append(len(tokens))
        ayah_word_end.append(len(word_tok_end))
    word_end_time = {}  # word index -> (end of its last token, start of the next word) in s
    word_start_time = {}
    seg_end_words = {}  # word index at a timing boundary -> time (s)
    w = 0
    segs = []
    merge = {a: b for a, b in MERGE.get(n, [])}
    i = 0
    while i < len(timing):
        last = merge.get(timing[i]['ayah'], timing[i]['ayah'])
        j = next(k for k, t in enumerate(timing) if t['ayah'] == last)
        segs.append((timing[i]['start_time'] / 1000, timing[j]['end_time'] / 1000))
        i = j + 1
    if n == 1:
        segs = [(None, segs[0][0])] + segs  # the basmala, after the isti'adha
    log = []
    for j, (start, end) in enumerate(segs):
        if start is None:  # Al-Fatiha: find the pause between isti'adha and basmala
            pre = x[: int(end * SR)]
            frame = 1600
            energy = np.array([np.mean(pre[i:i + frame] ** 2) for i in range(0, len(pre) - frame, frame)])
            lo, hi = int(len(energy) * 0.25), int(len(energy) * 0.75)
            start = (lo + int(np.argmin(energy[lo:hi]))) * frame / SR
        lp, step = logprobs(x[int(start * SR): int(end * SR)])
        # a window of the text: what this stretch could hold
        heard = len([1 for t, i in enumerate(lp.argmax(-1)) if i and (t == 0 or lp[t - 1].argmax() != i)])
        k = w
        base = word_tok_end[w - 1] if w else 0
        while k < len(word_tok_end) and word_tok_end[k] - base < heard * 1.5 + 60:
            k += 1
        k = min(max(k, w + 1), len(word_tok_end))
        last_seg = j == len(segs) - 1
        if last_seg:
            k = len(word_tok_end)
        win_tokens = tokens[base: word_tok_end[k - 1]]
        win_word_ends = [word_tok_end[i] - base for i in range(w, k)]
        min_word = (k - w - 1) if last_seg else 0
        taken, first, last, score = align(lp, win_tokens, win_word_ends, min_word)
        for i in range(w, w + taken):
            b0 = (word_tok_end[i - 1] - base) if i else 0
            b1 = word_tok_end[i] - base
            fs = [f for f in first[b0:b1] if f >= 0]
            ls = [f for f in last[b0:b1] if f >= 0]
            word_start_time[i] = start + (min(fs) if fs else 0) * step
            word_end_time[i] = start + ((max(ls) + 1) if ls else 0) * step
        w += taken
        seg_end_words[w] = end
        log.append(f'{n}:seg{j + 1} words {w - taken}-{w} score {score:.2f}')
    if w != len(word_tok_end):
        raise RuntimeError(f'surah {n}: aligned {w} of {len(word_tok_end)} words\n' + '\n'.join(log))
    # cut each ayah
    cuts, prev = [], 0.0
    if n == 1:
        prev = segs[0][0] if segs[0][0] is not None else 0.0
    for ai, e in enumerate(ayah_word_end):
        if e in seg_end_words:
            end = seg_end_words[e]
        else:  # in the pause between word e-1 and word e
            end = (word_end_time[e - 1] + word_start_time[e]) / 2
        cuts.append((ayahs[ai][1], prev, end, e not in seg_end_words))
        prev = end
    if n == 1:  # the basmala starts after the isti'adha
        pre = x[: int(segs[1][0] * SR)]
        frame = 1600
        energy = np.array([np.mean(pre[i:i + frame] ** 2) for i in range(0, len(pre) - frame, frame)])
        lo, hi = int(len(energy) * 0.25), int(len(energy) * 0.75)
        b = (lo + int(np.argmin(energy[lo:hi]))) * frame / SR
        cuts[0] = (1, b, cuts[0][2], False)
    return [f'{n}\t{a}\t{int(s * 1000)}\t{int(e * 1000)}\t{"inner" if inner else "timed"}' for a, s, e, inner in cuts]


def opus(args, out):
    subprocess.run(['ffmpeg', '-v', 'error', '-y', *args, '-vn', '-ac', '1', '-c:a', 'libopus', '-b:a', '24k',
                    '-vbr', 'on', '-application', 'audio', '-map_metadata', '-1', str(out)], check=True)


def encode(n):
    opus(['-i', str(SRC / f'{n:03d}.mp3')], DST / f'{n:03d}.opus')
    return n


def clip(job):
    folder, (n, a, s, e) = job
    opus(['-ss', f'{s / 1000:.3f}', '-to', f'{e / 1000:.3f}', '-i', str(SRC / f'{n:03d}.mp3')],
         Path(folder) / f'{n:03d}{a:03d}.opus')


def rows():
    for line in (ROOT / 'data/audio-cuts.tsv').read_text().splitlines():
        n, a, s, e, _ = line.split('\t')
        yield int(n), int(a), int(s), int(e)


if __name__ == '__main__':
    if sys.argv[1:2] == ['--encode']:
        DST.mkdir(parents=True, exist_ok=True)
        with Pool() as pool:
            for n in pool.imap_unordered(encode, range(1, 115)):
                print(n, 'encoded', flush=True)
        (ROOT / 'app/assets/audio-cuts.tsv').write_text((ROOT / 'data/audio-cuts.tsv').read_text())
        sys.exit()
    if sys.argv[1:2] == ['--clips']:
        Path(sys.argv[2]).mkdir(parents=True, exist_ok=True)
        with Pool() as pool:
            pool.map(clip, [(sys.argv[2], r) for r in rows()], chunksize=16)
        sys.exit()
    todo = [int(a) for a in sys.argv[1:]] or list(range(1, 115))
    # longest first, so the pool ends together
    todo.sort(key=lambda n: -(SRC / f'{n:03d}.mp3').stat().st_size)
    out = []
    with Pool(6) as pool:
        for r in pool.imap_unordered(surah, todo):
            out += r
            print(r[0].split('\t')[0], 'done', flush=True)
    # merge into the table (a few surahs can be redone)
    table = ROOT / 'data/audio-cuts.tsv'
    redone = {int(r.split('\t')[0]) for r in out}
    keep = [l for l in table.read_text().splitlines() if int(l.split('\t')[0]) not in redone] if table.exists() else []
    lines = sorted(keep + out, key=lambda r: tuple(map(int, r.split('\t')[:2])))
    table.write_text('\n'.join(lines) + '\n')
