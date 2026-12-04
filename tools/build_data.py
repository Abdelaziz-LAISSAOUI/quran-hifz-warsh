"""Build the compact layout file the app reads.

Inputs (see README):
  source/ayah-masks/output/pages/*.json   v2 geometry (normalized to the page)
  source/surah_ayah_mapping.json.gz       surah:ayah numbering (geometry ignored: legacy scan)
Output:
  data/layout.json  (also copied to app/assets/layout.json)
  app/assets/pages/*.png  (scans copied from source/mushaf-shathili/pngs)
    surahs: [{n, ar, en, ayahs, page}]          page = first page index (0-based)
    pages[i]: {
      img:   "page0004.png" (source scan, stretch to 1488x2207 aspect),
      lines: [[line, top, bottom], ...]          normalized y of each text line
      ayahs: [[surah, ayah, [[line, left, right], ...], [[word, line, x], ...]], ...]
             normalized x per line segment, then the waqfs inside the ayah
             (from data/waqf.json, made by tools/find_waqf.py): the waqf word's
             index and where its piece of line ends
      headers:   [[top, bottom]],  basmalas: [[line, top, bottom, left, right]]
    }
"""
import gzip, json, collections, shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
r4 = lambda v: round(v, 4)

mapping = json.load(gzip.open(ROOT / 'source/surah_ayah_mapping.json.gz'))
waqf = json.load(open(ROOT / 'data/waqf.json'))
by_page = collections.defaultdict(list)
surahs = []
for s in mapping['surahs']:
    assert s['canonical_ayah_count'] == s['detected_ayah_count']
    surahs.append(dict(n=s['number'], ar=s['name_ar'], en=s['name_en'],
                       ayahs=s['canonical_ayah_count'], page=s['pages'][0]))
    for a in s['ayahs']:
        by_page[a['page_number']].append(a)

pages = []
for p in range(606):
    d = json.load(open(ROOT / f'source/ayah-masks/output/pages/{p:03d}.json'))
    nums = sorted(by_page[p], key=lambda a: a['ayah_index_on_page'])
    assert len(nums) == len(d['ayahs']), p
    lines = {}
    ayahs = []
    for a, n in zip(d['ayahs'], nums):
        segs = []
        for s in a['segments']:
            segs.append([s['line'], r4(s['x_left_norm']), r4(s['x_right_norm'])])
            t, b = lines.get(s['line'], (1, 0))
            lines[s['line']] = (min(t, s['y_top_norm']), max(b, s['y_bottom_norm']))
        key = f"{n['surah_number']}:{n['ayah_number']}"
        ayahs.append([n['surah_number'], n['ayah_number'], segs, waqf.get(key, [])])
    H = d['dimensions']['height']
    pages.append(dict(
        img=f'page{p + 4:04d}.png',
        lines=[[k, r4(t), r4(b)] for k, (t, b) in sorted(lines.items())],
        ayahs=ayahs,
        headers=[[r4(h['y_top'] / H), r4(h['y_bottom'] / H)] for h in d['headers']],
        basmalas=[[b['line'], r4(b['y_top_norm']), r4(b['y_bottom_norm']),
                   r4(b['x_left_norm']), r4(b['x_right_norm'])] for b in d.get('basmalas', [])],
    ))

total = sum(len(p['ayahs']) for p in pages)
assert total == 6236, total
out = ROOT / 'data/layout.json'
out.write_text(json.dumps(dict(version=2, aspect=[1488, 2207], surahs=surahs, pages=pages),
                          ensure_ascii=False, separators=(',', ':')))
print(f'wrote {out} ({out.stat().st_size/1e6:.2f} MB): {len(pages)} pages, {total} ayahs')

assets = ROOT / 'app/assets'
(assets / 'pages').mkdir(parents=True, exist_ok=True)
shutil.copy(out, assets / 'layout.json')
for p in pages:
    src = ROOT / 'source/mushaf-shathili/pngs' / p['img']
    dst = assets / 'pages' / p['img']
    if not dst.exists() or dst.stat().st_size != src.stat().st_size:
        shutil.copy(src, dst)
print(f'copied layout + {len(pages)} page images to {assets}')
