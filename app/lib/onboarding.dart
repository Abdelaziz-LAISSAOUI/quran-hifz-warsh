// Story-style onboarding (tap forward/back side to move, hold to pause, X to
// close). Mirrors in Arabic: tap the left side to go forward, bars fill RTL.
// Each story shows a live demo on a real mushaf page instead of a picture.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'i18n.dart';
import 'layout.dart';
import 'listen/edition.dart';
import 'memorize.dart';

const _bg = Color(0xFF173F2F);
const _gold = Color(0xFFC9A04E);

/// Demo pages (0-based): Al-Baqarah opening, and Ayat al-Dayn (2:282) which
/// fills a whole page.
const _shortPage = 1;
const _longPage = 47;

class _Story {
  final String Function(S) title;
  final String Function(S) body;
  final Duration? duration; // null: stays until the user moves on
  final Widget Function(Mushaf m, ValueListenable<bool> paused) demo;

  const _Story(this.title, this.body, this.duration, this.demo);
}

final _stories = <_Story>[
  _Story(
    (t) => t.appName,
    (t) => t.welcomeBody,
    const Duration(seconds: 4),
    (m, p) => const _Welcome(),
  ),
  _Story(
    (t) => t.hiddenTitle,
    (t) => t.hiddenBody,
    const Duration(seconds: 6),
    (m, p) => _PageDemo(
      mushaf: m,
      page: _shortPage,
      paused: p,
      script: _Script.still,
    ),
  ),
  _Story(
    (t) => t.tapTitle,
    (t) => t.tapBody,
    const Duration(seconds: 8),
    (m, p) => _PageDemo(
      mushaf: m,
      page: _shortPage,
      paused: p,
      script: _Script.tapAyahs,
    ),
  ),
  _Story(
    (t) => t.waqfTitle,
    (t) => t.waqfBody,
    const Duration(seconds: 10),
    (m, p) => _PageDemo(
      mushaf: m,
      page: _longPage,
      paused: p,
      script: _Script.tapWaqfs,
    ),
  ),
  _Story(
    (t) => t.peekTitle,
    (t) => t.peekBody,
    const Duration(seconds: 7),
    (m, p) =>
        _PageDemo(mushaf: m, page: _shortPage, paused: p, script: _Script.peek),
  ),
  _Story(
    (t) => t.reciteTitle,
    (t) => t.reciteBody,
    const Duration(seconds: 9),
    (m, p) => _PageDemo(
      mushaf: m,
      page: _shortPage,
      paused: p,
      script: _Script.recite,
    ),
  ),
  _Story(
    (t) => t.correctTitle,
    (t) => t.correctBody,
    const Duration(seconds: 9),
    (m, p) => _PageDemo(
      mushaf: m,
      page: _shortPage,
      paused: p,
      script: _Script.mistake,
    ),
  ),
  _Story(
    (t) => t.toolsTitle,
    (t) => t.toolsBody,
    const Duration(seconds: 9),
    (m, p) => const _Tools(),
  ),
  _Story(
    (t) => t.tryTitle,
    (t) => t.tryBody,
    null,
    (m, p) => _PageDemo(
      mushaf: m,
      page: _shortPage,
      paused: p,
      script: _Script.interactive,
    ),
  ),
];

class OnboardingScreen extends StatefulWidget {
  final Mushaf mushaf;
  final VoidCallback onDone;

