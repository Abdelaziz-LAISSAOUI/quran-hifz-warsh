import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/i18n.dart';
import 'package:hifz/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('always full screen: dock below the page, the rest in more', (
    t,
  ) async {
    t.view.physicalSize = const Size(412, 892) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);

    // record system UI mode changes
    final modes = <String>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemChrome.setEnabledSystemUIMode') {
          modes.add(call.arguments as String);
        }
        return null;
      },
    );

    SharedPreferences.setMockInitialValues({'onboarded': true, 'page': 10});
    appLanguage.value = 'en';
    rootBundle.clear();
    await t.pumpWidget(const App());
    for (
      var i = 0;
      i < 50 && find.byType(ReaderScreen).evaluate().isEmpty;
      i++
    ) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
      await t.pump();
    }
    await t.pumpAndSettle();

    expect(modes.last, 'SystemUiMode.immersiveSticky');
    expect(find.byType(AppBar), findsNothing);
    expect(find.textContaining('·  11'), findsOneWidget); // page 11 in dock

    // the page ends above the dock
    final dockTop = t.getTopLeft(find.byTooltip('More')).dy;
    final pageBottom = t.getBottomLeft(find.byType(PageView)).dy;
    expect(pageBottom, lessThan(dockTop));

    // tap the page to reveal, then undo from the dock
    final undo = find.byTooltip('Undo');
    IconButton undoButton() => t.widget<IconButton>(
      find.ancestor(of: undo, matching: find.byType(IconButton)),
    );
    expect(undoButton().onPressed, isNull);
    await t.tapAt(const Offset(206, 300));
    await t.pump();
    expect(undoButton().onPressed, isNotNull);
    await t.tap(undo);
    await t.pump();
    expect(undoButton().onPressed, isNull);

    // more: uncover the whole page
    await t.tap(find.byTooltip('More'));
    await t.pumpAndSettle();
    expect(find.text('Settings & help'), findsOneWidget);
    await t.tap(find.text('Show all'));
    await t.pumpAndSettle();
    expect(undoButton().onPressed, isNotNull);

    // more: reading mode takes undo and the mic out of the dock
    await t.tap(find.byTooltip('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('Reading mode'));
    await t.pumpAndSettle();
    expect(find.text('Ayah'), findsNothing); // ayah / waqf only to memorize
    Navigator.of(t.element(find.text('Reading mode'))).pop();
    await t.pumpAndSettle();
    expect(undo, findsNothing);
    expect(find.byTooltip('Recite to reveal'), findsNothing);
    expect(find.textContaining('·  11'), findsOneWidget); // same page
  });
}
