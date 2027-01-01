import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/pressable.dart';
import '../../learn/present/learn_ui.dart';
import '../../learn/present/path_art/path_art_view.dart';
import 'leerpad_widgets.dart';
import '../../../i18n/i18n.dart';

/// Asks, from the bottom of the screen, whether the reader really wants to
/// leave the lesson. True only for "Stoppen"; dismissing the sheet stays.
Future<bool> showStopLessonSheet(
  BuildContext context, {
  required String title,
  required String body,
}) async {
  final leave = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => StopLessonSheet(title: title, body: body),
  );
  return leave ?? false;
}

class StopLessonSheet extends StatelessWidget {
  const StopLessonSheet({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    // Smaller on a short screen, so both buttons stay in view.
    final art = (MediaQuery.sizeOf(context).height * .21).clamp(110.0, 172.0);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const LesGrab(),
            Center(child: ArtPicture('readingSill', size: art)),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: LesText.title),
            const SizedBox(height: 4),
            Text(
              body,
              textAlign: TextAlign.center,
              style: LesText.p.copyWith(color: AppTheme.inkMuted),
            ),
            const SizedBox(height: 20),
            LearnButton(
              label: tr('leerpad.stop_lesson_sheet.verder-leren'),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: AppHaptics.tap(() => Navigator.of(context).pop(true)),
              style: TextButton.styleFrom(
                // #DC2626; on dark its own lighter red.
                foregroundColor: AppTheme.danger,
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: AppTheme.buttonLabel,
              ),
              child: Text(tr('leerpad.stop_lesson_sheet.stoppen')),
            ),
          ],
        ),
      ),
    );
  }
}
