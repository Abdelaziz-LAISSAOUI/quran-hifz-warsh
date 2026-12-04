import 'dart:async';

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

  /// The player bar; a tap on the page hides it, the recitation goes on.
  bool _listenBarShown = true;
  late int _page;

  // Full screen: no app bar, no controls, system bars hidden. A small pill
  // (page, undo, exit) floats below the page and fades when idle.
  bool _fullscreen = false;
  bool _pillAwake = true;
  bool _showHint = false;
  Timer? _pillTimer;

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
    if (_fullscreen) _wakePill();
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
    _pillTimer?.cancel();
    if (_fullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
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
    if (_fullscreen) _wakePill();
  }

  void _setFullscreen(bool on) {
    SystemChrome.setEnabledSystemUIMode(
      on ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
    setState(() => _fullscreen = on);
    if (!on) {
      _pillTimer?.cancel();
      return;
    }
    // Explain the gestures the first time only.
    final firstTime = !(widget.prefs.getBool('fullscreenHint') ?? false);
    if (firstTime) widget.prefs.setBool('fullscreenHint', true);
    _showHint = firstTime;
    _wakePill(seconds: firstTime ? 6 : 3);
  }

  /// Shows the pill at full opacity, then lets it fade after a few seconds.
  void _wakePill({int seconds = 3}) {
    _pillTimer?.cancel();
    if (!_pillAwake) setState(() => _pillAwake = true);
    _pillTimer = Timer(Duration(seconds: seconds), () {
      if (mounted) {
        setState(() {
          _pillAwake = false;
          _showHint = false;
        });
      }
    });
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
    if (_fullscreen) _wakePill();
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
    final surah = _mushaf.surahOf(_current);
    final t = S.of(context);
    // The reader keeps the same layout in every language: only labels change.
    return PopScope(
      // Back leaves full screen first instead of closing the app.
      canPop: !_fullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _fullscreen) _setFullscreen(false);
      },
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Scaffold(
          backgroundColor: _fullscreen ? Colors.white : null,
          appBar: _fullscreen
              ? null
              : AppBar(
                  backgroundColor: Colors.transparent,
                  title: InkWell(
                    onTap: _openIndex,
                    child: Text(
                      '${surah.nameAr}  ·  ${_current.number}',
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                  actions: [
                    // Added first: actions are right-aligned, so the existing
                    // buttons keep their positions.
                    IconButton(
                      tooltip: t.fullscreen,
                      icon: const Icon(Icons.fullscreen),
                      onPressed: () => _setFullscreen(true),
                    ),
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
                          _memo.hiding
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () {
                          _memo.setHiding(!_memo.hiding);
                          widget.prefs.setBool('hiding', _memo.hiding);
                          if (!_memo.hiding) _recitation.stop();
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
            top: !_fullscreen,
            bottom: !_fullscreen,
            // Same tree in both modes so the PageView keeps its state.
            child: Column(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      Positioned.fill(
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
                              // in reading mode a tap brings the pill back
                              onTap: _fullscreen && !_memo.hiding
                                  ? _wakePill
                                  : null,
                              onAyahHold: canListen
                                  ? (a) => _listenFrom(_mushaf.pages[i], a)
                                  : null,
                              // while listening a tap shows or hides the
                              // player; the recitation goes on either way
                              onTapInstead: _toggleListenBar,
                            ),
                          ),
                        ),
                      ),
                      if (_fullscreen)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 16 + MediaQuery.paddingOf(context).bottom,
                          child: Center(child: _pill(t, surah)),
                        ),
                      // while reciting: listening, or the word to correct
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom:
                            (_fullscreen ? 76 : 8) +
                            (_fullscreen
                                ? MediaQuery.paddingOf(context).bottom
                                : 0),
                        child: ListenableBuilder(
                          listenable: Listenable.merge([_recitation, _player]),
                          builder: (context, _) => Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 520),
                              child: _recitation.active
                                  ? ReciteBar(session: _recitation)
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
                if (!_fullscreen)
                  ListenableBuilder(
                    listenable: Listenable.merge([_memo, _player]),
                    builder: (context, _) =>
                        _memo.hiding ? _controls(t) : _readingControls(t),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(S t, Surah surah) {
    const fg = Colors.white;
    return AnimatedOpacity(
      opacity: _pillAwake ? 1 : .3,
      duration: const Duration(milliseconds: 400),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            child: _showHint
                ? Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: .75),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      t.fullscreenHint(_memo.hiding, listen: canListen),
                      textAlign: TextAlign.center,
                      textDirection: t.ar
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      style: const TextStyle(color: fg, fontSize: 13),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          Material(
            color: Colors.black.withValues(alpha: .6),
            shape: const StadiumBorder(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ListenableBuilder(
                listenable: Listenable.merge([_memo, _player]),
                builder: (context, _) {
                  final page = _current;
                  final shown = _memo.of(page).revealed.length;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_memo.hiding)
                        IconButton(
                          tooltip: t.undo,
                          color: fg,
                          disabledColor: Colors.white38,
                          icon: const Icon(Icons.undo),
                          // while listening the reciter decides what shows
                          onPressed: shown == 0 || _player.active
                              ? null
                              : () {
                                  _memo.undo(page);
                                  _wakePill();
                                },
                        )
                      else
                        const SizedBox(width: 12),
                      Text(
                        '${surah.nameAr}  ·  ${page.number}',
                        style: const TextStyle(color: fg, fontSize: 15),
                      ),
                      _listenButton(t, color: fg),
                      if (_memo.hiding) _micButton(t, color: fg),
                      IconButton(
                        tooltip: t.exitFullscreen,
                        color: fg,
                        icon: const Icon(Icons.fullscreen_exit),
                        onPressed: () => _setFullscreen(false),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Reading mode: listen from the top of the page, or tap a verse.
  Widget _readingControls(S t) => !canListen
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
          child: ListenableBuilder(
            listenable: _player,
            builder: (context, _) => Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _listenButton(t, tonal: true),
                const SizedBox(width: 8),
                Text(
                  _player.active ? t.reciterName : t.tapVerseToListen,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.outline,
                  ),
                ),
              ],
            ),
          ),
        );

  Widget _controls(S t) {
    final page = _current;
    final shown = _memo.of(page).revealed.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      // compact icons: six controls on a narrow phone
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(visualDensity: VisualDensity.compact),
        ),
        child: Row(
          children: [
            SegmentedButton<RevealMode>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: RevealMode.ayah, label: Text(t.ayah)),
                ButtonSegment(value: RevealMode.waqf, label: Text(t.waqf)),
              ],
              selected: {_memo.mode},
              onSelectionChanged: (s) {
                _memo.setMode(s.first);
                widget.prefs.setInt('mode', s.first.index);
              },
            ),
            const Spacer(),
            _listenButton(t),
            _micButton(t, tonal: true),
            IconButton(
              tooltip: t.undo,
              icon: const Icon(Icons.undo),
              onPressed: shown == 0 || _player.active
                  ? null
                  : () => _memo.undo(page),
            ),
            IconButton(
              tooltip: t.hideAll,
              icon: const Icon(Icons.restart_alt),
              onPressed: shown == 0 || _player.active
                  ? null
                  : () => _memo.hideAll(page),
            ),
            IconButton(
              tooltip: t.showAll,
              icon: const Icon(Icons.done_all),
              onPressed: _memo.isComplete(page) || _player.active
                  ? null
                  : () => _memo.showAll(page),
            ),
          ],
        ),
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
