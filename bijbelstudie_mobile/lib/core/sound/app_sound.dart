import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/music/data/music_audio.dart';

/// The short interface sounds of the study path and the lessons: the same idea
/// as Duolingo's "pop" on a tap, the two-note ding for a right answer and one
/// short muted note for a wrong one.
///
/// Like the level-up chime (`progress_tree/domain/chime.dart`) the sounds are
/// synthesised, not shipped as audio files. They are written once to the temp
/// directory as tiny WAVs and played from a small low-latency player pool, so a
/// tap has its sound within a frame or two instead of after a decode.
///
/// Everything fails silently: sound is decoration, and a device without an
/// audio route must never break the screen that asked for it.
enum AppSfx {
  /// A button or tile was pressed.
  tap,

  /// A choice was selected (answer option, segment).
  select,

  /// The right answer.
  correct,

  /// The right answer, again: three or more in a row.
  combo,

  /// The wrong answer.
  wrong,

  /// A tile that is not open yet was tapped.
  locked,

  /// A step was finished and the next one opens.
  next,

  /// A lesson, round or test was completed.
  complete,
}

abstract final class AppSound {
  static const _prefKey = 'sound_effects_enabled';
  static const _poolSize = 4;

  /// Whether the effects play. Loaded by [init]; changed by [setEnabled].
  static bool enabled = true;

  static final _files = <AppSfx, String>{};
  static final _pool = <AudioPlayer>[];
  static int _next = 0;
  static Future<void>? _ready;

  /// Prepares the files and players. Safe to call repeatedly; call it early
  /// (at app start) so the first tap already has its sound.
  static Future<void> init() => _ready ??= _init();

  static Future<void> _init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled = prefs.getBool(_prefKey) ?? true;

      final dir = await getTemporaryDirectory();
      for (final sfx in AppSfx.values) {
        final file = File(p.join(dir.path, 'sfx_${sfx.name}.wav'));
        await file.writeAsBytes(_wav(sfx), flush: true);
        _files[sfx] = file.path;
      }

      for (var i = 0; i < _poolSize; i++) {
        final player = AudioPlayer(playerId: 'sfx_$i');
        await player.setPlayerMode(PlayerMode.lowLatency);
        await player.setReleaseMode(ReleaseMode.stop);
        // Same rule as the chime: respect the silent switch, and never take
        // the audio session away from the background music.
        if (!MusicAudioSession.inUse) {
          await player.setAudioContext(
            AudioContextConfig(
              respectSilence: true,
              focus: AudioContextConfigFocus.mixWithOthers,
            ).build(),
          );
        }
        _pool.add(player);
      }
    } catch (_) {
      /* decoration only */
    }
  }

  static Future<void> setEnabled(bool value) async {
    enabled = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, value);
    } catch (_) {}
  }

  /// Plays [sfx] now. Never throws, never awaits the sound.
  ///
  /// One press is one sound: a button ticks by itself, and what it does may
  /// ask for a tick as well (a selection, the next step). The second of two
  /// ticks that close together is dropped. Verdicts and fanfares always play.
  static void play(AppSfx sfx) {
    if (!enabled) return;
    if (_ticks.contains(sfx)) {
      if (_sinceTick.isRunning && _sinceTick.elapsedMilliseconds < 80) return;
      _sinceTick
        ..reset()
        ..start();
    }
    unawaited(_play(sfx));
  }

  static Future<void> _play(AppSfx sfx) async {
    try {
      await init();
      final path = _files[sfx];
      if (path == null || _pool.isEmpty) return;
      final player = _pool[_next];
      _next = (_next + 1) % _pool.length;
      await player.stop();
      await player.play(DeviceFileSource(path), volume: _volume[sfx] ?? 0.7);
    } catch (_) {
      /* decoration only */
    }
  }

  static const _ticks = {AppSfx.tap, AppSfx.select, AppSfx.next};
  static final _sinceTick = Stopwatch();

  static const _volume = <AppSfx, double>{
    AppSfx.tap: 0.5,
    AppSfx.select: 0.5,
    AppSfx.correct: 0.8,
    AppSfx.combo: 0.8,
    AppSfx.wrong: 0.6,
    AppSfx.locked: 0.7,
    AppSfx.next: 0.5,
    AppSfx.complete: 0.9,
  };
}

// ---------------------------------------------------------------------------
// Synthesis

const int _rate = 44100;

typedef _Note = ({
  double freq,
  double at,
  double len,
  double gain,
  double? slideTo,
  bool soft,
});

