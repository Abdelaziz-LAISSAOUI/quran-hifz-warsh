<p align="center"><img src="docs/logo.png" width="120" alt="Hifz logo"></p>

# Hifz: memorize the Quran on the pages you know

**Hifz** is a free, open-source Android app to memorize and revise the Quran on
the real pages of the **Mushaf Al-Shathili (Warsh 'an Nafi')**. Recite, and the
page opens as you go. Slip, and it shows you the right word. Nobody needs to
listen to you.

> 📴 **Works fully offline.** No internet, no account, no server. Your phone
> itself listens to your recitation and checks it, and your voice never leaves
> it. The whole Quran recited by Shaykh Yassin Al-Jazairi is inside the app too.
> Revise on a plane, in the masjid, or anywhere without a signal.

**[⬇ Download the latest APK](https://github.com/Abdelaziz-LAISSAOUI/quran-hifz-warsh/releases/latest)**
(Android 7+, arm64). Pick one of the two editions: everything else is the same,
and nothing is downloaded later.

| Edition | Size | |
|---|---|---|
| `hifz-…-full-arm64.apk` | ~540 MB | with the whole Quran recited by Shaykh Yassin Al-Jazairi, to listen to |
| `hifz-…-lite-arm64.apk` | ~116 MB | without the recitation, for phones short on space |

Both are the same app: installing one over the other keeps your progress. Try
it on the surahs you know and
[tell us how it went](https://github.com/Abdelaziz-LAISSAOUI/quran-hifz-warsh/issues).

<p align="center">
  <img src="docs/intro/6-recite.gif" width="240" alt="The page opens as you recite, offline">
  &nbsp;
  <img src="docs/intro/7-corrected.gif" width="240" alt="A mistake: the right word and what was heard">
</p>

## What it offers

- **Fully offline, fully private.** Everything, mistake detection included,
  runs on your phone: no internet, no account, and no audio is ever sent
  anywhere. Checking 5 s of recitation takes about 0.1 s on a recent phone. A
  Bluetooth or wired headset mic is used when one is connected.
- **The real mushaf page.** Verses are hidden on the actual page scan, one block
  per piece of line, so the shape of the page stays and your visual memory
  works as it does with a printed mushaf.
- **Recite to reveal.** Tap the mic and recite normally, without stopping
  after each ayah. The page opens as you say it, exactly at each waqf, and
  the next page follows.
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
- **Listen to a reciter, offline.** The whole Quran by **Shaykh Yassin Al-Jazairi**
  (Warsh) is in the app. Hold a verse in reading mode, or tap the
  headphones: play, pause, ±5 s, seek, previous/next ayah, and repeat each
  ayah 1, 2, 3 times or forever. The recitation flows on as recorded, never
  cut between ayat, and the page turns with it. In memorize mode each ayah is revealed as it is recited, so you see
  what you hear.
- **Tap to reveal too.** Reveal by ayah, or waqf by waqf (up to the next ص)
  for long verses. Hold to peek at just what comes next, undo, hide or show
  all, surah index.
- **Just the page.** Always full screen, the page in its printed shape
  (never stretched, so you memorize the real page) and every control in one
  bar under it, so nothing covers a line while you recite.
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
      Memorize and revise the Quran on the pages you know.<br><i>Mushaf Al-Shathili · Warsh 'an Nafi'.</i><br><b>Works offline · nothing leaves your phone.</b>
    </td>
    <td width="33%" valign="top">
      <img src="docs/intro/2-hidden.gif" width="240" alt="Every page starts hidden"><br>
      <b>2. Every page starts hidden</b><br>
      Each block is a piece of a line, with a break wherever a verse ends or there is a waqf. The shape of the page stays, so your visual memory can do its work.
    </td>
    <td width="33%" valign="top">
      <img src="docs/intro/3-tap.gif" width="240" alt="Recite, then tap"><br>
      <b>3. Recite, then tap</b><br>
      Recite the highlighted verse from memory, then tap anywhere on the page to check yourself. The next verse lights up.
    </td>
  </tr>
  <tr>
    <td width="33%" valign="top">
      <img src="docs/intro/4-waqf.gif" width="240" alt="Long verse? Go waqf by waqf"><br>
      <b>4. Long verse? Go waqf by waqf</b><br>
      Switch to Waqf mode and each tap reveals up to the next waqf, the ص over a word. Even a verse that fills the whole page goes one stretch at a time.
    </td>
    <td width="33%" valign="top">
      <img src="docs/intro/5-peek.gif" width="240" alt="Stuck? Hold to peek"><br>
      <b>5. Stuck? Hold to peek</b><br>
      Press and hold to see what comes next: the next ayah, or up to the next waqf. Let go and it hides again, and your progress is kept.
    </td>
    <td width="33%" valign="top">
      <img src="docs/intro/6-recite.gif" width="240" alt="Recite, and the page opens"><br>
      <b>6. Recite, and the page opens</b><br>
      Tap the mic and recite as you normally would. The page opens as you say it, then the next page. Nobody needs to listen, and no internet either: your phone listens, and your voice never leaves it.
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
      Swipe to turn pages, right to left like a printed mushaf. Recite to reveal (offline), listen to Shaykh Yassin Al-Jazairi (hold a verse, or tap the headphones), undo, jump to any surah, and under ⋮ hide or show the page, switch to plain reading, settings.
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

> 📴 **يعمل دون إنترنت تمامًا.** لا إنترنت، ولا حساب، ولا خادم. هاتفك نفسه
> يسمع قراءتك ويصحّحها، وصوتك لا يخرج منه أبدًا. راجع في الطائرة أو في المسجد
> أو في أي مكان لا تصله الشبكة.

- **صفحة المصحف الحقيقية:** تُخفى الآيات على صورة الصفحة نفسها، فيبقى شكلها
  وتعمل ذاكرتك البصرية.
- **اقرأ لتكشف:** اضغط على الميكروفون واقرأ كعادتك دون توقف بعد كل آية،
  فتنكشف الصفحة وأنت تقرأ، عند كل وقف بدقة، ثم الصفحة التالية.
- **يصحّح لك عند الخطأ:** الكلمة المتروكة أو الزائدة أو المتغيرة، حتى الحركة
  حسب درجة الدقة التي تختارها. ترى الكلمة الصحيحة وما سُمع منك، ويمكنك إيقاف
  اكتشاف الأخطاء.
- **الحفظ لا التجويد:** لا تُحسب عليك المدود ولا الغنة ولا القلقلة ولا الإمالة.
- **استمع إلى القارئ دون إنترنت:** القرآن كاملًا بصوت **الشيخ ياسين الجزائري** برواية
  ورش، داخل التطبيق. اضغط مطوَّلًا على آية في وضع القراءة أو على السماعة:
  تشغيل وإيقاف، ±5 ثوانٍ، التنقل بين الآيات، وتكرار الآية مرة أو مرتين أو ثلاثًا
  أو بلا توقف. وفي وضع الحفظ تنكشف كل آية عند تلاوتها فترى ما تسمع.
- **اكشف بالضغط أيضًا:** آية آية، أو وقفًا وقفًا (إلى علامة ص التالية) في
  الآيات الطويلة. اضغط مطوَّلًا لترى ما يلي فقط.

**[⬇ حمّل التطبيق](https://github.com/Abdelaziz-LAISSAOUI/quran-hifz-warsh/releases/latest)**
واختر إحدى النسختين: `hifz-…-full-arm64.apk` (حوالي 540 ميغابايت) وفيها القرآن كاملًا
بصوت الشيخ ياسين الجزائري للاستماع، أو `hifz-…-lite-arm64.apk` (حوالي 116 ميغابايت)
دون التلاوة، للهواتف ذات المساحة المحدودة. وكل ما عدا ذلك واحد، وتثبيت إحداهما
فوق الأخرى يحفظ تقدّمك. جرّبه على السور التي تحفظها، ثم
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
tools/find_waqf.py    finds each waqf's ص on the scans -> data/waqf.json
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
pip install opencv-python-headless numpy   # for find_waqf.py only
python3 tools/find_waqf.py    # data/waqf.json (committed; needs data/layout.json)
python3 tools/build_data.py
```

Waqfs come from the Warsh text (a word ending in ۖ) and are placed on the page
by finding the printed ص over that word: 4,868 of the 4,885 waqfs inside an
ayah are found; the other 17 simply merge with the next stretch.

- Recitation audio: Shaykh Yassin Al-Jazairi (Warsh 'an Nafi'), the surah recordings
  and ayah timings of [mp3quran.net](https://mp3quran.net) (reciter 14). The
  timings follow the Madani count of Warsh (6,214 ayat) and the app the Kufi
  count of its layout (6,236), so `tools/cut_audio.py` aligns each timed
  stretch with the text using the recitation model and places the ayah ends
  only the app has in the pause between words. The app plays each surah whole
  and only seeks by these times (`data/audio-cuts.tsv`), so nothing is cut.
  `tools/check_audio.py` heard every ayah (cut out with `--clips`) and
  compared it with its text. (The per-ayah files of
  QuranHub/quran-audio-warsh-aljazaery were tried first: some ayat are missing
  or shifted there.)

  ```sh
  mkdir -p source/audio-mp3quran && cd source/audio-mp3quran
  for s in $(seq -f %03g 1 114); do
    curl -sO https://cdn.mp3quran.net/audio/yassen-jazairi/r1/$s.mp3
    curl -s -o t$s.json "https://www.mp3quran.net/api/v3/ayat_timing?surah=$((10#$s))&read=14"
  done
  cd ../..
  spike/tajweed/.venv/bin/python tools/cut_audio.py            # data/audio-cuts.tsv (committed, ~2 h)
  spike/tajweed/.venv/bin/python tools/cut_audio.py --encode   # app/assets/audio/SSS.opus (not committed)
  spike/tajweed/.venv/bin/python tools/cut_audio.py --clips /tmp/ayat
  spike/tajweed/.venv/bin/python tools/check_audio.py /tmp/ayat
  ```
- Recitation model: [Hisnlabs/tajweed-v2](https://huggingface.co/Hisnlabs/tajweed-v2) (Apache-2.0),
  and the Warsh text from [fawazahmed0/quran-api](https://github.com/fawazahmed0/quran-api)
  for the phonetic reference.

## Run

```sh
spike/tajweed/setup.sh   # downloads the model into app/assets/models (not committed)
# and the recitation into app/assets/audio (full edition only): see Data sources
export BOT=false   # stops the Flutter tool hanging on a cloud-metadata probe on this network
cd app
flutter test
flutter run --flavor full       # phone connected with USB debugging
# two editions (lib/listen/edition.dart): full has the recitation, lite has none
flutter build apk --release --flavor full --split-per-abi --target-platform android-arm64
flutter build apk --release --flavor lite --split-per-abi --target-platform android-arm64
# release builds are signed with the key named in app/android/key.properties
# (storeFile, storePassword, keyAlias, keyPassword; never committed);
# without that file they fall back to the debug key
flutter test tool/gen_icons_test.dart   # regenerate logo / launcher icons
```

## How memorize mode works

- A hidden page shows a block for each piece of a verse on each line, cut
  again at every waqf, so the page's shape (where verses end) stays visible.
- **Tap** anywhere on the page to reveal the next unit (highlighted block).
  - **Ayah** mode reveals a whole verse.
  - **Waqf** mode reveals up to the next waqf (the ص over a word), which
    suits long verses.
- **Press and hold** to peek at the next unit only; letting go hides it again.
- Recite to reveal opens each block once its words are said; a stretch
  between two waqfs opens exactly on its waqf word.
- Undo is in the bar below the page; hide all and show all are under ⋮
  (more). Tapping after the page is fully revealed moves on to the next
  page.
- ⋮ (more) switches between memorize and plain reading, and between ayah
  and waqf.
- Tap the surah and page in the bar to jump to any surah.
- The headphones play Shaykh Yassin Al-Jazairi from the next hidden ayah; each ayah
  is revealed as it starts (undo, hide all and show all wait until you stop
  listening). In reading mode, hold any verse to play from it. While
  listening, a tap on the page hides or shows the player (it does not
  reveal); the recitation goes on, so you can see the whole page.
  Listening and recite to reveal never run together: starting one stops the
  other.

## Roadmap ideas

1. Grades from recitation: mistakes found while reciting feed a per-verse score.
2. Revision scheduler (spaced repetition) driven by those scores, per page or per verse.
3. Progress map: which pages/surahs are memorized and how strong each one is.
4. Hints: show the first word of the hidden verse.
5. Tajweed remarks (madd, ghunna, qalqalah) as a separate, optional check.
6. Dark mode, juz/hizb navigation (thumun markers are already in the dataset).
