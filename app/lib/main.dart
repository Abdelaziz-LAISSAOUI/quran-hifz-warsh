import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'layout.dart';
import 'listen/edition.dart';
import 'listen/listen_bar.dart';
import 'listen/player.dart';
import 'memorize.dart';
import 'onboarding.dart';
import 'recite/recite_bar.dart';
import 'recite/session.dart';
import 'settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  appLanguage.value = prefs.getString('lang') ?? 'ar';
  appLanguage.addListener(() => prefs.setString('lang', appLanguage.value));
  stopOnMistake.value = prefs.getBool('stopOnMistake') ?? true;
  stopOnMistake.addListener(
    () => prefs.setBool('stopOnMistake', stopOnMistake.value),
  );
  detectMistakes.value = prefs.getBool('detectMistakes') ?? true;
  detectMistakes.addListener(
    () => prefs.setBool('detectMistakes', detectMistakes.value),
  );
  final strictness = prefs.getInt('mistakeStrictness') ?? 0;
  mistakeStrictness.value = Strictness.values[strictness.clamp(0, 2)];
  mistakeStrictness.addListener(
    () => prefs.setInt('mistakeStrictness', mistakeStrictness.value.index),
  );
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
  late final ReciteSession _recitation;
  late final ListenPlayer _player;

  late int _page;

  /// The player bar; a tap on the page hides it, the recitation goes on.
  bool _listenBarShown = true;

  Mushaf get _mushaf => widget.mushaf;
  PageLayout get _current => _mushaf.pages[_page];

  @override
  void initState() {
    super.initState();
    // Always full screen: the page, and the dock below it.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _page = (widget.prefs.getInt('page') ?? 0).clamp(
      0,
      _mushaf.pages.length - 1,
    );
    _pager = PageController(initialPage: _page);
    _memo = MemorizeController(
      mode: RevealMode.values[widget.prefs.getInt('mode') ?? 0],
      hiding: widget.prefs.getBool('hiding') ?? true,
    );
    _recitation = ReciteSession(
      mushaf: _mushaf,
      memo: _memo,
      onPageDone: _nextPage,
    );
    _player = ListenPlayer(_mushaf)
      ..repeat = widget.prefs.getInt('repeat') ?? 1
      ..onAyahStart = _onListenAyah
      ..addListener(_onPlayerChanged);
  }

  /// The reciter starts an ayah: show its page, and in memorize mode reveal
  /// it, so you see what you hear.
  void _onListenAyah(PageLayout page, int ayahIndex) {
    if (page.index != _page) {
      _pager.animateToPage(
        page.index,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    }
    final ids = page.ayahs[ayahIndex].chunkIds;
    if (_memo.hiding) {
      final hidden = [
        for (final id in ids)
          if (!_memo.of(page).revealed.contains(id)) id,
      ];
      if (hidden.isNotEmpty) _memo.reveal(page, hidden);
    }
    _memo.setPlaying(page, ids);
  }

  void _onPlayerChanged() {
    if (!_player.active && _memo.playing != null) _memo.setPlaying(null, []);
    if (_player.repeat != (widget.prefs.getInt('repeat') ?? 1)) {
      widget.prefs.setInt('repeat', _player.repeat);
    }
  }

  /// Play from [ayahIndex] of [page] on (the reciter and the mic can't both
  /// be on).
  void _listenFrom(PageLayout page, int ayahIndex) {
    _recitation.stop();
    setState(() => _listenBarShown = true);
    _player.select(page, ayahIndex);
  }

  /// While listening, a tap on the page shows or hides the player bar
  /// (instead of revealing); false when not listening.
  bool _toggleListenBar() {
    if (!_player.active) return false;
    setState(() => _listenBarShown = !_listenBarShown);
    return true;
  }

  /// The listen button: from the next hidden ayah in memorize mode, from the
  /// page's first ayah otherwise; stop if already playing.
  void _toggleListen() {
    if (_player.active) {
      _player.stop();
      return;
    }
    final page = _current;
    final hidden = _memo.hiding ? _memo.firstHidden(page) : null;
    _listenFrom(page, hidden?.ayahIndex ?? 0);
  }

  Widget _listenButton(S t, {Color? color, bool tonal = false}) => !canListen
      ? const SizedBox.shrink()
      : ListenableBuilder(
          listenable: _player,
          builder: (context, _) {
            final on = _player.active;
            final icon = Icon(on ? Icons.headset_off : Icons.headphones);
            final tooltip = on ? t.listenStop : t.listen;
            return tonal
                ? IconButton.filledTonal(
                    tooltip: tooltip,
                    icon: icon,
                    onPressed: _toggleListen,
                  )
                : IconButton(
                    tooltip: tooltip,
                    color: color,
                    icon: icon,
                    onPressed: _toggleListen,
                  );
          },
        );

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _pager.dispose();
    _recitation.dispose();
    _player.dispose();
    _memo.dispose();
    super.dispose();
  }

  void _onPageChanged(int p) {
    setState(() => _page = p);
    widget.prefs.setInt('page', p);
    _recitation.pageChanged(_mushaf.pages[p]);
  }

  void _goTo(int p) => _pager.jumpToPage(p);

  /// Start or stop listening: lines open as they are recited.
  void _toggleRecite() {
    if (_recitation.active) {
      _recitation.stop();
    } else {
      _player.stop();
      _recitation.start(_current);
    }
  }

  /// The mic button: stop while listening, start on a page with hidden lines.
  Widget _micButton(S t, {Color? color, bool tonal = false}) =>
      ListenableBuilder(
        listenable: _recitation,
        builder: (context, _) {
          final on = _recitation.active;
          final onPressed = on || !_memo.isComplete(_current)
              ? _toggleRecite
              : null;
          final icon = Icon(on ? Icons.stop : Icons.mic);
          final tooltip = on ? t.reciteStop : t.recite;
          return tonal
              ? IconButton.filledTonal(
                  tooltip: tooltip,
                  icon: icon,
                  onPressed: onPressed,
                )
              : IconButton(
                  tooltip: tooltip,
                  color: color,
                  disabledColor: Colors.white38,
                  icon: icon,
                  onPressed: onPressed,
                );
        },
      );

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
    final t = S.of(context);
    // Room for the selfie camera: the page starts below it.
    final top = MediaQuery.viewPaddingOf(context).top;
    // The reader keeps the same layout in every language: only labels change.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Column(
          children: [
            SizedBox(height: top),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: PageView.builder(
                      controller: _pager,
                      reverse: true, // right-to-left like a printed mushaf
                      itemCount: _mushaf.pages.length,
                      onPageChanged: _onPageChanged,
                      itemBuilder: (context, i) => MushafPageView(
                        fill: true,
                        mushaf: _mushaf,
                        page: _mushaf.pages[i],
                        controller: _memo,
                        onPageComplete: _nextPage,
                        onAyahHold: canListen
                            ? (a) => _listenFrom(_mushaf.pages[i], a)
                            : null,
                        // while listening a tap shows or hides the
                        // player; the recitation goes on either way
                        onTapInstead: _toggleListenBar,
                      ),
                    ),
                  ),
                  // above the dock: a mistake to correct, or the player
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 8,
                    child: ListenableBuilder(
                      listenable: Listenable.merge([_recitation, _player]),
                      builder: (context, _) => Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 520),
                          child: _recitation.active
                              ? ReciteBar(session: _recitation, card: true)
                              : _player.active && _listenBarShown
                              ? ListenBar(player: _player, mushaf: _mushaf)
                              : const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _dock(t),
          ],
        ),
      ),
    );
  }

  /// The bar below the page: the controls of the mode, or the recording row
  /// while reciting. Same height in every state, so the page never jumps.
  Widget _dock(S t) {
    return Material(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: ListenableBuilder(
            listenable: Listenable.merge([_memo, _player, _recitation]),
            builder: (context, _) {
              if (_recitation.active) {
                return Center(child: ReciteBar(session: _recitation));
              }
              return _controls(t);
            },
          ),
        ),
      ),
    );
  }

  /// Surah and page (opens the index), then the mode's buttons, then more.
  Widget _controls(S t) {
    final page = _current;
    final surah = _mushaf.surahOf(page);
    final shown = _memo.of(page).revealed.length;
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: _openIndex,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  const Icon(Icons.menu_book_outlined, size: 20),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      '${surah.nameAr}  ·  ${page.number}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 17),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_memo.hiding)
          IconButton(
            tooltip: t.undo,
            icon: const Icon(Icons.undo),
            // while listening the reciter decides what shows
            onPressed: shown == 0 || _player.active
                ? null
                : () => _memo.undo(page),
          ),
        _listenButton(t),
        if (_memo.hiding) _micButton(t, tonal: true),
        IconButton(
          tooltip: t.more,
          icon: const Icon(Icons.more_vert),
          onPressed: _openMore,
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  /// What is used less often: the mode, ayah or waqf, cover or uncover the
  /// page, the surah index and the settings.
  void _openMore() {
    final t = S.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true, // as tall as it needs, scrolls if too tall
      builder: (sheet) => Directionality(
        textDirection: t.ar ? TextDirection.rtl : TextDirection.ltr,
        child: ListenableBuilder(
          listenable: Listenable.merge([_memo, _player]),
          builder: (sheet, _) {
            final page = _current;
            final shown = _memo.of(page).revealed.length;
            void close() => Navigator.of(sheet).pop();
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: true, label: Text(t.memorizeMode)),
                        ButtonSegment(value: false, label: Text(t.readingMode)),
                      ],
                      selected: {_memo.hiding},
                      onSelectionChanged: (s) => _setHiding(s.first),
                    ),
                    if (_memo.hiding) ...[
                      const SizedBox(height: 12),
                      SegmentedButton<RevealMode>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: RevealMode.ayah,
                            label: Text(t.ayah),
                          ),
                          ButtonSegment(
                            value: RevealMode.waqf,
                            label: Text(t.waqf),
                          ),
                        ],
                        selected: {_memo.mode},
                        onSelectionChanged: (s) {
                          _memo.setMode(s.first);
                          widget.prefs.setInt('mode', s.first.index);
                        },
                      ),
                      const SizedBox(height: 4),
                      ListTile(
                        leading: const Icon(Icons.restart_alt),
                        title: Text(t.hideAll),
                        enabled: shown > 0 && !_player.active,
                        onTap: () {
                          _memo.hideAll(page);
                          close();
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.done_all),
                        title: Text(t.showAll),
                        enabled: !_memo.isComplete(page) && !_player.active,
                        onTap: () {
                          _memo.showAll(page);
                          close();
                        },
                      ),
                    ] else
                      const SizedBox(height: 4),
                    ListTile(
                      leading: const Icon(Icons.menu_book_outlined),
                      title: Text(t.surahIndex),
                      onTap: () {
                        close();
                        _openIndex();
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.settings_outlined),
                      title: Text(t.settings),
                      onTap: () {
                        close();
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => SettingsScreen(mushaf: _mushaf),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _setHiding(bool hiding) {
    _memo.setHiding(hiding);
    widget.prefs.setBool('hiding', hiding);
    if (!hiding) _recitation.stop();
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
