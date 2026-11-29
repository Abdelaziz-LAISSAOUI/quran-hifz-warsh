# Quran Memorizer (Hifz)

A Flutter app for memorizing and revising the Quran on the real pages of the
**Mushaf Al-Shathili (Warsh 'an Nafi')**, without needing someone to listen to you.

Verses are hidden on the actual page image and revealed as you recite, so you
build a visual memory of each page, not just of the text.

## Layout

```
app/            Flutter app (Android)
  lib/layout.dart     page / ayah / chunk model, loads assets/layout.json
  lib/memorize.dart   hide-reveal logic + page widget with the mask painter
  lib/main.dart       reader screen, controls, surah index
  lib/onboarding.dart story-style intro with live demos (first launch; replay in Settings)
  lib/settings.dart   settings & help, about
  tool/logo_painter.dart  the logo, drawn in code
  tool/gen_icons_test.dart  renders it to launcher icons + assets/logo.png + docs/logo.png
  assets/             generated: layout.json + 606 page scans (do not edit)
tools/build_data.py   builds data/layout.json and copies assets into the app
source/               upstream data (git clones, not ours)
data/layout.json      compact layout: 606 pages, 6236 ayahs (~0.5 MB, 65 KB gzipped)
```

## Data sources

- Page scans: [neon-x-hub/mushaf-shathili](https://github.com/neon-x-hub/mushaf-shathili) (`pngs/`)
- Ayah geometry: [neon-x-hub/mushaf-shathili-ayah-masks](https://github.com/neon-x-hub/mushaf-shathili-ayah-masks) v2
  (`output/pages/*.json`, normalized to 1488×2207, which is the aspect ratio every scan is stretched to)
- Surah:ayah numbering: `surah_ayah_mapping.json.gz` from that repo's v2.0.0 release.
  Only the numbering is used; its geometry is from the older low-res scan.

Rebuild data:

```sh
git clone --depth 1 https://github.com/neon-x-hub/mushaf-shathili.git source/mushaf-shathili
git clone --depth 1 https://github.com/neon-x-hub/mushaf-shathili-ayah-masks.git source/ayah-masks
curl -L -o source/surah_ayah_mapping.json.gz \
  https://github.com/neon-x-hub/mushaf-shathili-ayah-masks/releases/download/v2.0.0/surah_ayah_mapping.json.gz
python3 tools/build_data.py
```

## Run

```sh
export BOT=false   # stops the Flutter tool hanging on a cloud-metadata probe on this network
cd app
flutter test
flutter run                     # phone connected with USB debugging
flutter build apk --split-per-abi
flutter test tool/gen_icons_test.dart   # regenerate logo / launcher icons
```

## How memorize mode works

- A hidden page shows a block for each piece of a verse on each line, so the
  page's shape (where verses end) stays visible.
- **Tap** anywhere on the page to reveal the next unit (highlighted block).
  - **Ayah** mode reveals a whole verse.
  - **Line** mode reveals one line-piece at a time, which suits long verses.
- **Press and hold** to peek at the whole page; letting go hides it again.
- Undo / hide all / show all from the bottom bar. Tapping after the page is
  fully revealed moves on to the next page.
- The eye icon switches between memorize and plain reading.

## Roadmap ideas

1. Self-grading: after a reveal, mark the verse as correct / hesitated / wrong.
2. Revision scheduler (spaced repetition) driven by those grades, per page or per verse.
3. Progress map: which pages/surahs are memorized and how strong each one is.
4. Hints: show the first word of the hidden verse.
5. Audio recitation (Warsh) to listen to the revealed verse.
6. Dark mode, juz/hizb navigation (thumun markers are already in the dataset).
