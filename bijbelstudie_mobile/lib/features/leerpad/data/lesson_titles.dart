/// The lesson titles in the language of this run.
library;

import '../../../i18n/i18n.dart';
import 'leerpad_titles.g.dart';
import 'leerpad_titles_intl.g.dart';

Map<String, Map<int, String>> get lessonTitles => leerpadTitlesIntl[appLocale.code] ?? leerpadTitles;
