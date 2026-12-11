// Hide / reveal logic and the page widget that paints the masks.

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'layout.dart';

/// What a tap reveals: the whole ayah, or up to its next waqf (the ص).
enum RevealMode { ayah, waqf }

/// Which chunks of one page are visible, plus an undo history.
class PageReveal {
  final Set<int> revealed = {};

  /// Revealed chunks where a recitation mistake was heard (shown in red).
  final Set<int> mistakes = {};
  final List<List<int>> _history = [];

  void _apply(List<int> ids, {bool mistake = false}) {
    final added = ids.where(revealed.add).toList();
    if (added.isNotEmpty) _history.add(added);
    if (mistake) mistakes.addAll(ids);
  }

  bool undo() {
    if (_history.isEmpty) return false;
    final ids = _history.removeLast();
    revealed.removeAll(ids);
    mistakes.removeAll(ids);
    return true;
  }

  void reset() {
    revealed.clear();
    mistakes.clear();
    _history.clear();
  }
}

class MemorizeController extends ChangeNotifier {
  RevealMode mode;
  bool hiding;

  /// Held down: the next unit shows until let go.
  bool peeking = false;

  /// The ayah the reciter is playing: (page index, chunk ids), highlighted.
  (int, Set<int>)? playing;
  final Map<int, PageReveal> _pages = {};

  MemorizeController({this.mode = RevealMode.ayah, this.hiding = true});

  PageReveal of(PageLayout page) =>
      _pages.putIfAbsent(page.index, PageReveal.new);

  /// Chunk ids the next tap would reveal (empty when the page is fully shown).
  List<int> nextUnit(PageLayout page) {
    final r = of(page);
    for (final c in page.chunks) {
      if (r.revealed.contains(c.id)) continue;
      final ayah = page.ayahs[c.ayahIndex];
      final unit = mode == RevealMode.waqf ? ayah.parts[c.part] : ayah.chunkIds;
      return unit.where((id) => !r.revealed.contains(id)).toList();
    }
    return const [];
  }

  bool isComplete(PageLayout page) =>
      of(page).revealed.length == page.chunks.length;

  /// Reveals the next unit; returns false if the page was already complete.
  bool revealNext(PageLayout page) {
    final ids = nextUnit(page);
    if (ids.isEmpty) return false;
    of(page)._apply(ids);
    notifyListeners();
    return true;
  }

  /// The first chunk still hidden (null when the page is fully shown).
  Chunk? firstHidden(PageLayout page) {
    final r = of(page);
    for (final c in page.chunks) {
      if (!r.revealed.contains(c.id)) return c;
    }
    return null;
  }

  /// Reveals [ids] as one undo step; [mistake] marks them in red.
  void reveal(PageLayout page, List<int> ids, {bool mistake = false}) {
    of(page)._apply(ids, mistake: mistake);
    notifyListeners();
  }

  void undo(PageLayout page) {
    if (of(page).undo()) notifyListeners();
  }

  void hideAll(PageLayout page) {
    of(page).reset();
    notifyListeners();
  }

  void showAll(PageLayout page) {
    of(page)._apply([for (final c in page.chunks) c.id]);
    notifyListeners();
  }

  void setMode(RevealMode m) {
    mode = m;
    notifyListeners();
  }

  void setHiding(bool h) {
    hiding = h;
    notifyListeners();
  }

  void setPlaying(PageLayout? page, List<int> ids) {
    playing = page == null ? null : (page.index, ids.toSet());
    notifyListeners();
  }

  void setPeeking(bool p) {
    if (peeking == p) return;
    peeking = p;
    notifyListeners();
  }
}

/// A mushaf page with memorization masks painted on top.
class MushafPageView extends StatefulWidget {
  final Mushaf mushaf;
  final PageLayout page;
  final MemorizeController controller;
  final VoidCallback onPageComplete;

  /// Called on every tap, before the reveal logic (e.g. to wake overlays).
  final VoidCallback? onTap;

  /// Takes the tap instead of the reveal when it returns true (e.g. while
  /// listening, when the reciter decides what shows).
  final bool Function()? onTapInstead;

  /// In reading mode, a long press on an ayah: its index in the page.
  final void Function(int ayahIndex)? onAyahHold;

  const MushafPageView({
    super.key,
    required this.mushaf,
    required this.page,
    required this.controller,
    required this.onPageComplete,
    this.onTap,
    this.onAyahHold,
    this.onTapInstead,
    this.fill = false,
  });

