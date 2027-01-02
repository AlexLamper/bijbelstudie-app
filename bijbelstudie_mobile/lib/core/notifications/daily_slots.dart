import 'notification_schedule.dart';
import 'notification_service.dart' show QuietHours, RenderedVariant;
import '../../i18n/i18n.dart';

/// The owner's rule: never more than this many notifications on one calendar
/// day, whatever their type - the day's text, and at most one in the evening.
/// Enforced in one place, `applyDailyCap` in notification_scheduler.dart.
const int kMaxNotificationsPerDay = 2;

/// How much of a verse goes into the notification; both platforms fold a
/// longer text out when the reader opens it.
const int kDayTextMax = 240;

/// Cuts at a word boundary and adds an ellipsis (the server's `shorten`).
String shortenLine(String text, int max) {
  final clean = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (clean.length <= max) return clean;
  final cut = clean.substring(0, (max - 1).clamp(1, clean.length));
  final space = cut.lastIndexOf(' ');
  final head = space > max / 3 ? cut.substring(0, space) : cut;
  return '${head.replaceAll(RegExp(r'[\s.,;:!?·-]+$'), '')}…';
}

/// The day's text, plain: the same verse as on Start. Without a verse (never
/// fetched, offline) it says that the text is there and leaves the words out.
RenderedVariant dayTextLine(ScheduleVerse? verse) => verse == null
    ? RenderedVariant(
        variantId: 'dt0',
        title: tr('core.notifications.daily_slots.tekst-van-de-dag'),
        body: tr('core.notifications.daily_slots.de-bijbeltekst-van-vandaag-staat-klaar'),
      )
    : RenderedVariant(
        variantId: 'dt1',
        title: tr('core.notifications.daily_slots.tekst-van-de-dag'),
        body:
            '${shortenLine(verse.text, kDayTextMax - verse.reference.length - 3)}'
            ' - ${refLabel(verse.reference)}',
      );

/// What the device knows about today, for the evening.
class EveningFacts {
  const EveningFacts({
    required this.goalMinutes,
    required this.secondsRead,
    required this.studiedToday,
    required this.streak,
    required this.daysSinceStudied,
  });

  final int goalMinutes;
  final int secondsRead;

  /// A chapter read or a lesson finished today: the streak is safe.
  final bool studiedToday;
  final int streak;

  /// 0 today, 1 yesterday, null never.
  final int? daysSinceStudied;

  bool get _goalReached => secondsRead >= goalMinutes * 60;

  /// Tonight's reminder, or null. One of the two, never both: the daily goal
  /// for a reader who began and is not there yet, the streak for a reader who
  /// did nothing yet. Whoever reached the goal hears nothing more.
  RenderedVariant? get tonight {
    if (_goalReached) return null;
    if (secondsRead >= 60) {
      final left = ((goalMinutes * 60 - secondsRead) / 60).ceil();
      return RenderedVariant(
        variantId: 'dg1',
        title:
            tr('core.notifications.daily_slots.nog-voor-je-dagdoel', {'left': left, 'minuten': left == 1 ? tr('core.notifications.daily_slots.minuut') : tr('core.notifications.daily_slots.minuten')}),
        body:
            tr('core.notifications.daily_slots.je-las-vandaag-al-van-de', {'secondsRead': secondsRead ~/ 60, 'goalMinutes': goalMinutes}),
      );
    }
    if (studiedToday || daysSinceStudied != 1) return null;
    return _streakLine;
  }

  /// Tomorrow evening's, in case the app is not opened tomorrow: only the
  /// streak, and only when today keeps it alive until then.
  RenderedVariant? get tomorrow => studiedToday ? _streakLine : null;

  RenderedVariant? get _streakLine => streak < 2
      ? null
      : RenderedVariant(
          variantId: 'rk1',
          title: tr('core.notifications.daily_slots.je-reeks-van-dagen', {'streak': streak}),
          body: tr('core.notifications.daily_slots.lees-vandaag-een-hoofdstuk-of-doe'),
        );
}

/// Moves a daily slot out of quiet hours without changing its date: into the
/// morning edge of the window when it sits before it, otherwise half an hour
/// before the window opens.
int clampDailyMinutes(int minutes, QuietHours quiet) {
  if (!quiet.contains(minutes)) return minutes;
  final start = quiet.startMinutes;
  final end = quiet.endMinutes;
  if (start < end) return end; // e.g. 13:00-15:00: after the window
  if (minutes < end) return end; // early morning, window wraps midnight
  return (start - 30).clamp(0, 24 * 60 - 1);
}

/// The two times of a day. A reader who wants the day's text in the evening
/// gets the reminder an hour earlier (by day an hour later), so the two never
/// arrive together.
({int text, int evening}) dailyTimes({
  required int textMinutes,
  required int eveningMinutes,
  required QuietHours quiet,
}) {
  final text = clampDailyMinutes(textMinutes, quiet);
  var evening = clampDailyMinutes(eveningMinutes, quiet);
  if ((evening - text).abs() < 45) evening = text + (text >= 18 * 60 ? -60 : 60);
  return (text: text, evening: evening);
}

/// Days since 1970-01-01 of a local calendar date - the id slot of that date's
/// morning and evening (`% 14`), stable across recomputes, so today's evening
/// can be cancelled without knowing when it was scheduled.
int epochDayOf(DateTime localDate) =>
    DateTime.utc(localDate.year, localDate.month, localDate.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

int dailySlotFor(DateTime localDate) => epochDayOf(localDate) % 14;
