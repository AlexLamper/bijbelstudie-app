import '../../../core/config/app_config.dart';

/// The public profile page of [userId] on the website. It exists only when
/// its owner switched it on.
String publicProfileUrl(String userId) {
  final base = AppConfig.apiBaseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');
  return '$base/gebruiker/$userId';
}