  /// Stretch the page over all the space given instead of keeping the
  /// scan's proportions (full screen). Masks are fractions, so they follow.
  final bool fill;

  @override
  State<MushafPageView> createState() => _MushafPageViewState();
}

class _MushafPageViewState extends State<MushafPageView> {
  void _tap(Offset at, Size size) {
    widget.onTap?.call();
    if (widget.onTapInstead?.call() ?? false) return;
    final c = widget.controller;
    if (!c.hiding) return;
    if (!c.revealNext(widget.page)) widget.onPageComplete();
  }

  /// Memorize mode: peek. Reading mode: listen from the ayah held.
  void _hold(Offset at, Size size) {
    final c = widget.controller;
    if (c.hiding) {
      c.setPeeking(true);
      return;
    }
    final x = at.dx / size.width, y = at.dy / size.height;
    for (final chunk in widget.page.chunks) {
      if (chunk.rect.contains(Offset(x, y))) {
        HapticFeedback.selectionClick();
        widget.onAyahHold?.call(chunk.ayahIndex);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = LayoutBuilder(
      builder: (context, box) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => _tap(d.localPosition, box.biggest),
        onLongPressStart: (d) => _hold(d.localPosition, box.biggest),
        onLongPressEnd: (_) => widget.controller.setPeeking(false),
        onLongPressCancel: () => widget.controller.setPeeking(false),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/pages/${widget.page.image}',
              fit: BoxFit.fill,
              filterQuality: FilterQuality.medium,
              gaplessPlayback: true,
            ),
            ListenableBuilder(
              listenable: widget.controller,
              builder: (context, _) => CustomPaint(
                painter: _MaskPainter(
                  page: widget.page,
                  controller: widget.controller,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (widget.fill) return page;
    return Center(
      child: AspectRatio(aspectRatio: widget.mushaf.aspect, child: page),
    );
  }
}

class _MaskPainter extends CustomPainter {
  final PageLayout page;
  final MemorizeController controller;

  _MaskPainter({required this.page, required this.controller});

  static const _mask = Color(0xFFEDE4D3);
  static const _maskNext = Color(0xFFDCCBA8);
  static const _outline = Color(0xFFCDBB98);
  static const _mistake = Color(0x33D32F2F);
  static const _mistakeOutline = Color(0xAAD32F2F);
  static const _playing = Color(0x2E2E6B4F);

  @override
  void paint(Canvas canvas, Size size) {
    _paintMasks(canvas, size);
    // the ayah being recited by the reciter, in every mode
    final playing = controller.playing;
    if (playing != null && playing.$1 == page.index) {
      final fill = Paint()..color = _playing;
      for (final id in playing.$2) {
        final r = page.chunks[id].rect;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              r.left * size.width + 2,
              r.top * size.height + 1.5,
              r.right * size.width - 2,
              r.bottom * size.height - 1.5,
            ),
            const Radius.circular(5),
          ),
          fill,
        );
      }
    }
  }

  void _paintMasks(Canvas canvas, Size size) {
    if (!controller.hiding) return;
    final revealed = controller.of(page).revealed;
    final mistakes = controller.of(page).mistakes;
    final next = controller.nextUnit(page).toSet();
    // a peek shows only the next unit
    final peeked = controller.peeking ? next : const <int>{};
    final fill = Paint()..color = _mask;
    final fillNext = Paint()..color = _maskNext;
    final stroke = Paint()
      ..color = _outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    // Gaps between blocks keep the page's shape readable: one row per line,
    // and a break wherever an ayah ends mid-line.
    const gapX = 2.0, gapY = 1.5;
    for (final c in page.chunks) {
      final hidden = !revealed.contains(c.id) && !peeked.contains(c.id);
      if (!hidden && !mistakes.contains(c.id)) continue;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTRB(
          c.rect.left * size.width + gapX,
          c.rect.top * size.height + gapY,
          c.rect.right * size.width - gapX,
          c.rect.bottom * size.height - gapY,
        ),
        const Radius.circular(5),
      );
      if (!hidden) {
        // a line recited wrong: shown, tinted red
        canvas.drawRRect(r, Paint()..color = _mistake);
        canvas.drawRRect(
          r,
          Paint()
            ..color = _mistakeOutline
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        continue;
      }
      canvas.drawRRect(r, next.contains(c.id) ? fillNext : fill);
      canvas.drawRRect(r, stroke);
    }
  }

  @override
  bool shouldRepaint(_MaskPainter old) => true;
}
