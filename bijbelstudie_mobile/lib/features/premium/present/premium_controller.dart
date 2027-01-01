import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import '../domain/trial_offer.dart';
import '../data/trial_reminder.dart';
import '../../../core/analytics/analytics.dart';
import '../../../core/config/revenuecat_config.dart';
import '../../bible/present/bible_providers.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/present/profile_provider.dart';
import '../data/price_test.dart';
import '../data/purchase_service.dart';
import '../domain/store_copy.dart';
import '../../../core/api/store_pro_signal.dart';

// ─── State ────────────────────────────────────────────────────────────────────

enum PurchaseStatus { idle, loading, success, error }

/// Whether the paywall has real store prices to show.
///
/// Split out from [PurchaseStatus], which is about a purchase in flight. The
/// prices load once when the paywall is first reached and can fail on their
/// own - no API key in the build, products not approved in App Store Connect,
/// no offering marked current, a simulator with no StoreKit - and every one of
/// those used to render as a bare `-` with nothing else said.
enum PriceStatus { loading, ready, unavailable }

class PremiumState {
  const PremiumState({
    this.status = PurchaseStatus.idle,
    this.packages = const [],
    this.customerInfo,
    this.errorMessage,
    this.priceStatus = PriceStatus.loading,
    this.priceError,
    this.weeklyProduct,
    this.yearlyProduct,
    this.priceDiagnostics,
    this.weeklyTrial,
  });

  final PurchaseStatus status;
  final List<Package> packages;
  final CustomerInfo? customerInfo;
  final String? errorMessage;

  final PriceStatus priceStatus;

  /// Why the prices are missing, in Dutch and safe to show. Null unless
  /// [priceStatus] is [PriceStatus.unavailable].
  final String? priceError;

  /// The two products the paywall renders, resolved from the current offering
  /// or, failing that, looked up by product id.
  final StoreProduct? weeklyProduct;
  final StoreProduct? yearlyProduct;

  /// What the store actually answered, in plain technical terms.
  ///
  /// Everything that can still break here is configuration - a key missing
  /// from the build, an offering with no packages, product ids that do not
  /// match App Store Connect - and none of it is distinguishable from the
  /// others once it has been flattened into "prijzen konden niet worden
  /// geladen". This says which, so the fix is findable without a debugger
  /// attached to a TestFlight build.
  final String? priceDiagnostics;

  /// The free trial the weekly plan will start with for *this* reader, or null:
  /// no trial configured in the store, or the account already used it. The
  /// paywall only says "gratis" when this is set. Since Dec 2026 the trial
  /// sits on the weekly plan (7 days, then € 4,99 a week); yearly has none.
  final TrialOffer? weeklyTrial;

  bool get isPro =>
      customerInfo?.entitlements.active.containsKey(kRcProEntitlement) ??
      false;

  PremiumState copyWith({
    PurchaseStatus? status,
    List<Package>? packages,
    CustomerInfo? customerInfo,
    String? errorMessage,
  }) {
    return PremiumState(
      status: status ?? this.status,
      packages: packages ?? this.packages,
      customerInfo: customerInfo ?? this.customerInfo,
      errorMessage: errorMessage ?? this.errorMessage,
      priceStatus: priceStatus,
      priceError: priceError,
      weeklyProduct: weeklyProduct,
      yearlyProduct: yearlyProduct,
      priceDiagnostics: priceDiagnostics,
      weeklyTrial: weeklyTrial,
    );
  }

  /// Prices replace themselves wholesale rather than merging: a reload that
  /// found nothing must clear what a previous one found, or the paywall keeps
  /// quoting a price the store no longer offers.
  PremiumState withPrices({
    required PriceStatus priceStatus,
    String? priceError,
    List<Package> packages = const [],
    StoreProduct? weeklyProduct,
    StoreProduct? yearlyProduct,
    CustomerInfo? customerInfo,
    String? priceDiagnostics,
    TrialOffer? weeklyTrial,
  }) {
    return PremiumState(
      status: status,
      errorMessage: errorMessage,
      packages: packages,
      customerInfo: customerInfo ?? this.customerInfo,
      priceStatus: priceStatus,
      priceError: priceError,
      weeklyProduct: weeklyProduct,
      yearlyProduct: yearlyProduct,
      priceDiagnostics: priceDiagnostics,
      weeklyTrial: weeklyTrial,
    );
  }
}

