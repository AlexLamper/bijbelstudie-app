import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../../../core/api/api_client.dart';
import '../../auth/present/auth_controller.dart';

/// The Pro price test: which RevenueCat offering this reader sees.
///
/// The server decides (`GET /api/v1/price-test`, lib/priceTest.ts in the
/// website repo): a signed-in reader gets the arm stored on the account - the
/// same arm the website uses - and a guest the arm their RevenueCat id hashes
/// to, which the account adopts on sign-up. The app only asks and obeys; the
/// server also stamps the arm on the funnel events, so nothing else changes.
///
/// Anything that goes wrong (offline, an older server, a timeout) means "no
/// test": the current offering, today's prices. A price test must never be
/// the reason the paywall shows no prices.
@immutable
class PriceTestArm {
  const PriceTestArm({
    this.test,
    this.arm = control,
    this.offering,
    this.running = false,
  });

  static const String control = 'controle';
  static const PriceTestArm none = PriceTestArm();

  final String? test;
  final String arm;

  /// RevenueCat offering id to show; null for the current one.
  final String? offering;
  final bool running;

  factory PriceTestArm.fromJson(Map<String, dynamic> json) {
    final offering = json['offering'];
    return PriceTestArm(
      test: json['test'] is String ? json['test'] as String : null,
      arm: json['arm'] is String ? json['arm'] as String : control,
      offering: offering is String && offering.isNotEmpty ? offering : null,
      running: json['running'] == true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PriceTestArm &&
      other.test == test &&
      other.arm == arm &&
      other.offering == offering &&
      other.running == running;

  @override
  int get hashCode => Object.hash(test, arm, offering, running);
}

/// A seam for tests; the real one asks the server.
abstract class PriceTestSource {
  Future<PriceTestArm> current();

  /// Forget the cached answer (signing in or out changes where the arm comes from).
  ///
  /// [guestSubject]: the RevenueCat id the reader had as a guest, just before
  /// signing in. Sent with the next request, so the new account stores the arm
  /// the guest was shown instead of hashing its own id to another one.
  void reset({String? guestSubject});
}

final priceTestSourceProvider = Provider<PriceTestSource>(
  (ref) => PriceTestRepository(ref.watch(apiClientProvider)),
);

class PriceTestRepository implements PriceTestSource {
  PriceTestRepository(this._api);

  static const Duration _timeout = Duration(seconds: 4);

  final ApiClient _api;
  Future<PriceTestArm>? _pending;
  String? _guestSubject;

  @override
  Future<PriceTestArm> current() => _pending ??= _fetch();

  @override
  void reset({String? guestSubject}) {
    _pending = null;
    _guestSubject = guestSubject;
  }

  Future<PriceTestArm> _fetch() async {
    try {
      String? subject = _guestSubject;
      try {
        if (subject == null && !kIsWeb && await Purchases.isConfigured)
          subject = await Purchases.appUserID;
      } catch (_) {}
      final response = await _api.dio
          .get<Map<String, dynamic>>(
            '/price-test',
            queryParameters: {if (subject != null) 'subject': subject},
          )
          .timeout(_timeout);
      final data = response.data;
      final arm = data == null
          ? PriceTestArm.none
          : PriceTestArm.fromJson(data);
      unawaited(_tagRevenueCat(arm));
      return arm;
    } catch (_) {
      // Not cached: the next paywall asks again.
      _pending = null;
      return PriceTestArm.none;
    }
  }

  /// RevenueCat's own charts can then be split by arm too.
  Future<void> _tagRevenueCat(PriceTestArm arm) async {
    if (kIsWeb || !arm.running || arm.test == null) return;
    try {
      if (!await Purchases.isConfigured) return;
      await Purchases.setAttributes({
        'price_test': arm.test!,
        'price_arm': arm.arm,
      });
    } catch (_) {}
  }
}
