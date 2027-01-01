import 'package:flutter/widgets.dart' show Locale, WidgetsBinding;
import 'package:shared_preferences/shared_preferences.dart';

/// The languages the app has a dictionary for. Dutch is the source and the
/// fallback; a new language is a line here, `assets/i18n/<code>.json` and its
/// book names in `books.dart`.
enum AppLocale {
  nl('nl', 'NL', decimal: ',', thousands: '.', timeZone: 'Europe/Amsterdam'),
  de('de', 'DE', decimal: ',', thousands: '.', timeZone: 'Europe/Berlin');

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

/// Languages every reader may get. Only Dutch for now, so a Dutch reader with a
/// German phone never finds the app in German one morning.
const Set<AppLocale> _released = {AppLocale.nl};

/// `--dart-define=I18N_PREVIEW=true` lets the stored choice and the phone's
/// language pick an unreleased language as well.
const bool _preview = bool.fromEnvironment('I18N_PREVIEW');

/// `--dart-define=APP_LOCALE=de` builds the app in one language, whatever else
/// is set.
const String _defined = String.fromEnvironment('APP_LOCALE');

/// The languages this build can switch to.
Set<AppLocale> get enabledLocales => _preview ? AppLocale.values.toSet() : _released;

const String localePrefsKey = 'app.locale';

/// The order of precedence, apart from where the values come from.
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
  return AppLocale.nl;
}

/// What this run of the app speaks. Reads nothing from the phone while Dutch is
/// the only language there is to choose.
Future<AppLocale> resolveLocale() async {
  final enabled = enabledLocales;
  if (_defined.isNotEmpty || enabled.length < 2) {
    return chooseLocale(defined: _defined, enabled: enabled);
  }
  String? stored;
  try {
    stored = (await SharedPreferences.getInstance()).getString(localePrefsKey);
  } catch (_) {
    // No stored choice, then: the phone's language decides.
  }
  return chooseLocale(
    stored: stored,
    device: WidgetsBinding.instance.platformDispatcher.locale.languageCode,
    enabled: enabled,
  );
}

/// Keeps a choice for the next start; the language is fixed once the app runs.
Future<void> storeLocale(AppLocale locale) async =>
    (await SharedPreferences.getInstance()).setString(localePrefsKey, locale.code);
