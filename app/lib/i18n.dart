// UI strings in Arabic (default) and English.
//
// The language follows the app locale, so `S.of(context)` works anywhere
// below MaterialApp. The reader screen keeps an LTR layout in both
// languages (only its labels change); every other screen mirrors to RTL.

import 'package:material_ui/material_ui.dart';

import 'layout.dart';
import 'recite/follow.dart';

const repoUrl = 'https://github.com/Abdelaziz-LAISSAOUI/quran-hifz-warsh';

const supportedLanguages = ['ar', 'en'];

/// Current UI language code; saved to prefs by main.dart.
final appLanguage = ValueNotifier<String>('ar');

class S {
  final bool ar;

  const S._(this.ar);

  static S of(BuildContext context) =>
      S._(Localizations.localeOf(context).languageCode == 'ar');

  String _t(String en, String arabic) => ar ? arabic : en;

  String get appName => _t('Hifz', 'حفظ');
  String get tagline => _t(
    'Memorize the Quran on the pages you know',
    'احفظ القرآن على صفحات المصحف التي تعرفها',
  );

  // reader
  String get ayah => _t('Ayah', 'آية');
  String get waqf => _t('Waqf', 'وقف');
  String get surahIndex => _t('Surah index', 'فهرس السور');
  String get readingMode => _t('Reading mode', 'وضع القراءة');
  String get memorizeMode => _t('Memorize mode', 'وضع الحفظ');
  String get settings => _t('Settings & help', 'الإعدادات والمساعدة');
  String get undo => _t('Undo', 'تراجع');
  String get hideAll => _t('Hide all', 'إخفاء الكل');
  String get showAll => _t('Show all', 'إظهار الكل');
  String get fullscreen => _t('Full screen', 'ملء الشاشة');
  String get exitFullscreen => _t('Exit full screen', 'الخروج من ملء الشاشة');
  String fullscreenHint(bool memorizing, {bool listen = true}) => memorizing
      ? _t(
          'Tap to reveal · Hold to peek · Back to exit',
          'اضغط للكشف · اضغط مطوَّلًا لتلقي نظرة · زر الرجوع للخروج',
        )
      : !listen
      ? _t(
          'Swipe to turn pages · Back to exit',
          'اسحب لتقليب الصفحات · زر الرجوع للخروج',
        )
      : _t(
          'Hold a verse to listen · Swipe to turn pages · Back to exit',
          'اضغط مطوَّلًا على آية لتستمع إليها · اسحب لتقليب الصفحات · زر الرجوع للخروج',
        );

  // listen to the reciter
  String get listen => _t('Listen to the reciter', 'استمع إلى القارئ');
  String get listenStop => _t('Stop', 'إيقاف');
  String get tapVerseToListen =>
      _t('Listen, or hold a verse', 'استمع، أو اضغط مطوَّلًا على آية');
  String get reciterName =>
      _t('Shaykh Yassin Al-Jazairi', 'الشيخ ياسين الجزائري');
  String ayahNumber(int n) => _t('Ayah $n', 'الآية $n');
  String get play => _t('Play', 'تشغيل');
  String get pause => _t('Pause', 'إيقاف مؤقت');
  String get back5 => _t('Back 5 seconds', 'رجوع 5 ثوانٍ');
  String get forward5 => _t('Forward 5 seconds', 'تقدّم 5 ثوانٍ');
  String get previousAyah => _t('Previous ayah', 'الآية السابقة');
  String get nextAyah => _t('Next ayah', 'الآية التالية');

  // recite to reveal
  String get recite => _t('Recite to reveal', 'اقرأ لتكشف');
  String get reciteStop => _t('Stop listening', 'أوقف التسميع');
  String get recitePreparing => _t('Getting ready…', 'جارٍ التحضير…');
  String reciteListening(int? ayah) => ayah == null
      ? _t('Listening…', 'أستمع…')
      : _t('Listening… ayah $ayah', 'أستمع… الآية $ayah');
  String get phoneMic => _t('Phone microphone', 'ميكروفون الهاتف');
  String reciteMistake(String surah, int ayah) => _t(
    'Check this word · $surah, ayah $ayah',
    'راجع هذه الكلمة · $surah، الآية $ayah',
  );
  String get reciteContinue => _t('Continue', 'تابع');
  String reciteHeard(String heard) => _t('Heard: $heard', 'سُمِع: $heard');
  String get reciteHeardNothing =>
      _t('Heard: nothing', 'لم يُسمع شيء من الكلمة');

