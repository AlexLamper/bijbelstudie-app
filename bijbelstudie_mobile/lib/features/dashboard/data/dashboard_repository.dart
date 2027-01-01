import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../auth/present/auth_controller.dart';
import '../../progress_tree/domain/tree_state.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../present/dashboard_providers.dart';
import 'daily_verse_store.dart';
import 'dashboard_models.dart';
import '../../../i18n/i18n.dart';

final dashboardRepositoryProvider = Provider((ref) {
  return DashboardRepository(
    ref.watch(apiClientProvider),
    // Read lazily inside the callback, so this provider does not depend on
    // the level state - the dashboard has to work whether or not anything is watching it.
    onXp: (xp) => ref.read(treeAnimationEventProvider.notifier).push(xp),
    onStreak: (echo) => ref.read(streakEchoProvider.notifier).push(echo),
  );
});

/// Where a write endpoint's streak lands. See [StreakEcho].
typedef StreakSink = void Function(StreakEcho? echo);

class DashboardRepository {
  DashboardRepository(this._apiClient, {XpSink? onXp, StreakSink? onStreak})
    : _onXp = onXp,
      _onStreak = onStreak;

  final ApiClient _apiClient;

  /// Forwards the `xp` a call earned to the reader's level state, so the XP bar
  /// moves without a second request. See [XpSink].
  ///
  /// Private on purpose: `preview_data.dart` and the widget tests `implements`
  /// this class, and a public field would oblige every one of those fakes to
  /// declare a member they have no use for.
  final XpSink? _onXp;

  /// Forwards the streak a write endpoint reported to the Start tab's header,
  /// so it does not keep showing the number from before this call. Private for
  /// the same reason as [_onXp].
  final StreakSink? _onStreak;

  /// One request for the whole tab. The website makes six; on a phone that is
  /// six round trips before anything renders.
  ///
  /// [version] is the translation the reader is in; the verse of the day comes
  /// back in it (with its licence notice), or in the Statenvertaling when that
  /// translation lacks the verse. Without it the server answers in the
  /// Statenvertaling, as it always did.
  Future<DashboardData> getDashboard({String? version}) async {
    try {
      final response = await _apiClient.dio.get(
        '/dashboard',
        queryParameters: {if (version != null && version.isNotEmpty) 'version': version},
      );
      return DashboardData.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw Exception(tr('dashboard.dashboard_repository.fout-bij-ophalen-dashboard', {'message': e.message}));
    }
  }

  /// Records the open chapter and, server-side, marks it read and logs a
  /// reading session. Failures are swallowed: losing a progress ping must
  /// never block the reader.
  Future<void> recordRead({
    required String book,
    required int chapter,
    required String version,
    String? commentary,
    // False where the caller already pays for this reading (a lesson): the
    // chapter is still marked read, but no chapter XP is granted.
    bool? awardXp,
  }) async {
    try {
      final response = await _apiClient.dio.post(
        '/last-read',
        data: {
          'book': book,
          'chapter': chapter,
          'version': version,
          if (commentary != null) 'commentary': commentary,
          if (awardXp != null) 'awardXp': awardXp,
          // Never tick the chapter in a "Bijbel in een jaar" plan (a removed
          // feature) - the server still auto-ticks for builds that omit this.
          'planTick': false,
        },
      );
      // Null on a chapter already marked read, which is the common case.
      _onXp?.call((response.data as Map?)?['xp']);
      // Reading a chapter advances the streak server-side now, so the header
      // has to hear about it: the Start tab may well be served from the cached
      // payload written before this read.
      _onStreak?.call(StreakEcho.fromJson(response.data));
    } catch (_) {
      // best effort
    }
  }

  /// The server's copy of where the reader was, across every device.
  ///
  /// The same document `recordRead` writes. Returns null when it cannot be had
  /// - offline, signed out, or nothing recorded yet - which the caller treats
  /// as "the server has nothing to say", never as "start at Genesis 1".
  Future<LastRead?> getLastRead() async {
    try {
      final response = await _apiClient.dio.get('/last-read');
      final data = response.data as Map<String, dynamic>?;
      return LastRead.fromJson(data?['lastReadChapter'] as Map<String, dynamic>?);
    } catch (_) {
      return null;
    }
  }

