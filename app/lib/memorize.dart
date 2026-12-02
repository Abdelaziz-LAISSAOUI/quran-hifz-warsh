// Hide / reveal logic and the page widget that paints the masks.

import 'package:material_ui/material_ui.dart';

import 'layout.dart';

enum RevealMode { ayah, line }

/// Which chunks of one page are visible, plus an undo history.
class PageReveal {
  final Set<int> revealed = {};
  final List<List<int>> _history = [];

  void _apply(List<int> ids) {
    final added = ids.where(revealed.add).toList();
    if (added.isNotEmpty) _history.add(added);
  }

  bool undo() {
    if (_history.isEmpty) return false;
    revealed.removeAll(_history.removeLast());
    return true;
  }

  void reset() {
    revealed.clear();
    _history.clear();
  }
}

class MemorizeController extends ChangeNotifier {
  RevealMode mode;
  bool hiding;
  final Map<int, PageReveal> _pages = {};

  MemorizeController({this.mode = RevealMode.ayah, this.hiding = true});

  PageReveal of(PageLayout page) =>
      _pages.putIfAbsent(page.index, PageReveal.new);

  /// Chunk ids the next tap would reveal (empty when the page is fully shown).
  List<int> nextUnit(PageLayout page) {
    final r = of(page);
    for (final c in page.chunks) {
      if (r.revealed.contains(c.id)) continue;
      if (mode == RevealMode.line) return [c.id];
      return page.ayahs[c.ayahIndex].chunkIds
          .where((id) => !r.revealed.contains(id))
          .toList();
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

  /// The ayah the next unit belongs to (null when the page is fully shown).
  int? nextAyahIndex(PageLayout page) {
    final ids = nextUnit(page);
    if (ids.isEmpty) return null;
    return page.chunks.firstWhere((c) => c.id == ids.first).ayahIndex;
  }

  /// Reveals every remaining chunk of one ayah, as a single undo step.
  void revealAyah(PageLayout page, int ayahIndex) {
    of(page)._apply(page.ayahs[ayahIndex].chunkIds);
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
}

/// A mushaf page with memorization masks painted on top.
class MushafPageView extends StatefulWidget {
  final Mushaf mushaf;
  final PageLayout page;
  final MemorizeController controller;
  final VoidCallback onPageComplete;

  /// Called on every tap, before the reveal logic (e.g. to wake overlays).
  final VoidCallback? onTap;

  const MushafPageView({
    super.key,
    required this.mushaf,
    required this.page,
    required this.controller,
    required this.onPageComplete,
    this.onTap,
  });

  @override
  State<MushafPageView> createState() => _MushafPageViewState();
}

class _MushafPageViewState extends State<MushafPageView> {
  bool _peeking = false;

  void _tap() {
    widget.onTap?.call();
    final c = widget.controller;
    if (!c.hiding) return;
    if (!c.revealNext(widget.page)) widget.onPageComplete();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: AspectRatio(
        aspectRatio: widget.mushaf.aspect,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _tap,
          onLongPressStart: (_) => setState(() => _peeking = true),
          onLongPressEnd: (_) => setState(() => _peeking = false),
          onLongPressCancel: () => setState(() => _peeking = false),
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
                    peeking: _peeking,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MaskPainter extends CustomPainter {
  final PageLayout page;
  final MemorizeController controller;
  final bool peeking;

  _MaskPainter({
    required this.page,
    required this.controller,
    required this.peeking,
  });

  static const _mask = Color(0xFFEDE4D3);
  static const _maskNext = Color(0xFFDCCBA8);
  static const _outline = Color(0xFFCDBB98);

  @override
  void paint(Canvas canvas, Size size) {
    if (!controller.hiding || peeking) return;
    final revealed = controller.of(page).revealed;
    final next = controller.nextUnit(page).toSet();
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
      if (revealed.contains(c.id)) continue;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTRB(
          c.rect.left * size.width + gapX,
          c.rect.top * size.height + gapY,
          c.rect.right * size.width - gapX,
          c.rect.bottom * size.height - gapY,
        ),
        const Radius.circular(5),
      );
      canvas.drawRRect(r, next.contains(c.id) ? fillNext : fill);
      canvas.drawRRect(r, stroke);
    }
  }

  @override
  bool shouldRepaint(_MaskPainter old) => true;
}
