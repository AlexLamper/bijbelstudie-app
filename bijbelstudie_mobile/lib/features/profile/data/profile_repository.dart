import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import '../../auth/present/auth_controller.dart';
import 'profile_model.dart';

final profileRepositoryProvider = Provider((ref) {
  return ProfileRepository(ref.watch(apiClientProvider));
});

class ProfileRepository {
  final ApiClient _apiClient;

  ProfileRepository(this._apiClient);

  Future<ProfileModel> getProfile() async {
    try {
      final response = await _apiClient.dio.get('/me');
      final data = response.data as Map<String, dynamic>;
      return ProfileModel.fromJson(data);
    } on DioException catch (e) {
      throw Exception('Fout bij ophalen profiel: ${e.message}');
    }
  }

  Future<ProfileModel> updateProfile({String? name, ReadingPreferences? preferences}) async {
    final response = await _apiClient.dio.patch(
      '/me',
      data: {
        if (name != null) 'name': name,
        if (preferences != null) 'preferences': preferences.toJson(),
      },
    );
    return ProfileModel.fromJson(response.data as Map<String, dynamic>);
  }

  /// Uploads a new profile photo (`POST /me/avatar`, multipart, field `file`;
  /// jpeg/png/webp, max 2 MB) and returns the refreshed profile.
  ///
  /// The client's default `Content-Type: application/json` would break a
  /// multipart body, so it is overridden here, and the timeouts are raised for
  /// this call only - an upload on a slow mobile connection outlasts the 10/15
  /// second defaults.
  Future<ProfileModel> uploadAvatar(File file) async {
    try {
      final path = file.path.toLowerCase();
      final subtype = path.endsWith('.png')
          ? 'png'
          : path.endsWith('.webp')
              ? 'webp'
              : 'jpeg';
      final form = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          file.path,
          filename: 'avatar.${subtype == 'jpeg' ? 'jpg' : subtype}',
          contentType: DioMediaType('image', subtype),
        ),
      });
      final response = await _apiClient.dio.post(
        '/me/avatar',
        data: form,
        options: Options(
          contentType: 'multipart/form-data',
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),
        ),
      );
      return ProfileModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw AvatarException(_avatarMessage(e, 'Foto uploaden mislukt. Probeer het opnieuw.'));
    }
  }

  /// Removes the uploaded photo (`DELETE /me/avatar`); the server falls back to
  /// the Google picture when the account has one. Returns the refreshed profile.
  Future<ProfileModel> deleteAvatar() async {
    try {
      final response = await _apiClient.dio.delete('/me/avatar');
      return ProfileModel.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw AvatarException(_avatarMessage(e, 'Foto verwijderen mislukt. Probeer het opnieuw.'));
    }
  }

  String _avatarMessage(DioException e, String fallback) {
    switch (e.response?.statusCode) {
      case 413:
        return 'Deze foto is te groot (maximaal 2 MB).';
      case 400:
      case 415:
      case 422:
        return 'Dit bestandstype wordt niet ondersteund. Kies een JPEG-, PNG- of WebP-foto.';
    }
    return fallback;
  }

  /// Forces the server to reconcile Pro with RevenueCat and returns the
  /// resulting flag.
  ///
  /// RevenueCat does not re-send a webhook for an already-owned purchase or a
  /// restore, so without this call Pro can stay locked on the server forever
  /// while the app's local CustomerInfo insists it is active. Returns null if
  /// the endpoint is unreachable, so callers can fall back to re-reading /me.
  Future<bool?> syncPremium() async {
    try {
      final response = await _apiClient.dio.post('/sync-premium');
      final data = response.data as Map<String, dynamic>;
      return data['isPro'] as bool? ?? false;
    } catch (_) {
      return null;
    }
  }

  /// Apple guideline 5.1.1(v): account deletion has to complete in-app.
  Future<void> deleteAccount() async {
    await _apiClient.dio.delete('/account', data: {'confirm': 'VERWIJDER'});
  }
}

/// A failed photo upload or removal; [message] is Dutch and ready to show.
class AvatarException implements Exception {
  const AvatarException(this.message);

  final String message;

  @override
  String toString() => message;
}
