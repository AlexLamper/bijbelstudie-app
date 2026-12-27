import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/premium/present/pro_access_provider.dart';
import '../../features/premium/present/promo_moments.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../features/auth/domain/display_name.dart';
import '../../features/auth/present/auth_controller.dart' show authStorageProvider;
import '../../features/daily_goal/data/daily_goal_repository.dart';
import '../../features/daily_goal/domain/daily_goal.dart';
import '../../features/daily_goal/present/daily_goal_providers.dart';
import '../../features/dashboard/data/daily_verse_store.dart';
import '../../features/dashboard/data/dashboard_models.dart';
import '../../features/dashboard/present/dashboard_providers.dart';
import '../../features/feedback/data/review_prompt.dart';
import '../../features/settings/data/notification_prefs.dart';
import '../../features/studies/data/enrollment_models.dart';
import '../../features/studies/data/study_plan_store.dart';
import '../analytics/analytics.dart';
import '../config/preview_config.dart';
import 'daily_slots.dart';
import 'notification_art.dart';
import 'notification_copy.dart';
import 'notification_schedule.dart';
import 'notification_service.dart';
import 'reminder_engagement.dart';
import 'reminder_policy.dart';
import 'retention_store.dart';

/// The two shapes a "streak" can take, chosen by cadence (`RETENTION_PLAN.md`
/// §2). `none` = the reader picked "geen ritme": no streak, no nudges.
enum RetentionModel { dailyStreak, weekGoal, none }

/// A cadence resolved from the server [StudyRhythm] (preferred) or the local
/// [StudyCadence] (offline fallback), flattened to just what the scheduler
/// needs.
class CadenceInfo {
  const CadenceInfo({
    required this.model,
    this.weekGoalTarget = 1,
    this.fixedWeekdays = const {},
    this.everyOtherDay = false,
    this.anchor,
    this.remind = true,
  });

  static const none = CadenceInfo(model: RetentionModel.none, remind: false);

  final RetentionModel model;

  /// Completions needed inside the ISO week, for [RetentionModel.weekGoal].
  final int weekGoalTarget;

  /// `DateTime` weekday ints (Mon=1..Sun=7). Empty = every day.
  final Set<int> fixedWeekdays;

  final bool everyOtherDay;
  final DateTime? anchor;

  /// False for `ownPace` / `free`: the ring may still show, but no reminder is
  /// scheduled (§4.3).
  final bool remind;

  bool isCadenceDay(DateTime day) {
    if (!remind) return false;
    if (everyOtherDay && anchor != null) {
      final diff = DateTime(day.year, day.month, day.day)
          .difference(DateTime(anchor!.year, anchor!.month, anchor!.day))
          .inDays;
      return diff % 2 == 0;
    }
    if (fixedWeekdays.isEmpty) return true;
    return fixedWeekdays.contains(day.weekday);
  }

  /// How many cadence days remain in [day]'s ISO week, counting [day] itself.
  int cadenceDaysLeftThisWeek(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final sunday = d.add(Duration(days: 7 - d.weekday));
    var count = 0;
    for (var t = d; !t.isAfter(sunday); t = t.add(const Duration(days: 1))) {
      if (isCadenceDay(t)) count++;
    }
    return count;
  }
}

