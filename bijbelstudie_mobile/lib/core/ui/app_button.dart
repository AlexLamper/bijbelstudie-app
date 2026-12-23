import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'press_down.dart';
import 'pressable.dart';

/// `.btn-p`, `.btn-s`, `.btn-d`, `.btn-ok`, `.btn-bad`, `.btn-t` and `.btn-off`
/// of the design.
enum AppButtonKind { primary, secondary, danger, ok, bad, text, off }

/// 36, 44 and 48 high.
enum AppButtonSize { small, medium, large }

/// The one button of the app: a thick edge underneath that it sinks into when
/// pressed. Pro is a [AppButtonKind.primary] like any other - green, never gold.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = AppButtonKind.primary,
    this.size = AppButtonSize.medium,
    this.leading,
    this.trailing,
    this.leadingWidget,
    this.expand = true,
    this.loading = false,
    this.height,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonKind kind;
  final AppButtonSize size;
  final IconData? leading;
  final IconData? trailing;

  /// Anything richer than an icon in front of the label - a provider's logo.
  final Widget? leadingWidget;

  /// Fills the line; off for a button that shares its row.
  final bool expand;
  final bool loading;

  /// Overrides the height of [size].
  final double? height;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final (Color bg, Color fg, Color? border, Color? edge) = switch (kind) {
      AppButtonKind.primary => (
        AppTheme.lightTeal,
        Colors.white,
        null,
        AppTheme.tealEdge,
      ),
      AppButtonKind.secondary => (
        AppTheme.surface,
        AppTheme.ink,
        AppTheme.ruleStrong,
        AppTheme.ruleStrong,
      ),
      AppButtonKind.danger => (
        AppTheme.surface,
        AppTheme.danger,
        AppTheme.ruleStrong,
        AppTheme.ruleStrong,
      ),
      AppButtonKind.ok => (
        AppTheme.lightPositive,
        Colors.white,
        null,
        const Color(0xFF047A55),
      ),
      AppButtonKind.bad => (
        AppTheme.lightDestructive,
        Colors.white,
        null,
        const Color(0xFFB01E1E),
      ),
      AppButtonKind.text => (Colors.transparent, AppTheme.tealStrong, null, null),
      AppButtonKind.off => (AppTheme.rule, AppTheme.inkFaint, null, null),
    };
    final small = size == AppButtonSize.small;
    final minHeight =
        height ??
        switch (size) {
          AppButtonSize.small => 36.0,
          AppButtonSize.medium => 44.0,
          AppButtonSize.large => 48.0,
        };
    final radius = BorderRadius.circular(small ? 10 : 12);
    final enabled = onPressed != null && !loading && kind != AppButtonKind.off;

    final face = Container(
      constraints: BoxConstraints(minHeight: minHeight),
      width: expand ? double.infinity : null,
      padding: EdgeInsets.symmetric(horizontal: small ? 14 : 20, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        border: border == null ? null : Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (loading)
            SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: fg),
            )
          else ...[
            if (leadingWidget != null) ...[
              leadingWidget!,
              const SizedBox(width: 10),
            ] else if (leading != null) ...[
              Icon(leading, size: small ? 16 : 19, color: fg),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: AppTheme.buttonLabel.copyWith(
                  fontSize: small ? 13.5 : 15,
                  height: 1.25,
                  color: fg,
                ),
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 8),
              Icon(trailing, size: small ? 16 : 18, color: fg),
            ],
          ],
        ],
      ),
    );

    return Opacity(
      opacity: enabled || loading || kind == AppButtonKind.off ? 1 : 0.6,
      child: Semantics(
        button: true,
        enabled: enabled,
        child: edge == null
            ? Pressable(
                enabled: enabled,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: enabled ? AppHaptics.tap(onPressed) : null,
                  child: face,
                ),
              )
            : PressDown(
                enabled: enabled,
                depth: small ? 3 : 4,
                radius: radius,
                edge: edge,
                onTap: AppHaptics.tap(onPressed),
                child: face,
              ),
      ),
    );
  }
}

/// `.tile`: a white card on a 3 px edge that goes down when pressed. [selected]
/// draws the green outline of a choice.
class AppTile extends StatelessWidget {
  const AppTile({
    super.key,
    required this.child,
    this.onTap,
    this.selected = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    this.radius = AppTheme.radiusLg,
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final EdgeInsets padding;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final corners = BorderRadius.circular(radius);
    final line = selected ? AppTheme.lightTeal : AppTheme.rule;
    return Semantics(
      button: onTap != null,
      selected: selected,
      child: PressDown(
        enabled: onTap != null,
        depth: 3,
        pressedScale: 1,
        radius: corners,
        edge: line,
        onTap: AppHaptics.tap(onTap),
        child: Container(
          width: double.infinity,
          // A thicker outline takes its pixel from the padding, so nothing moves.
          padding: selected
              ? padding.subtract(const EdgeInsets.all(1))
              : padding,
          decoration: BoxDecoration(
            color: selected
                ? Color.alphaBlend(AppTheme.tealFaint, AppTheme.surface)
                : color ?? AppTheme.surface,
            borderRadius: corners,
            border: Border.all(color: line, width: selected ? 2 : 1),
          ),
          child: child,
        ),
      ),
    );
  }
}
