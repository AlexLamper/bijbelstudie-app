import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../progress_tree/present/level_up_celebration.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../data/profile_model.dart';
import '../data/profile_repository.dart';
import 'profile_activity_feed.dart';
import 'profile_provider.dart';
import 'profile_ui.dart';
import '../../../i18n/i18n.dart';

/// The server refuses anything over this; we stop it on the device first.
const int _maxAvatarBytes = 2 * 1024 * 1024;

/// The reader's profile photo with a camera badge; tapping it opens the
/// upload flow (or, when a photo is set, the replace/remove sheet).
///
/// The picker resizes to 512x512 at quality 85 before anything is sent - the
/// backend stores the bytes in MongoDB, so a typical result is well under
/// 150 KB.
class ProfileAvatarEditor extends ConsumerStatefulWidget {
  const ProfileAvatarEditor({super.key, required this.profile, this.size = 96});

  final ProfileModel profile;
  final double size;

  @override
  ConsumerState<ProfileAvatarEditor> createState() =>
      _ProfileAvatarEditorState();
}

class _ProfileAvatarEditorState extends ConsumerState<ProfileAvatarEditor> {
  bool _busy = false;
  final ImagePicker _picker = ImagePicker();

  bool get _hasPhoto => (widget.profile.image?.trim() ?? '').isNotEmpty;

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _onTap() async {
    if (_busy) return;
    final action = await showProfileSheet<_AvatarAction>(
      context,
      builder: (sheetContext) {
        void choose(_AvatarAction action) => Navigator.of(sheetContext).pop(action);
        return ProfileRowGroup(
          children: _hasPhoto
              ? [
                  ProfileRow(
                    icon: LucideIcons.camera,
                    label: tr('profile.profile_avatar_editor.nieuwe-foto'),
                    onTap: () => choose(_AvatarAction.replace),
                  ),
                  ProfileRow(
                    icon: LucideIcons.trash2,
                    label: tr('profile.profile_avatar_editor.foto-verwijderen'),
                    danger: true,
                    onTap: () => choose(_AvatarAction.remove),
                  ),
                ]
              : [
                  ProfileRow(
                    icon: LucideIcons.camera,
                    label: tr('profile.profile_avatar_editor.foto-maken'),
                    onTap: () => choose(_AvatarAction.camera),
                  ),
                  ProfileRow(
                    icon: LucideIcons.images,
                    label: tr('profile.profile_avatar_editor.kies-uit-bibliotheek'),
                    onTap: () => choose(_AvatarAction.gallery),
                  ),
                ],
        );
      },
    );
    if (action == null || !mounted) return;

    switch (action) {
      case _AvatarAction.camera:
        await _pickAndUpload(ImageSource.camera);
      case _AvatarAction.gallery:
        await _pickAndUpload(ImageSource.gallery);
      case _AvatarAction.replace:
        await _chooseSourceThenUpload();
      case _AvatarAction.remove:
        await _remove();
    }
  }

  /// "Nieuwe foto" still needs to know camera or library.
  Future<void> _chooseSourceThenUpload() async {
    final source = await showProfileSheet<ImageSource>(
      context,
      builder: (sheetContext) => ProfileRowGroup(
        children: [
          ProfileRow(
            icon: LucideIcons.camera,
            label: tr('profile.profile_avatar_editor.foto-maken'),
            onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
          ),
          ProfileRow(
            icon: LucideIcons.images,
            label: tr('profile.profile_avatar_editor.kies-uit-bibliotheek'),
            onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
          ),
        ],
      ),
    );
    if (source == null || !mounted) return;
    await _pickAndUpload(source);
  }

  Future<void> _pickAndUpload(ImageSource source) async {
    final XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
    } catch (_) {
      _toast(
        source == ImageSource.camera
            ? tr('profile.profile_avatar_editor.de-camera-is-niet-beschikbaar-controleer')
            : tr('profile.profile_avatar_editor.je-foto-s-zijn-niet-beschikbaar'),
      );
      return;
    }
    if (picked == null || !mounted) return; // cancelled

    final file = File(picked.path);
    if (await file.length() > _maxAvatarBytes) {
      _toast(tr('profile.profile_avatar_editor.deze-foto-is-te-groot-maximaal'));
      return;
    }
    await _run(() => ref.read(profileRepositoryProvider).uploadAvatar(file));
  }

  Future<void> _remove() =>
      _run(() => ref.read(profileRepositoryProvider).deleteAvatar());

  Future<void> _run(Future<ProfileModel> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(profileProvider);
      ref.invalidate(dashboardProvider);
    } on AvatarException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast(tr('profile.profile_avatar_editor.dat-is-niet-gelukt-controleer-je'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final size = widget.size;
    final badge = size * 30 / 96;

    return Semantics(
      button: true,
      label: _hasPhoto ? tr('profile.profile_avatar_editor.profielfoto-wijzigen') : tr('profile.profile_avatar_editor.profielfoto-toevoegen'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ProfileAvatar(profile: widget.profile, size: size),
              if (_busy)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withValues(alpha: 0.35),
                    ),
                    child: const Center(
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: badge,
                  height: badge,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppTheme.ruleStrong),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.ruleStrong,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: LucideIcon(
                    LucideIcons.camera,
                    size: badge / 2,
                    color: AppTheme.tealStrong,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _AvatarAction { camera, gallery, replace, remove }

/// Fires the level-up celebration from the Profiel tab.
///
/// Without a host here a level-up earned on the website since the last open
/// would not be celebrated on this tab. The
/// Start tab (`DailyGoalMoments`) and the lesson screen keep their own
/// listeners. Renders nothing.
class LevelUpCelebrationHost extends ConsumerStatefulWidget {
  const LevelUpCelebrationHost({super.key});

  @override
  ConsumerState<LevelUpCelebrationHost> createState() =>
      _LevelUpCelebrationHostState();
}

class _LevelUpCelebrationHostState
    extends ConsumerState<LevelUpCelebrationHost> {
  /// Guards against a rebuild pushing a second dialog while the first is up.
  bool _celebrating = false;

  void _maybeCelebrate() {
    if (_celebrating) return;
    final tree = ref.read(treeStateProvider).value;
    final pending = ref.read(pendingLevelUpProvider);
    if (tree == null || pending == null) return;

    _celebrating = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await showLevelUpCelebration(
        context,
        ref,
        level: pending,
        reducedMotion: tree.reducedMotion,
      );
      _celebrating = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(treeStateProvider);
    ref.listen(pendingLevelUpProvider, (_, next) {
      if (next != null) _maybeCelebrate();
    });
    _maybeCelebrate();
    return const SizedBox.shrink();
  }
}
