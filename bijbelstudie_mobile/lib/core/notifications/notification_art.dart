import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../features/dashboard/domain/verse_day.dart';
import '../../features/dashboard/present/widgets/daily_verse_photo.dart';
import 'notification_service.dart';

/// The picture on a notification: the day's photo from the "Tekst van de dag"
/// card on the two types that carry the verse, nothing on the others.
///
/// Best-effort throughout: a notification without a picture is still a
/// notification.
class NotificationArt {
  const NotificationArt._();

  /// The photo's path on disk for a notification of [type] firing at [when],
  /// or null. The OS needs a file, so the bundled asset is copied out once.
  static Future<String?> photoFor(NotifType type, DateTime when) async {
    if (type != NotifType.dailyVerse && type != NotifType.morning) return null;
    try {
      final key = verseDayKey(when);
      final file = File('${(await _dir()).path}/daytext-$key.jpg');
      if (await file.exists() && await file.length() > 0) return file.path;
      final bytes = await rootBundle.load(dailyVersePhotoAsset(key));
      await file.writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
        flush: true,
      );
      return file.path;
    } catch (_) {
      return null;
    }
  }

  static Future<Directory> _dir() async =>
      Directory('${(await getTemporaryDirectory()).path}/notif-photos')
          .create(recursive: true);

  /// Drops copies older than five days, and the folder older builds drew
  /// their pictures in.
  static Future<void> sweep({DateTime? now}) async {
    try {
      final cutoff = (now ?? DateTime.now()).subtract(const Duration(days: 5));
      await for (final entity in (await _dir()).list()) {
        if (entity is! File) continue;
        final stat = await entity.stat();
        if (stat.modified.isBefore(cutoff)) await entity.delete();
      }
      final old = Directory('${(await getTemporaryDirectory()).path}/levensboom');
      if (await old.exists()) await old.delete(recursive: true);
    } catch (_) {
      // Housekeeping must never break a schedule.
    }
  }
}