/// Resolve a cadence. [rhythm] wins when present; [localCadence] is the offline
/// fallback.
CadenceInfo cadenceFrom({
  StudyRhythm? rhythm,
  List<int> reminderDays = const [],
  StudyCadence? localCadence,
  DateTime? startedAt,
}) {
  if (rhythm != null) {
    switch (rhythm) {
      case StudyRhythm.daily:
        return const CadenceInfo(model: RetentionModel.dailyStreak);
      case StudyRhythm.threePerWeek:
        return const CadenceInfo(
          model: RetentionModel.weekGoal,
          weekGoalTarget: 3,
          fixedWeekdays: {1, 3, 5},
        );
      case StudyRhythm.weekly:
        final wd = startedAt?.weekday ?? 1;
        return CadenceInfo(
          model: RetentionModel.weekGoal,
          weekGoalTarget: 1,
          fixedWeekdays: {wd},
        );
      case StudyRhythm.ownDays:
        final days = reminderDays
            .map((d) => d == 0 ? 7 : d) // 0=Sun -> DateTime Sun=7
            .toSet();
        return CadenceInfo(
          model: RetentionModel.weekGoal,
          weekGoalTarget: days.isEmpty ? 1 : days.length,
          fixedWeekdays: days,
        );
      case StudyRhythm.free:
        return CadenceInfo.none;
    }
  }

  switch (localCadence) {
    case StudyCadence.daily:
      return const CadenceInfo(model: RetentionModel.dailyStreak);
    case StudyCadence.everyOtherDay:
      return CadenceInfo(
        model: RetentionModel.dailyStreak,
        everyOtherDay: true,
        anchor: startedAt,
      );
    case StudyCadence.threePerWeek:
      return const CadenceInfo(
        model: RetentionModel.weekGoal,
        weekGoalTarget: 3,
        fixedWeekdays: {1, 3, 5},
      );
    case StudyCadence.weekly:
      final wd = startedAt?.weekday ?? 1;
      return CadenceInfo(
        model: RetentionModel.weekGoal,
        weekGoalTarget: 1,
        fixedWeekdays: {wd},
      );
    case StudyCadence.ownPace:
      // Ring shows a daily streak; no reminder is scheduled.
      return const CadenceInfo(model: RetentionModel.dailyStreak, remind: false);
    case null:
      return const CadenceInfo(model: RetentionModel.dailyStreak, remind: false);
  }
}

/// One notification the scheduler wants to write. [when] is a `tz.TZDateTime` in
/// production; tests pass a plain `DateTime`.
class Candidate {
  Candidate({
    required this.type,
    required this.when,
    required this.variant,
    required this.deepLink,
    this.slot = 0,
  });

  final NotifType type;
  final DateTime when;
  final RenderedVariant variant;
  final String deepLink;
  final int slot;
}

/// The one place the daily total is enforced (DAILY_HABIT_PLAN.md §1): per
/// local calendar day at most [maxPerDay] notifications, counting the ones
/// that day already has in [used] (fired, or armed and kept - see
/// [RetentionStore.usedByDay]). Within a day the highest priority wins - the
/// morning and evening slots outrank every other scheduled type - and a tie
/// goes to the earlier one.
List<Candidate> applyDailyCap(
  List<Candidate> candidates, {
  Map<String, int> used = const {},
  int maxPerDay = kMaxNotificationsPerDay,
}) {
  final byDay = <String, List<Candidate>>{};
  for (final c in candidates) {
    byDay.putIfAbsent(retentionDayKey(c.when), () => []).add(c);
  }
  final kept = <Candidate>[];
  for (final entry in byDay.entries) {
    final room = maxPerDay - (used[entry.key] ?? 0);
    if (room <= 0) continue;
    final list = [...entry.value]
      ..sort((a, b) {
        final p = b.type.priority.compareTo(a.type.priority);
        return p != 0 ? p : a.when.compareTo(b.when);
      });
    kept.addAll(list.take(room));
  }
  kept.sort((a, b) => a.when.compareTo(b.when));
  return kept;
}

/// Whether this device holds a signed-in session (a stored access token).
/// Without one nothing may be armed: every notification is the previous
/// reader's plan, study and streak. A function so tests can stand in.
final notificationSessionProvider = Provider<Future<bool> Function()>((ref) {
  return () async {
    if (PreviewConfig.enabled) return true;
    try {
      final token = await ref.read(authStorageProvider).getToken();
      return token != null && token.isNotEmpty;
    } catch (_) {
      return false;
    }
  };
});

/// "Please re-derive the notifications", callable from anywhere:
///
/// ```dart
/// ref.read(notificationReschedulerProvider).requestReschedule();
/// ```
///
/// Works from a widget's `WidgetRef` and from a provider's `Ref` alike.
/// Requests made in the same turn of the event loop fold into one run, and
/// runs are serialized by [NotificationScheduler.recompute] (a request that
/// arrives mid-run becomes one more run afterwards). No timers: a pending
/// debounce timer would outlive every widget test that touches a trigger.
final notificationReschedulerProvider = Provider<NotificationRescheduler>((ref) {
  return NotificationRescheduler(ref);
});

class NotificationRescheduler {
  NotificationRescheduler(this._ref);

  final Ref _ref;
  bool _pending = false;
  bool _refresh = false;

  /// A throttled content change that was not fetched yet; the next request
  /// of any kind fetches.
  bool _dirty = false;
  DateTime? _lastRefresh;

  /// How long a throttled request (a finished step) reuses the last fetch.
  static const throttleWindow = Duration(minutes: 2);

