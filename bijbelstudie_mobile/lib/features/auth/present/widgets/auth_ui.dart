import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/lucide_icon.dart';
import '../../../../core/ui/press_down.dart';
import '../../../../core/ui/pressable.dart';

/// Opens one of the sign-in sheets: white, 24 round at the top, with a grab.
Future<T?> showAuthSheet<T>(BuildContext context, Widget child) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.surface,
    barrierColor: const Color(0x80000000),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        16 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.viewPaddingOf(context).bottom,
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
    ),
  );
}

/// The close cross of a sheet.
class SheetClose extends StatelessWidget {
  const SheetClose({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Sluiten',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 40, height: 40),
      onPressed: () => Navigator.of(context).pop(),
      icon: LucideIcon(LucideIcons.x, size: 22, color: AppTheme.inkMuted),
    );
  }
}

/// A label over a 44 high field; [password] adds the eye.
class AuthField extends StatefulWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    this.password = false,
    this.keyboardType = TextInputType.text,
    this.autofill,
    this.action = TextInputAction.next,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final bool password;
  final TextInputType keyboardType;
  final String? autofill;
  final TextInputAction action;

  @override
  State<AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<AuthField> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    // A capitalised or autocorrected address is another string to the server.
    final isEmail = widget.keyboardType == TextInputType.emailAddress;
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: AppTheme.meta.copyWith(
            fontWeight: FontWeight.w600,
            color: AppTheme.inkSoft,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: widget.controller,
          obscureText: widget.password && !_shown,
          keyboardType: widget.keyboardType,
          textInputAction: widget.action,
          autofillHints: widget.autofill == null ? null : [widget.autofill!],
          autocorrect: !isEmail && !widget.password,
          enableSuggestions: !isEmail && !widget.password,
          textCapitalization: isEmail || widget.password
              ? TextCapitalization.none
              : TextCapitalization.words,
          style: AppTheme.body.copyWith(color: AppTheme.ink),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: AppTheme.surface,
            hintText: widget.hint,
            hintStyle: AppTheme.body.copyWith(color: AppTheme.inkFaint),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            enabledBorder: border(AppTheme.ruleStrong),
            border: border(AppTheme.ruleStrong),
            focusedBorder: border(AppTheme.lightTeal, 1.5),
            suffixIconConstraints: const BoxConstraints(
              minWidth: 44,
              minHeight: 40,
            ),
            suffixIcon: widget.password
                ? IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 40,
                      height: 40,
                    ),
                    tooltip: _shown
                        ? 'Wachtwoord verbergen'
                        : 'Wachtwoord tonen',
                    onPressed: () => setState(() => _shown = !_shown),
                    icon: LucideIcon(
                      _shown ? LucideIcons.eyeOff : LucideIcons.eye,
                      size: 20,
                      color: AppTheme.inkMuted,
                    ),
                  )
                : null,
          ),
        ),
      ],
    );
  }
}

/// Sign in with Apple in the shape of the other buttons: black on a grey edge,
/// white in dark.
class AppleButton extends StatelessWidget {
  const AppleButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.height = 48,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final face = AppTheme.isDark ? Colors.white : Colors.black;
    final ink = AppTheme.isDark ? Colors.black : Colors.white;
    final radius = BorderRadius.circular(12);
    return Opacity(
      opacity: onPressed == null ? 0.6 : 1,
      child: Semantics(
        button: true,
        label: semanticLabel,
        child: PressDown(
          enabled: onPressed != null,
          depth: 4,
          radius: radius,
          edge: AppTheme.isDark
              ? const Color(0xFFA1A1AA)
              : const Color(0xFF52525B),
          onTap: AppHaptics.tap(onPressed),
          child: Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(color: face, borderRadius: radius),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.apple, size: 22, color: ink),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.buttonLabel.copyWith(
                      fontSize: 15,
                      color: ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
