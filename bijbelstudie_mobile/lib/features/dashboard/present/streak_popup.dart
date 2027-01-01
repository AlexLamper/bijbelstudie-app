import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/preview_config.dart';
import '../../../core/notifications/retention_store.dart';
import '../../auth/present/auth_controller.dart';
import 'dashboard_providers.dart';
import 'streak_detail_sheet.dart';
import 'widgets/streak_ring.dart';
import '../../../i18n/i18n.dart';

/// The streak popup ("Je leesreeks") for a NEW account: shown once, ever, per
/// account, right after setup and before the guide starts - the guide only
/// begins once the popup is closed. Existing readers never get it (no daily
/// popup on Start). The gate is written the moment the popup opens.
class StreakPopupGate {
  const StreakPopupGate._();

  static String _key(String? accountId) => 'streak_popup_day.${accountId ?? 'anon'}';

  /// The device's own calendar day. The server counts Dutch days; the popup
  /// only needs "not twice today" from where the reader is sitting.
  static String dayKey([DateTime? now]) {
    final d = now ?? DateTime.now();
    final m = '${d.month}'.padLeft(2, '0');
    final day = '${d.day}'.padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  static Future<bool> alreadyShown(String? accountId, {DateTime? now, SharedPreferences? prefs}) async {
    try {
      final store = prefs ?? await SharedPreferences.getInstance();
      return store.containsKey(_key(accountId));
    } catch (_) {
      // Unreadable prefs: say "shown", so a broken store never means a popup
      // on every open.
      return true;
    }
  }

  static Future<void> markShown(String? accountId, {DateTime? now, SharedPreferences? prefs}) async {
    try {
      final store = prefs ?? await SharedPreferences.getInstance();
      await store.setString(_key(accountId), dayKey(now));
    } catch (_) {}
  }
}

/// Process-wide: two callers landing at once must not stack two popups.
bool _open = false;

String? _accountId(WidgetRef ref) {
  try {
    return ref.read(authControllerProvider).value?.id;
  } catch (_) {
    return null;
  }
}

/// Opens the popup if this account has never seen it. Completes when it is
/// closed (or straight away when it is not shown).
Future<void> _maybeShow(
  BuildContext context,
  WidgetRef ref, {
  required String dismissLabel,
  bool Function()? stillWanted,
}) async {
  // Design-preview mode renders canned screens for the store screenshots; a
  // sheet over Start would end up in every one of them.
  if (_open || PreviewConfig.enabled) return;
  final accountId = _accountId(ref);
  if (await StreakPopupGate.alreadyShown(accountId)) return;
  if (!context.mounted) return;
  if (stillWanted != null && !stillWanted()) return;

  // Everything the sheet needs from `ref` is read before the first await
  // that follows: the widget behind it may be gone once the sheet closes.
  final cadence = resolveStreakCadence(ref);
  final done = ref.read(retentionStoreProvider.notifier).completionsThisWeek;
  // Starts the request if nothing has yet; the sheet follows it as it lands.
  ref.read(dashboardProvider);

  _open = true;
  try {
    await StreakPopupGate.markShown(accountId);
    if (!context.mounted) return;
    await showStreakPopupSheet(
      context,
      cadence: cadence,
      completionsThisWeek: done,
      dismissLabel: dismissLabel,
    );
  } finally {
    _open = false;
  }
}

/// Right after setup, before the guide: shows the popup (once per account) and
/// completes when the reader closes it, so the caller starts the guide after.
Future<void> showStreakPopupBeforeTour(BuildContext context, WidgetRef ref) {
  return _maybeShow(context, ref, dismissLabel: tr('dashboard.streak_popup.start-de-rondleiding'));
}