// ─── Provider (Riverpod 3.x Notifier API) ────────────────────────────────────

final premiumControllerProvider =
    NotifierProvider<PremiumController, PremiumState>(PremiumController.new);

// ─── Controller ───────────────────────────────────────────────────────────────

class PremiumController extends Notifier<PremiumState> {
  void _log(String message) {
    assert(() {
      // ignore: avoid_print
      print('[RevenueCat][PremiumController] $message');
      return true;
    }());
  }

  @override
  PremiumState build() {
    // Mirror the store's answer for the API client (X-Bs-Store-Pro), so the
    // server never starts the reverse trial on a store subscriber or store
    // trial it has not heard about yet.
    listenSelf((_, next) => StoreProSignal.active = next.isPro);
    // Deferred to a microtask on purpose, and this is the whole reason the
    // paywall showed nothing.
    //
    // `loadPrices()` is async, so calling it here runs its body synchronously
    // up to the first `await` - and its first act is to read `state`. Reading
    // a synchronous Notifier's state inside `build()`, before `build` has
    // returned, throws "Tried to read the state of an uninitialized provider".
    // The future was unawaited, so that throw surfaced nowhere: the provider
    // simply kept its initial value, `PriceStatus.loading`, for the rest of
    // the app's life. The paywall rendered "..." with a disabled buy button,
    // the price notice never appeared (it only shows on `unavailable`) and the
    // retry never fired. A microtask runs after `build` returns, by which time
    // the state exists.
    Future.microtask(loadPrices);
    return const PremiumState();
  }

  PurchaseService get _svc => ref.read(purchaseServiceProvider);

  /// The load in flight, so re-entering the paywall while the store is still
  /// answering joins that attempt instead of starting a second one.
  Future<void>? _inFlight;

  /// Fetches the prices the paywall renders.
  ///
  /// Public and re-runnable: this provider is not autoDispose, so `build` runs
  /// once for the whole app run. A single failed attempt - the app opened on a
  /// dead network, the store not yet reachable at launch - used to mean the
  /// paywall showed `-` until the app was killed and relaunched, with no way to
  /// try again. The paywall calls this on entry and from its retry button.
  Future<void> loadPrices() {
    return _inFlight ??= _load().whenComplete(() => _inFlight = null);
  }

