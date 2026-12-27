import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Notifications carry no picture. Earlier builds put the day's photo on them
/// and kept copies on disk; this clears those.
class NotificationArt {
  const NotificationArt._();

  static bool _swept = false;

  static Future<void> sweep() async {
    if (_swept) return;
    _swept = true;
    try {
      final temp = (await getTemporaryDirectory()).path;
      for (final name in const ['notif-photos', 'levensboom']) {
        final old = Directory('$temp/$name');
        if (await old.exists()) await old.delete(recursive: true);
      }
    } catch (_) {
      // Housekeeping must never break a schedule.
    }
  }
}