  /// [contentChanged]: progress moved (a lesson finished, a chapter read), so
  /// the schedule's words are refetched instead of reused from the cache. Pass
  /// false for a settings change or a resume - the cached words are still
  /// right (or are refetched once they are stale anyway).
  ///
  /// [throttle]: for frequent small changes (each finished step). Within
  /// [throttleWindow] of the last fetch the change is only remembered, and
  /// the next request - the lesson's end, a resume - fetches it.
  void requestReschedule({bool contentChanged = true, bool throttle = false}) {
    if (kIsWeb) return;
    var force = contentChanged || _dirty;
    final last = _lastRefresh;
    if (force &&
        throttle &&
        last != null &&
        DateTime.now().difference(last) < throttleWindow) {
      force = false;
      _dirty = true;
    } else if (force) {
      _dirty = false;
    }
    _refresh = _refresh || force;
    if (_pending) return;
    _pending = true;
    // A microtask, not a zero timer: every request of this turn still lands
    // first, and it never shows up as a pending timer in a widget test.
    scheduleMicrotask(() {
      _pending = false;
      final refresh = _refresh;
      _refresh = false;
      if (refresh) _lastRefresh = DateTime.now();
      NotificationScheduler.recompute(_ref, refreshContent: refresh).catchError(
          (Object e, StackTrace st) =>
              debugPrint('[Notifications] reschedule failed: $e\n$st'));
    });
  }
}

/// Writes the reader's notifications: the day's text once a day at the time
/// they chose, and in the evening at most one reminder - the daily goal or the
/// streak (`EveningFacts`). Everything is cancelled and written again on every
/// run, so a goal that was reached in the meantime takes its reminder away.
class NotificationScheduler {
  static bool _running = false;
  static Ref? _queued;
  static bool _queuedRefresh = false;

  /// Runs one recompute at a time. Launch, resume, the dashboard and every
  /// completion all ask for one, often together; overlapping runs would
  /// interleave their cancel-then-schedule passes. A request that arrives
  /// mid-run is folded into one more run afterwards, with the newest ref.
  ///
  /// [refreshContent] refetches `/notifications/schedule` even when the cached
  /// copy is fresh; a queued request keeps the flag if any caller set it.
  static Future<void> recompute(Ref ref, {bool refreshContent = false}) async {
    if (kIsWeb) return;
    if (_running) {
      _queued = ref;
      _queuedRefresh = _queuedRefresh || refreshContent;
      return;
    }
    _running = true;
    try {
      Ref? next = ref;
      var refresh = refreshContent;
      while (next != null) {
        _queued = null;
        _queuedRefresh = false;
        try {
          await _recomputeOnce(next, refreshContent: refresh);
        } catch (e, st) {
          if (_queued == null) rethrow;
          debugPrint('[Notifications] recompute failed, rerunning: $e\n$st');
        }
        next = _queued;
        refresh = _queuedRefresh;
      }
    } finally {
      _running = false;
    }
  }

  @visibleForTesting
  static void debugReset() {
    _running = false;
    _queued = null;
    _queuedRefresh = false;
  }

  /// The day's text for the next 14 local days, and the evening of today and
  /// tomorrow (a streak does not outlive that without the app being opened,
  /// which runs this again). Pure: no plugin, no network.
  @visibleForTesting
  static List<Candidate> dailyCandidates({
    required NotificationPrefs prefs,
    required NotificationSchedule? schedule,
    required EveningFacts facts,
    Map<String, ScheduleVerse> localVerses = const {},
    required tz.TZDateTime now,
  }) {
    if (!prefs.masterEnabled) return const [];
    final times = dailyTimes(
      textMinutes: prefs.morningMinutes,
      eveningMinutes: prefs.eveningMinutes,
      quiet: prefs.quietHours,
    );
    final snoozedUntil = prefs.snoozedUntilEpochMs;
    final out = <Candidate>[];
    void add(NotifType type, DateTime date, int minutes, RenderedVariant line, String route) {
      final when = tz.TZDateTime(
          now.location, date.year, date.month, date.day, minutes ~/ 60, minutes % 60);
      if (!when.isAfter(now)) return;
      if (snoozedUntil != null && when.millisecondsSinceEpoch < snoozedUntil) return;
      out.add(Candidate(
        type: type,
        when: when,
        slot: dailySlotFor(date),
        variant: line,
        deepLink: route,
      ));
    }

    for (var offset = 0; offset < 14; offset++) {
      final date = DateTime(now.year, now.month, now.day + offset);
      final key = retentionDayKey(date);
      if (prefs.verseEnabled) {
        add(NotifType.morning, date, times.text,
            dayTextLine(schedule?.dayFor(key)?.verse ?? localVerses[key]), '/dashboard');
      }
      final evening = switch (offset) {
        0 => facts.tonight,
        1 => facts.tomorrow,
        _ => null,
      };
      if (evening != null && prefs.eveningEnabled) {
        add(NotifType.evening, date, times.evening, evening, '/read');
      }
    }
    return out;
  }