  Future<void> _load() async {
    final keySource = RevenueCatConfig.sdkKeySource();

    if (kIsWeb) {
      state = state.withPrices(
        priceStatus: PriceStatus.unavailable,
        priceError: 'Aankopen zijn niet beschikbaar in de webversie.',
        priceDiagnostics: _diagnostics(keySource: keySource, configured: false),
      );
      return;
    }

    // The SDK is configured in main.dart and only when a key was supplied. No
    // key means no store connection at all, and every call below would throw
    // an opaque platform error - so say what is actually wrong instead.
    if (RevenueCatConfig.sdkPublicApiKey().isEmpty) {
      _log('No RevenueCat SDK key in this build ($keySource).');
      state = state.withPrices(
        priceStatus: PriceStatus.unavailable,
        priceError:
            'Deze build bevat geen winkelconfiguratie, dus prijzen kunnen niet '
            'worden opgehaald.',
        priceDiagnostics: _diagnostics(
          keySource: keySource,
          configured: false,
          extra:
              'Geen RevenueCat SDK-sleutel in deze build. Bouw met '
              '--dart-define=REVENUECAT_APPLE_KEY=appl_xxx, of gebruik een '
              'TestFlight-build.',
        ),
      );
      return;
    }

    // Keeps whatever is already on screen while the store is re-asked, so a
    // retry does not blank out prices that are still perfectly valid.
    state = state.withPrices(
      priceStatus: PriceStatus.loading,
      packages: state.packages,
      weeklyProduct: state.weeklyProduct,
      yearlyProduct: state.yearlyProduct,
    );

    // Each stage below is fenced off from the next. The three store calls fail
    // for unrelated reasons, and one of them failing must not throw away what
    // the others already answered - one `try` around all three meant a hiccup
    // in `getCustomerInfo`, which has nothing to do with pricing, discarded
    // prices that had just been fetched successfully.
    final configured = await RevenueCatConfig.ensureConfigured();
    String? rawError;

    var packages = const <Package>[];
    String? offeringId;
    var offeringCount = 0;
    var offeringRead = false;

    if (configured) {
      // The price test picks the offering (price_test.dart). Any failure there
      // is "no test", never "no prices".
      String? testOffering;
      try {
        testOffering = (await ref.read(priceTestSourceProvider).current()).offering;
      } catch (e) {
        _log('Price test unavailable: $e');
      }
      try {
        final snapshot = await _svc.getOfferingSnapshot(offeringId: testOffering);
        packages = snapshot.packages;
        offeringId = snapshot.currentOfferingId;
        offeringCount = snapshot.offeringCount;
        offeringRead = true;
      } catch (e) {
        rawError = '$e';
        _log('Offerings lookup failed: $e');
      }
    } else {
      _log('RevenueCat SDK is not configured; skipping store calls.');
    }

    var weekly = _svc.findWeeklyPackage(packages)?.storeProduct;
    var yearly = _svc.findYearlyPackage(packages)?.storeProduct;

    // The offering is the usual source, but it is also the usual thing to be
    // misconfigured. Falling back to a direct product lookup means a missing
    // or empty "current" offering costs the packaging, not the prices.
    int? productsReturned;
    if (configured && (weekly == null || yearly == null)) {
      _log('Offering incomplete (weekly=${weekly != null}, yearly=${yearly != null}); '
          'falling back to a direct product lookup.');
      try {
        final direct = await _svc.getProductsById(kRcProductIds);
        productsReturned = direct.length;
        weekly ??= direct[kRcWeeklyProductId];
        yearly ??= direct[kRcYearlyProductId];
      } catch (e) {
        rawError ??= '$e';
        _log('Product lookup failed: $e');
      }
    }

    // Last, and deliberately unable to affect the prices: this only refreshes
    // the entitlement. A null result leaves the previously known CustomerInfo
    // in place rather than pretending the subscription went away.
    CustomerInfo? info;
    if (configured) {
      try {
        info = await _svc.getCustomerInfo();
      } catch (e) {
        _log('CustomerInfo failed; keeping the prices we have: $e');
      }
    }

    // Both, not either. "Ready" with one product missing rendered a silent
    // "-" on the other tile with no notice and nothing to retry.
    final ready = weekly != null && yearly != null;
    final diagnostics = _diagnostics(
      keySource: keySource,
      configured: configured,
      offeringRead: offeringRead,
      offeringId: offeringId,
      offeringCount: offeringCount,
      packages: packages,
      productsReturned: productsReturned,
      weekly: weekly,
      yearly: yearly,
      rawError: rawError,
    );

    // The CustomerInfo from this load, else the one already known: with
    // neither, an iOS "unknown" eligibility (a fresh install has no receipt
    // yet) counted as "bought before" and the 7-day trial never showed.
    final weeklyTrial = weekly == null ? null : await _svc.trialFor(weekly, info ?? state.customerInfo);

    if (!ref.mounted) return;
    state = state.withPrices(
      priceStatus: ready ? PriceStatus.ready : PriceStatus.unavailable,
      priceError: ready
          ? null
          : _priceError(
              configured: configured,
              partial: weekly != null || yearly != null,
              failed: rawError != null,
            ),
      packages: packages,
      weeklyProduct: weekly,
      yearlyProduct: yearly,
      customerInfo: info,
      priceDiagnostics: diagnostics,
      weeklyTrial: weeklyTrial,
    );
    _log(
      'Prices: weekly=${weekly?.priceString ?? '(none)'} '
      'yearly=${yearly?.priceString ?? '(none)'} '
      'from ${packages.length} package(s); configured=$configured',
    );
  }

