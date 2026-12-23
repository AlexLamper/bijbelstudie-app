import 'package:flutter/material.dart';

import 'app_button.dart';

/// Full-width button of the forms; [AppButton] draws it.
class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isSecondary;
  final Widget? leading;
  final double height;

  const PrimaryButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.isSecondary = false,
    this.leading,
    this.height = 48,
  });

  @override
  Widget build(BuildContext context) => AppButton(
    label: text,
    onPressed: onPressed,
    loading: isLoading,
    kind: isSecondary ? AppButtonKind.secondary : AppButtonKind.primary,
    leadingWidget: leading,
    height: height,
  );
}
