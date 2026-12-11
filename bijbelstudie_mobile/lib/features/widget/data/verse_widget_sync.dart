import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../../dashboard/data/daily_verse_store.dart';
import '../../dashboard/present/widgets/daily_verse_photo.dart';
import '../../progress_tree/domain/verse_scene.dart';
import '../../../core/router/app_router.dart';
import '../../bible/present/bible_providers.dart';
import '../../settings/data/reading_settings.dart';
import '../../study/present/study_pane_controller.dart';
import '../present/widget_setup.dart';

/// Keeps the home-screen widget ("Tekst van de dag") in step with the app.
///
/// The app draws the widget itself with [VerseWidgetCard] - same photo, same
/// layers, same type as the card on Start - and hands the native widget two
/// finished pictures (small and medium). The native side (iOS WidgetKit in
/// `ios/VerseWidget/`, Android `VerseWidgetProvider`) only shows the right one
/// and opens the app on tap. So the widget can never drift from the app's look,
/// and the licensed-text rules stay in Dart: only today's single verse with its
/// reference is rendered, the same as the daily verse card shows.
///
/// The picture is refreshed whenever the app syncs (on open and whenever the
/// daily verse changes), so it shows the newest verse the app has seen.
class VerseWidgetSync {
  VerseWidgetSync(this._ref);

  final Ref _ref;

  /// Shared with the iOS widget extension; must match both targets'
  /// App Groups entitlement.
  static const appGroupId = 'group.com.bijbel-studie.app';
  static const iOSKind = 'VerseWidget';
  static const androidProvider = 'VerseWidgetProvider';

  static const _small = Size(158, 158);
  static const _medium = Size(338, 158);

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  Future<void>? _running;

  Future<void> syncNow() {
    if (!_supported) return Future.value();
    return _running ??= _sync().whenComplete(() => _running = null);
  }

  Future<void> _sync() async {
    try {
      final memory = _ref.read(dailyVerseStoreProvider);
      if (memory.history.isEmpty) return;
      final today = dayKey(DateTime.now());
      final entry = memory.history.firstWhere(
        (e) => e.date == today,
        orElse: () => memory.history.first,
      );
      final photo = dailyVersePhotoAsset(verseSceneKey(DateTime.now()));
      final reference = entry.version.isEmpty
          ? entry.reference
          : '${entry.reference} ${entry.version}';

      await HomeWidget.setAppGroupId(appGroupId);
      for (final (key, size, small) in [
        ('verse_small', _small, true),
        ('verse_medium', _medium, false),
      ]) {
        await HomeWidget.renderFlutterWidget(
          MediaQuery(
            data: const MediaQueryData(),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: SizedBox.fromSize(
                size: size,
                child: VerseWidgetCard(
                  photoAsset: photo,
                  reference: small ? entry.reference : reference,
                  text: entry.text,
                  small: small,
                  // The launcher clips the widget to its own shape.
                  radius: 0,
                ),
              ),
            ),
          ),
          key: key,
          logicalSize: size,
          appGroupId: appGroupId,
        );
      }
      // Where a tap should land: the chapter of today's verse.
      await HomeWidget.saveWidgetData<String>(
        'verse_link',
        'bijbelstudie://read?book=${Uri.encodeComponent(entry.book)}'
            '&chapter=${entry.chapter}&verse=${entry.verse}',
      );
      await HomeWidget.saveWidgetData<String>('verse_day', entry.date);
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

/// Watches the daily verse memory and refreshes the widget when it changes.
/// Read once from the app shell so it lives for the whole session.
final verseWidgetAutoSyncProvider = Provider<void>((ref) {
  ref.listen<DailyVerseMemory>(dailyVerseStoreProvider, (prev, next) {
    final changed = prev == null ||
        prev.history.isEmpty != next.history.isEmpty ||
        (next.history.isNotEmpty &&
            prev.history.isNotEmpty &&
            (prev.history.first.date != next.history.first.date ||
                prev.history.first.text != next.history.first.text));
    if (next.loaded && changed) unawaited(ref.read(verseWidgetSyncProvider).syncNow());
  }, fireImmediately: true);
});

/// A tap on the widget while the app is running opens today's chapter in the
/// reader, like the verse card's own link on Start. (A cold start from the
/// widget opens the app on Start, where the same verse card is.)
final verseWidgetClicksProvider = Provider<void>((ref) {
  if (kIsWeb) return;
  final sub = HomeWidget.widgetClicked.listen((uri) {
    if (uri == null || uri.host != 'read') return;
    final book = uri.queryParameters['book'];
    final chapter = int.tryParse(uri.queryParameters['chapter'] ?? '');
    if (book == null || chapter == null) return;
    final router = ref.read(routerProvider);
    final location = router.routeInformationProvider.value.uri.path;
    // Signed out or still onboarding: leave the user where they are.
    const outside = ['/', '/onboarding', '/login', '/register', '/setup', '/tour'];
    if (outside.contains(location)) return;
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