  /// The customer-facing sentence: calm, Dutch, and never jargon. The detail
  /// lives in [_diagnostics], behind the "Details" expander.
  String _priceError({
    required bool configured,
    required bool partial,
    required bool failed,
  }) {
    if (!configured) {
      return 'De verbinding met ${StoreCopy.storeInSentence} kon niet worden opgezet. Sluit de '
          'app helemaal af en open hem opnieuw.';
    }
    if (failed) {
      return 'Prijzen konden niet worden geladen. Controleer je verbinding en '
          'probeer het opnieuw.';
    }
    if (partial) {
      return 'Eén van de twee abonnementen kwam niet terug uit ${StoreCopy.storeInSentence}. '
          'Het andere kun je gewoon nemen.';
    }
    return '${StoreCopy.isPlay ? 'Google Play' : 'De App Store'} gaf geen abonnementen terug. Controleer of de '
        'producten actief en goedgekeurd zijn.';
  }

  /// The technical block behind "Details" on the paywall.
  ///
  /// Everything that can still break here is store configuration that only the
  /// account holder can see, and none of it is distinguishable from the others
  /// once flattened into "prijzen konden niet worden geladen". So this reports,
  /// in the order someone debugging it needs: which key the build carries,
  /// whether the SDK came up at all, what the RevenueCat dashboard answered,
  /// which product ids were asked of the store, how many came back, which
  /// prices resolved, and the raw error if one was thrown.
  String _diagnostics({
    required String keySource,
    required bool configured,
    bool offeringRead = false,
    String? offeringId,
    int offeringCount = 0,
    List<Package> packages = const [],
    int? productsReturned,
    StoreProduct? weekly,
    StoreProduct? yearly,
    String? rawError,
    String? extra,
  }) {
    // i18n-off: diagnostics, for the developer.
    final lines = <String>[
      'Sleutelbron: $keySource',
      'SDK geconfigureerd: ${configured ? 'ja' : 'nee'}',
    ];

    if (!offeringRead) {
      lines.add('Huidig aanbod: niet opgehaald');
    } else if (offeringId == null) {
      lines.add(
        'Huidig aanbod: geen ("current" niet ingesteld) · '
        '$offeringCount aanbod/aanbiedingen in het project',
      );
    } else {
      final ids = packages.map((p) => p.identifier).join(', ');
      lines.add(
        'Huidig aanbod: "$offeringId" · ${packages.length} pakket(ten)'
        '${ids.isEmpty ? '' : ' [$ids]'}',
      );
    }

    lines.add('Gevraagde product-ids: ${kRcProductIds.join(', ')}');
    lines.add(
      productsReturned == null
          ? 'Producten van de store: niet apart opgevraagd'
          : 'Producten van de store: $productsReturned van ${kRcProductIds.length}',
    );
    lines.add(
      'Prijzen: jaar=${yearly?.priceString ?? '(geen)'} · '
      'week=${weekly?.priceString ?? '(geen)'}',
    );
    lines.add('Fout: ${rawError ?? 'geen'}');
    if (extra != null) lines.add(extra);
    return lines.join('\n');
    // i18n-on
  }

  Future<void> purchaseWeekly() => _purchase(kRcWeeklyProductId);
  Future<void> purchaseYearly() => _purchase(kRcYearlyProductId);

  /// Reported on every purchase event so the App Store funnel can be read
  /// separately from the web one.
  String _intervalOf(String productId) =>
      productId == kRcYearlyProductId ? 'annual' : 'weekly';