  /// Today's minutes and the streak, from what this device holds.
  static Future<EveningFacts> _eveningFacts(Ref ref) async {
    final today = goalDayKey();
    var progress = ref.read(dailyGoalProvider).progress;
    if (!ref.read(dailyGoalProvider).loaded) {
      final cached = await ref.read(dailyGoalRepositoryProvider).cached();
      if (cached != null) progress = DailyGoalProgress(goal: cached);
    }
    final goal = progress.goal.forDay(today);
    final retention = ref.read(retentionStoreProvider);
    final last = retention.lastCompletionDay;
    final gap = last == null || last.isEmpty
        ? null
        : retentionDayGap(last, retentionDayKey());
    return EveningFacts(
      goalMinutes: goal.minutes,
      secondsRead: goal.day == progress.goal.day ? progress.seconds : 0,
      studiedToday: gap == 0,
      streak: retention.localStreak,
      daysSinceStudied: gap,
    );
  }

  /// `push_opened`, `push_ignored`, `reminders_paused`. Measurement only.
  static void _reportEngagement(Ref ref, EngagementUpdate update) {
    try {
      final analytics = ref.read(analyticsProvider);
      for (final type in update.tapped) {
        analytics.track(AnalyticsEvents.pushOpened, {'type': type});
      }
      for (final type in update.ignored) {
        analytics.track(AnalyticsEvents.pushIgnored, {'type': type});
      }
      final paused = update.pausedAfter;
      if (paused != null) {
        analytics.track(AnalyticsEvents.remindersPaused, {'ignored': '$paused'});
      }
    } catch (_) {}
  }

  /// Verses the device holds for a given date (the dashboard's daily-verse
  /// archive), for days the schedule does not cover.
  static Map<String, ScheduleVerse> _localVerses(Ref ref) {
    final out = <String, ScheduleVerse>{};
    try {
      for (final e in ref.read(dailyVerseStoreProvider).history) {
        if (e.text.trim().isEmpty || e.reference.trim().isEmpty) continue;
        out.putIfAbsent(e.date, () => ScheduleVerse(text: e.text, reference: e.reference));
      }
    } catch (_) {}
    return out;
  }

  static Future<NotificationSchedule?> _loadSchedule(
    Ref ref,
    String? zone, {
    required bool force,
  }) async {
    try {
      return await ref
          .read(notificationScheduleRepositoryProvider)
          .load(timeZone: zone, force: force)
          .timeout(const Duration(seconds: 15));
    } catch (e) {
      debugPrint('[Notifications] schedule unavailable: $e');
      return null;
    }
  }

  /// Waits (briefly) for the verse archive's first read from disk, so the
  /// daily-verse copy is not rendered from an empty history.
  static Future<void> _verseLoaded(Ref ref) async {
    if (ref.read(dailyVerseStoreProvider).loaded) return;
    final done = Completer<void>();
    final sub = ref.listen<bool>(
      dailyVerseStoreProvider.select((m) => m.loaded),
      (_, loaded) {
        if (loaded && !done.isCompleted) done.complete();
      },
    );
    try {
      await done.future.timeout(const Duration(seconds: 2));
    } catch (_) {
      // Render from whatever is there.
    } finally {
      sub.close();
    }
  }

