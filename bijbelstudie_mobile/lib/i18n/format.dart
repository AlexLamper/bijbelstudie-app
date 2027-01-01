/// Dates and numbers the way the reader writes them. The names and the order
/// ("3 mei", "3. Mai") are in the dictionary under `format.`.
library;

import 'i18n.dart';

/// "januari".
String monthName(int month) => tr('format.month.$month');

/// "jan", "mrt".
String monthShort(int month) => tr('format.month-short.$month');

/// "maandag" for [DateTime.monday].
String weekdayName(int weekday) => tr('format.weekday.$weekday');

/// "ma" for [DateTime.monday].
String weekdayShort(int weekday) => tr('format.weekday-short.$weekday');

/// "Ma" up to "Zo".
List<String> get weekdayInitials => [for (var d = 1; d <= 7; d++) tr('format.weekday-initial.$d')];

/// "3 mei".
String dayMonth(DateTime d) => tr('format.day-month', {'day': d.day, 'month': monthName(d.month)});

/// "3 mei 2026".
String dayMonthYear(DateTime d) =>
    tr('format.day-month-year', {'day': d.day, 'month': monthName(d.month), 'year': d.year});

/// "3 mrt 2026".
String dayMonthShortYear(DateTime d) =>
    tr('format.day-month-short-year', {'day': d.day, 'month': monthShort(d.month), 'year': d.year});

/// "zondag 3 mei".
String weekdayDayMonth(DateTime d) => tr('format.weekday-day-month', {
  'weekday': weekdayName(d.weekday),
  'day': d.day,
  'month': monthName(d.month),
});

/// A number Dart wrote with a point, "1.5", as "1,5".
String localDecimal(String number) => number.replaceAll('.', appLocale.decimal);

/// For the two sizes ("1.5 MB") the Dutch app has always shown with a point.
String sizeDecimal(String number) => appLocale == AppLocale.nl ? number : localDecimal(number);
