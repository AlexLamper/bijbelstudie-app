// ignore_for_file: invalid_use_of_visible_for_testing_member
// Writes down every word and every screen-reader label on the screens the
// preview data can show, to compare two versions of the app:
//
//   SCREENS_OUT=/tmp/new.json flutter test test_i18n/screens_test.dart
//   SCREENS_LANG=de ...       the same in German
//   SCREENS_LANG=proef ...    with <marks> around every dictionary text, so that
//                             what has none is still hard-coded (or content)
//
// On a branch and on main, and the two files must be the same. See
// docs/i18n/STAND.md.
import 'dart:convert';
import 'dart:io';

import 'package:bijbelstudie_mobile/core/preview/preview_data.dart';
import 'package:bijbelstudie_mobile/core/router/app_router.dart';
import 'package:bijbelstudie_mobile/i18n/i18n.dart';
import 'package:bijbelstudie_mobile/i18n/nl.g.dart';
import 'package:bijbelstudie_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const routes = [
  '/login', '/login/email', '/onboarding', '/register', '/wachtwoord-vergeten', '/setup', '/tour', '/dashboard', '/study', '/studies', //
  '/notes', '/profile', '/profile/badges', '/profile/favorieten', '/profile/bijbel', '/bronnen', '/ranglijst',
  '/vriendenkring', '/vriendenkring/u1', '/read', '/commentary', '/search', '/bronnen/heidelberger', '/studies/boeken',
  '/studies/boek-genesis', '/pro-intro', '/premium', '/premium?gate=ai', '/premium?gate=notities', '/pro-recap', '/pro-welkom',
  '/studie/hoofdstuk/genesis/1', '/studie/ronde', '/studie/boek-genesis/1', '/studie/boek-markus/2', '/studie/boek-psalmen/23',
  '/settings', '/nergens',
];

void main() {
  final out = Platform.environment['SCREENS_OUT'];
  final screens = <String, List<String>>{};
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await prepare(Platform.environment['SCREENS_LANG']);
  });

  for (final route in routes) {
    testWidgets(route, (tester) async {
      tester.view.physicalSize = const Size(390, 6000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final onError = FlutterError.onError;
      // No network and no plugins here: a screen that complains still has words.
      FlutterError.onError = (_) {};
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(PreviewData.scope(const BijbelStudieApp()));
      await tester.pump();
      final container = ProviderScope.containerOf(tester.element(find.byType(BijbelStudieApp)));
      container.read(routerProvider).go(route);
      final seen = <String>{};
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 400));
        for (final e in tester.allElements) {
          final w = e.widget;
          if (w is RichText) seen.add('tekst: ${w.text.toPlainText()}');
          if (w is Semantics && w.properties.label != null) seen.add('label: ${w.properties.label}');
          if (w is Tooltip) seen.add('tip: ${w.message}');
          if (w is TextField) seen.add('veld: ${w.decoration?.hintText} ${w.decoration?.labelText}');
        }
      }
      screens[route] = seen.toList()..sort();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 2));
      while (tester.takeException() != null) {}
      semantics.dispose();
      FlutterError.onError = onError;
    });
  }

  tearDownAll(() {
    if (out != null) File(out).writeAsStringSync(const JsonEncoder.withIndent(' ').convert(screens));
    final words = screens.values.expand((e) => e).toSet().length;
    // ignore: avoid_print
    print('${screens.length} schermen, $words verschillende teksten');
  });
}

Future<void> prepare(String? language) async {
  if (language == 'proef') {
    setLocale(AppLocale.de, {for (final e in nlTexts.entries) e.key: '<${e.value}>'});
    return;
  }
  final locale = AppLocale.fromCode(language);
  if (locale == null) return;
  final json = jsonDecode(File('assets/i18n/${locale.code}.json').readAsStringSync()) as Map;
  setLocale(locale, json.cast<String, String>());
}
