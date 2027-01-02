import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../../dashboard/data/daily_verse_store.dart';
import '../../../core/router/app_router.dart';
import '../../bible/present/bible_providers.dart';
import '../../bible/present/read_screen.dart' show pendingVerseAnchorProvider;
import '../../settings/data/reading_settings.dart';
import '../../../i18n/i18n.dart';
import '../../study/present/study_pane_controller.dart';

/// Keeps the home-screen widget ("Tekst van de dag") in step with the app.
///
/// The native widgets (iOS WidgetKit in `ios/VerseWidget/`, Android
/// `VerseWidgetProvider`) fetch the verse of the day themselves, so they work
/// and change daily without the app being opened. All the app hands them is the
/// reader's translation, and a nudge to redraw when the verse or the
/// translation changes.
class VerseWidgetSync {
  VerseWidgetSync(this._ref);

  final Ref _ref;

  /// Shared with the iOS widget extension; must match both targets'
  /// App Groups entitlement.
  static const appGroupId = 'group.com.bijbel-studie.app';
  static const iOSKind = 'VerseWidget';
  static const androidProvider = 'VerseWidgetProvider';

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  Future<void> syncNow() async {
    if (!_supported) return;
    try {
      await HomeWidget.setAppGroupId(appGroupId);
      await HomeWidget.saveWidgetData<String>('app_language', appLocale.code);
      await HomeWidget.saveWidgetData<String>(
        'verse_version',
        _ref.read(readingSettingsProvider).lastVersionId,
      );
      await HomeWidget.updateWidget(iOSName: iOSKind, androidName: androidProvider);
    } catch (e) {
      // A widget that does not refresh is not worth a crash or a message.
      debugPrint('Verse widget sync failed: $e');
    }
  }

  /// Android only: asks the launcher to place the widget. False when the
  /// launcher cannot (then the caller shows the manual steps).
  Future<bool> requestPin() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final supported = await HomeWidget.isRequestPinWidgetSupported() ?? false;
      if (!supported) return false;
      await HomeWidget.requestPinWidget(androidName: androidProvider);
      return true;
    } catch (_) {
      return false;
    }
  }
}

final verseWidgetSyncProvider = Provider<VerseWidgetSync>(VerseWidgetSync.new);

/// Redraws the widget when the daily verse or the reader's translation changes.
/// Read once from the app shell so it lives for the whole session.
final verseWidgetAutoSyncProvider = Provider<void>((ref) {
  void sync() => unawaited(ref.read(verseWidgetSyncProvider).syncNow());
  ref.listen<String>(
    readingSettingsProvider.select((s) => s.lastVersionId),
    (_, _) => sync(),
    fireImmediately: true,
  );
  ref.listen<String?>(
    dailyVerseStoreProvider.select(
      (memory) => memory.history.isEmpty ? null : memory.history.first.text,
    ),
    (_, _) => sync(),
  );
});

/// A tap on the widget while the app is running opens today's chapter in the
/// reader, scrolled to the verse and briefly highlighted, like the verse card's own link on Start. (A cold start from the
/// widget opens the app on Start, where the same verse card is.)
final verseWidgetClicksProvider = Provider<void>((ref) {
  if (kIsWeb) return;
  final sub = HomeWidget.widgetClicked.listen((uri) {
    if (uri == null || uri.host != 'read') return;
    final book = uri.queryParameters['book'];
    final chapter = int.tryParse(uri.queryParameters['chapter'] ?? '');
    if (book == null || chapter == null) return;
    final verse = int.tryParse(uri.queryParameters['verse'] ?? '');
    final router = ref.read(routerProvider);
    final location = router.routeInformationProvider.value.uri.path;
    // Signed out or still onboarding: leave the user where they are.
    const outside = ['/', '/onboarding', '/login', '/register', '/setup', '/tour'];
    if (outside.contains(location)) return;
    // The reader scrolls to this verse and pulses it for a moment once the
    // chapter has rendered (same anchor search results and cross-references use).
    if (verse != null && verse > 0) {
      ref.read(pendingVerseAnchorProvider.notifier).set(verse);
    }
    ref.read(readerLocationProvider.notifier).openChapter(
      versionId: ref.read(readingSettingsProvider).lastVersionId,
      book: book,
      chapter: chapter,
    );
    ref.read(studyPaneProvider.notifier).showReader();
    router.go('/study');
  });
  ref.onDispose(sub.cancel);
});
