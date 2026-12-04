"""Find where every waqf (the small ص over a word) sits on the page scans.

The Warsh text marks each waqf (a word ending in U+06D6), but the layout only
knows each ayah's pieces of line. This finds the printed marks and turns each
waqf inside an ayah into a cut: the blank gap just after the marked word.

  1. Candidates: the ص template (tools/waqf_mark.png) matched at a few sizes,
     since the scans are not all zoomed alike.
  2. Alignment: per ayah, the text says how many waqfs there are and roughly
     where (words spread over the ayah's width by printed length). Candidates
     are matched to them in reading order, so look-alikes such as مِن in the
     text, or the ayah-end mark, are left out.
  3. Cut: the widest blank column run in the letters' band, just left of the
     mark (the mark sits over the word's last letter).

Needs opencv-python-headless and numpy:
  python tools/find_waqf.py      ->  data/waqf.json
    {"s:a": [[word, line, x], ...]}  word: index of the waqf word in the ayah;
                                     line, x: where its piece of line ends.
Then run tools/build_data.py to fold it into layout.json.
"""
import json, sys
from multiprocessing import Pool
from pathlib import Path

import cv2
import numpy as np

ROOT = Path(__file__).resolve().parent.parent
W = 1094  # width the template was cut at
H = round(W * 2207 / 1488)
TPL = cv2.imread(str(ROOT / 'tools/waqf_mark.png'), cv2.IMREAD_GRAYSCALE)
SCALES = (0.85, 0.95, 1.05, 1.15, 1.25, 1.35)
MIN_SCORE = 0.6
REL = (-0.25, 0.4)  # a mark's centre, from its line's top, in line heights
TOL = 0.06  # how far the text's guess may be off, in page widths

layout = json.load(open(ROOT / 'data/layout.json'))
text = {(a[0], a[1]): a[2] for a in json.load(open(ROOT / 'data/reference-warsh.json'))['ayahs']}


def load(p):
    img = cv2.imread(str(ROOT / f"source/mushaf-shathili/pngs/{layout['pages'][p]['img']}"),
                     cv2.IMREAD_GRAYSCALE)
    return cv2.resize(img, (W, H), interpolation=cv2.INTER_AREA)