_Note _n(
  double freq,
  double at,
  double len, {
  double gain = 0.3,
  double? slideTo,
  bool soft = false,
}) => (freq: freq, at: at, len: len, gain: gain, slideTo: slideTo, soft: soft);

final _recipes = <AppSfx, List<_Note>>{
  // One round, dry click for a button.
  AppSfx.tap: [_n(480, 0, 0.055, gain: 0.26)],
  // Shorter, higher and lighter: a tick for picking an option.
  AppSfx.select: [_n(1150, 0, 0.03, gain: 0.28)],
  // Two bright rising notes, the Duolingo "ding-ding".
  AppSfx.correct: [
    _n(784, 0, 0.22, gain: 0.30),
    _n(1174.66, 0.09, 0.36, gain: 0.30),
  ],
  // The same two notes with a third on top: it keeps climbing.
  AppSfx.combo: [
    _n(784, 0, 0.20, gain: 0.28),
    _n(1174.66, 0.08, 0.24, gain: 0.28),
    _n(1567.98, 0.16, 0.42, gain: 0.28),
  ],
  // One short, low, muted note. It says "no" without making a point of it.
  AppSfx.wrong: [_n(233, 0, 0.12, gain: 0.30, soft: true)],
  // A dull double knock: "this one is not open yet".
  AppSfx.locked: [
    _n(170, 0, 0.11, gain: 0.45, slideTo: 120, soft: true),
    _n(150, 0.10, 0.14, gain: 0.45, slideTo: 100, soft: true),
  ],
  // The same click as a button: moving on is a button press.
  AppSfx.next: [_n(480, 0, 0.055, gain: 0.26)],
  // Brisk rising arpeggio: C5 E5 G5 C6.
  AppSfx.complete: [
    _n(523.25, 0.00, 0.30, gain: 0.26),
    _n(659.25, 0.09, 0.30, gain: 0.26),
    _n(783.99, 0.18, 0.34, gain: 0.26),
    _n(1046.5, 0.30, 0.70, gain: 0.30),
  ],
};

/// The WAV of [sfx], for measuring it in a test.
@visibleForTesting
Uint8List debugSfxWav(AppSfx sfx) => _wav(sfx);

Uint8List _wav(AppSfx sfx) {
  final notes = _recipes[sfx]!;
  final total = notes.map((n) => n.at + n.len).reduce(math.max) + 0.05;
  final frames = (_rate * total).round();
  final samples = Float64List(frames);

  for (final note in notes) {
    final start = (note.at * _rate).round();
    final length = (note.len * _rate).round();
    var phase = 0.0;
    for (var i = 0; i < length; i++) {
      final index = start + i;
      if (index >= frames) break;
      final t = i / _rate;
      final progress = i / length;
      final freq = note.slideTo == null
          ? note.freq
          : note.freq + (note.slideTo! - note.freq) * progress;
      phase += 2 * math.pi * freq / _rate;
      final attack = t < 0.006 ? t / 0.006 : 1.0;
      final decay = math.exp(-progress * 4.2);
      // Fade the very end so a note never clicks off.
      final tail = progress > 0.9 ? (1 - progress) / 0.1 : 1.0;
      var wave = math.sin(phase);
      if (note.soft) {
        // A touch of the second harmonic: warmer, less "beep".
        wave = 0.8 * wave + 0.2 * math.sin(2 * phase);
      } else {
        wave = 0.9 * wave + 0.1 * math.sin(2 * phase);
      }
      samples[index] += wave * note.gain * attack * decay * tail;
    }
  }
  return _encode(samples);
}

Uint8List _encode(Float64List samples) {
  final dataBytes = samples.length * 2;
  final out = ByteData(44 + dataBytes);
  void ascii(int offset, String value) {
    for (var i = 0; i < value.length; i++) {
      out.setUint8(offset + i, value.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  out.setUint32(4, 36 + dataBytes, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  out.setUint32(16, 16, Endian.little);
  out.setUint16(20, 1, Endian.little);
  out.setUint16(22, 1, Endian.little);
  out.setUint32(24, _rate, Endian.little);
  out.setUint32(28, _rate * 2, Endian.little);
  out.setUint16(32, 2, Endian.little);
  out.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  out.setUint32(40, dataBytes, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    out.setInt16(
      44 + i * 2,
      (samples[i].clamp(-1.0, 1.0) * 32767).round(),
      Endian.little,
    );
  }
  return out.buffer.asUint8List();
}
