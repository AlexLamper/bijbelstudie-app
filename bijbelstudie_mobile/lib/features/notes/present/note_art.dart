import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../learn/present/path_art/art_layout.dart';
import '../../learn/present/path_art/path_art_view.dart';

/// A living drawing with a title and a line under it: the empty, failed and
/// "nothing found" states of Notities and Zoeken.
class ArtState extends StatelessWidget {
  const ArtState({
    super.key,
    required this.art,
    required this.title,
    this.description,
    this.size = 148,
    this.asleep = false,
  });

  /// A key of `artPainters`.
  final String art;
  final String title;
  final String? description;
  final double size;
  final bool asleep;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(30, 24, 30, 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: size,
            child: FittedBox(
              child: PathArtView(
                art: PlacedArt(
                  name: art,
                  rect: Rect.zero,
                  lesson: '',
                  mirrored: false,
                  awake: !asleep,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(title, style: AppTheme.h2, textAlign: TextAlign.center),
          if (description != null) ...[
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 270),
              child: Text(
                description!,
                textAlign: TextAlign.center,
                style: AppTheme.body.copyWith(color: AppTheme.inkMuted),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
