import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../learn/present/path_art/art_layout.dart';
import '../../learn/present/path_art/path_art_view.dart';
import '../../../i18n/i18n.dart';

/// The pieces Vriendenkring, a friend's profile and Groepen share.

/// The header: chevron, the 22 px title and the actions, on the page ground up
/// to the edge of the screen.
class FriendsHeader extends StatelessWidget implements PreferredSizeWidget {
  const FriendsHeader({super.key, required this.title, this.actions = const [], this.below});

  final String title;
  final List<Widget> actions;

  /// The tabs, 48 high.
  final Widget? below;

  @override
  Size get preferredSize => Size.fromHeight(62 + (below == null ? 0 : 48));

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final canPop = Navigator.of(context).canPop();
    return Material(
      color: AppTheme.surface,
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 62,
              child: Padding(
                padding: EdgeInsets.fromLTRB(canPop ? 10 : 20, 14, 12, 8),
                child: Row(
                  children: [
                    if (canPop) ...[
                      FriendsIconButton(
                        icon: LucideIcons.chevronLeft,
                        size: 25,
                        tooltip: tr('friends.friends_kit.terug'),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: 2),
                    ],
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.h1.copyWith(fontSize: 22, height: 1.3),
                        ),
                      ),
                    ),
                    ...actions,
                  ],
                ),
              ),
            ),
            ?below,
          ],
        ),
      ),
    );
  }
}

/// `.icon-btn`: a quiet 40 px square.
class FriendsIconButton extends StatelessWidget {
  const FriendsIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 20,
    this.color,
  });

  final String icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: LucideIcon(icon, size: size, color: color ?? AppTheme.inkMuted),
    );
  }
}

/// `.h2` above a card, with a line of `.meta` under it or something beside it.
class FriendsHeading extends StatelessWidget {
  const FriendsHeading(this.title, {super.key, this.description, this.trailing});

  final String title;
  final String? description;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(child: Text(title, style: AppTheme.h2)),
              if (trailing != null) ...[const SizedBox(width: 12), trailing!],
            ],
          ),
          if (description != null) ...[
            const SizedBox(height: 2),
            Text(description!, style: AppTheme.meta),
          ],
        ],
      ),
    );
  }
}

/// `.card.rows`: a white card with hairlines between its rows, 16 in from the
/// sides.
class FriendsRows extends StatelessWidget {
  const FriendsRows({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(height: 1, thickness: 1, indent: 16, endIndent: 16, color: AppTheme.rule),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// `.nm`: a person's name.
TextStyle get friendNameStyle => AppTheme.h3.copyWith(fontSize: 14.5);

/// The design's flame with the number of days beside it.
class FriendFlame extends StatelessWidget {
  const FriendFlame({super.key, required this.days, this.size = 18});

  final int days;
  final double size;

  static const _svg =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
      '<path d="M12.5 1.8c.6 3.9 5.9 6.3 5.9 12.1a6.4 6.4 0 0 1-12.8 0c0-2.6 1.3-4.6 2.7-6.1.3 1.4 1 2.2 1.8 2.6 0-3.5.6-6.3 2.4-8.6z" fill="#EA580C"/>'
      '<path d="M12.2 11.3c.4 1.9 2.7 2.7 2.7 5.2a2.9 2.9 0 0 1-5.8 0c0-2.2 2.2-3.1 3.1-5.2z" fill="#F4C95D"/></svg>';

  static Widget mark(double size) => SvgPicture.string(_svg, width: size, height: size);

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Semantics(
      label: tr('friends.friends_kit.reeks-van-dagen', {'days': days}),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          mark(size),
          const SizedBox(width: 4),
          Text(
            '$days',
            style: friendNameStyle.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}

/// One of the living drawings, at [size].
class FriendsArt extends StatelessWidget {
  const FriendsArt(this.name, {super.key, required this.size, this.awake = true});

  final String name;
  final double size;
  final bool awake;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: FittedBox(
      child: PathArtView(
        art: PlacedArt(
          name: name,
          rect: Rect.zero,
          lesson: '',
          mirrored: false,
          awake: awake,
        ),
      ),
    ),
  );
}

/// The small white button of a row, or the grey one that says it is done.
class FriendsSmallButton extends StatelessWidget {
  const FriendsSmallButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.done = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final bool done;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return AppButton(
      label: label,
      onPressed: done ? null : onPressed,
      kind: done ? AppButtonKind.off : AppButtonKind.secondary,
      size: AppButtonSize.small,
      expand: expand,
      leadingWidget: icon == null
          ? null
          : LucideIcon(
              icon!,
              size: 16,
              strokeWidth: 2.6,
              color: done ? AppTheme.inkFaint : AppTheme.ink,
            ),
    );
  }
}

/// The question before something that cannot be taken back lightly. True on
/// the right-hand button.
Future<bool> askFriendsConfirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
  bool danger = true,
}) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      AppTheme.dependOn(dialogContext);
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 30, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 330),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTheme.h2),
                const SizedBox(height: 8),
                Text(body, style: AppTheme.body),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: tr('friends.friends_kit.annuleren'),
                        kind: AppButtonKind.secondary,
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppButton(
                        label: action,
                        kind: danger ? AppButtonKind.danger : AppButtonKind.primary,
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  return yes == true;
}

/// `.li`: one line of a menu sheet.
class FriendsMenuLine extends StatelessWidget {
  const FriendsMenuLine({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final String icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
          child: Row(
            children: [
              LucideIcon(icon, size: 20, color: danger ? AppTheme.danger : AppTheme.inkMuted),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: friendNameStyle.copyWith(
                    fontWeight: FontWeight.w600,
                    color: danger ? AppTheme.danger : AppTheme.ink,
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
