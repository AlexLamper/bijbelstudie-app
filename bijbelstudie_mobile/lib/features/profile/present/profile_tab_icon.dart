import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import 'profile_provider.dart';

/// The Profiel tab's icon: the reader's own profile photo at 24 px.
///
/// It used to be the progressTree, which is the account's *object* rather than
/// the account itself - in a row of tabs the eye reads the last one as "me",
/// and "me" is a face. The tree keeps its own place on Profiel and in the
/// Voortgang screens.
///
/// `GET /me` returns `image`: the uploaded photo, or the Google / Apple
/// picture. Without one - and while the request is still out, or if the image
/// fails to load - the same fallback the rest of the app uses: the first
/// letter of the name, and the person glyph when there is not even that.
class ProfileTabIcon extends ConsumerWidget {
  const ProfileTabIcon({super.key, required this.active, this.size = 24});

  final bool active;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final profile = ref.watch(profileProvider).value;
    final image = profile?.image?.trim();
    final name = profile?.name.trim() ?? '';
    final tint = active ? AppTheme.teal : AppTheme.inkMuted;

    Widget fallback() {
      if (name.isEmpty) {
        return Icon(
          active ? Icons.person : Icons.person_outline,
          size: size * 0.62,
          color: tint,
        );
      }
      return Text(
        name.characters.first.toUpperCase(),
        style: AppTheme.bodyStrong.copyWith(
          fontSize: size * 0.46,
          height: 1,
          color: active ? AppTheme.tealStrong : AppTheme.inkMuted,
        ),
      );
    }

    return SizedBox.square(
      dimension: size,
      child: Container(
        alignment: Alignment.center,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: active ? AppTheme.tealTint : AppTheme.paperSunken,
          shape: BoxShape.circle,
          border: Border.all(
            color: active ? AppTheme.teal : AppTheme.rule,
            width: active ? 1.5 : 1,
          ),
        ),
        child: image == null || image.isEmpty
            ? fallback()
            : CachedNetworkImage(
                imageUrl: image,
                width: size,
                height: size,
                fit: BoxFit.cover,
                fadeInDuration: const Duration(milliseconds: 150),
                placeholder: (context, _) => fallback(),
                errorWidget: (context, _, _) => fallback(),
              ),
      ),
    );
  }
}
