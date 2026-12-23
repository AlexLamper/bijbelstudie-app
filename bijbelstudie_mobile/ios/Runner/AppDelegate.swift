import AudioToolbox
import CoreHaptics
import Flutter
import UIKit
import UserNotifications
// For FlutterLocalNotificationsPlugin.setPluginRegistrantCallback.
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  /// The APNs side of the vriendenkring notifications. iOS gets real push,
  /// straight from Apple: `registerForRemoteNotifications` here, the device
  /// token back in `didRegisterForRemoteNotificationsWithDeviceToken`, and over
  /// to Dart on this one channel. No Firebase, no FCM, no push SDK and no new
  /// dependency - the backend holds the `.p8` key and talks to
  /// `api.push.apple.com` itself.
  ///
  /// Must match `kApnsChannelName` in
  /// `lib/core/notifications/social_push.dart`.
  private static let apnsChannelName = "nl.bijbelstudie/apns"

  private var apnsChannel: FlutterMethodChannel?

  /// The last token iOS issued. A cold start from a push can beat Dart's
  /// handler to the callback, so it is held here and read back with `getToken`.
  private var lastDeviceToken: String?

  /// Vibrations for Dart's `lib/core/ui/haptics.dart`; see `AppHapticsPlayer`.
  private var hapticsChannel: FlutterMethodChannel?
  private let haptics = AppHapticsPlayer()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // "Later vandaag" runs in a background engine; without this it has no
    // plugins and cannot re-post the notification.
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { (registry) in
      GeneratedPluginRegistrant.register(with: registry)
    }
    GeneratedPluginRegistrant.register(with: self)
    // Without a delegate iOS neither routes notification taps to the app nor
    // shows a notification that fires while the app is open.
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    // Opened here rather than on first use, so a push that arrives seconds
    // after launch already has somewhere to go.
    _ = ensureApnsChannel()
    openHapticsChannel()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func openHapticsChannel() {
    // Through a registrar rather than the window: this does not depend on when
    // the view controller is put on screen.
    guard let registrar = self.registrar(forPlugin: "BijbelStudieHaptics") else { return }
    let channel = FlutterMethodChannel(
      name: "nl.bijbelstudie/haptics",
      binaryMessenger: registrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let haptics = self?.haptics else {
        result(FlutterMethodNotImplemented)
        return
      }
      switch call.method {
      case "selection":
        result(haptics.play(.selection))
      case "light":
        result(haptics.play(.light))
      case "medium":
        result(haptics.play(.medium))
      case "heavy":
        result(haptics.play(.heavy))
      case "testCore":
        result(haptics.testCore())
      case "testSystem":
        result(haptics.testSystem())
      case "testVibrate":
        result(haptics.testVibrate())
      case "status":
        result(haptics.status())
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    hapticsChannel = channel
    haptics.warmUp()
  }

  /// The channel, created on the Flutter view controller the storyboard already
  /// put in the window. Nil only if that controller is not there yet, in which
  /// case the next call tries again.
  private func ensureApnsChannel() -> FlutterMethodChannel? {
    if let existing = apnsChannel {
      return existing
    }
    guard let controller = window?.rootViewController as? FlutterViewController else {
      return nil
    }
    let channel = FlutterMethodChannel(
      name: AppDelegate.apnsChannelName,
      binaryMessenger: controller.binaryMessenger
    )
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "registerForRemoteNotifications":
        // Dart only calls this once notification permission has been granted,
        // so it raises no dialog of its own. Calling it again is free: UIKit
        // answers with the token it already holds.
        UIApplication.shared.registerForRemoteNotifications()
        result(nil)
      case "unregisterFromRemoteNotifications":
        // Sign-out. The token has already been withdrawn server-side.
        UIApplication.shared.unregisterForRemoteNotifications()
        self?.lastDeviceToken = nil
        result(nil)
      case "getToken":
        result(self?.lastDeviceToken)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    apnsChannel = channel
    return channel
  }

  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    let hex = deviceToken.map { String(format: "%02x", $0) }.joined()
    lastDeviceToken = hex
    ensureApnsChannel()?.invokeMethod("onToken", arguments: hex)
    // FlutterAppDelegate hands the token on to any plugin that wants it.
    super.application(
      application,
      didRegisterForRemoteNotificationsWithDeviceToken: deviceToken
    )
  }

  override func application(
    _ application: UIApplication,
    didFailToRegisterForRemoteNotificationsWithError error: Error
  ) {
    lastDeviceToken = nil
    ensureApnsChannel()?.invokeMethod(
      "onRegistrationError",
      arguments: error.localizedDescription
    )
    super.application(
      application,
      didFailToRegisterForRemoteNotificationsWithError: error
    )
  }

  /// A push that arrived while the app was running. Its event id goes to Dart so
  /// the foreground pull does not raise the same hartje a second time as a local
  /// notification. The backend puts it in the payload as `eventId`.
  ///
  /// Note: without the `remote-notification` background mode this only fires
  /// with the app in the foreground, which is deliberate - that mode is for
  /// silent pushes, it costs an extra round of App Review scrutiny, and the
  /// pull's own event-id ledger already covers the rest.
  override func application(
    _ application: UIApplication,
    didReceiveRemoteNotification userInfo: [AnyHashable: Any],
    fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
  ) {
    if let eventId = userInfo["eventId"] as? String, !eventId.isEmpty {
      ensureApnsChannel()?.invokeMethod("onPushDelivered", arguments: eventId)
    }
    super.application(
      application,
      didReceiveRemoteNotification: userInfo,
      fetchCompletionHandler: completionHandler
    )
  }
}