  Future<void> _purchase(String productId) async {
    _log('Purchase requested for product="$productId"');
    final interval = _intervalOf(productId);
    final analytics = ref.read(analyticsProvider);
    // Only the weekly plan carries the trial; see PremiumState.weeklyTrial.
    final trial = productId == kRcWeeklyProductId ? state.weeklyTrial : null;
    final trialFlag = trial != null ? 'yes' : 'no';
    analytics.track(AnalyticsEvents.checkoutStarted, {'interval': interval, 'trial': trialFlag});
    final package = productId == kRcWeeklyProductId
        ? _svc.findWeeklyPackage(state.packages)
        : _svc.findYearlyPackage(state.packages);
    state = state.copyWith(status: PurchaseStatus.loading);
    try {
      final info = package != null
          ? await _svc.purchasePackage(package)
          : await _svc.purchaseByProductId(productId);
      // Stay on `loading` until the server agrees: content is gated on the
      // server profile, so announcing Pro before that is a promise the app
      // cannot keep yet.
      state = state.copyWith(customerInfo: info);
      _log(
        'Purchase success. Active entitlements: ${info.entitlements.active.keys.join(', ')}',
      );
      analytics.track(AnalyticsEvents.checkoutCompleted, {'interval': interval, 'trial': trialFlag});
      if (trial != null) {
        analytics.track(AnalyticsEvents.trialStarted, {'interval': interval});
        // A reminder before the first charge is part of the trial's promise
        // on the paywall ("Dag 5: we sturen je een herinnering"). Best-effort:
        // a refused notification permission must not touch the purchase.
        unawaited(ref.read(trialReminderProvider).schedule(trial).catchError((_) {}));
      }
      final serverPro = await _syncServerPremium();
      _settleAfterStoreSuccess(info, serverPro);
    } on PlatformException catch (e) {
      final code = PurchasesErrorHelper.getErrorCode(e);
      if (code == PurchasesErrorCode.purchaseCancelledError) {
        state = state.copyWith(status: PurchaseStatus.idle);
        _log('Purchase cancelled by user.');
        analytics.track(AnalyticsEvents.purchaseCancelled, {'interval': interval});
        return;
      }
      state = state.copyWith(
        status: PurchaseStatus.error,
        errorMessage: _errorMessage(code),
      );
      analytics.track(AnalyticsEvents.purchaseFailed, {'interval': interval});
      _log('Purchase failed: code=$code message="${e.message}"');
    } on StateError catch (e) {
      final availableProducts = state.packages
          .map((p) => p.storeProduct.identifier)
          .toList(growable: false);
      final availablePackages = state.packages
          .map((p) => p.identifier)
          .toList(growable: false);
      state = state.copyWith(
        status: PurchaseStatus.error,
        errorMessage:
            'Product niet gevonden in ${StoreCopy.storeName}/RevenueCat. Controleer of je IAP-producten gekoppeld en beschikbaar zijn.',
      );
      _log(
        'Product lookup failed. Requested="$productId", error="$e". '
        'Available package IDs=$availablePackages '
        'Available product IDs=$availableProducts',
      );
    } catch (e) {
      state = state.copyWith(
        status: PurchaseStatus.error,
        errorMessage: 'Aankoop mislukt: $e',
      );
      _log('Purchase failed with error: $e');
    }
  }

  Future<void> restorePurchases() async {
    _log('Restore purchases requested.');
    state = state.copyWith(status: PurchaseStatus.loading);
    try {
      final info = await _svc.restorePurchases();
      state = state.copyWith(customerInfo: info);
      _log(
        'Restore success. Active entitlements: ${info.entitlements.active.keys.join(', ')}',
      );
      ref.read(analyticsProvider).track(AnalyticsEvents.purchasesRestored);
      final serverPro = await _syncServerPremium();
      _settleAfterStoreSuccess(info, serverPro, restore: true);
    } on PlatformException catch (e) {
      final code = PurchasesErrorHelper.getErrorCode(e);
      if (code == PurchasesErrorCode.purchaseCancelledError) {
        state = state.copyWith(status: PurchaseStatus.idle);
        _log('Restore cancelled by user.');
        return;
      }
      state = state.copyWith(
        status: PurchaseStatus.error,
        errorMessage: _errorMessage(code),
      );
      _log('Restore failed: code=$code message="${e.message}"');
    } catch (e) {
      state = state.copyWith(
        status: PurchaseStatus.error,
        errorMessage: 'Herstel mislukt. Probeer het opnieuw.',
      );
      _log('Restore failed: $e');
    }
  }

  void clearStatus() => state = state.copyWith(status: PurchaseStatus.idle);

