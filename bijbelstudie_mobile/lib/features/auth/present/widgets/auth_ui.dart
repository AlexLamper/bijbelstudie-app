import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/ui/lucide_icon.dart';
import '../../../../core/ui/press_down.dart';
import '../../../../core/ui/pressable.dart';
import '../../../onboarding/present/onboarding_ui.dart';
import '../../../../i18n/i18n.dart';

/// Opens a sign-in form as a page of its own.
Future<T?> openAuthPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

/// A whole screen for one sign-in form, in the look of the setup questions:
/// the back chevron, a heading, the form, and [footer] at the bottom.
class AuthPage extends StatelessWidget {
  const AuthPage({
    super.key,
    required this.title,
    this.sub,
    required this.onBack,
    required this.children,
    this.footer = const [],
  });

  final String title;
  final String? sub;
  final VoidCallback onBack;
  final List<Widget> children;
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 20, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  tooltip: tr('auth.widgets.auth_ui.terug'),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 44,
                    height: 44,
                  ),
                  onPressed: onBack,
                  icon: LucideIcon(
                    LucideIcons.chevronLeft,
                    size: 25,
                    color: AppTheme.inkMuted,
                  ),
                ),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(title, style: onboardingHeading()),
                              if (sub != null) ...[
                                const SizedBox(height: 6),
                                Text(sub!, style: onboardingSub),
                              ],
                              const SizedBox(height: 22),
                              ...children,
                            ],
                          ),
                          if (footer.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 16),
                              child: Column(children: footer),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Heb je al een account? Inloggen": the way to the other form.
class AuthSwitch extends StatelessWidget {
  const AuthSwitch({
    super.key,
    required this.question,
    required this.action,
    required this.onTap,
  });

  final String question;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return TextButton(
      onPressed: onTap,
      child: Text.rich(
        TextSpan(
          style: AppTheme.meta.copyWith(
            fontSize: 13.5,
            color: AppTheme.inkSoft,
          ),
          children: [
            TextSpan(text: '$question '),
            TextSpan(
              text: action,
              style: TextStyle(
                color: AppTheme.tealStrong,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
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
                        ? tr('auth.widgets.auth_ui.wachtwoord-verbergen')
                        : tr('auth.widgets.auth_ui.wachtwoord-tonen'),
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