  /// A sound of the phonetic script, by name (harakat, madd) or as itself.
  String _sound(String c) => switch (c) {
    'َ' => _t('fatha', 'فتحة'),
    'ُ' => _t('damma', 'ضمة'),
    'ِ' => _t('kasra', 'كسرة'),
    'ا' => _t('madd alif', 'ألف المد'),
    'ۥ' => _t('madd waw', 'واو المد'),
    'ۦ' => _t('madd yaa', 'ياء المد'),
    _ => '«$c»',
  };

  /// Why a word counted as wrong, one difference at a time.
  String editReason(Edit e) => switch (e.kind) {
    EditKind.changed => _t(
      '${_sound(e.heard)} instead of ${_sound(e.expected)}',
      '${_sound(e.heard)} بدل ${_sound(e.expected)}',
    ),
    EditKind.missing => _t(
      '${_sound(e.expected)} missing',
      'نقص ${_sound(e.expected)}',
    ),
    EditKind.extra => _t(
      'extra ${_sound(e.heard)}',
      'زيادة ${_sound(e.heard)}',
    ),
  };
  String reciteLastMistake(String word) =>
      _t('Last mistake: $word', 'آخر خطأ: $word');
  String get reciteNoPermission => _t(
    'Microphone access is needed to listen to your recitation.',
    'يلزم إذن الميكروفون للاستماع إلى قراءتك.',
  );
  String get reciteModelError => _t(
    'The recitation model could not be loaded.',
    'تعذّر تحميل نموذج التحقق من القراءة.',
  );
  String get reciteFailed =>
      _t('Listening stopped because of an error.', 'توقف الاستماع بسبب خطأ.');

  // settings: recitation
  String get detectMistakes => _t('Detect mistakes', 'اكتشاف الأخطاء');
  String get detectMistakesOn => _t(
    'Wrong words are pointed out as you recite.',
    'تُنبَّه إلى الكلمات الخاطئة أثناء القراءة.',
  );
  String get detectMistakesOff => _t(
    'Lines only open as you recite them; nothing is pointed out.',
    'تنكشف الأسطر فقط عند قراءتها، دون تنبيه إلى الأخطاء.',
  );
  String get strictness => _t('How strict', 'درجة الدقة');
  String get strictLenient => _t('Lenient', 'متساهل');
  String get strictBalanced => _t('Balanced', 'متوسط');
  String get strictStrict => _t('Strict', 'دقيق');
  String strictnessSub(int level) => switch (level) {
    0 => _t(
      'Only a skipped or clearly changed word.',
      'فقط كلمة متروكة أو متغيرة بوضوح.',
    ),
    1 => _t(
      'Also two changed harakat (kataba / kutiba), a dropped letter or an added wa.',
      'وأيضًا تغيير حركتين (كَتَبَ / كُتِبَ)، أو حرف ساقط، أو واو زائدة.',
    ),
    _ => _t(
      'Even a single harakah. May sometimes stop you when you were right.',
      'حتى حركة واحدة. قد يوقفك أحيانًا وأنت مصيب.',
    ),
  };
  String get onMistake =>
      _t('When I make a mistake reciting', 'عند الخطأ في القراءة');
  String get onMistakeStop => _t('Stop and show me', 'توقف وأرني الصواب');
  String get onMistakeStopSub => _t(
    'Listening pauses on the wrong word until you tap Continue.',
    'يتوقف الاستماع عند الكلمة الخاطئة حتى تضغط «تابع».',
  );
  String get onMistakeMark => _t('Mark it and keep going', 'علّمه وتابع');
  String get onMistakeMarkSub => _t(
    'The line is shown in red and listening goes on.',
    'يظهر السطر باللون الأحمر ويستمر الاستماع.',
  );