def candidates(img):
    best = np.full(img.shape, -1, np.float32)
    for sc in SCALES:
        t = cv2.resize(TPL, None, fx=sc, fy=sc, interpolation=cv2.INTER_AREA)
        r = cv2.matchTemplate(img, t, cv2.TM_CCOEFF_NORMED)
        th, tw = t.shape
        view = best[th // 2:th // 2 + r.shape[0], tw // 2:tw // 2 + r.shape[1]]
        np.maximum(view, r, out=view)
    ys, xs = np.where(best >= MIN_SCORE)
    taken = []
    for i in np.argsort(-best[ys, xs]):
        y, x = ys[i], xs[i]
        if any(abs(y - a) < 14 and abs(x - b) < 16 for a, b, _ in taken):
            continue
        taken.append((y, x, float(best[y, x])))
    return [(x / W, y / H, s) for y, x, s in taken]


def printed_length(w):
    return sum(1 for ch in w if not (0x64B <= ord(ch) <= 0x65F or ord(ch) == 0x670
                                     or 0x6D6 <= ord(ch) <= 0x6ED or 0x8D3 <= ord(ch) <= 0x8FF)) + 1


def align(expected, cands):
    """Match expected positions to candidates in order (both sorted)."""
    miss = 1.0
    skip = lambda c: max(0, c[1] - 0.62) * 12
    match = lambda e, c: abs(e - c[0]) / TOL - (c[1] - 0.62) * 12
    m, n = len(expected), len(cands)
    D = [[float('inf')] * (n + 1) for _ in range(m + 1)]
    B = [[None] * (n + 1) for _ in range(m + 1)]
    D[0][0] = 0
    for i in range(m + 1):
        for j in range(n + 1):
            d = D[i][j]
            if d == float('inf'):
                continue
            steps = []
            if i < m: steps.append((i + 1, j, miss, None))
            if j < n: steps.append((i, j + 1, skip(cands[j]), None))
            if i < m and j < n: steps.append((i + 1, j + 1, match(expected[i], cands[j]), (i, j)))
            for a, b, cost, pair in steps:
                if d + cost < D[a][b]:
                    D[a][b] = d + cost
                    B[a][b] = (i, j, pair)
    pairs, i, j = {}, m, n
    while (i, j) != (0, 0):
        i, j, pair = B[i][j]
        if pair:
            pairs[pair[0]] = cands[pair[1]]
    return pairs


def gap_left_of(img, top, bottom, x):
    """Centre of the widest blank column run in the letters' band near x."""
    y0, y1 = int((top + (bottom - top) * 0.35) * H), int((top + (bottom - top) * 0.9) * H)
    ink = (img[y0:y1] < 128).sum(0)
    best = run = None
    for c in range(int((x + 0.008) * W), int((x - 0.05) * W), -1):
        if ink[c] == 0:
            run = (c, run[1]) if run else (c, c)
        else:
            if run and (best is None or run[1] - run[0] > best[1] - best[0]):
                best = run
            run = None
    if run and (best is None or run[1] - run[0] > best[1] - best[0]):
        best = run
    if best is None or best[1] - best[0] < 2:
        return x - 0.008
    return (best[0] + best[1]) / 2 / W


def page(p):
    pg = layout['pages'][p]
    img = load(p)
    lines = {l[0]: (l[1], l[2]) for l in pg['lines']}
    src = json.load(open(ROOT / f'source/ayah-masks/output/pages/{p:03d}.json'))
    marks = []
    for x, y, s in candidates(img):
        for k, (t, b) in lines.items():
            if REL[0] <= (y - t) / (b - t) <= REL[1]:
                marks.append((k, x, s))
                break
    out, missed = {}, []
    for ai, (sura, aya, segs) in enumerate(pg['ayahs']):
        words = text[(sura, aya)]
        # reading-order distance from the ayah's start
        starts, u = [], 0
        for _, l, r in segs:
            starts.append(u)
            u += r - l
        total = u
        mk = src['ayahs'][ai].get('marker')
        if mk and mk.get('line') == segs[-1][0]:
            total -= mk['w'] / 1488 * 1.1  # the ayah number is not text
        lens = [printed_length(w) for w in words]
        acc, waqfs, expected = 0, [], []
        for i, w in enumerate(words):
            acc += lens[i]
            if w.endswith('ۖ'):
                waqfs.append(i)
                expected.append(acc / sum(lens) * total)
        cands = sorted((starts[si] + r - x, s, k, x)
                       for k, x, s in marks
                       for si, (ln, l, r) in enumerate(segs)
                       if ln == k and l - 0.003 <= x <= r + 0.003)
        pairs = align(expected, cands)
        cuts = []
        for e, wi in enumerate(waqfs):
            if wi == len(words) - 1:
                continue  # the ayah's end
            if e not in pairs:
                missed.append(f'{sura}:{aya} word {wi + 1}')
                continue
            _, _, k, x = pairs[e]
            seg = next(sg for sg in segs if sg[0] == k)
            cx = min(max(gap_left_of(img, *lines[k], x), seg[1]), seg[2])
            cuts.append([wi, k, round(cx, 4)])
        if cuts:
            out[f'{sura}:{aya}'] = cuts
    return out, missed


if __name__ == '__main__':
    with Pool() as pool:
        results = pool.map(page, range(len(layout['pages'])))
    waqf, missed = {}, []
    for o, m in results:
        waqf.update(o)
        missed += m
    dst = ROOT / 'data/waqf.json'
    dst.write_text(json.dumps(waqf, separators=(',', ':')))
    print(f'wrote {dst}: {sum(map(len, waqf.values()))} waqfs in {len(waqf)} ayahs; '
          f'{len(missed)} not found on the scan: {", ".join(missed)}', file=sys.stderr)
