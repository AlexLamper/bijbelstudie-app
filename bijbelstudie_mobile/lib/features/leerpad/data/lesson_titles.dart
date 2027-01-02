/// The lesson titles in the language of this run.
library;

import '../../../i18n/i18n.dart';
import 'leerpad_titles.g.dart';
import 'leerpad_titles_intl.g.dart';

Map<String, Map<int, String>> get lessonTitles => appLocale == AppLocale.nl
    ? leerpadTitles
    : _byLanguage[appLocale.code] ??= {
        // In the order of the books; a study not written yet is the English one.
        for (final id in leerpadTitles.keys)
          id: leerpadTitlesIntl[appLocale.code]?[id] ?? leerpadTitlesIntl['en']![id]!,
      };

final Map<String, Map<String, Map<int, String>>> _byLanguage = {};
