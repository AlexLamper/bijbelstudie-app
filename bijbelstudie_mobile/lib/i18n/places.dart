/// How a place in the Bible is shown, as `lib/i18n/places.ts` on the website.
/// The Dutch name stays the key; only on the way to the screen is it changed.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'i18n.dart';

Map<String, String> _names = const {};

/// `assets/leerpad/<code>/places-names.json` is a copy of the website's file.
Future<void> loadPlaceNames(String code) async {
  try {
    final json = jsonDecode(await rootBundle.loadString('assets/leerpad/$code/places-names.json')) as Map;
    _names = json.cast<String, String>();
  } catch (_) {
    _names = const {};
  }
}

String placeLabel(String name) => appLocale == AppLocale.nl ? name : _names[name] ?? name;