  const OnboardingScreen({
    super.key,
    required this.mushaf,
    required this.onDone,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress;
  final _paused = ValueNotifier(false);
  int _i = 0;

  _Story get _story => _stories[_i];
  bool get _isLast => _i == _stories.length - 1;

  @override
  void initState() {
    super.initState();
    _progress = AnimationController(vsync: this)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed && !_isLast) _go(_i + 1);
      });
    _start();
  }

  @override
  void dispose() {
    _progress.dispose();
    _paused.dispose();
    super.dispose();
  }

  void _start() {
    final d = _story.duration;
    if (d == null) {
      _progress.value = 1;
    } else {
      _progress.duration = d;
      _progress.forward(from: 0);
    }
  }

  void _go(int i) {
    if (i < 0) i = 0;
    if (i >= _stories.length) return;
    setState(() => _i = i);
    _start();
  }

  void _pause(bool p) {
    _paused.value = p;
    if (p) {
      _progress.stop();
    } else if (_story.duration != null && _progress.value < 1) {
      _progress.forward();
    }
    setState(() {});
  }

  void _tap(TapUpDetails d) {
    final w = MediaQuery.sizeOf(context).width;
    final x = d.globalPosition.dx;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    if (rtl ? x > w * 2 / 3 : x < w / 3) {
      _go(_i - 1);
    } else if (!_isLast) {
      _go(_i + 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final paused = _paused.value;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _bg,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: _tap,
          onLongPressStart: (_) => _pause(true),
          onLongPressEnd: (_) => _pause(false),
          onLongPressCancel: () => _pause(false),
          child: SafeArea(
            child: Column(
              children: [
                // chrome fades out while holding, like stories
                AnimatedOpacity(
                  opacity: paused ? 0 : 1,
                  duration: const Duration(milliseconds: 150),
                  child: _header(),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                    child: KeyedSubtree(
                      key: ValueKey(_i), // restart the demo on each visit
                      child: _story.demo(widget.mushaf, _paused),
                    ),
                  ),
                ),
                AnimatedOpacity(
                  opacity: paused ? 0 : 1,
                  duration: const Duration(milliseconds: 150),
                  child: _caption(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 0),
    child: Row(
      children: [
        for (var k = 0; k < _stories.length; k++)
          Expanded(
            child: Container(
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
              child: k < _i
                  ? const _Bar(1)
                  : k == _i
                  ? AnimatedBuilder(
                      animation: _progress,
                      builder: (_, _) => _Bar(_progress.value),
                    )
                  : null,
            ),
          ),
        IconButton(
          tooltip: S.of(context).close,
          color: Colors.white,
          icon: const Icon(Icons.close),
          onPressed: widget.onDone,
        ),
      ],
    ),
  );

  Widget _caption() => Padding(
    padding: const EdgeInsets.fromLTRB(28, 16, 28, 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _story.title(S.of(context)),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _story.body(S.of(context)),
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 16,
            height: 1.4,
          ),
        ),
        if (_i == 0) ...[
          const SizedBox(height: 16),
          Text(
            S.of(context).tapToContinue,
            style: const TextStyle(
              color: _gold,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (_isLast) ...[
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: _bg,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: widget.onDone,
              child: Text(
                S.of(context).startMemorizing,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _Bar extends StatelessWidget {
  final double value;

  const _Bar(this.value);

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    alignment: AlignmentDirectional.centerStart,
    widthFactor: value,
    child: Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  );
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(48),
          child: Image.asset('assets/logo.png', width: 200, height: 200),
        ),
        const SizedBox(height: 28),
        const OfflineBadge(),
      ],
    ),
  );
}

/// "Works offline · nothing leaves your phone", on a dark background.
class OfflineBadge extends StatelessWidget {
  const OfflineBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.white12,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: Colors.white24),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.wifi_off, color: Colors.white, size: 20),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            S.of(context).offlineBadge,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Tools extends StatelessWidget {
  const _Tools();

  @override
  Widget build(BuildContext context) {
    final t = S.of(context);
    final items = [
      (Icons.mic, t.toolRecite),
      if (canListen) (Icons.headphones, t.toolListen),
      (Icons.undo, t.toolUndo),
      (Icons.restart_alt, t.toolHide),
      (Icons.done_all, t.toolShow),
      (Icons.visibility_off, t.toolEye),
      (Icons.menu_book_outlined, t.toolIndex),
      (Icons.fullscreen, t.toolFullscreen),
    ];
    // shrinks to fit a short screen instead of running into the title
    return LayoutBuilder(
      builder: (context, box) => Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(width: box.maxWidth, child: _list(items)),
        ),
      ),
    );
  }

  Widget _list(List<(IconData, String)> items) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (icon, text) in items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white12,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: Colors.white),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

enum _Script { still, tapAyahs, tapWaqfs, peek, recite, mistake, interactive }

/// In the mistake demo: the ayah said wrong (2:3, يُومِنُونَ) and its line.
const _mistakeAyah = 2;

/// A real mushaf page that plays a scripted demo (or is interactive).
class _PageDemo extends StatefulWidget {
  final Mushaf mushaf;
  final int page;
  final ValueListenable<bool> paused;
  final _Script script;

  const _PageDemo({
    required this.mushaf,
    required this.page,
    required this.paused,
    required this.script,
  });

  @override
  State<_PageDemo> createState() => _PageDemoState();
}

class _PageDemoState extends State<_PageDemo> {
  late final MemorizeController _memo;
  Timer? _timer;
  int _tick = 0;
  Offset? _finger; // normalized position of the demo finger
  bool _holding = false;
  bool _showMistake = false; // the mistake demo's correction card
  int _mistakeTicks = 0; // how long it has been shown

  PageLayout get _page => widget.mushaf.pages[widget.page];

  @override
  void initState() {
    super.initState();
    _memo = MemorizeController(
      mode: widget.script == _Script.tapWaqfs
          ? RevealMode.waqf
          : RevealMode.ayah,
    );
    if (widget.script == _Script.peek) {
      // two ayat recited: a peek shows only the third
      _memo.revealNext(_page);
      _memo.revealNext(_page);
    }
    final step = switch (widget.script) {
      _Script.tapWaqfs => 600,
      _Script.peek => 500,
      _Script.recite || _Script.mistake => 900,
      _ => 1100,
    };
    if (widget.script != _Script.still &&
        widget.script != _Script.interactive) {
      _timer = Timer.periodic(Duration(milliseconds: step), (_) => _step());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _memo.dispose();
    super.dispose();
  }

  void _step() {
    if (widget.paused.value) return;
    _tick++;
    switch (widget.script) {
      case _Script.tapAyahs:
      case _Script.tapWaqfs:
        final next = _memo.nextUnit(_page);
        if (next.isEmpty) {
          _memo.hideAll(_page); // loop
          setState(() => _finger = null);
          return;
        }
        setState(() => _finger = _page.chunks[next.first].rect.center);
        _memo.revealNext(_page);
        if (widget.script == _Script.tapAyahs) {
          Timer(const Duration(milliseconds: 350), () {
            if (mounted) setState(() => _finger = null);
          });
        }
      case _Script.peek:
        // 2 ticks hidden, 4 ticks holding (page visible), repeat
        final phase = _tick % 6;
        final hold = phase >= 2;
        if (hold != _holding) {
          setState(() {
            _holding = hold;
            _finger = hold ? const Offset(.5, .55) : null;
          });
          _memo.setPeeking(hold);
        }
      case _Script.recite:
        // lines open one after another, at a reciting pace
        final next = _memo.firstHidden(_page);
        if (next == null) {
          _memo.hideAll(_page); // loop
        } else {
          _memo.reveal(_page, [next.id]);
        }
      case _Script.mistake:
        // recite up to 2:3, slip on its first line, then show the correction
        if (_showMistake) {
          // leave the correction in view for a few seconds, then loop
          if (++_mistakeTicks >= 5) {
            _memo.hideAll(_page);
            setState(() => _showMistake = false);
          }
          return;
        }
        final next = _memo.firstHidden(_page);
        if (next == null) return;
        final wrong = next.ayahIndex == _mistakeAyah;
        _memo.reveal(_page, [next.id], mistake: wrong);
        if (wrong) {
          setState(() {
            _showMistake = true;
            _mistakeTicks = 0;
          });
        }
      case _Script.still:
      case _Script.interactive:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = AspectRatio(
      aspectRatio: widget.mushaf.aspect,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 24)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LayoutBuilder(
            builder: (context, box) => Stack(
              children: [
                Positioned.fill(
                  child: MushafPageView(
                    mushaf: widget.mushaf,
                    page: _page,
                    controller: _memo,
                    onPageComplete: () => _memo.hideAll(_page),
                  ),
                ),
                if (_finger != null)
                  Positioned(
                    left: _finger!.dx * box.maxWidth - 22,
                    top: _finger!.dy * box.maxHeight - 22,
                    child: _Finger(holding: _holding),
                  ),
                if (widget.script == _Script.recite ||
                    widget.script == _Script.mistake)
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: _DemoBar(mistake: _showMistake),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return Center(
      child: widget.script == _Script.interactive
          ? page
          : IgnorePointer(child: page),
    );
  }
}

class _Finger extends StatelessWidget {
  final bool holding;

  const _Finger({required this.holding});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(holding),
    tween: Tween(begin: .6, end: 1),
    duration: const Duration(milliseconds: 250),
    builder: (_, t, _) => Transform.scale(
      scale: t,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: (holding ? _gold : _bg).withValues(alpha: .35),
          border: Border.all(color: holding ? _gold : _bg, width: 2),
        ),
      ),
    ),
  );
}

/// The recite bar as the demos show it: listening, or a word to correct.
class _DemoBar extends StatelessWidget {
  final bool mistake;

  const _DemoBar({required this.mistake});

  @override
  Widget build(BuildContext context) {
    final t = S.of(context);
    const red = Color(0xFFB3261E);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: Container(
        key: ValueKey(mistake),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: mistake ? const Color(0xFFF9DEDC) : const Color(0xFFEDF3EE),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
        ),
        child: mistake
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    t.demoMistakeWord,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      color: red,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    t.demoMistakeWhy,
                    style: const TextStyle(color: red, fontSize: 12),
                  ),
                ],
              )
            : Row(
                children: [
                  const _Pulse(),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      t.reciteListening(null),
                      style: const TextStyle(color: _bg, fontSize: 14),
                    ),
                  ),
                  const Icon(Icons.wifi_off, color: Colors.black54, size: 14),
                  const SizedBox(width: 4),
                  Text(
                    t.offline,
                    style: const TextStyle(color: Colors.black54, fontSize: 12),
                  ),
                  const SizedBox(width: 12),
                  const Icon(Icons.stop, color: _bg, size: 20),
                ],
              ),
      ),
    );
  }
}

/// A mic that breathes, as if hearing a voice.
class _Pulse extends StatefulWidget {
  const _Pulse();

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) => Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: _bg, width: 1.5 + 4 * _c.value),
      ),
      child: const Icon(Icons.mic, size: 16, color: _bg),
    ),
  );
}
