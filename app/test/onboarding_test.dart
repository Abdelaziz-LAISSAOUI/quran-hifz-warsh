import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/i18n.dart';
import 'package:hifz/main.dart';
import 'package:hifz/onboarding.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> launch(
  WidgetTester t, {
  required String lang,
  bool onboarded = false,
}) async {
  SharedPreferences.setMockInitialValues({'onboarded': onboarded});
  appLanguage.value = lang;
  // the asset cache keeps futures from the previous test's fake-async zone
  rootBundle.clear();
  await t.pumpWidget(const App());
  // the layout asset loads for real, outside the fake clock
  for (
    var i = 0;
    i < 50 && find.byType(LoadingScreen).evaluate().isNotEmpty;
    i++
  ) {
    await t.runAsync(() => Future.delayed(const Duration(milliseconds: 100)));
    await t.pump();
  }
  await t.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets(
    'Arabic (default): onboarding advances by tapping the left side',
    (t) async {
      await launch(t, lang: 'ar');
      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.text('حفظ'), findsOneWidget);

      await t.tapAt(const Offset(100, 400)); // left = forward in RTL
      await t.pump();
      expect(find.text('كل صفحة تبدأ مخفية'), findsOneWidget);

      await t.tapAt(const Offset(700, 400)); // right = back in RTL
      await t.pump();
      expect(find.text('حفظ'), findsOneWidget);

      await t.tap(find.byTooltip('إغلاق'));
      await t.pumpAndSettle();
      expect(find.byType(ReaderScreen), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('onboarded'), isTrue);
    },
  );

  testWidgets('English: onboarding advances by tapping the right side', (
    t,
  ) async {
    await launch(t, lang: 'en');
    await t.tapAt(const Offset(700, 400));
    await t.pump();
    expect(find.text('Every page starts hidden'), findsOneWidget);
  });

  testWidgets('reader keeps its LTR layout in Arabic, only labels change', (
    t,
  ) async {
    await launch(t, lang: 'ar', onboarded: true);
    expect(find.byType(OnboardingScreen), findsNothing);
    final ayah = t.getCenter(find.text('آية'));
    final waqf = t.getCenter(find.text('وقف'));
    final settings = t.getCenter(find.byTooltip('الإعدادات والمساعدة'));
    final width = t.view.physicalSize.width / t.view.devicePixelRatio;
    expect(ayah.dx, lessThan(waqf.dx)); // same order as English
    expect(ayah.dx, lessThan(width / 2)); // mode switch still bottom-left
    expect(settings.dx, greaterThan(width / 2)); // actions still top-right
  });
}
