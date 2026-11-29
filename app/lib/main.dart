import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'layout.dart';
import 'memorize.dart';
import 'onboarding.dart';
import 'settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  appLanguage.value = prefs.getString('lang') ?? 'ar';
  appLanguage.addListener(() => prefs.setString('lang', appLanguage.value));
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: appLanguage,
      builder: (context, lang, _) => MaterialApp(
        onGenerateTitle: (context) => S.of(context).appName,
        debugShowCheckedModeBanner: false,
        locale: Locale(lang),
        supportedLocales: [for (final l in supportedLanguages) Locale(l)],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          colorSchemeSeed: const Color(0xFF2E6B4F),
          scaffoldBackgroundColor: const Color(0xFFFAF7F0),
          useMaterial3: true,
        ),
        home: const LoadingScreen(),
      ),
    );
  }
}

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final results = await Future.wait([
      Mushaf.load(),
      SharedPreferences.getInstance(),
    ]);
    if (!mounted) return;
    final mushaf = results[0] as Mushaf;
    final prefs = results[1] as SharedPreferences;
    final nav = Navigator.of(context);
    void openReader() => nav.pushReplacement(
      MaterialPageRoute(
        builder: (_) => ReaderScreen(mushaf: mushaf, prefs: prefs),
      ),
    );
    if (prefs.getBool('onboarded') ?? false) {
      openReader();
    } else {
      nav.pushReplacement(
        MaterialPageRoute(
          builder: (_) => OnboardingScreen(
            mushaf: mushaf,
            onDone: () {
              prefs.setBool('onboarded', true);
              openReader();
            },
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class ReaderScreen extends StatefulWidget {
  final Mushaf mushaf;
  final SharedPreferences prefs;

  const ReaderScreen({super.key, required this.mushaf, required this.prefs});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late final PageController _pager;
  late final MemorizeController _memo;
  late int _page;

  Mushaf get _mushaf => widget.mushaf;
  PageLayout get _current => _mushaf.pages[_page];

  @override
  void initState() {
    super.initState();
    _page = (widget.prefs.getInt('page') ?? 0).clamp(
      0,
      _mushaf.pages.length - 1,
    );
    _pager = PageController(initialPage: _page);
    _memo = MemorizeController(
      mode: RevealMode.values[widget.prefs.getInt('mode') ?? 0],
      hiding: widget.prefs.getBool('hiding') ?? true,
    );
  }

  @override
  void dispose() {
    _pager.dispose();
    _memo.dispose();
    super.dispose();
  }

  void _onPageChanged(int p) {
    setState(() => _page = p);
    widget.prefs.setInt('page', p);
  }

  void _goTo(int p) => _pager.jumpToPage(p);

  void _nextPage() {
    if (_page + 1 < _mushaf.pages.length) {
      _pager.nextPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _openIndex() async {
    final p = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => SurahIndex(mushaf: _mushaf, currentPage: _page),
      ),
    );
    if (p != null) _goTo(p);
  }

  @override
  Widget build(BuildContext context) {
    final surah = _mushaf.surahOf(_current);
    final t = S.of(context);
    // The reader keeps the same layout in every language: only labels change.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          title: InkWell(
            onTap: _openIndex,
            child: Text(
              '${surah.nameAr}  ·  ${_current.number}',
              style: const TextStyle(fontSize: 18),
            ),
          ),
          actions: [
            IconButton(
              tooltip: t.surahIndex,
              icon: const Icon(Icons.menu_book_outlined),
              onPressed: _openIndex,
            ),
            ListenableBuilder(
              listenable: _memo,
              builder: (context, _) => IconButton(
                tooltip: _memo.hiding ? t.readingMode : t.memorizeMode,
                icon: Icon(
                  _memo.hiding ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () {
                  _memo.setHiding(!_memo.hiding);
                  widget.prefs.setBool('hiding', _memo.hiding);
                },
              ),
            ),
            IconButton(
              tooltip: t.settings,
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SettingsScreen(mushaf: _mushaf),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pager,
                  reverse: true, // right-to-left like a printed mushaf
                  itemCount: _mushaf.pages.length,
                  onPageChanged: _onPageChanged,
                  itemBuilder: (context, i) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: MushafPageView(
                      mushaf: _mushaf,
                      page: _mushaf.pages[i],
                      controller: _memo,
                      onPageComplete: _nextPage,
                    ),
                  ),
                ),
              ),
              ListenableBuilder(
                listenable: _memo,
                builder: (context, _) =>
                    _memo.hiding ? _controls(t) : const SizedBox(height: 8),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls(S t) {
    final page = _current;
    final shown = _memo.of(page).revealed.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Row(
        children: [
          SegmentedButton<RevealMode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: RevealMode.ayah, label: Text(t.ayah)),
              ButtonSegment(value: RevealMode.line, label: Text(t.line)),
            ],
            selected: {_memo.mode},
            onSelectionChanged: (s) {
              _memo.setMode(s.first);
              widget.prefs.setInt('mode', s.first.index);
            },
          ),
          const Spacer(),
          IconButton(
            tooltip: t.undo,
            icon: const Icon(Icons.undo),
            onPressed: shown == 0 ? null : () => _memo.undo(page),
          ),
          IconButton(
            tooltip: t.hideAll,
            icon: const Icon(Icons.restart_alt),
            onPressed: shown == 0 ? null : () => _memo.hideAll(page),
          ),
          IconButton(
            tooltip: t.showAll,
            icon: const Icon(Icons.done_all),
            onPressed: _memo.isComplete(page)
                ? null
                : () => _memo.showAll(page),
          ),
        ],
      ),
    );
  }
}

class SurahIndex extends StatelessWidget {
  final Mushaf mushaf;
  final int currentPage;

  const SurahIndex({
    super.key,
    required this.mushaf,
    required this.currentPage,
  });

  @override
  Widget build(BuildContext context) {
    final current = mushaf.surahOf(mushaf.pages[currentPage]).number;
    final t = S.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.surahs)),
      body: ListView.builder(
        itemCount: mushaf.surahs.length,
        itemBuilder: (context, i) {
          final s = mushaf.surahs[i];
          return ListTile(
            selected: s.number == current,
            leading: CircleAvatar(child: Text('${s.number}')),
            title: Text(
              s.nameAr,
              textDirection: TextDirection.rtl,
              style: const TextStyle(fontSize: 20),
            ),
            subtitle: Text(t.surahInfo(s)),
            trailing: Text(t.pageShort(s.firstPage + 1)),
            onTap: () => Navigator.of(context).pop(s.firstPage),
          );
        },
      ),
    );
  }
}