  static Future<void> _recomputeOnce(Ref ref, {bool refreshContent = false}) async {
    final prefsCtl = ref.read(notificationPrefsProvider.notifier);
    await prefsCtl.loaded;
    final prefs = ref.read(notificationPrefsProvider);

    final service = ref.read(notificationServiceProvider);
    await service.initialise();

    if (!prefs.masterEnabled) {
      await service.cancelAllManaged();
      return;
    }
    if (!await ref.read(notificationSessionProvider)()) {
      // Signed out (or the session expired): nothing of the previous
      // reader's may stay armed, and nothing is written from the cache.
      await service.cancelAllManaged();
      return;
    }
    if (!await service.hasPermission()) {
      // Nothing scheduled without permission; the settings hint covers it.
      return;
    }

    final store = ref.read(retentionStoreProvider.notifier);
    await store.loaded;
    // A recompute only ever runs with the app in the foreground, so today
    // counts as opened: today's evening slot is not armed again.
    await store.markOpened();

    // How the reader answered the reminders that fired since the last run
    // decides how many the next batch may hold (reminder_policy.dart).
    await ReminderEngagement.recordOpen();
    final engagement = await ReminderEngagement.evaluate(
      sentLog: ref.read(retentionStoreProvider).sentLog,
      now: DateTime.now(),
    );
    _reportEngagement(ref, engagement);
    final policy = engagement.policy;

    final schedule = await _loadSchedule(
      ref,
      service.localZoneName,
      force: refreshContent,
    );
    await _verseLoaded(ref);

    // Timezone change -> wipe and re-derive everything against the new zone.
    final zone = service.localZoneName ?? DateTime.now().timeZoneName;
    if (ref.read(retentionStoreProvider).tzName != zone) {
      await service.cancelAllManaged();
      await store.noteTimezone(zone);
    }

    final now = tz.TZDateTime.now(tz.local);
    final candidates = dailyCandidates(
      prefs: prefs,
      schedule: schedule,
      facts: await _eveningFacts(ref),
      localVerses: _localVerses(ref),
      now: now,
    );

    // ── Daily total + write ─────────────────────────────────────────────
    // A "Later vandaag" re-post is moot once the day's study is done; one
    // that stays counts towards its day.
    if (store.studiedToday) await service.cancelSnooze();
    final capped = applyDailyCap(
      candidates,
      used: await _withSnooze(store.usedByDay(now)),
      maxPerDay: policy.dailyCap,
    );
    // At most `runBudget` texts until the reader opens the app again: texts
    // nobody looks at stop. The evening ends by itself, after tomorrow.
    final kept = applyRunBudget<Candidate>(
      capped,
      policy: policy,
      now: now,
      when: (c) => c.when,
      counts: (c) => c.type == NotifType.morning,
    );

    for (final type in NotifType.values) {
      if (type == NotifType.milestone) continue;
      // A vriendenkring notification is not part of this batch: it was pushed
      // by APNs or raised by the foreground pull, and a recompute runs on
      // every resume. Cancelling it here would take a hartje out of the tray
      // the moment the reader opened the app for anything else.
      if (type.isSocial) continue;
      await service.cancelType(type);
    }

    // Earlier builds put a photo on the day's text; its copies go.
    await NotificationArt.sweep();

    final armed = <({NotifType type, DateTime firesAt})>[];
    for (final c in kept) {
      // One failed write must not cost the rest of the batch.
      if (await _write(service, c)) armed.add((type: c.type, firesAt: c.when));
    }
    // The ledger records the instant each one-shot fires; it only counts as
    // "sent" once that instant has passed, so re-running before then keeps it
    // instead of dropping it (`sentTagFired`).
    await store.replaceArmed(armed, now: now);
  }

  /// [used] plus the pending "Later vandaag" re-post, on its own day.
  static Future<Map<String, int>> _withSnooze(Map<String, int> used) async {
    final at = await NotificationService.snoozeRepostAt();
    if (at == null) return used;
    final key = retentionDayKey(at);
    return {...used, key: (used[key] ?? 0) + 1};
  }

  /// Writes [c]; true when the OS accepted it.
  static Future<bool> _write(NotificationService service, Candidate c) async {
    try {
      final when = c.when;
      await service.scheduleOneShot(
        c.type,
        when is tz.TZDateTime ? when : tz.TZDateTime.from(when, tz.local),
        c.variant,
        deepLink: c.deepLink,
        slot: c.slot,
      );
      return true;
    } catch (e, st) {
      debugPrint('[Notifications] ${c.type.id} slot ${c.slot} failed: $e\n$st');
      return false;
    }
  }

