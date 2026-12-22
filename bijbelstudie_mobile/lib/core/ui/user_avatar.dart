import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Someone's picture, always the full circle edge to edge.
///
/// With a photo: the photo, cropped to cover. Without one (or while it loads,
/// or when it fails): the initials in white on a solid colour that belongs to
/// the name, so a list of people without photos still reads as faces rather
/// than as pale rings with a small letter in them.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.name, this.image, this.size = 36});

  final String name;
  final String? image;
  final double size;

  /// All carry white text at AA contrast, in light and dark alike.
  static const _fills = <Color>[
    Color(0xFF0F766E),
    Color(0xFF1D4ED8),
    Color(0xFF7E22CE),
    Color(0xFFB45309),
    Color(0xFFBE185D),
    Color(0xFF4D7C0F),
    Color(0xFF0E7490),
    Color(0xFF9F1239),
  ];

  /// "Jan de Vries" -> "JV", "Noor" -> "N", an emoji stays one whole emoji.
  static String initialsOf(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '?';
    final first = words.first.characters.first.toUpperCase();
    final last = words.last.characters.first.toUpperCase();
    // "Piet (werk)" should not become "P(", nor an emoji share its circle.
    final letter = RegExp(r'^\p{L}$', unicode: true);
    return words.length > 1 && letter.hasMatch(first) && letter.hasMatch(last)
        ? '$first$last'
        : first;
  }

  static Color fillFor(String name) {
    var hash = 0;
    for (final unit in name.trim().toLowerCase().codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return _fills[hash % _fills.length];
  }

  /// Google hands out 96px pictures by default, soft on a phone screen.
  static String sharperUrl(String url) => url.contains('googleusercontent.com')
      ? url.replaceFirst(RegExp(r'=s\d+(-c)?$'), '=s384-c')
      : url;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final initials = initialsOf(name);
    final url = image?.trim() ?? '';

    final letters = ColoredBox(
      color: fillFor(name),
      child: Center(
        child: Text(
          initials,
          maxLines: 1,
          textAlign: TextAlign.center,
          textScaler: TextScaler.noScaling,
          textHeightBehavior: const TextHeightBehavior(
            leadingDistribution: TextLeadingDistribution.even,
          ),
          style: TextStyle(
            fontFamily: AppTheme.sansFontName,
            fontSize: size * (initials.characters.length > 1 ? 0.42 : 0.52),
            height: 1,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );

    return SizedBox.square(
      dimension: size,
      child: ClipOval(
        child: url.isEmpty
            ? letters
            : Image(
                image: CachedNetworkImageProvider(sharperUrl(url)),
                width: size,
                height: size,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                excludeFromSemantics: true,
                frameBuilder: (_, child, frame, sync) => frame == null && !sync
                    ? letters
                    // White behind it: a transparent picture must not turn
                    // into a hole in the circle.
                    : ColoredBox(color: Colors.white, child: child),
                errorBuilder: (_, _, _) => letters,
              ),
      ),
    );
  }
}
