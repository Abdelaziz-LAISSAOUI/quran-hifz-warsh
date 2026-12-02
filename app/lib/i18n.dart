// UI strings in Arabic (default) and English.
//
// The language follows the app locale, so `S.of(context)` works anywhere
// below MaterialApp. The reader screen keeps an LTR layout in both
// languages (only its labels change); every other screen mirrors to RTL.

import 'package:material_ui/material_ui.dart';

import 'layout.dart';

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
  String get line => _t('Line', 'سطر');
  String get surahIndex => _t('Surah index', 'فهرس السور');
  String get readingMode => _t('Reading mode', 'وضع القراءة');
  String get memorizeMode => _t('Memorize mode', 'وضع الحفظ');
  String get settings => _t('Settings & help', 'الإعدادات والمساعدة');
  String get undo => _t('Undo', 'تراجع');
  String get hideAll => _t('Hide all', 'إخفاء الكل');
  String get showAll => _t('Show all', 'إظهار الكل');
  String get fullscreen => _t('Full screen', 'ملء الشاشة');
  String get exitFullscreen => _t('Exit full screen', 'الخروج من ملء الشاشة');
  String fullscreenHint(bool memorizing) => memorizing
      ? _t(
          'Tap to reveal · Hold to peek · Back to exit',
          'اضغط للكشف · اضغط مطوَّلًا لتلقي نظرة · زر الرجوع للخروج',
        )
      : _t(
          'Swipe to turn pages · Back to exit',
          'اسحب لتقليب الصفحات · زر الرجوع للخروج',
        );

  // recite to reveal
  String get recite => _t('Recite to reveal', 'اقرأ لتكشف');
  String reciteTitle(String surah, int ayah) =>
      _t('$surah · ayah $ayah', '$surah · الآية $ayah');
  String get recitePreparing => _t('Getting ready…', 'جارٍ التحضير…');
  String get reciteListening =>
      _t('Listening… recite the ayah', 'أستمع… اقرأ الآية');
  String get phoneMic => _t('Phone microphone', 'ميكروفون الهاتف');
  String get reciteDone => _t('Done', 'انتهيت');
  String get reciteChecking => _t('Checking…', 'جارٍ التحقق…');
  String get recitePassed => _t('Well done!', 'أحسنت!');
  String get reciteMissed =>
      _t('These words were missed or changed:', 'هذه الكلمات فاتتك أو تغيّرت:');
  String reciteNotRight(int accuracy) => _t(
    'Not quite: $accuracy% matched. Try again.',
    'ليست صحيحة تمامًا: تطابق $accuracy٪. حاول مرة أخرى.',
  );
  String get reciteShowAyah => _t('Show the ayah', 'أظهر الآية');
  String get tryAgain => _t('Try again', 'حاول مجددًا');
  String get reciteNothingHeard => _t(
    'I couldn\'t hear a recitation. Check the microphone and try again.',
    'لم أسمع قراءة. تحقق من الميكروفون وحاول مجددًا.',
  );
  String get reciteNoPermission => _t(
    'Microphone access is needed to listen to your recitation.',
    'يلزم إذن الميكروفون للاستماع إلى قراءتك.',
  );
  String get reciteModelError => _t(
    'The recitation model could not be loaded.',
    'تعذّر تحميل نموذج التحقق من القراءة.',
  );
  String get reciteNoReference => _t(
    'This ayah can\'t be checked yet.',
    'لا يمكن التحقق من هذه الآية بعد.',
  );

  // surah index
  String get surahs => _t('Surahs', 'السور');
  String surahInfo(Surah s) =>
      _t('${s.nameEn} · ${s.ayahCount} ayahs', 'عدد آياتها ${s.ayahCount}');
  String pageShort(int page) => _t('p. $page', 'ص $page');

  // settings
  String get language => _t('Language', 'اللغة');
  String get replayIntro => _t('Replay introduction', 'إعادة عرض المقدمة');
  String get replayIntroSub =>
      _t('See how memorize mode works again', 'شاهد طريقة وضع الحفظ مرة أخرى');
  String get sourceCode =>
      _t('Source code on GitHub', 'الكود المصدري على GitHub');
  String get credits => _t(
    'Mushaf Al-Shathili, Warsh \'an Nafi\', calligraphy by Dr. Mohamed Cherifi.',
    'مصحف الشاذلي، برواية ورش عن نافع، بخط الدكتور محمد بن سعيد شريفي.',
  );
  String get pageScans => _t('Page scans', 'صور الصفحات');
  String get ayahPositions => _t('Ayah positions', 'مواضع الآيات');

  // onboarding
  String get close => _t('Close', 'إغلاق');
  String get tapToContinue => _t('Tap to continue  ›', 'اضغط للمتابعة  ‹');
  String get startMemorizing => _t('Start memorizing', 'ابدأ الحفظ');
  String get welcomeBody => _t(
    'Memorize and revise the Quran on the pages you know.\n'
        'Mushaf Al-Shathili · Warsh \'an Nafi\'',
    'احفظ القرآن وراجعه على صفحات المصحف التي تعرفها.\n'
        'مصحف الشاذلي · رواية ورش عن نافع',
  );
  String get hiddenTitle =>
      _t('Every page starts hidden', 'كل صفحة تبدأ مخفية');
  String get hiddenBody => _t(
    'Each block is a piece of a line, with a break wherever a verse ends. '
        'The shape of the page stays, so your visual memory can do its work.',
    'كل كتلة جزء من سطر، مع فاصل حيث تنتهي كل آية. '
        'يبقى شكل الصفحة ظاهرًا لتعمل ذاكرتك البصرية.',
  );
  String get tapTitle => _t('Recite, then tap', 'اقرأ ثم اضغط');
  String get tapBody => _t(
    'Recite the highlighted verse from memory, then tap anywhere on the page '
        'to check yourself. The next verse lights up.',
    'اقرأ الآية المظلَّلة من حفظك، ثم اضغط في أي مكان على الصفحة '
        'لتتحقق من قراءتك. ثم تُضاء الآية التالية.',
  );
  String get lineTitle =>
      _t('Long verse? Go line by line', 'آية طويلة؟ اكشفها سطرًا سطرًا');
  String get lineBody => _t(
    'Switch to Line mode to reveal one line at a time, even for a verse '
        'that fills the whole page.',
    'اختر وضع «سطر» لتكشف سطرًا واحدًا في كل مرة، '
        'حتى في آية تملأ الصفحة كلها.',
  );
  String get peekTitle =>
      _t('Stuck? Hold to peek', 'نسيت؟ اضغط مطوَّلًا لتلقي نظرة');
  String get peekBody => _t(
    'Press and hold to see the whole page. Let go and it hides again, '
        'and your progress is kept.',
    'اضغط مطوَّلًا لترى الصفحة كاملة. ارفع إصبعك فتُخفى من جديد، '
        'ويبقى تقدّمك محفوظًا.',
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
