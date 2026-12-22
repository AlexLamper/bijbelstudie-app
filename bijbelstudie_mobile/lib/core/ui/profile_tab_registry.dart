import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Shared state between the reward celebration (`reward_celebration.dart`) and
/// the Profiel tab icon in the bottom bar (`ProfileTabBeacon`).
///
/// The celebration flies the medal into the tab, so it needs the icon's screen
/// position; the tab in turn has to play its "gulp" when the medal lands and
/// keep an orange dot until the reader opens Profiel.
///
/// The position comes from a [GlobalKey] owned by whichever beacon is mounted
/// (see [ProfileTabRegistry.attach]); there is at most one tab bar, but a
/// per-state key keeps a duplicate mount (hot reload, tests) from crashing.
class ProfileTabRegistry {
  ProfileTabRegistry._();

  static GlobalKey? _key;
  static bool Function()? _isVisible;

  /// Called by the beacon in `initState`. [isVisible] says whether the tab bar
  /// is actually on screen right now (false while a full-screen route such as
  /// a lesson covers the shell).
  static void attach(GlobalKey key, bool Function() isVisible) {
    _key = key;
    _isVisible = isVisible;
  }

  static void detach(GlobalKey key) {
    if (identical(_key, key)) {
      _key = null;
      _isVisible = null;
    }
  }

  /// The icon's rectangle in global (screen) coordinates, or null when the
  /// tab bar is not mounted or is covered by another route.
  static Rect? targetRect() {
    final context = _key?.currentContext;
    if (context == null || !context.mounted) return null;
    if (!(_isVisible?.call() ?? false)) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}

/// Whether the Profiel tab wears the orange "something new" dot. Set when a
/// reward lands, cleared when the reader opens Profiel.
class ProfileTabUnread extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final profileTabUnreadProvider =
    NotifierProvider<ProfileTabUnread, bool>(ProfileTabUnread.new);

enum ProfileTabFxPhase { idle, expect, gulp }

/// One-shot cues for the tab icon. [tick] changes on every cue so a repeated
/// phase is still seen as an event.
class ProfileTabFx {
  const ProfileTabFx(this.phase, this.tick);
  final ProfileTabFxPhase phase;
  final int tick;
}

class ProfileTabFxController extends Notifier<ProfileTabFx> {
  @override
  ProfileTabFx build() => const ProfileTabFx(ProfileTabFxPhase.idle, 0);

  void expect() => state = ProfileTabFx(ProfileTabFxPhase.expect, state.tick + 1);

  void gulp() => state = ProfileTabFx(ProfileTabFxPhase.gulp, state.tick + 1);
}

final profileTabFxProvider =
    NotifierProvider<ProfileTabFxController, ProfileTabFx>(
      ProfileTabFxController.new,
    );
