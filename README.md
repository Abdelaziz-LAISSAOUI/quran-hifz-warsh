<p align="center"><img src="docs/logo.png" width="120" alt="Hifz logo"></p>

# Hifz: memorize the Quran on the pages you know

**Hifz** is a free, open-source Android app to memorize and revise the Quran on
the real pages of the **Mushaf Al-Shathili (Warsh 'an Nafi')**. Recite, and the
page opens as you go. Slip, and it shows you the right word. Nobody needs to
listen to you.

**[⬇ Download the latest APK](https://github.com/Abdelaziz-LAISSAOUI/quran-hifz-warsh/releases/latest)**
(Android 7+, arm64). Try it on the surahs you know and
[tell us how it went](https://github.com/Abdelaziz-LAISSAOUI/quran-hifz-warsh/issues).

<p align="center">
  <img src="docs/intro/6-recite.gif" width="240" alt="Lines open as you recite">
  &nbsp;
  <img src="docs/intro/7-corrected.gif" width="240" alt="A mistake: the right word and what was heard">
</p>

## What it offers

- **The real mushaf page.** Verses are hidden on the actual page scan, one block
  per piece of line, so the shape of the page stays and your visual memory
  works as it does with a printed mushaf.
- **Recite to reveal.** Tap the mic and recite normally, without stopping
  after each ayah. Each line opens as soon as you have said it, and the next
  page follows.
- **Corrected when you slip.** A skipped, added or changed word is caught.
  Choose how strict it is:
  - *Lenient*: a skipped or clearly changed word.
  - *Balanced*: also two changed harakat (كَتَبَ / كُتِبَ), a dropped letter
    or an added و.
  - *Strict*: even a single harakah.

  The app shows the right word and *why* it thinks you were wrong ("heard
  يُومَنُونَ · fatha instead of kasra"). It either stops on the mistake or
  marks the line in red and keeps listening, as you prefer. Or turn mistake
  detection off and simply recite to reveal.
- **Memorization, not tajweed.** Madd lengths, ghunna, qalqalah, imala and
  tasheel don't count against you, and the ending of a word at a waqf is
  forgiven.
- **Private and offline.** The recitation model runs on your phone. No account,
  no internet, and no audio leaves the device. A Bluetooth or wired headset mic
  is used when one is connected.
- **Tap to reveal too.** Reveal by ayah, or line by line for long verses. Hold
  to peek at the whole page, undo, hide or show all, full screen, surah index.
- **Arabic and English**, with a short illustrated introduction on first launch.

## A quick tour

This is the introduction the app shows on first launch (replay it any time
from Settings), recorded on a phone. Each step plays a live demo on a real
mushaf page.

<table>
  <tr>
    <td width="33%" valign="top">
      <img src="docs/intro/1-welcome.gif" width="240" alt="Hifz"><br>
      <b>1. Hifz</b><br>
      Memorize and revise the Quran on the pages you know.<br><i>Mushaf Al-Shathili · Warsh 'an Nafi'.</i>
    </td>
    <td width="33%" valign="top">
      <img src="docs/intro/2-hidden.gif" width="240" alt="Every page starts hidden"><br>
      <b>2. Every page starts hidden</b><br>
      Each block is a piece of a line, with a break wherever a verse ends. The shape of the page stays, so your visual memory can do its work.
    </td>
    <td width="33%" valign="top">
      <img src="docs/intro/3-tap.gif" width="240" alt="Recite, then tap"><br>
      <b>3. Recite, then tap</b><br>
      Recite the highlighted verse from memory, then tap anywhere on the page to check yourself. The next verse lights up.
    </td>
  </tr>
  <tr>
    <td width="33%" valign="top">
      <img src="docs/intro/4-line.gif" width="240" alt="Long verse? Go line by line"><br>
      <b>4. Long verse? Go line by line</b><br>
      Switch to Line mode to reveal one line at a time, even for a verse that fills the whole page.
    </td>
    <td width="33%" valign="top">
      <img src="docs/intro/5-peek.gif" width="240" alt="Stuck? Hold to peek"><br>
      <b>5. Stuck? Hold to peek</b><br>
      Press and hold to see the whole page. Let go and it hides again, and your progress is kept.
    </td>
    <td width="33%" valign="top">
      <img src="docs/intro/6-recite.gif" width="240" alt="Recite, and the page opens"><br>
      <b>6. Recite, and the page opens</b><br>
      Tap the mic and recite as you normally would. Each line opens as soon as you have said it, then the next page. Nobody needs to listen: it all happens on your phone, even offline.
    </td>
  </tr>
  <tr>
    <td width="33%" valign="top">
      <img src="docs/intro/7-corrected.gif" width="240" alt="Corrected when you slip"><br>
      <b>7. Corrected when you slip</b><br>
      A skipped, added or changed word, even a harakah, is caught. You see the right word and what was heard. Choose how strict it is in Settings, or turn it off.
    </td>
    <td width="33%" valign="top">
      <img src="docs/intro/8-tools.png" width="240" alt="Your tools"><br>
      <b>8. Your tools</b><br>
      Swipe to turn pages, right to left like a printed mushaf. Recite to reveal, undo, hide or show the page, switch to plain reading, jump to any surah, full screen.
    </td>
    <td width="33%" valign="top">
      <img src="docs/intro/9-your-turn.gif" width="240" alt="Your turn"><br>
      <b>9. Your turn</b><br>
      Tap the page to reveal the start of Al-Baqarah, verse by verse.
    </td>
  </tr>
</table>

Mistake detection is set in **Settings**: turn it on or off, choose how strict
it is, and whether a mistake stops you or is marked in red as you go on.

<p align="center"><img src="docs/intro/settings.png" width="240" alt="Settings: detect mistakes, how strict, what happens on a mistake"></p>

## بالعربية

**حفظ** تطبيق مجاني ومفتوح المصدر لأندرويد، لحفظ القرآن ومراجعته على صفحات
**مصحف الشاذلي برواية ورش عن نافع** كما تعرفها.

- **صفحة المصحف الحقيقية:** تُخفى الآيات على صورة الصفحة نفسها، فيبقى شكلها
  وتعمل ذاكرتك البصرية.
- **اقرأ لتكشف:** اضغط على الميكروفون واقرأ كعادتك دون توقف بعد كل آية،
  فينكشف كل سطر بمجرد قراءته، ثم الصفحة التالية.
- **يصحّح لك عند الخطأ:** الكلمة المتروكة أو الزائدة أو المتغيرة، حتى الحركة
  حسب درجة الدقة التي تختارها. ترى الكلمة الصحيحة وما سُمع منك، ويمكنك إيقاف
  اكتشاف الأخطاء.
- **الحفظ لا التجويد:** لا تُحسب عليك المدود ولا الغنة ولا القلقلة ولا الإمالة.
- **خاص ودون إنترنت:** النموذج يعمل على هاتفك، ولا يخرج أي صوت منه.

**[⬇ حمّل التطبيق](https://github.com/Abdelaziz-LAISSAOUI/quran-hifz-warsh/releases/latest)**
وجرّبه على السور التي تحفظها، ثم
[أخبرنا برأيك](https://github.com/Abdelaziz-LAISSAOUI/quran-hifz-warsh/issues).

## How recite to reveal works

1. The phone listens continuously (16 kHz mono). At every breath, and every
   few seconds of speech, the audio since the last confirmed word is passed
   to [tajweed-v2](https://huggingface.co/Hisnlabs/tajweed-v2) (Hisnlabs,
   Apache-2.0), an int8 ONNX model that writes the Quran phonetic script of
   what it hears. A check takes about 0.1 s for 5 s of audio on a recent phone.
2. What was heard is aligned with the words still hidden, from where you are,
   across ayat (`app/lib/recite/follow.dart`). A basmala, the isti'adha or
   going back over words you already said is ignored.
3. A line opens once its words are settled. The layout only gives line
   widths, so an ayah's words are spread over its lines by printed length
   (`lines.dart`).
4. A word is wrong when its differences, each weighted by the model's
   confidence, reach the chosen strictness. Tajweed marks are reduced to the
   plain sound first.

## Layout

```
app/            Flutter app (Android)
  lib/layout.dart     page / ayah / chunk model, loads assets/layout.json
  lib/memorize.dart   hide-reveal logic + page widget with the mask painter
  lib/main.dart       reader screen, controls, surah index
  lib/recite/         recite to reveal: recorder, log-mel, ONNX model, follower,
                      word-to-line mapping, session and bar
  lib/onboarding.dart story-style intro with live demos (first launch; replay in Settings)
  lib/settings.dart   settings & help, about
  tool/logo_painter.dart  the logo, drawn in code
  tool/gen_icons_test.dart  renders it to launcher icons + assets/logo.png + docs/logo.png
  assets/             generated: layout.json + 606 page scans + reference-warsh.json
                      (do not edit); models/ gets the ONNX model from setup.sh
tools/build_data.py   builds data/layout.json and copies assets into the app
spike/tajweed/        model download (setup.sh), Warsh phonetic reference
                      (build_reference.py), desktop recorder and checker
docs/intro/           README GIFs and screenshots, recorded from the app's introduction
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

- Recitation model: [Hisnlabs/tajweed-v2](https://huggingface.co/Hisnlabs/tajweed-v2) (Apache-2.0),
  and the Warsh text from [fawazahmed0/quran-api](https://github.com/fawazahmed0/quran-api)
  for the phonetic reference.

## Run

```sh
spike/tajweed/setup.sh   # downloads the model into app/assets/models (not committed)
export BOT=false   # stops the Flutter tool hanging on a cloud-metadata probe on this network
cd app
flutter test
flutter run                     # phone connected with USB debugging
flutter build apk --release --split-per-abi
# release builds are signed with the key named in app/android/key.properties
# (storeFile, storePassword, keyAlias, keyPassword; never committed);
# without that file they fall back to the debug key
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

1. Grades from recitation: mistakes found while reciting feed a per-verse score.
2. Revision scheduler (spaced repetition) driven by those scores, per page or per verse.
3. Progress map: which pages/surahs are memorized and how strong each one is.
4. Hints: show the first word of the hidden verse.
5. Audio recitation (Warsh) to listen to the revealed verse.
6. Tajweed remarks (madd, ghunna, qalqalah) as a separate, optional check.
7. Dark mode, juz/hizb navigation (thumun markers are already in the dataset).