  /// Premium content is gated on the server profile, and RevenueCat only fires
  /// a webhook for a NEW transaction - never for an already-owned purchase or a
  /// restore. So we actively ask the server to reconcile against RevenueCat,
  /// then refresh the profile. We retry briefly to ride out store propagation.
  Future<bool> _syncServerPremium() async {
    try {
      return await _reconcileServerPremium();
    } finally {
      // The server equips the gold ring the moment an account becomes Pro -
      // it is the standard for Pro, written by /api/v1/sync-premium and the
      // RevenueCat webhook. The level state was fetched before the purchase, so
      // refetch it and the ring shows now rather than on the next launch. A
      // read only: the app never writes the ring itself, the server is the
      // truth. Unawaited on purpose, the same way applyGrant does it.
      if (ref.mounted) {
        unawaited(ref.read(treeStateProvider.notifier).refresh());
      }
    }
  }

  /// Whether the server reports Pro after reconciling.
  Future<bool> _reconcileServerPremium() async {
    final repo = ref.read(profileRepositoryProvider);
    for (var attempt = 0; attempt < 5; attempt++) {
      final synced = await repo.syncPremium();
      ref.invalidate(profileProvider);
      if (synced == true) return true;
      if (synced == null) {
        // Endpoint unreachable/undeployed: fall back to reading the profile in
        // case a webhook already updated it.
        try {
          final profile = await ref.read(profileProvider.future);
          if (profile.isPro) return true;
        } catch (_) {}
      }
      await Future.delayed(const Duration(seconds: 2));
    }
    return false;
  }

  /// The store accepted the purchase or restore; only claim Pro when the
  /// server does too, and say which half is missing otherwise.
  void _settleAfterStoreSuccess(
    CustomerInfo info,
    bool serverPro, {
    bool restore = false,
  }) {
    if (!ref.mounted) return;
    if (serverPro) {
      // Everything the server served while this account was free carries a
      // `locked` flag baked into the payload. Drop it now, so a commentary or
      // grondtekst the reader returns to is fetched again as Pro rather than
      // still showing the upgrade prompt until a restart.
      ref.invalidate(commentaryChapterProvider);
      ref.invalidate(originalChapterProvider);
      state = state.copyWith(status: PurchaseStatus.success);
      return;
    }
    final storePro = info.entitlements.active.containsKey(kRcProEntitlement);
    _log(
      'Store ${restore ? 'restore' : 'purchase'} finished but server is not Pro '
      '(store entitlement "$kRcProEntitlement" active: $storePro).',
    );
    state = state.copyWith(
      status: PurchaseStatus.error,
      errorMessage: storePro
          ? 'Je aankoop is gelukt, maar Pro wordt nog verwerkt. Open de app over een minuut opnieuw.'
          : restore
              ? 'Geen actief Pro-abonnement gevonden om te herstellen.'
              : 'Je betaling is ontvangen, maar Pro kon niet worden geactiveerd. Tik later op "Aankopen herstellen" of neem contact met ons op.',
    );
  }

  String _errorMessage(PurchasesErrorCode code) {
    switch (code) {
      case PurchasesErrorCode.networkError:
      case PurchasesErrorCode.offlineConnectionError:
        return 'Geen internetverbinding. Controleer je verbinding en probeer opnieuw.';
      case PurchasesErrorCode.productAlreadyPurchasedError:
        return 'Je hebt dit product al aangeschaft. Gebruik "Aankopen herstellen".';
      case PurchasesErrorCode.purchaseNotAllowedError:
        return 'Aankopen zijn niet toegestaan op dit apparaat. Controleer je ${StoreCopy.storeName}-instellingen.';
      case PurchasesErrorCode.paymentPendingError:
        return 'Je betaling wordt nog verwerkt. Premium wordt geactiveerd zodra dit voltooid is.';
      case PurchasesErrorCode.productNotAvailableForPurchaseError:
        return 'Dit product is momenteel niet beschikbaar in de store. Probeer het later opnieuw.';
      case PurchasesErrorCode.storeProblemError:
        return 'Er is een probleem met de store. Probeer het later opnieuw.';
      case PurchasesErrorCode.insufficientPermissionsError:
        return 'Geen toestemming om aankopen te doen.';
      default:
        return 'Aankoop mislukt. Probeer het opnieuw.';
    }
  }
}