  /// Advances the daily streak, once per calendar day.
  ///
  /// The server owns every rule here: it bumps at most once per Dutch calendar
  /// day, spends banked freezes to bridge missed days (every account, not just
  /// Pro), hands out a freeze on every seventh day, and re-evaluates the
  /// badges. Returns null when the call did not go through, which the caller
  /// treats as "no celebration", never as "streak lost".
  ///
  /// Reading a chapter does this too, server-side, inside `POST /last-read` -
  /// this call is for a finished lesson, which is not a chapter read.
  Future<StreakResult?> bumpStreak() async {
    try {
      final response = await _apiClient.dio.post('/streak');
      final data = response.data as Map<String, dynamic>;
      _onXp?.call(data['xp']);
      _onStreak?.call(StreakEcho.fromJson(data));
      return StreakResult.fromJson(data);
    } catch (_) {
      return null;
    }
  }

  /// The shared verse-of-the-day archive, newest day first.
  ///
  /// `GET /daytext` only ever serves today, so the archive behind "Voorgaande
  /// dagen" is kept server-side: every day the feed is fetched is filed there
  /// once, for everyone. Without it the device copy starts empty on a new
  /// install and fills one day at a time.
  ///
  /// Returns an empty list on any failure - the archive is a nicety, and the
  /// device's own copy still stands.
  Future<List<DailyVerseEntry>> getDayTextHistory({int limit = 60}) async {
    try {
      final response = await _apiClient.dio.get(
        '/daytext/history',
        queryParameters: {'limit': limit},
      );
      final body = response.data;
      final entries = body is Map<String, dynamic> ? body['entries'] : body;
      if (entries is! List) return const [];
      return entries
          .whereType<Map<String, dynamic>>()
          .map(_entryFromJson)
          .whereType<DailyVerseEntry>()
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  /// One archive row. Routed through [DailyVerse.fromJson] so the English book
  /// names the feed uses are normalised exactly once, the same way today's
  /// verse is.
  static DailyVerseEntry? _entryFromJson(Map<String, dynamic> json) {
    final date = json['date'] as String?;
    final verse = DailyVerse.fromJson(json);
    if (date == null || date.isEmpty || verse == null) return null;
    final version = verse.version;
    return DailyVerseEntry(
      date: date,
      text: verse.text,
      reference: verse.reference,
      book: verse.book,
      chapter: verse.chapter,
      verse: verse.verse,
      // The server names the translation in full ("Statenvertaling"); the
      // archive prints the abbreviation after the reference.
      version: version == null || version.isEmpty
          ? ''
          : versionAbbreviation(version.toLowerCase()),
    );
  }

  /// Today's verse on its own, in [version] when given - what the card asks
  /// for when the reader's translation changed after `/dashboard` answered.
  /// Public and cached per translation on the CDN.
  Future<DailyVerse?> getDailyVerse({String? version}) async {
    try {
      final response = await _apiClient.dio.get(
        '/daytext',
        queryParameters: {if (version != null && version.isNotEmpty) 'version': version},
      );
      return DailyVerse.fromJson(response.data as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }
}

/// What `POST /streak` answers with.
class StreakResult {
  const StreakResult({
    required this.streak,
    required this.freezes,
    required this.newBadges,
  });

  final int streak;
  final int freezes;

  /// Badge ids that were not on the account before this call.
  final List<String> newBadges;

  factory StreakResult.fromJson(Map<String, dynamic> json) {
    final xp = json['xp'] as Map<String, dynamic>?;
    return StreakResult(
      streak: (json['streak'] as num?)?.toInt() ?? 0,
      freezes: (json['freezes'] as num?)?.toInt() ?? 0,
      newBadges: (xp?['newBadges'] as List? ?? const [])
          .map((b) => b as String)
          .toList(growable: false),
    );
  }
}
