import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:dio/dio.dart';
import '../../features/auth/data/auth_local_storage.dart';
import '../../features/bible/domain/copy_policy.dart';
import '../config/app_config.dart';
import 'store_pro_signal.dart';

/// Called when the refresh token is dead and the user has to log in again.
typedef SessionExpiredCallback = void Function();

class ApiClient {
  late final Dio dio;

  /// A second Dio without the auth interceptor. The refresh call must not be
  /// able to trigger its own refresh - that is how you get an infinite loop.
  late final Dio _refreshDio;

  final AuthLocalStorage _storage;

  SessionExpiredCallback? onSessionExpired;

  /// Single-flight guard. A screen that fires five requests at once gets five
  /// 401s; without this they would each start a refresh, and because refresh
  /// tokens rotate, four of those five would present an already-rotated token
  /// and trip the server's replay detection - logging the user out for doing
  /// nothing wrong.
  Future<RefreshResult>? _refreshInFlight;

  static String get baseUrl => AppConfig.effectiveApiBaseUrl;

  static String get _platform {
    if (kIsWeb) return 'web';
    if (Platform.isIOS) return 'ios';
    if (Platform.isAndroid) return 'android';
    return 'unknown';
  }

  ApiClient(this._storage) {
    final options = BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        // What this build can honour. The API only lists and serves a
        // copy-restricted translation to a client that says it respects the
        // limit, because an installed build from before the limit existed
        // cannot be fixed - see features/bible/domain/copy_policy.dart and the
        // website's lib/bibleCopyPolicy.ts. Drop this header and the licensed
        // translations disappear from the picker.
        capabilitiesHeader: copyGuardCapability,
        // Which app this is, so "Laatst actief" in the admin is stamped on
        // every request and not only on a token refresh (lib/clientPlatform.ts).
        'X-Bs-Platform': _platform,
      },
    );

    dio = Dio(options);
    _refreshDio = Dio(options);

    // Every call, the refresh included (often the first request of a launch):
    // tells the server the store already gives Pro, so it never hands this
    // reader the one-time reverse trial. See [StoreProSignal].
    final storePro = InterceptorsWrapper(
      onRequest: (options, handler) {
        if (StoreProSignal.active) options.headers[StoreProSignal.header] = '1';
        handler.next(options);
      },
    );
    dio.interceptors.add(storePro);
    _refreshDio.interceptors.add(storePro);

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Credential endpoints establish a session; they never act on one.
          // Sending a stale bearer token with a login is at best noise, and it
          // is what made the 401 below ambiguous in the first place.
          if (_isPublicAuthCall(options)) return handler.next(options);

          final token = await _storage.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (DioException e, handler) async {
          if (e.response?.statusCode != 401 || _isPublicAuthCall(e.requestOptions)) {
            return handler.next(e);
          }
          // A request that already went round once: its 401 stands.
          if (e.requestOptions.extra[_retriedKey] == true) return handler.next(e);

          // Sent with a token that has since been replaced (another request's
          // refresh landed while this one was in flight): retry with the
          // current one instead of spending the refresh token again.
          final sentWith = _bearerOf(e.requestOptions);
          final current = await _storage.getToken();
          if (current != null && current.isNotEmpty && sentWith != null && current != sentWith) {
            return _retry(e, current, handler);
          }

          RefreshResult result;
          try {
            result = await _refreshAccessToken();
          } on _TransientRefreshFailure {
            // The refresh endpoint itself couldn't be reached, or answered
            // with something other than a definitive rejection (timeout,
            // offline, DNS failure, 5xx). That says nothing about whether the
            // refresh token is still good, so keep the session and just let
            // the original error surface - the next request retries refresh
            // from scratch instead of the device being logged out for being
            // briefly offline.
            return handler.next(e);
          }

          if (result.accessToken == null) {
            await _storage.clear();
            onSessionExpired?.call();
            return handler.next(e);
          }
          return _retry(e, result.accessToken!, handler);
        },
      ),
    );
  }

  static const _retriedKey = 'bs_auth_retried';

  /// Retries the original request exactly once with [token].
  Future<void> _retry(
    DioException e,
    String token,
    ErrorInterceptorHandler handler,
  ) async {
    try {
      final options = e.requestOptions
        ..headers['Authorization'] = 'Bearer $token'
        ..extra[_retriedKey] = true;
      final retried = await dio.fetch(options);
      return handler.resolve(retried);
    } on DioException catch (retryError) {
      return handler.next(retryError);
    }
  }

  static String? _bearerOf(RequestOptions options) {
    final header = options.headers['Authorization'];
    if (header is! String || !header.startsWith('Bearer ')) return null;
    return header.substring('Bearer '.length);
  }

  /// When the access token runs out, as a UTC instant read off its own `exp`
  /// claim. Null when there is no token or it cannot be read (an opaque token,
  /// a malformed one) - the caller then leaves it to the 401 path.
  static DateTime? accessTokenExpiry(String? token) {
    if (token == null) return null;
    final parts = token.split('.');
    if (parts.length != 3) return null;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      final exp = payload is Map ? payload['exp'] : null;
      if (exp is! num) return null;
      return DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000, isUtc: true);
    } catch (_) {
      return null;
    }
  }

  /// Refreshes ahead of time, on launch and whenever the app comes back to the
  /// foreground: when the access token is gone, unreadable or within
  /// [margin] of running out. Each refresh also renews the refresh token's own
  /// lifetime server-side (it rotates into a fresh 400-day one), so a reader
  /// who opens the app now and then is never asked to sign in again.
  ///
  /// Never signs anyone out for a transient failure; a definitive rejection
  /// (401 from `/auth/refresh`) goes through [onSessionExpired] like any other.
  Future<void> refreshIfStale({Duration margin = const Duration(minutes: 3)}) async {
    try {
      final access = await _storage.getToken();
      if (_storage.lastReadFailed) return; // Try again on the next resume.
      final expiry = accessTokenExpiry(access);
      final stale = access == null ||
          access.isEmpty ||
          expiry == null ||
          expiry.isBefore(DateTime.now().toUtc().add(margin));
      if (!stale) return;
      final result = await _refreshAccessToken();
      if (result.accessToken == null && result.definitive) {
        await _storage.clear();
        onSessionExpired?.call();
      }
    } on _TransientRefreshFailure {
      // Offline or the server is having a moment: the next request retries.
    } catch (_) {}
  }

  /// The endpoints that *establish* a session rather than consume one.
  ///
  /// A 401 from any of these means "those credentials are wrong", not "your
  /// session expired", and the difference is not cosmetic. Only `/auth/refresh`
  /// used to be excluded here, so a mistyped password on the login screen fell
  /// straight into the refresh branch below: the client spent the device's
  /// refresh token trying to rescue a session that was never in trouble, and
  /// when that failed - as it does on any device whose last session had already
  /// ended - it wiped secure storage and fired [onSessionExpired], which sends
  /// the router to `/login?expired=1`.
  ///
  /// The visible result was a login that "does nothing": the typed credentials
  /// were discarded along with the screen, and the real message
  /// ("E-mailadres of wachtwoord klopt niet") was replaced by "Je sessie is
  /// verlopen" for a user who had not been signed in at all. It also cost two
  /// requests per attempt, so the server's 10-per-15-minutes login limit was
  /// reached in five tries.
  ///
  /// Registration never showed any of this, which is what made it look like a
  /// login-only bug: `/auth/register` answers 201 or 409, never 401.
  static bool _isPublicAuthCall(RequestOptions options) {
    const publicAuthPaths = [
      '/auth/login',
      '/auth/register',
      '/auth/google',
      '/auth/apple',
      '/auth/refresh',
    ];
    return publicAuthPaths.any(options.path.contains);
  }

  Future<RefreshResult> _refreshAccessToken() {
    return _refreshInFlight ??= _doRefresh().whenComplete(() {
      _refreshInFlight = null;
    });
  }

  Future<RefreshResult> _doRefresh() async {
    final String? refreshToken;
    try {
      refreshToken = await _storage.getRefreshToken();
    } on SecureStorageUnavailable {
      // The Keychain/KeyStore did not answer (a phone still locked after a
      // reboot). The token is still there; try again later.
      throw const _TransientRefreshFailure();
    }
    if (refreshToken == null || refreshToken.isEmpty) {
      // Nothing to refresh with - this is a definitive "log in again", not a
      // transient failure. Not definitive enough to fire on a proactive
      // refresh, though: a signed-out app has nothing to expire.
      return const RefreshResult(null, definitive: false);
    }

    try {
      final response = await _refreshDio.post(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      final data = response.data as Map<String, dynamic>;
      final access = data['accessToken'] as String?;
      final newRefresh = data['refreshToken'] as String?;
      if (access == null || access.isEmpty) {
        // 2xx with a malformed body isn't a rejection either, but there is
        // nothing usable to retry with, so treat it as transient rather than
        // wiping the session on what is most likely a server bug.
        throw const _TransientRefreshFailure();
      }

      // The refresh token first: it is the one that cannot be recovered if the
      // app dies between the two writes (the server has already rotated it).
      if (newRefresh != null && newRefresh.isNotEmpty) {
        await _storage.saveRefreshToken(newRefresh);
      }
      await _storage.saveToken(access);
      return RefreshResult(access);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      // Only a definitive rejection from the refresh endpoint itself means
      // "this refresh token is dead, log in again". Everything else -
      // timeouts, no connection, DNS failure, 5xx - is transient: the device
      // may simply be offline, and logging the user out for that is the
      // exact bug this guards against.
      //
      // Only 401: that is the one status `/auth/refresh` answers a dead or
      // revoked token with. A 403 is not something it ever sends - it is a
      // firewall or bot challenge in front of the server - and used to sign
      // readers out for it.
      if (status == 401) {
        return const RefreshResult(null);
      }
      throw const _TransientRefreshFailure();
    } on _TransientRefreshFailure {
      rethrow;
    } catch (_) {
      // Anything else unexpected (JSON parse failure, etc.) is also treated
      // as transient - never clear credentials on ambiguity.
      throw const _TransientRefreshFailure();
    }
  }
}

/// Outcome of a refresh attempt that reached a definitive answer: either a
/// fresh access token, or `null` meaning the refresh token is confirmed dead
/// (an explicit 401/403 from `/auth/refresh`, or none was stored at all).
class RefreshResult {
  final String? accessToken;

  /// False for "no refresh token stored": a reason to fail the request at
  /// hand, but not to announce an expired session from a proactive refresh.
  final bool definitive;
  const RefreshResult(this.accessToken, {this.definitive = true});
}

/// Thrown when refresh could not reach a definitive answer (network error,
/// timeout, 5xx, malformed response). The caller must not treat this as a
/// reason to sign the user out.
class _TransientRefreshFailure implements Exception {
  const _TransientRefreshFailure();
}
