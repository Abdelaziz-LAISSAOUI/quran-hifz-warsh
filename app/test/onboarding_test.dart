import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/main.dart';
import 'package:hifz/onboarding.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> launch(WidgetTester t) async {
  // the asset cache keeps futures from the previous test's fake-async zone
  rootBundle.clear();
  await t.pumpWidget(const App());
  // the layout asset loads for real, outside the fake clock
  for (var i = 0; i < 50 && find.byType(LoadingScreen).evaluate().isNotEmpty; i++) {
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
    await t.pump();
  }
  await t.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('first launch shows onboarding, closing it opens the reader', (t) async {
    SharedPreferences.setMockInitialValues({});
    await launch(t);
    expect(find.byType(OnboardingScreen), findsOneWidget);

    // tapping the right side advances to the next story
    await t.tapAt(const Offset(700, 400));
    await t.pump();
    expect(find.text('Every page starts hidden'), findsOneWidget);

    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();
    expect(find.byType(ReaderScreen), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('onboarded'), isTrue);
  });

  testWidgets('later launches go straight to the reader', (t) async {
    SharedPreferences.setMockInitialValues({'onboarded': true});
    await launch(t);
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.byType(ReaderScreen), findsOneWidget);
  });
}
