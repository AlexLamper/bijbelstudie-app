import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../auth/present/auth_controller.dart';
import '../../../i18n/i18n.dart';

/// `/feedback` on the website, as a sheet.
///
/// Reports land in the same collection the admin console reads, so an in-app
/// report is indistinguishable from a web one apart from its `page` field.
Future<void> showFeedbackSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.surface,
    barrierColor: const Color(0x80000000),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: const _FeedbackForm(),
    ),
  );
}

class _FeedbackForm extends ConsumerStatefulWidget {
  const _FeedbackForm();

  @override
  ConsumerState<_FeedbackForm> createState() => _FeedbackFormState();
}

class _FeedbackFormState extends ConsumerState<_FeedbackForm> {
  static final _categories = {
    'bug': tr('feedback.feedback_sheet.er-gaat-iets-mis'),
    'feature': tr('feedback.feedback_sheet.idee-of-verzoek'),
    'praise': tr('feedback.feedback_sheet.compliment'),
    'other': tr('feedback.feedback_sheet.iets-anders'),
  };

  final _controller = TextEditingController();
  String _category = 'other';
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _controller.text.trim();
    if (message.isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .post(
            '/feedback',
            data: {'message': message, 'category': _category, 'page': 'app'},
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('feedback.feedback_sheet.bedankt-voor-je-feedback'))),
      );
    } on DioException {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('feedback.feedback_sheet.versturen-mislukt-probeer-het-opnieuw'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color),
    );
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
            Text(tr('feedback.feedback_sheet.feedback'), style: AppTheme.h1),
            const SizedBox(height: 2),
            Text(tr('feedback.feedback_sheet.wat-werkt-goed-en-wat-niet'), style: AppTheme.meta),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in _categories.entries)
                  _Chip(
                    label: entry.value,
                    selected: _category == entry.key,
                    onTap: () => setState(() => _category = entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              minLines: 4,
              maxLines: 8,
              autofocus: true,
              style: AppTheme.body.copyWith(height: 1.55, color: AppTheme.ink),
              decoration: InputDecoration(
                hintText: tr('feedback.feedback_sheet.je-bericht'),
                filled: true,
                fillColor: AppTheme.surface,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                enabledBorder: border(AppTheme.ruleStrong),
                border: border(AppTheme.ruleStrong),
                focusedBorder: border(AppTheme.lightTeal),
              ),
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder(
              valueListenable: _controller,
              builder: (context, value, _) {
                final empty = value.text.trim().isEmpty;
                return AppButton(
                  label: tr('feedback.feedback_sheet.versturen'),
                  kind: empty ? AppButtonKind.off : AppButtonKind.primary,
                  loading: _sending,
                  onPressed: empty || _sending ? null : _send,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// One kind of feedback to pick.
class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final line = selected ? AppTheme.lightTealStrong : AppTheme.rule;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppTheme.lightTealStrong : AppTheme.surface,
        shape: StadiumBorder(side: BorderSide(color: line)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: AppTheme.body.copyWith(
                  fontSize: 13.5,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : AppTheme.inkSoft,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
