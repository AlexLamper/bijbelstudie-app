import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../auth/present/auth_controller.dart';

/// `POST /api/v1/pro-gift`: the gift was opened or closed, so neither the app
/// nor the website shows it again. Best effort: a failed call only means it is
/// offered once more on a later open.
class ProGiftRepository {
  ProGiftRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<void> markSeen() async {
    try {
      await _apiClient.dio.post('/pro-gift');
    } catch (_) {}
  }
}

final proGiftRepositoryProvider = Provider<ProGiftRepository>((ref) {
  return ProGiftRepository(ref.watch(apiClientProvider));
});
