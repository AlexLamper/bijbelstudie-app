import 'package:flutter/foundation.dart';
import '../../../i18n/i18n.dart';

/// Store names in customer-facing copy.
///
/// Play review rejects an Android paywall that sends people to "Apple
/// ID-instellingen" or "je App Store-account" (misleading payment disclosure),
/// and App Review does the same the other way round. Every sentence that names
/// a store reads it from here.
class StoreCopy {
  StoreCopy._();

  static bool get isPlay => defaultTargetPlatform == TargetPlatform.android;

  /// "App Store" / "Google Play", for compounds like "je App Store-account".
  static String get storeName => isPlay ? tr('premium.store_copy.google-play') : tr('premium.store_copy.app-store');

  /// "de App Store" / "Google Play", mid-sentence ("uit de App Store").
  static String get storeInSentence => isPlay ? tr('premium.store_copy.google-play') : tr('premium.store_copy.de-app-store');

  /// Where a subscriber manages or cancels, completing "in je ...".
  static String get manageLocation => isPlay
      ? tr('premium.store_copy.google-play-account-play-store-betalingen')
      : tr('premium.store_copy.apple-id-instellingen');

  /// The auto-renewal disclosure under the paywall's buttons. Apple requires
  /// the 24-hour rule; Play subscriptions can be cancelled up to renewal.
  static String get renewalNotice => isPlay
      ? tr('premium.store_copy.het-abonnement-wordt-automatisch-verlengd-tot')
      : tr('premium.store_copy.het-abonnement-wordt-automatisch-verlengd-tenzij');

  /// The disclosure when the annual plan starts with a free trial: the trial
  /// length, what is charged after it and when, and how to stop it - the
  /// three things 3.1.2(a) and Play's policy require next to a trial offer.
  static String trialRenewalNotice(int days, String yearlyPrice) => isPlay
      ? tr('premium.store_copy.na-de-gratis-proefperiode-van-dagen', {'days': days, 'yearlyPrice': yearlyPrice})
      : tr('premium.store_copy.na-de-gratis-proefperiode-van-dagen-2', {'days': days, 'yearlyPrice': yearlyPrice});
}
