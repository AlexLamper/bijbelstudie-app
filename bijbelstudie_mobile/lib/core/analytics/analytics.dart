import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../../features/auth/data/auth_local_storage.dart';
import '../../features/auth/present/auth_controller.dart' show apiClientProvider, authStorageProvider;

/// Funnel event names. These must exist in the server allowlist
/// (`lib/analyticsSchema.ts` in the web repo) or the event is silently dropped.
class AnalyticsEvents {
  AnalyticsEvents._();

  static const pricingViewed = 'pricing_viewed';

  /// The reverse trial (website `lib/reverseTrial.ts`): a gate refused because
  /// of the reader's personal limit, and what they chose on the recap. Closed
  /// sets on the server: `feature` is ai/notes/study/audio, `action`
  /// upgrade/continue_free. `trial_recap_shown` is recorded by the server.
  static const personalLimitHit = 'personal_limit_hit';
  static const trialRecapAction = 'trial_recap_action';
  static const planSelected = 'plan_selected';
  static const checkoutStarted = 'checkout_started';
  static const checkoutCompleted = 'checkout_completed';
  static const purchaseCancelled = 'purchase_cancelled';
  static const purchaseFailed = 'purchase_failed';
  static const purchasesRestored = 'purchases_restored';
  static const paywallHit = 'paywall_hit';
  static const paywallCtaClicked = 'paywall_cta_clicked';

  /// The paywall was closed without buying. `source` (the entry point) and
  /// `trial` ('yes'/'no': was a free trial on offer).
  static const paywallDismissed = 'paywall_dismissed';

  /// The Pro promo was put on screen. `trigger` says what earned it the slot.
  static const promoShown = 'promo_shown';

  /// One screen of the three-screen pitch. `step` (goal/demo/benefits), `source`.
  static const presellStepViewed = 'presell_step_viewed';

  /// The study goal picked in setup or the pitch. `goal` is a [StudyGoal] id.
  static const onboardingGoalSelected = 'onboarding_goal_selected';

  /// An answer in the onboarding questions. `step` (reason, change,
  /// experience, translation), `answer` (option index or translation id).
  static const onboardingAnswer = 'onboarding_answer';

  /// A store purchase that started a free trial. `interval`.
  static const trialStarted = 'trial_started';

  /// Cross-references. `surface` says where the list was opened, `action`
  /// what was done with it and `testament` which direction the reader moved
  /// in. Book, chapter and verse are deliberately absent: the server allowlist
  /// refuses that cardinality, so an event carrying them is dropped in silence.
  static const crossRefOpened = 'crossref_opened';
  static const crossRefFollowed = 'crossref_followed';

  /// The tree's own funnel (PROGRESS_TREE_GROWTH_PLAN.md §13). Numbers travel as
  /// strings, which the server's number and boolean props accept.
  ///
  /// `level`, `step`, `phase` (the phase id) and `floored` ('true'/'false').
  static const treeLevelupSeen = 'tree_levelup_seen';

  /// `fromPos`, `toPos`: the tree's position before and after a lesson's XP.
  static const treeGrowthMoment = 'tree_growth_moment';

  /// `step`, `level`.
  static const treeGroeiOpened = 'tree_groei_opened';

  /// No props.
  static const treeStudioOpened = 'tree_studio_opened';

  /// The hands-on onboarding guide (`tour_controller.dart`). `step` is a
  /// [GuideStepId] id (mark/swipe/ask/study).
  ///
  /// `replay` ('true'/'false'): started again from Profiel.
  static const guideStarted = 'guide_started';

  /// `step`, `how` ('done', or 'fallback' when the action failed and the
  /// guide moved on anyway).
  static const guideStepCompleted = 'guide_step_completed';

  /// `step`, `how` ('skip' for Overslaan, 'close' for stopping the guide).
  static const guideStepSkipped = 'guide_step_skipped';

  /// Walked to the end. `done`, `skipped`: step counts.
  static const guideFinished = 'guide_finished';

  /// Retention (Nov 2026). `type` is a reminder's [NotifType.id]: tapped, or
  /// fired and left lying (no tap, no open within three hours). Sent by the
  /// scheduler on the next open (reminder_engagement.dart).
  static const pushOpened = 'push_opened';
  static const pushIgnored = 'push_ignored';

  /// The reader came back after `ignored` reminders in a row went unanswered.
  static const remindersPaused = 'reminders_paused';

  // daily_goal_set, daily_goal_reached and level_up are written by the
  // server itself (lib/dailyGoal.ts, lib/gamification.ts), so a closed app or
  // a lost request cannot drop them.
}

/// Fire-and-forget funnel tracking for the mobile app.
///
/// Everything here fails silently by design: telemetry must never interrupt a
/// purchase, and a failed analytics call during checkout would be far more
/// costly than the missing data point.
///
/// Events are queued and flushed in small batches to `/api/v1/analytics`, which
/// authenticates with the same bearer token as every other call. Nothing is
/// sent while logged out - there is no anonymous write path from the app.
class Analytics {
  Analytics(this._client, this._storage);

  final ApiClient _client;
  final AuthLocalStorage _storage;

  final List<Map<String, dynamic>> _queue = [];
  bool _flushing = false;

  static const _maxBatch = 20;

  /// Reported on every event so the iOS funnel is never conflated with web.
  static String get platform {
    if (kIsWeb) return 'web';
    try {
      if (Platform.isIOS) return 'ios';
      if (Platform.isAndroid) return 'android';
    } catch (_) {
      // Platform is unavailable on some targets; fall through.
    }
    return 'web';
  }

  void track(String name, [Map<String, String>? props]) {
    final merged = <String, String>{'platform': platform, ...?props};
    _queue.add({'name': name, 'props': merged});
    unawaited(flush());
  }

  /// Sends whatever is queued. Safe to call at any time.
  ///
  /// There is deliberately no debounce timer here. Event volume is a handful
  /// per session, so batching would save nothing measurable - and a pending
  /// `Future.delayed` is a timer that outlives the widget that created it,
  /// which leaks into widget tests and, worse, keeps work scheduled after the
  /// screen is gone. Because `flush` drains the whole queue, several `track`
  /// calls in the same turn still coalesce into one request.
  Future<void> flush() async {
    if (_queue.isEmpty || _flushing) return;
    _flushing = true;

    try {
      // Logged-out users are not tracked: the endpoint requires a user, and
      // queueing indefinitely would leak events across accounts on this device.
      final token = await _storage.getToken();
      if (token == null || token.isEmpty) {
        _queue.clear();
        return;
      }

      final batch = List<Map<String, dynamic>>.from(_queue.take(_maxBatch));
      _queue.removeRange(0, batch.length);

      await _client.dio.post<dynamic>('/analytics', data: batch);
    } catch (_) {
      // Dropped on purpose. Retrying telemetry is not worth the battery, the
      // bandwidth, or the risk of a retry storm on a flaky connection. This
      // also swallows secure-storage failures, which happen on simulators and
      // must never surface to the user.
    } finally {
      _flushing = false;
    }
  }
}

final analyticsProvider = Provider<Analytics>((ref) {
  return Analytics(
    ref.read(apiClientProvider),
    ref.read(authStorageProvider),
  );
});