  // surah index
  String get surahs => _t('Surahs', 'السور');
  String surahInfo(Surah s) =>
      _t('${s.nameEn} · ${s.ayahCount} ayahs', 'عدد آياتها ${s.ayahCount}');
  String pageShort(int page) => _t('p. $page', 'ص $page');

  // settings
  String get language => _t('Language', 'اللغة');
  String get replayIntro => _t('Replay introduction', 'إعادة عرض المقدمة');
  String get replayIntroSub => _t(
    'See how memorizing and reciting work again',
    'شاهد طريقة الحفظ والتسميع مرة أخرى',
  );
  String get sourceCode =>
      _t('Source code on GitHub', 'الكود المصدري على GitHub');
  String get credits => _t(
    'Mushaf Al-Shathili, Warsh \'an Nafi\', calligraphy by Dr. Mohamed Cherifi.',
    'مصحف الشاذلي، برواية ورش عن نافع، بخط الدكتور محمد بن سعيد شريفي.',
  );
  String get pageScans => _t('Page scans', 'صور الصفحات');
  String get ayahPositions => _t('Ayah positions', 'مواضع الآيات');
  String get recitationAudio => _t(
    'Recitation: Shaykh Yassin Al-Jazairi, Warsh',
    'التلاوة: الشيخ ياسين الجزائري، رواية ورش',
  );
  String get recitationModel => _t(
    'Recitation model (tajweed-v2, Hisnlabs)',
    'نموذج التعرف على التلاوة (tajweed-v2، Hisnlabs)',
  );

