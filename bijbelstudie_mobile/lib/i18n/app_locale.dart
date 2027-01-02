import 'package:flutter/widgets.dart' show Locale, WidgetsBinding;
import 'package:shared_preferences/shared_preferences.dart';

/// The languages the app has a dictionary for. Dutch is the source and the
/// fallback; a new language is a line here, `assets/i18n/<code>.json` and its
/// book names in `books.dart`.
enum AppLocale {
  nl('nl', 'NL', decimal: ',', thousands: '.', timeZone: 'Europe/Amsterdam'),
  de('de', 'DE', decimal: ',', thousands: '.', timeZone: 'Europe/Berlin'),
  en('en', 'US', decimal: '.', thousands: ',', timeZone: 'America/New_York'),
  es('es', 'ES', decimal: ',', thousands: '.', timeZone: 'Europe/Madrid'),
  pt('pt', 'BR', decimal: ',', thousands: '.', timeZone: 'America/Sao_Paulo'),
  fr('fr', 'FR', decimal: ',', thousands: '\u202f', timeZone: 'Europe/Paris');

  const AppLocale(
    this.code,
    this.country, {
    required this.decimal,
    required this.thousands,
    required this.timeZone,
  });

  final String code;
  final String country;
  final String decimal;
  final String thousands;

  /// Only used when the phone does not say where it is.
  final String timeZone;

  /// "nl-NL", for a voice, `Accept-Language` and the like.
  String get tag => '$code-$country';
  Locale get flutter => Locale(code, country);

  static AppLocale? fromCode(String? code) {
    final wanted = code?.trim().toLowerCase().split(RegExp('[-_]')).first;
    for (final locale in values) {
      if (locale.code == wanted) return locale;
    }
    return null;
  }
}

/// Languages every reader may get: the app follows the phone, and Instellingen
/// can overrule it.
const Set<AppLocale> _released = {AppLocale.nl, AppLocale.de, AppLocale.en, AppLocale.es, AppLocale.pt, AppLocale.fr};

/// `--dart-define=APP_LOCALE=de` builds the app in one language, whatever else
/// is set.
const String _defined = String.fromEnvironment('APP_LOCALE');

/// The languages this build can switch to.
Set<AppLocale> get enabledLocales => _released;

const String localePrefsKey = 'app.locale';

/// Set once the app has decided whether this installation follows the phone.
const String _followKey = 'app.locale.followed';

/// The order of precedence, apart from where the values come from. A phone in a
/// language the app does not speak gets English, the name it shows there too.
AppLocale chooseLocale({
  String defined = '',
  String? stored,
  String? device,
  Set<AppLocale> enabled = _released,
}) {
  final fixed = AppLocale.fromCode(defined);
  if (fixed != null) return fixed;
  for (final code in [stored, device]) {
    final locale = AppLocale.fromCode(code);
    if (locale != null && enabled.contains(locale)) return locale;
  }
  final unknown = device != null && device.isNotEmpty && device != 'und';
  return unknown && enabled.contains(AppLocale.en) ? AppLocale.en : AppLocale.nl;
}

/// What this run of the app speaks.
///
/// An installation that was used before there was a second language stays
/// Dutch, whatever the phone says: its reader, account and notes are Dutch.
Future<AppLocale> resolveLocale() async {
  if (_defined.isNotEmpty) return chooseLocale(defined: _defined);
  String? stored;
  try {
    final prefs = await SharedPreferences.getInstance();
    if (!prefs.containsKey(_followKey)) {
      if (!prefs.containsKey(localePrefsKey) && prefs.getKeys().isNotEmpty) {
        await prefs.setString(localePrefsKey, AppLocale.nl.code);
      }
      await prefs.setBool(_followKey, true);
    }
    stored = prefs.getString(localePrefsKey);
  } catch (_) {
    // No stored choice, then: the phone's language decides.
  }
  return chooseLocale(stored: stored, device: WidgetsBinding.instance.platformDispatcher.locale.languageCode);
}

/// The choice made in Instellingen; null follows the phone.
Future<String?> storedLocale() async => (await SharedPreferences.getInstance()).getString(localePrefsKey);

/// Keeps a choice for the next start; the language is fixed once the app runs.
Future<void> storeLocale(AppLocale? locale) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(_followKey, true);
  if (locale == null) {
    await prefs.remove(localePrefsKey);
  } else {
    await prefs.setString(localePrefsKey, locale.code);
  }
}