/// Plays the app's short ticks.
///
/// Core Haptics first. UIKit's feedback generators, which Flutter uses too, only
/// tell iOS that something happened and leave it to iOS whether to play it; on
/// a reader's iPhone nothing was felt from either. They stay as the fallback
/// for a device or a moment where the engine does not run.
///
/// Everything runs on the main thread, where the channel calls come in.
final class AppHapticsPlayer {
  enum Tick {
    case selection, light, medium, heavy

    var intensity: Float {
      switch self {
      case .selection: return 0.5
      case .light: return 0.65
      case .medium: return 0.85
      case .heavy: return 1.0
      }
    }

    var sharpness: Float {
      switch self {
      case .selection: return 0.7
      case .light: return 0.6
      case .medium: return 0.5
      case .heavy: return 0.4
      }
    }
  }

  private var engine: CHHapticEngine?
  private var lastError: String?
  private var lastStop: String?

  /// The generators are kept: one that is made and dropped per tick can stay
  /// silent.
  private var impacts: [UIImpactFeedbackGenerator.FeedbackStyle: UIImpactFeedbackGenerator] = [:]
  private lazy var selection = UISelectionFeedbackGenerator()

  private var supported: Bool {
    CHHapticEngine.capabilitiesForHardware().supportsHaptics
  }

  /// Starts the engine ahead of the first tap, off the launch path.
  func warmUp() {
    DispatchQueue.main.async { [weak self] in
      guard let self = self, let engine = self.readyEngine() else { return }
      engine.start(completionHandler: nil)
    }
  }

  /// Returns the route that played it: "core" or "system".
  func play(_ tick: Tick) -> String {
    if playCore(tick) { return "core" }
    playSystem(tick)
    return "system"
  }

  // MARK: Core Haptics

  private func readyEngine() -> CHHapticEngine? {
    if let engine = engine { return engine }
    guard supported else { return nil }
    do {
      let made = try CHHapticEngine()
      // No sound of its own, so it stays out of the music's audio session.
      made.playsHapticsOnly = true
      made.isAutoShutdownEnabled = true
      made.stoppedHandler = { [weak self] reason in
        DispatchQueue.main.async { self?.lastStop = "\(reason.rawValue)" }
      }
      // The haptic server restarted: this engine is done, the next tick makes
      // a new one.
      made.resetHandler = { [weak self] in
        DispatchQueue.main.async { self?.engine = nil }
      }
      engine = made
      return made
    } catch {
      lastError = "maken: \(error.localizedDescription)"
      return nil
    }
  }

  private func playCore(_ tick: Tick) -> Bool {
    // Twice: an engine that went stale in the background is replaced once.
    for _ in 0..<2 {
      guard let engine = readyEngine() else { return false }
      do {
        try engine.start()
        let event = CHHapticEvent(
          eventType: .hapticTransient,
          parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: tick.intensity),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: tick.sharpness),
          ],
          relativeTime: 0
        )
        let pattern = try CHHapticPattern(events: [event], parameters: [])
        try engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
        lastError = nil
        return true
      } catch {
        lastError = "spelen: \(error.localizedDescription)"
        self.engine = nil
      }
    }
    return false
  }

  // MARK: UIKit

  private func playSystem(_ tick: Tick) {
    let style: UIImpactFeedbackGenerator.FeedbackStyle
    switch tick {
    case .selection:
      selection.selectionChanged()
      selection.prepare()
      return
    case .light: style = .light
    case .medium: style = .medium
    case .heavy: style = .heavy
    }
    let generator = impacts[style] ?? UIImpactFeedbackGenerator(style: style)
    impacts[style] = generator
    generator.impactOccurred()
    generator.prepare()
  }

  // MARK: The test in the admin screen

  func testCore() -> String {
    playCore(.heavy) ? "afgespeeld" : "niet gelukt"
  }

  func testSystem() -> String {
    playSystem(.heavy)
    return "gevraagd"
  }

  /// The long buzz of a phone call, to tell a silent motor from a silent app.
  func testVibrate() -> String {
    AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    return "gevraagd"
  }

  func status() -> [String: String] {
    [
      "Core Haptics": supported ? "ja" : "nee",
      "Energiebesparing": ProcessInfo.processInfo.isLowPowerModeEnabled ? "aan" : "uit",
      "Laatste fout": lastError ?? "geen",
      "Laatste stop": lastStop ?? "geen",
      "iOS": UIDevice.current.systemVersion,
    ]
  }
}
