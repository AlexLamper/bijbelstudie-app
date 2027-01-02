import 'package:flutter/foundation.dart';
import '../../../i18n/i18n.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Token storage. On iOS this is the Keychain, which is what App Review
/// expects for anything that grants account access.
///
/// Two tokens, not one: a short-lived access token that is sent with every
/// request, and a long-lived opaque refresh token (400 days, renewed on every
/// use, so an app that is opened now and then stays signed in for good) that
/// is sent to exactly one endpoint. A single long-lived token would be a
/// password that never expires and cannot be revoked from the server.
///
/// A read that FAILS is not a read that found nothing. The Keychain refuses
/// reads while an iPhone is still locked after a reboot, and iOS "prewarms"
/// apps in the background exactly then; Android's KeyStore can be briefly
/// unavailable too. This class used to answer such a failure with null and
/// then delete the entry - which signed the reader out for good, the most
/// likely reason behind "my session keeps expiring". Now a failed read keeps
/// the entry, says so ([lastReadFailed]), and the next read tries again.
class AuthLocalStorage {
  final FlutterSecureStorage _storage;

  AuthLocalStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  /// Every language has its own server and accounts, so its own tokens.
  static String get _suffix => appLocale == AppLocale.nl ? '' : '.${appLocale.code}';
  static String get _tokenKey => 'jwt_token$_suffix';
  static String get _refreshKey => 'refresh_token$_suffix';

  /// The access token, remembered after the first read.
  ///
  /// Every request goes through the bearer interceptor, and every one of those
  /// used to cost a Keychain/KeyStore round trip - a platform-channel call that
  /// is serialised with every other one. Opening the Start tab fires eight or
  /// nine requests at once, so the reads alone delayed the *start* of every
  /// request behind the platform thread. The token is already held in memory by
  /// Dio for the duration of each request; keeping one copy here changes what
  /// it costs, not who can reach it.
  ///
  /// Writes and deletions go through this class, so the copy cannot go stale:
  /// [_tokenLoaded] is only true while [_token] is known to match storage.
  String? _token;
  bool _tokenLoaded = false;

  Future<void> saveToken(String token) async {
    _token = token;
    _tokenLoaded = true;
    await _storage.write(key: _tokenKey, value: token);
  }

  /// True when the last read of either token could not be completed (as
  /// opposed to finding no token). A session is assumed to exist then: an
  /// entry that is absent reads as null without an error, so only a stored
  /// one can fail to read.
  bool get lastReadFailed => _lastReadFailed;
  bool _lastReadFailed = false;

  /// The access token, or null when there is none - or when it could not be
  /// read right now ([lastReadFailed]); that answer is not remembered, so the
  /// next call reads again.
  Future<String?> getToken() async {
    if (_tokenLoaded) return _token;
    try {
      final value = await _read(_tokenKey);
      _token = value;
      _tokenLoaded = true;
      return value;
    } on SecureStorageUnavailable {
      return null;
    }
  }

  Future<void> deleteToken() async {
    _token = null;
    _tokenLoaded = true;
    await _storage.delete(key: _tokenKey);
  }

  Future<void> saveRefreshToken(String token) async {
    await _storage.write(key: _refreshKey, value: token);
  }

  /// The refresh token, or null when none is stored.
  ///
  /// Throws [SecureStorageUnavailable] when it could not be read: the caller
  /// must treat that as "try again later", never as "signed out".
  Future<String?> getRefreshToken() => _read(_refreshKey);

  /// A read that answers "a token" or "no token", or throws
  /// [SecureStorageUnavailable] - never hangs.
  ///
  /// The Keychain/KeyStore is not a plain file. A device still locked after
  /// boot (iOS prewarming launches apps then), a KeyStore that is briefly
  /// busy, or a platform channel that does not answer all make `read` throw or
  /// stall. Each is retried a couple of times, and the entry is NEVER deleted
  /// on failure: deleting it is what used to turn a locked phone into a
  /// signed-out reader. The deadline keeps a channel that never answers from
  /// holding up the splash screen.
  Future<String?> _read(String key) async {
    Object? lastError;
    for (var attempt = 0; attempt < 3; attempt++) {
      if (attempt > 0) await Future<void>.delayed(Duration(milliseconds: 250 * attempt));
      try {
        final value = await _storage.read(key: key).timeout(const Duration(seconds: 4));
        _lastReadFailed = false;
        return value;
      } catch (e) {
        lastError = e;
      }
    }
    debugPrint('[AuthLocalStorage] read of $key failed: $lastError');
    _lastReadFailed = true;
    throw SecureStorageUnavailable(lastError);
  }

  Future<void> deleteRefreshToken() async {
    await _storage.delete(key: _refreshKey);
  }

  Future<void> clear() async {
    await deleteToken();
    await deleteRefreshToken();
  }
}

/// The secure store could not be read right now. Not the same as "no token":
/// the caller keeps the session and tries again later.
class SecureStorageUnavailable implements Exception {
  const SecureStorageUnavailable(this.cause);

  final Object? cause;

  @override
  String toString() => 'SecureStorageUnavailable($cause)';
}
