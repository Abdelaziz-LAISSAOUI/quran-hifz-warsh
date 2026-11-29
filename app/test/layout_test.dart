import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/layout.dart';
import 'package:hifz/memorize.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('layout loads all pages and ayahs', () async {
    final m = await Mushaf.load();
    expect(m.pages.length, 606);
    expect(m.surahs.length, 114);
    expect(m.pages.fold<int>(0, (n, p) => n + p.ayahs.length), 6236);
    for (final p in m.pages) {
      for (final c in p.chunks) {
        expect(c.rect.left, lessThan(c.rect.right));
        expect(c.rect.top, lessThan(c.rect.bottom));
      }
    }
  });

  test('ayah and line reveal modes, undo', () async {
    final m = await Mushaf.load();
    final page = m.pages[96]; // first ayah spans 3 lines
    final c = MemorizeController();
    final first = page.ayahs.first.chunkIds;
    expect(first.length, greaterThan(1));

    c.revealNext(page);
    expect(c.of(page).revealed, first.toSet());

    c.undo(page);
    c.setMode(RevealMode.line);
    c.revealNext(page);
    expect(c.of(page).revealed, {first.first});

    c.showAll(page);
    expect(c.isComplete(page), isTrue);
    expect(c.revealNext(page), isFalse);
  });
}
