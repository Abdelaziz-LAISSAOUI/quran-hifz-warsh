import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hifz/i18n.dart';
import 'package:hifz/main.dart';
import 'package:hifz/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('switching language in settings updates the UI and is saved', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'onboarded': true});
    appLanguage.value = 'ar';
    final prefs = await SharedPreferences.getInstance();
    void save() => prefs.setString('lang', appLanguage.value);
    appLanguage.addListener(save);
    addTearDown(() => appLanguage.removeListener(save));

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
    await t.pump(const Duration(seconds: 1)); // finish the route transition

    await t.tap(find.byTooltip('المزيد'));
    await t.pumpAndSettle();
    await t.tap(find.text('الإعدادات والمساعدة'));
    await t.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('الكود المصدري على GitHub'), findsOneWidget);

    await t.tap(find.text('English'));
    await t.pumpAndSettle();
    expect(find.text('Settings & help'), findsOneWidget);
    expect(find.text('Source code on GitHub'), findsOneWidget);
    expect(prefs.getString('lang'), 'en');
  });
}
