/// The calendar side of the "Tekst van de dag" card: which day's photo it
/// shows and how dark the wash over it is.
library;

/// `yyyymmdd` for [day], local time. Picks the day's photo, so everyone
/// opening the app on the same date sees the same one.
String verseDayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}'
    '${day.month.toString().padLeft(2, '0')}'
    '${day.day.toString().padLeft(2, '0')}';

enum DayPhase { dawn, day, dusk, night }

DayPhase timeOfDayForHour(int hour) {
  if (hour < 6 || hour >= 21) return DayPhase.night;
  if (hour < 9) return DayPhase.dawn;
  if (hour < 18) return DayPhase.day;
  return DayPhase.dusk;
}
