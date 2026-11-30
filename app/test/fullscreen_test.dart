import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/i18n.dart';
import 'package:hifz/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('full screen: enter, reveal, undo, back exits, page kept', (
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
    expect(find.textContaining('·  11'), findsOneWidget); // page 11 in app bar

    // enter
    await t.tap(find.byTooltip('Full screen'));
    await t.pump();
    expect(find.byType(AppBar), findsNothing);
    expect(find.text('Ayah'), findsNothing); // bottom controls hidden
    expect(find.byTooltip('Exit full screen'), findsOneWidget);
    expect(find.textContaining('·  11'), findsOneWidget); // same page, in pill
    expect(
      find.textContaining('Tap to reveal'),
      findsOneWidget,
    ); // first-time hint
    expect(modes.last, 'SystemUiMode.immersiveSticky');

    // tap the page to reveal, then undo from the pill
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

    // the pill fades but stays usable; the hint goes away
    await t.pump(const Duration(seconds: 7));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Tap to reveal'), findsNothing);

    // back exits full screen instead of leaving the app
    final handled = await t.binding.handlePopRoute();
    await t.pump();
    expect(handled, isTrue);
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.byType(ReaderScreen), findsOneWidget);
    expect(find.textContaining('·  11'), findsOneWidget);
    expect(modes.last, 'SystemUiMode.edgeToEdge');

    // second time: no hint
    await t.tap(find.byTooltip('Full screen'));
    await t.pump();
    expect(find.textContaining('Tap to reveal'), findsNothing);
    await t.tap(find.byTooltip('Exit full screen'));
    await t.pumpAndSettle();
    expect(find.byType(AppBar), findsOneWidget);
  });
}
