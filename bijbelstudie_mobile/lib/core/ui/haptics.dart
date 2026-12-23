import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Every vibration in the app goes through here; the names match
/// [HapticFeedback].
///
/// On iOS nothing was felt from Flutter's own calls on a reader's iPhone, so
/// the app plays its ticks itself with Core Haptics (`AppHapticsPlayer` in
/// `AppDelegate.swift`) and falls back to the system's feedback there.
/// Android, and an iOS host without the channel, use [HapticFeedback].
abstract final class Haptics {
  static const _channel = MethodChannel('nl.bijbelstudie/haptics');

  static Future<void> selectionClick() =>
      _run('selection', HapticFeedback.selectionClick);

  static Future<void> lightImpact() => _run('light', HapticFeedback.lightImpact);

  static Future<void> mediumImpact() =>
      _run('medium', HapticFeedback.mediumImpact);

  static Future<void> heavyImpact() => _run('heavy', HapticFeedback.heavyImpact);

  static Future<void> _run(String kind, Future<void> Function() fallback) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return fallback();
    }
    try {
      await _channel.invokeMethod<void>(kind);
    } catch (_) {
      await fallback();
    }
  }

  /// The admin test: runs one route ('testCore', 'testSystem', 'testVibrate')
  /// and returns what the phone says about it. iOS only.
  static Future<String> test(String route) async {
    try {
      final answer = await _channel.invokeMethod<String>(route);
      final status = await _channel.invokeMapMethod<String, String>('status');
      final lines = [
        for (final e in (status ?? const <String, String>{}).entries)
          '${e.key}: ${e.value}',
      ]..sort();
      return ['Resultaat: $answer', ...lines].join('\n');
    } catch (e) {
      return 'Geen verbinding met de iPhone-kant: $e';
    }
  }
}
