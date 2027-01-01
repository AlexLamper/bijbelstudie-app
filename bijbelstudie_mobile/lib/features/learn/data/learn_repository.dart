import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/api_client.dart';
import '../../auth/present/auth_controller.dart';
import 'learn_models.dart';
import '../../../i18n/i18n.dart';

/// What the onboarding stored about the reader's bible knowledge
/// (`setup_flow_screen.dart`); it picks the three suggested studies.
const _kExperienceKey = 'onboarding_bible_experience';

class LearnException implements Exception {
  const LearnException(this.message, {this.code});

  final String message;
  final String? code;

  bool get energyEmpty => code == 'ENERGY_EMPTY';

  @override
  String toString() => message;
}

final learnRepositoryProvider = Provider(
  (ref) => LearnRepository(ref.watch(apiClientProvider)),
);

/// The path. Invalidate it after anything that moves the reader along.
final learnStateProvider = FutureProvider.autoDispose<LearnState>(
  (ref) => ref.watch(learnRepositoryProvider).state(),
);

/// Every study that can be chosen; only asked for on the choice screen.
final learnStudiesProvider = FutureProvider.autoDispose<List<LearnStudyCard>>(
  (ref) => ref.watch(learnRepositoryProvider).studies(),
);

class LearnRepository {
  LearnRepository(this._client);

  final ApiClient _client;

  Future<Map<String, dynamic>> _call(
    Future<Response<dynamic>> Function() run,
  ) async {
    try {
      final res = await run();
      return Map<String, dynamic>.from(res.data as Map);
    } on DioException catch (e) {
      final data = e.response?.data;
      if (data is Map && data['error'] is String) {
        throw LearnException(
          data['message'] as String? ?? tr('learn.learn_repository.er-ging-iets-mis'),
          code: data['error'] as String,
        );
      }
      throw LearnException(
        tr('learn.learn_repository.controleer-je-verbinding-en-probeer-het'),
      );
    }
  }

  Future<LearnState> state() async {
    final level = (await SharedPreferences.getInstance()).getString(
      _kExperienceKey,
    );
    return LearnState.fromJson(
      await _call(
        () => _client.dio.get<dynamic>(
          '/learn',
          queryParameters: {'level': ?level},
        ),
      ),
    );
  }

  Future<List<LearnStudyCard>> studies() async {
    final data = await _call(() => _client.dio.get<dynamic>('/learn/studies'));
    return (data['studies'] as List? ?? const [])
        .whereType<Map>()
        .map((m) => LearnStudyCard.fromJson(Map<String, dynamic>.from(m)))
        .where((s) => isBookStudy(s.id))
        .toList();
  }

  Future<void> choose(String studyId) async {
    await _call(
      () => _client.dio.post<dynamic>('/learn', data: {'studyId': studyId}),
    );
  }

  Future<LearnSession> start(String kind, String? studyId, int? ref) async =>
      LearnSession.fromJson(
        await _call(
          () => _client.dio.post<dynamic>(
            '/learn/session',
            data: {'kind': kind, 'studyId': studyId, 'ref': ref},
            // The server collects the questions and the verses first.
            options: Options(receiveTimeout: const Duration(seconds: 40)),
          ),
        ),
      );

  Future<LearnFeedback> answer(
    String sessionId,
    String exerciseId,
    Object answer,
  ) async => LearnFeedback.fromJson(
    await _call(
      () => _client.dio.post<dynamic>(
        '/learn/session/$sessionId/answer',
        data: {'exerciseId': exerciseId, 'answer': answer},
      ),
    ),
  );

  Future<LearnResult> finish(String sessionId) async => LearnResult.fromJson(
    await _call(
      () => _client.dio.post<dynamic>('/learn/session/$sessionId/finish'),
    ),
  );

  Future<void> claimChest(String studyId, int part) async {
    await _call(
      () => _client.dio.post<dynamic>(
        '/learn/chest',
        data: {'studyId': studyId, 'part': part},
      ),
    );
  }
}
