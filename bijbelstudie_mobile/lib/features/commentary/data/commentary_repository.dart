import 'package:dio/dio.dart';
import '../../../i18n/content.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/db/content_cache.dart';
import '../../auth/present/auth_controller.dart';
import '../../bible/domain/bible_models.dart';

final commentaryRepositoryProvider = Provider((ref) {
  return CommentaryRepository(ref.watch(apiClientProvider), ref.watch(contentCacheProvider));
});

class CommentaryRepository {
  CommentaryRepository(this._apiClient, this._cache);

  final ApiClient _apiClient;
  final ContentCache? _cache;

  static const _kind = 'commentary';

  Future<List<BibleSource>> getCommentaries() async {
    if (!content.hasCommentaries) return const [];
    final response = await _apiClient.dio.get('/commentaries');
    final data = response.data as Map<String, dynamic>;
    return (data['commentaries'] as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(BibleSource.fromJson)
        .toList();
  }

  Future<List<String>> getBooks(String commentaryId) async {
    try {
      final response = await _apiClient.dio.get('/commentaries/$commentaryId/books');
      final data = response.data as Map<String, dynamic>;
      return (data['books'] as List<dynamic>).map((e) => e.toString()).toList();
    } on DioException catch (e) {
      throw _mapError(e, commentaryId);
    }
  }

  /// One commentary chapter.
  ///
  /// Three shapes come back from the corpus and all are normal:
  ///  - Matthew Henry keys its chapter introduction as verse **0**;
  ///  - Dachsel's entries are HTML fragments (`<ol><li><div class="s9">...`);
  ///  - KingComments keys a *chunk* of verses rather than a verse. `1 Petrus 2`
  ///    arrives as six entries - 1, 3, 9, 13, 18, 22 - while the text inside
  ///    them is written verse by verse, each one opening with its own
  ///    `<p><i><a href="#b60.2.4">1Pt 2:4</a>.</i>`. Taking the keys for the
  ///    verses covered is what used to leave 1Pt 2:4 out of "Ga naar vers".
  /// The renderer handles the markup; see `commentary_format.dart`. Which
  /// verses a payload really covers is `commentary_entries.dart`.
  Future<ChapterContent> getChapter(String commentaryId, String book, int chapter) async {
    final path = '/commentaries/$commentaryId/${Uri.encodeComponent(book)}/$chapter';

    final cached = await _cache?.read(
      kind: _kind,
      sourceId: commentaryId,
      book: book,
      chapter: chapter,
    );

    // A cached preview (`locked`) is never revalidated by ETag: it was served
    // to a free account, and after an upgrade a 304 would keep the paywall
    // on a chapter the reader has just paid for.
    final etag = cached?.payload['locked'] == true ? null : cached?.etag;

    try {
      final response = await _apiClient.dio.get(
        path,
        options: Options(
          headers: etag == null ? null : {'If-None-Match': etag},
          validateStatus: (status) => status != null && status < 400,
        ),
      );

      if (response.statusCode == 304 && cached != null) {
        await _cache?.touchFetchedAt(
          kind: _kind,
          sourceId: commentaryId,
          book: book,
          chapter: chapter,
        );
        return ChapterContent.fromJson(cached.payload, fromCache: true);
      }

      final data = response.data as Map<String, dynamic>;
      await _cache?.write(
        kind: _kind,
        sourceId: commentaryId,
        book: book,
        chapter: chapter,
        payload: data,
        etag: response.headers.value('etag'),
      );
      return ChapterContent.fromJson(data);
    } on DioException catch (e) {
      if (cached != null) return ChapterContent.fromJson(cached.payload, fromCache: true);
      throw _mapError(e, commentaryId);
    }
  }

  Object _mapError(DioException e, String sourceId) {
    if (e.response?.statusCode == 451) return ContentNotLicensedException(sourceId);
    return e;
  }
}
