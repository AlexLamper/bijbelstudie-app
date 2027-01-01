import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/pressable.dart';
import '../../auth/present/auth_controller.dart';
import '../../learn/present/learn_ui.dart';
import '../../../i18n/i18n.dart';

/// Everything the owner needs to find a reported question again. It travels as
/// readable text in `POST /api/v1/feedback`, so no backend change is needed.
class QuestionReport {
  const QuestionReport({
    required this.page,
    required this.location,
    required this.question,
    this.options = const [],
    this.correct,
    this.picked,
    this.explanation,
  });

  /// Short "where", shown under the report in the admin console.
  final String page;

  /// Labelled lines: study, lesson, question number.
  final List<String> location;
  final String question;

  /// In the order of the content, not the shuffled order on screen.
  final List<String> options;

  /// What the app marked as correct.
  final String? correct;
  final String? picked;
  final String? explanation;

  /// The server cuts at 4000, so the explanation comes last: it is the one part
  /// that can be looked up again.
  String message(String reason, String note) {
    // i18n-off: this goes to the team, not to the reader.
    final text = [
      'Melding over een vraag: $reason',
      if (note.trim().isNotEmpty) 'Toelichting: ${note.trim()}',
      '',
      ...location,
      '',
      'Vraag: $question',
      if (options.isNotEmpty) 'Opties:',
      for (final option in options) '- $option',
      if (correct != null) 'Als juist gemarkeerd: $correct',
      if (picked != null) 'Gekozen door gebruiker: $picked',
      if (explanation?.trim().isNotEmpty ?? false)
        'Uitleg: ${explanation!.trim()}',
    ].join('\n');
    // i18n-on
    return text.length <= 4000 ? text : text.substring(0, 4000);
  }
}

/// The small flag beside a verdict.
class QuestionFlagButton extends StatelessWidget {
  const QuestionFlagButton({super.key, required this.report});

  final QuestionReport report;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tr('feedback.question_report.fout-in-deze-vraag-melden'),
    visualDensity: VisualDensity.compact,
    icon: Icon(Icons.flag_outlined, size: 22, color: AppTheme.inkMuted),
    onPressed: AppHaptics.tap(() => showQuestionReportSheet(context, report)),
  );
}

Future<void> showQuestionReportSheet(
  BuildContext context,
  QuestionReport report,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: AppTheme.surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
  ),
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: _ReportForm(report: report),
  ),
);

class _ReportForm extends ConsumerStatefulWidget {
  const _ReportForm({required this.report});

  final QuestionReport report;

  @override
  ConsumerState<_ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends ConsumerState<_ReportForm> {
  static final _reasons = [
    tr('feedback.question_report.de-vraag-klopt-niet'),
    tr('feedback.question_report.het-antwoord-is-niet-juist'),
    tr('feedback.question_report.spelfout'),
    tr('feedback.question_report.iets-anders'),
  ];

  final _note = TextEditingController();
  String? _reason;
  String? _error;
  bool _sending = false;
  bool _sent = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _reason;
    if (reason == null || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final page = widget.report.page;
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .post(
            '/feedback',
            data: {
              'category': 'bug',
              'page': page.length <= 200 ? page : page.substring(0, 200),
              'message': widget.report.message(reason, _note.text),
              'platform': defaultTargetPlatform == TargetPlatform.iOS
                  ? 'ios'
                  : 'android',
            },
          );
      if (!mounted) return;
      setState(() => _sent = true);
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = switch (e) {
          _ when e.response?.statusCode == 429 =>
            tr('feedback.question_report.je-hebt-vandaag-al-veel-meldingen'),
          _ when e.response == null =>
            tr('feedback.question_report.geen-verbinding-controleer-je-internet-en'),
          _ => tr('feedback.question_report.versturen-mislukt-probeer-het-later-opnieuw'),
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        22,
        20,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _sent ? _thanks() : _form(),
      ),
    );
  }

  List<Widget> _thanks() => [
    Icon(Icons.check_circle_rounded, size: 48, color: AppTheme.positive),
    const SizedBox(height: 12),
    Text(
      tr('feedback.question_report.bedankt'),
      textAlign: TextAlign.center,
      style: AppTheme.screenTitle.copyWith(fontSize: 22),
    ),
    const SizedBox(height: 6),
    Text(
      tr('feedback.question_report.je-melding-is-doorgestuurd'),
      textAlign: TextAlign.center,
      style: AppTheme.bodyMuted,
    ),
    const SizedBox(height: 20),
    LearnButton(
      label: tr('feedback.question_report.sluiten'),
      onPressed: () => Navigator.of(context).pop(),
    ),
  ];

  List<Widget> _form() => [
    Text(
      tr('feedback.question_report.wat-klopt-er-niet'),
      style: AppTheme.screenTitle.copyWith(fontSize: 21),
    ),
    const SizedBox(height: 14),
    for (final reason in _reasons)
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: _option(reason),
      ),
    const SizedBox(height: 4),
    TextField(
      controller: _note,
      minLines: 2,
      maxLines: 4,
      maxLength: 500,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(
        hintText: tr('feedback.question_report.toelichting-niet-verplicht'),
        counterText: '',
      ),
    ),
    if (_error != null) ...[
      const SizedBox(height: 10),
      Text(
        _error!,
        style: AppTheme.bodyStrong.copyWith(color: AppTheme.destructive),
      ),
    ],
    const SizedBox(height: 14),
    LearnButton(
      label: _sending ? tr('feedback.question_report.versturen') : tr('feedback.question_report.doorsturen'),
      kind: _reason == null ? LearnBtnKind.off : LearnBtnKind.primary,
      onPressed: _reason == null || _sending ? null : _send,
    ),
  ];

  Widget _option(String reason) {
    final picked = _reason == reason;
    return Semantics(
      button: true,
      selected: picked,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          AppHaptics.selection();
          setState(() => _reason = reason);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            color: picked ? AppTheme.tealWash : AppTheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: picked ? AppTheme.teal : AppTheme.ruleStrong,
              width: picked ? 2 : 1.5,
            ),
          ),
          child: Text(
            reason,
            style: AppTheme.bodyStrong.copyWith(fontSize: 16),
          ),
        ),
      ),
    );
  }
}