  /// Un-celebrated streak milestones from the latest [DashboardData]. Called
  /// after a completion: fires an immediate `milestone` notification when
  /// backgrounded, otherwise the caller shows an in-app celebration.
  static Future<List<String>> pendingMilestones(WidgetRef ref) async {
    final store = ref.read(retentionStoreProvider.notifier);
    await store.loaded;
    final data = ref.read(dashboardProvider).value;
    if (data == null) return const [];
    final found = <String>[];
    for (final n in const [3, 7, 14, 30, 50, 100]) {
      if (data.streak >= n && !store.hasMilestone('streak-$n')) {
        found.add('streak-$n');
      }
    }
    for (final badge in data.badges) {
      if (!store.hasMilestone('badge-$badge')) found.add('badge-$badge');
    }
    return found;
  }

  /// The copy that actually matches [id] (`streak-<n>` or `badge-<id>`).
  ///
  /// Unlike [pickVariant] - built to rotate through *interchangeable* lines so
  /// a recurring reminder never repeats two days running - the milestone pool
  /// is not interchangeable: `ms2`/`ms3`/`ms4`/`ms7` hard-code "7 dagen" / "14
  /// dagen" / "30 dagen" / "100 dagen" as plain text for that exact streak
  /// length, not as a rotation slot. Selecting a slot with `n % pool.length`
  /// (the old approach) put the reader's real milestone through someone
  /// else's copy whenever the arithmetic lined up - a 14- or a 30-day streak
  /// both landed on index 6, `ms7`'s "100 dagen", because
  /// `14 % 8 == 30 % 8 == 6`. This maps each known id to its own template
  /// instead, so "100 dagen" only ever renders for `streak-100`.
  static RenderedVariant milestoneVariant(
    String id, {
    required Map<String, String?> tokens,
  }) {
    final pool = notificationCopy[NotifType.milestone] ?? const [];
    VariantTemplate byId(String templateId) => pool.firstWhere(
          (t) => t.id == templateId,
          orElse: () => pool.first,
        );

    final templateId = switch (id) {
      'streak-7' => 'ms2',
      'streak-14' => 'ms3',
      'streak-30' => 'ms4',
      'streak-100' => 'ms7',
      // 3, 50, or any other threshold with no dedicated line: the generic
      // "{streak} dagen op rij" line, filled with the real count.
      _ when id.startsWith('streak-') => 'ms1',
      // badge-<id>: no per-badge copy exists, so a neutral "new badge" line.
      _ => 'ms8',
    };
    return renderVariant(NotifType.milestone, byId(templateId), tokens);
  }

  /// Fires (backgrounded) or returns (foregrounded) the first pending
  /// milestone, marking it celebrated.
  static Future<RenderedVariant?> celebrateNextMilestone(
    WidgetRef ref, {
    required bool foregrounded,
  }) async {
    final pending = await pendingMilestones(ref);
    if (pending.isEmpty) return null;
    final id = pending.first;
    final store = ref.read(retentionStoreProvider.notifier);
    final data = ref.read(dashboardProvider).value;
    final variant = milestoneVariant(id, tokens: {
      'streak': '${data?.streak ?? 0}',
      'name': data == null ? null : displayFirstName(data.name, data.email),
    });
    await store.markMilestone(id);

    // A streak milestone is the clearest "this app is working for me" moment
    // there is, so it counts towards the rating gate. Recorded only - the
    // native review sheet is never fired from here; `ReviewPromptHost` picks
    // it up on the next calm screen. Badges are left out: several are handed
    // out for one-off actions rather than for sticking with it.
    if (id.startsWith('streak-')) {
      unawaited(
        ref
            .read(reviewPromptProvider.notifier)
            .recordSuccess(ReviewSignal.streakMilestone),
      );      // ...and the moment a reader who is clearly sticking with it is most
      // open to what Pro adds (3, 7 and 30 days; see kPromoStreakMilestones).
      requestStreakMomentFor(
        id,
        isPro: ref.read(hasProProvider),
        moments: ref.read(promoMomentProvider.notifier),
      );
    }

    if (!foregrounded && ref.read(notificationPrefsProvider).milestonesEnabled) {
      // Counts towards the daily total like everything else: every
      // notification today, fired or still to come.
      final now = DateTime.now();
      final today = store.usedByDay(now,
              stillArmed: NotifType.values.toSet())[retentionDayKey(now)] ??
          0;
      if (today >= kMaxNotificationsPerDay) return variant;
      final service = ref.read(notificationServiceProvider);
      await service.showNow(NotifType.milestone, variant, deepLink: '/dashboard');
      await store.recordNotificationSent(NotifType.milestone, now: now);
    }
    return variant;
  }
}
