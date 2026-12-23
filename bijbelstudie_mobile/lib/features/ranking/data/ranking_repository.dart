import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../auth/present/auth_controller.dart';
import '../domain/ranking.dart';

final rankingRepositoryProvider = Provider((ref) {
  return RankingRepository(ref.watch(apiClientProvider));
});

class RankingRepository {
  RankingRepository(this._apiClient);

  final ApiClient _apiClient;

  /// Null when the server does not know the ranking yet (404).
  Future<Ranking?> get(RankingPeriod period) async {
    try {
      final response = await _apiClient.dio.get(
        '/ranking',
        queryParameters: {'period': period.query},
      );
      return Ranking.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<void> setParticipating(bool participate) async {
    await _apiClient.dio.patch('/ranking', data: {'participate': participate});
  }
}
