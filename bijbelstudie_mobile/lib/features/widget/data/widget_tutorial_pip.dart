import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The widget tutorial. The iOS version shows the iOS steps (Wijzig > Voeg
/// widget toe), the Android one the launcher's long-press menu and drag.
/// The MP4 is for native Picture-in-Picture; the in-app sheet shows the same
/// animation as an animated WebP.
const widgetTutorialIosVideo = 'assets/videos/widget_tutorial_ios.mp4';

String get widgetTutorialAnimation => defaultTargetPlatform == TargetPlatform.iOS
    ? 'assets/videos/widget_tutorial_ios.webp'
    : 'assets/videos/widget_tutorial_android.webp';

/// iOS only: plays the widget tutorial in Picture-in-Picture, so it keeps
/// running in a small floating window while the reader goes to the home
/// screen and adds the widget. The native half is `WidgetTutorialPip` in
/// `ios/Runner/AppDelegate.swift`.
abstract final class WidgetTutorialPip {
  /// Must match `widgetTutorialChannelName` in AppDelegate.swift.
  static const _channel = MethodChannel('com.bijbelstudie.app/widget_tutorial');

  static bool get _ios => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  /// True once the floating window is actually on screen; false when the
  /// device has no PiP, it is switched off, or it did not start in time - the
  /// caller then shows the in-app tutorial instead.
  static Future<bool> start() async {
    if (!_ios) return false;
    try {
      final started = await _channel.invokeMethod<bool>(
        'start',
        {'asset': widgetTutorialIosVideo},
      );
      return started ?? false;
    } on PlatformException catch (e) {
      debugPrint('Widget tutorial PiP failed: $e');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<void> stop() async {
    if (!_ios) return;
    try {
      await _channel.invokeMethod<void>('stop');
    } on PlatformException {
      // Nothing to stop.
    } on MissingPluginException {
      // Older native build without the channel.
    }
  }
}