  // onboarding
  String get close => _t('Close', 'إغلاق');
  String get tapToContinue => _t('Tap to continue  ›', 'اضغط للمتابعة  ›');
  String get startMemorizing => _t('Start memorizing', 'ابدأ الحفظ');
  String get welcomeBody => _t(
    'Memorize and revise the Quran on the pages you know.\n'
        'Mushaf Al-Shathili · Warsh \'an Nafi\'',
    'احفظ القرآن وراجعه على صفحات المصحف التي تعرفها.\n'
        'مصحف الشاذلي · رواية ورش عن نافع',
  );
  String get offlineBadge => _t(
    'Works offline · nothing leaves your phone',
    'يعمل دون إنترنت · لا يخرج شيء من هاتفك',
  );
  String get offline => _t('Offline', 'دون إنترنت');
  String get offlineAbout => _t(
    'Works fully offline: no internet, no account. Your recitation is heard '
        'on your phone and never leaves it.',
    'يعمل دون إنترنت تمامًا، ودون حساب. تُسمَع قراءتك على هاتفك '
        'ولا تخرج منه أبدًا.',
  );
  String get hiddenTitle =>
      _t('Every page starts hidden', 'كل صفحة تبدأ مخفية');
  String get hiddenBody => _t(
    'Each block is a piece of a line, with a break wherever a verse ends '
        'or there is a waqf. The shape of the page stays, so your visual '
        'memory can do its work.',
    'كل كتلة جزء من سطر، مع فاصل حيث تنتهي كل آية أو يكون وقف. '
        'يبقى شكل الصفحة ظاهرًا لتعمل ذاكرتك البصرية.',
  );
  String get tapTitle => _t('Recite, then tap', 'اقرأ ثم اضغط');
  String get tapBody => _t(
    'Recite the highlighted verse from memory, then tap anywhere on the page '
        'to check yourself. The next verse lights up.',
    'اقرأ الآية المظلَّلة من حفظك، ثم اضغط في أي مكان على الصفحة '
        'لتتحقق من قراءتك. ثم تُضاء الآية التالية.',
  );
  String get waqfTitle =>
      _t('Long verse? Go waqf by waqf', 'آية طويلة؟ اكشفها وقفًا وقفًا');
  String get waqfBody => _t(
    'Switch to Waqf mode and each tap reveals up to the next waqf, the ص '
        'over a word. Even a verse that fills the whole page goes one '
        'stretch at a time.',
    'اختر وضع «وقف» فتكشف كل ضغطة إلى الوقف التالي، علامة ص فوق الكلمة. '
        'حتى الآية التي تملأ الصفحة تُكشف مقطعًا مقطعًا.',
  );
  String get peekTitle =>
      _t('Stuck? Hold to peek', 'نسيت؟ اضغط مطوَّلًا لتلقي نظرة');
  String get peekBody => _t(
    'Press and hold to see what comes next: the next ayah, or up to the '
        'next waqf. Let go and it hides again, and your progress is kept.',
    'اضغط مطوَّلًا لترى ما يلي: الآية التالية، أو إلى الوقف التالي. '
        'ارفع إصبعك فيُخفى من جديد، ويبقى تقدّمك محفوظًا.',
  );
  String get reciteTitle =>
      _t('Recite, and the page opens', 'اقرأ، فتنكشف الصفحة');
  String get reciteBody => _t(
    'Tap the mic and recite as you normally would. The page opens as you '
        'say it, then the next page. Nobody needs to listen, and no internet '
        'either: your phone listens, and your voice never leaves it.',
    'اضغط على الميكروفون واقرأ كعادتك. تنكشف الصفحة وأنت تقرأ، '
        'ثم الصفحة التالية. لا تحتاج إلى من يسمّع لك، ولا إلى إنترنت: '
        'هاتفك هو الذي يسمعك، وصوتك لا يخرج منه.',
  );
  String get correctTitle =>
      _t('Corrected when you slip', 'يصحّح لك عند الخطأ');
  String get correctBody => _t(
    'A skipped, added or changed word, even a harakah, is caught. You see '
        'the right word and what was heard. Choose how strict it is in '
        'Settings, or turn it off.',
    'تُكتشف الكلمة المتروكة أو الزائدة أو المتغيرة، حتى الحركة. ترى '
        'الكلمة الصحيحة وما سُمع منك. اختر درجة الدقة من الإعدادات، '
        'أو أوقفها.',
  );
  String get demoMistakeWord => 'يُومِنُونَ';
  String get demoMistakeWhy => _t(
    'Heard: يُومَنُونَ  ·  fatha instead of kasra',
    'سُمِع: يُومَنُونَ  ·  فتحة بدل كسرة',
  );
  String get toolRecite => _t(
    'Recite to reveal: the page opens as you recite, offline',
    'اقرأ لتكشف: تنكشف الصفحة وأنت تقرأ، دون إنترنت',
  );
  String get toolListen => _t(
    'Listen to Shaykh Yassin Al-Jazairi: hold a verse, or tap the headphones',
    'استمع إلى الشيخ ياسين الجزائري: اضغط مطوَّلًا على آية، أو على السماعة',
  );
  String get toolsTitle => _t('Your tools', 'أدواتك');
  String get toolsBody => _t(
    'Swipe to turn pages, right to left like a printed mushaf.',
    'اسحب لتقليب الصفحات كما في المصحف المطبوع.',
  );
  String get toolUndo => _t('Undo the last reveal', 'التراجع عن آخر كشف');
  String get toolHide => _t('Hide the page again', 'إخفاء الصفحة من جديد');
  String get toolShow => _t('Show the whole page', 'إظهار الصفحة كاملة');
  String get toolEye => _t(
    'Switch between memorizing and plain reading',
    'التبديل بين وضع الحفظ والقراءة',
  );
  String get toolFullscreen =>
      _t('Full screen: just you and the page', 'ملء الشاشة: أنت والصفحة فقط');
  String get toolIndex => _t('Jump to any surah', 'الانتقال إلى أي سورة');
  String get tryTitle => _t('Your turn', 'دورك الآن');
  String get tryBody => _t(
    'Tap the page to reveal the start of Al-Baqarah, verse by verse.',
    'اضغط على الصفحة لتكشف بداية سورة البقرة آيةً آية.',
  );
}
