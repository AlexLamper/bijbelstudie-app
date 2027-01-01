import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/pressable.dart';
import '../../learn/present/path_art/path_art_view.dart';
import '../../../i18n/i18n.dart';

/// Opens a bottom sheet in the app's style: 24 round, a grab bar and [child]
/// 20 from the sides. Grows with its content and scrolls when it must.
Future<T?> showProfileSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: const Color(0x80000000),
    builder: (context) => ProfileSheetBody(child: Builder(builder: builder)),
  );
}

class ProfileSheetBody extends StatelessWidget {
  const ProfileSheetBody({super.key, required this.child, this.controller});

  final Widget child;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return SingleChildScrollView(
      controller: controller,
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 5,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: AppTheme.ruleStrong,
                borderRadius: BorderRadius.circular(9),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// A round-less icon button of 42, for headers and sheets.
class ProfileIconButton extends StatelessWidget {
  const ProfileIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconSize = 22,
    this.size = 42,
    this.color,
  });

  final String icon;
  final String label;
  final VoidCallback? onTap;
  final double iconSize;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return IconButton(
      onPressed: onTap,
      tooltip: label,
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        fixedSize: Size.square(size),
        minimumSize: Size.square(size),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: LucideIcon(icon, size: iconSize, color: color ?? AppTheme.ink),
    );
  }
}

/// The title of a sheet with its close button.
class ProfileSheetTitle extends StatelessWidget {
  const ProfileSheetTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6),
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppTheme.h2)),
          ProfileIconButton(
            icon: LucideIcons.x,
            label: tr('profile.profile_ui.sluiten'),
            iconSize: 21,
            color: AppTheme.inkMuted,
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

/// Rows in one bordered block, a line between each two.
class ProfileRowGroup extends StatelessWidget {
  const ProfileRowGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: AppTheme.rule),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) Container(height: 1, color: AppTheme.rule),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

/// One row of a [ProfileRowGroup].
class ProfileRow extends StatelessWidget {
  const ProfileRow({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
    this.chevron = false,
    this.minHeight = 48,
  });

  final String icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  final bool chevron;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final color = danger ? AppTheme.danger : AppTheme.ink;
    return InkWell(
      onTap: AppHaptics.tap(onTap),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: [
              LucideIcon(icon, size: 19, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: AppTheme.body.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                    color: color,
                  ),
                ),
              ),
              if (chevron) ...[
                const SizedBox(width: 8),
                LucideIcon(LucideIcons.chevronRight, size: 17, color: color),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A drawing with a few words under it, for a screen that is empty or could not
/// be loaded.
class ProfileMessage extends StatelessWidget {
  const ProfileMessage({
    super.key,
    required this.art,
    required this.title,
    required this.body,
    this.artSize = 110,
    this.action,
  });

  final String art;
  final String title;
  final String body;
  final double artSize;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ArtPicture(art, size: artSize, ground: false),
        const SizedBox(height: 12),
        Text(title, textAlign: TextAlign.center, style: AppTheme.h2),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 290),
          child: Text(body, textAlign: TextAlign.center, style: AppTheme.body),
        ),
        if (action != null) ...[const SizedBox(height: 18), action!],
      ],
    );
  }
}

/// [ProfileMessage] for a request that failed, with the button to repeat it.
class ProfileLoadError extends StatelessWidget {
  const ProfileLoadError({super.key, required this.title, required this.onRetry});

  final String title;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ProfileMessage(
        art: 'hourglass',
        title: title,
        body: tr('profile.profile_ui.controleer-je-verbinding-en-probeer-het'),
        action: AppButton(
          label: tr('profile.profile_ui.opnieuw-proberen'),
          kind: AppButtonKind.secondary,
          expand: false,
          onPressed: onRetry,
        ),
      ),
    ),
  );
}

/// "Annuleren" and the choice next to it, at the foot of a dialog.
class ProfileDialogFrame extends StatelessWidget {
  const ProfileDialogFrame({super.key, required this.child, this.maxWidth = 342});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: child,
        ),
      ),
    );
  }
}
