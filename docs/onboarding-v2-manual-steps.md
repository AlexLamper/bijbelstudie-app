# Onboarding v2, new prices and the widget: what is still on you

Branch `feat/onboarding-v2` (Dec 2026). The code is done. These steps happen in
App Store Connect, Play Console, RevenueCat and Xcode. Nothing here can be done
from the repo.

## 1. New prices (do this before releasing the branch)

The app now looks for a **weekly** and a **yearly** plan. The monthly plan is no
longer shown.

| Plan | Product id | Price | Trial |
|---|---|---|---|
| Weekly | `bijbelstudie_pro_weekly` (new) | € 4,99 / week | 7 days free (introductory offer) |
| Yearly | `bijbelstudie_pro_yearly` (existing) | € 79,99 / year | none (remove the current offer) |

### App Store Connect (done by Claude on 11 Dec 2026)
Status: weekly created with a free 1-week intro offer, Dutch name, review
screenshot and notes (Prepare for Submission, goes along with the next app
version). Yearly had no trial; its price change to € 79,99 starts 12 Dec 2026
(existing subscribers also renew at the lower price). Still to do: the plan order.

1. In the existing subscription group, create an auto-renewable subscription
   `bijbelstudie_pro_weekly`, duration 1 week, price € 4,99.
2. Add an introductory offer to it: free, 1 week.
3. On `bijbelstudie_pro_yearly`: change the price to € 79,99 and remove its free
   trial.
4. Rank the plans in the group (yearly above weekly, so switching up is an
   upgrade).

### Play Console
1. Create subscription `bijbelstudie_pro_weekly` with a base plan "weekly",
   auto-renewing, € 4,99, and an offer "free trial 7 days" for new customers.
2. On `bijbelstudie_pro_yearly`: set € 79,99 and end the trial offer.

### RevenueCat
1. Import `bijbelstudie_pro_weekly` (both stores) and attach it to the `pro`
   entitlement.
2. In the current offering, add the package `$rc_weekly` with the weekly
   products. Keep `$rc_annual`. Remove `$rc_monthly`.

Existing monthly subscribers keep their subscription. The app still recognises
them through the `pro` entitlement.

### Website
The website (Stripe) still sells monthly/yearly at the old prices. If the web
should match, that is a separate change in the website repo.

### Server: reverse trial
New accounts still get the server-side 3 free Pro days. They now also see the
paywall with the 7-day store trial at the end of the onboarding. Decide whether
to keep the reverse trial, because both trials together are confusing.

## 2. Home-screen widget

### Android
The code is complete (`VerseWidgetProvider.kt`, `res/layout/verse_widget.xml`,
`res/xml/verse_widget_info.xml`, manifest receiver). Build the app once and
check the widget picker. It could not be compiled here (no Android SDK).

### iOS: add the extension target in Xcode (one time)
The Swift code is in `ios/VerseWidget/`. Xcode has to create the target, which
cannot be done by editing the project file by hand.

1. Open `ios/Runner.xcworkspace`. Choose File > New > Target > Widget Extension.
   Name it `VerseWidget`. Turn off "Include Configuration App Intent" and "Live
   Activity". Bundle id: `com.bijbel-studie.app.VerseWidget`.
2. Delete the Swift files Xcode generated. Add the existing files from
   `ios/VerseWidget/` (`VerseWidget.swift`, `Info.plist`,
   `VerseWidget.entitlements`) to the new target.
3. Set the deployment target to iOS 14 or higher. Set the Info.plist path to
   `VerseWidget/Info.plist` and the entitlements path to
   `VerseWidget/VerseWidget.entitlements`.
4. App Group `group.com.bijbel-studie.app`:
   - Create the group in the Apple Developer portal.
   - Enable it on the App IDs `com.bijbel-studie.app` and
     `com.bijbel-studie.app.VerseWidget`.
   - In Xcode, add the App Groups capability with this group to **Runner**
     too. That adds it to `Runner.entitlements`.
5. Signing (see `docs/ios-release-setup.md`): the extension needs its own App
   Store provisioning profile. Regenerate the Runner profiles after adding the
   App Group, then add both to the CI secrets. CI signs manually, so a build
   without these profiles fails.

Until step 4 is done, the app writes the pictures and nothing shows them. That
is harmless.

### How it works
The app draws the widget itself (`VerseWidgetCard`, the same photo, layers and
type as the daily verse card on Start). It saves a small and a medium picture
through `home_widget`. The native side only shows the picture, so app and widget
always match. The picture is refreshed whenever the app syncs the daily verse.
On a day the app is not opened, the widget keeps showing the last verse.
