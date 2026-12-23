import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/api_client.dart';
import '../../auth/present/auth_controller.dart';
import '../domain/tree_state.dart';

/// What a write to `/levensboom` came back with.
class ProgressTreeWrite {
  const ProgressTreeWrite.ok(this.tree) : error = null;

  const ProgressTreeWrite.failed(this.error) : tree = null;

  /// The fresh `levensboom` block, on success.
  final Map<String, dynamic>? tree;

  /// On failure: the server's code, `HTTP_<status>` for an answer without a JSON error body, or `NETWORK`
  /// when the host was never reached at all.
  final String? error;

  bool get isOk => tree != null;
}

/// Reads level, XP, streak and badges, and writes the few things the server
/// stores beside them.
///
/// The cached copy renders immediately on a cold start or with no network, and
/// is replaced as soon as the request lands.
class ProgressTreeRepository {
  ProgressTreeRepository(this._apiClient);

  final ApiClient _apiClient;

  static const _cacheKey = 'levensboom.lastState';

  Future<TreeState> fetch() async {
    final response = await _apiClient.dio.get('/gamification');
    final state = TreeState.fromJson(
      (response.data as Map).cast<String, dynamic>(),
    );
    await _cache(state);
    return state;
  }

  /// The last good state, or null. Best-effort: a device with no preferences
  /// plugin simply starts from the network.
  Future<TreeState?> cached() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw == null) return null;
      return TreeState.fromJson(
        (jsonDecode(raw) as Map).cast<String, dynamic>(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> cache(TreeState state) => _cache(state);

  /// Forgets the cached copy. Runs on sign-out, so whoever signs in next -
  /// a different account, or the same address re-created after a deletion -
  /// never opens on the previous reader's level and streak.
  static Future<void> clearCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_cacheKey);
    } catch (_) {
      // Nothing cached, or no preferences plugin: nothing to forget.
    }
  }

  Future<void> _cache(TreeState state) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(state.toJson()));
    } catch (_) {
      // State that cannot be cached still renders; nothing to report.
    }
  }

  /// Marks the celebration as seen and/or writes the two prefs.
  ///
  /// The marker lives on the account rather than on the device, so a level-up
  /// earned on the website is celebrated once here and not again.
  Future<void> markSeen({int? level, bool? reducedMotion, bool? disabled}) async {
    await _apiClient.dio.post(
      '/gamification/seen',
      data: {
        if (level != null) 'level': level,
        if (reducedMotion != null) 'reducedMotion': reducedMotion,
        if (disabled != null) 'disabled': disabled,
      },
    );
  }

  /// Turns the public profile on or off. A refusal comes back as a failure
  /// rather than as an exception.
  Future<ProgressTreeWrite> patchPublicProfile(bool value) async {
    try {
      final response = await _apiClient.dio.patch('/levensboom', data: {'publicProfile': value});
      final data = response.data;
      if (data is Map && data['levensboom'] is Map) {
        return ProgressTreeWrite.ok((data['levensboom'] as Map).cast<String, dynamic>());
      }
      return const ProgressTreeWrite.failed('MALFORMED');
    } on DioException catch (e) {
      final response = e.response;
      // No response at all: connection refused, DNS, timeout. In a debug build
      // that is a local dev server that is not running.
      if (response == null) return const ProgressTreeWrite.failed('NETWORK');
      final data = response.data;
      if (data is Map && data['error'] is String) {
        return ProgressTreeWrite.failed(data['error'] as String);
      }
      // A status without a JSON error body: the HTML not-found page of a
      // deployment that predates this route, an empty 405, a redirect.
      return ProgressTreeWrite.failed('HTTP_${response.statusCode}');
    } catch (_) {
      return const ProgressTreeWrite.failed('NETWORK');
    }
  }
}

final progressTreeRepositoryProvider = Provider<ProgressTreeRepository>((ref) {
  return ProgressTreeRepository(ref.watch(apiClientProvider));
});
