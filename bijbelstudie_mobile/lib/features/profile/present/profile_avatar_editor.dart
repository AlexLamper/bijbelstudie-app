import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../progress_tree/present/progress_tree_celebration.dart';
import '../../progress_tree/present/progress_tree_providers.dart';
import '../data/profile_model.dart';
import '../data/profile_repository.dart';
import 'profile_activity_feed.dart';
import 'profile_provider.dart';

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
    final action = await showModalBottomSheet<_AvatarAction>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: _hasPhoto
              ? [
                  ListTile(
                    leading: const Icon(Icons.photo_camera_outlined),
                    title: const Text('Nieuwe foto'),
                    onTap: () =>
                        Navigator.of(sheetContext).pop(_AvatarAction.replace),
                  ),
                  ListTile(
                    leading: Icon(Icons.delete_outline, color: AppTheme.destructive),
                    title: Text(
                      'Foto verwijderen',
                      style: TextStyle(color: AppTheme.destructive),
                    ),
                    onTap: () =>
                        Navigator.of(sheetContext).pop(_AvatarAction.remove),
                  ),
                  ListTile(
                    title: const Text('Annuleren'),
                    onTap: () => Navigator.of(sheetContext).pop(),
                  ),
                ]
              : [
                  ListTile(
                    leading: const Icon(Icons.photo_camera_outlined),
                    title: const Text('Foto maken'),
                    onTap: () =>
                        Navigator.of(sheetContext).pop(_AvatarAction.camera),
                  ),
                  ListTile(
                    leading: const Icon(Icons.photo_library_outlined),
                    title: const Text('Kies uit bibliotheek'),
                    onTap: () =>
                        Navigator.of(sheetContext).pop(_AvatarAction.gallery),
                  ),
                ],
        ),
      ),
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
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Foto maken'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Kies uit bibliotheek'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
          ],
        ),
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
            ? 'De camera is niet beschikbaar. Controleer de toegang in Instellingen.'
            : 'Je foto\'s zijn niet beschikbaar. Controleer de toegang in Instellingen.',
      );
      return;
    }
    if (picked == null || !mounted) return; // cancelled

    final file = File(picked.path);
    if (await file.length() > _maxAvatarBytes) {
      _toast('Deze foto is te groot (maximaal 2 MB). Kies een kleinere foto.');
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
      _toast('Dat is niet gelukt. Controleer je verbinding en probeer het opnieuw.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final size = widget.size;
    final badge = size * 0.32;

    return Semantics(
      button: true,
      label: _hasPhoto ? 'Profielfoto wijzigen' : 'Profielfoto toevoegen',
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
                  decoration: BoxDecoration(
                    color: AppTheme.tealStrong,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    Icons.photo_camera,
                    size: badge * 0.5,
                    color: Colors.white,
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
/// This used to live inside `ProgressTreeAvatar`, which the profile header
/// dropped when the tree gave way to a photo. Without a host here a level-up
/// earned on the website since the last open would never be celebrated. The
/// Start tab (`DailyGoalHeaderButton`) and the lesson screen keep their own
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
      await showProgressTreeCelebration(
        context,
        ref,
        seed: tree.seed,
        level: pending,
        avatar: tree.avatar,
        reducedMotion: tree.reducedMotion,
        tree: tree,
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
