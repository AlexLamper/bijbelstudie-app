import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/pressable.dart';
import '../../learn/present/learn_ui.dart';
import '../../learn/present/path_art/art_reading_sill.dart';
import '../../learn/present/path_art/path_art.dart';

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
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: _ReadingSill(size: art)),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTheme.displaySmall,
            ),
            const SizedBox(height: 6),
            Text(
              body,
              textAlign: TextAlign.center,
              style: AppTheme.bodyStrong.copyWith(
                fontWeight: FontWeight.w400,
                color: AppTheme.inkMuted,
              ),
            ),
            const SizedBox(height: 22),
            LearnButton(
              label: 'Verder leren',
              onPressed: () => Navigator.of(context).pop(false),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: AppHaptics.tap(() => Navigator.of(context).pop(true)),
              style: TextButton.styleFrom(
                // The dark theme's destructive red sinks into the sheet.
                foregroundColor: AppTheme.isDark
                    ? const Color(0xFFF87171)
                    : AppTheme.destructive,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: AppTheme.bodyStrong.copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('Stoppen'),
            ),
          ],
        ),
      ),
    );
  }
}

/// The reading sill, moving at the calm pace of the path's drawings (about 30 frames a
/// second) and standing still when the reader asked for less motion.
class _ReadingSill extends StatefulWidget {
  const _ReadingSill({required this.size});

  final double size;

  @override
  State<_ReadingSill> createState() => _ReadingSillState();
}

class _ReadingSillState extends State<_ReadingSill>
    with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((elapsed) {
    final now = elapsed.inMicroseconds / 1e6;
    if (now - _time.value >= 1 / 30) _time.value = now;
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ticker.stop();
      _time.value = 0;
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _SillPainter(_time, AppTheme.rule),
        ),
      ),
    );
  }
}

class _SillPainter extends CustomPainter {
  _SillPainter(this.time, this.ground) : super(repaint: time);

  final ValueNotifier<double> time;
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 200);
    paintArtGround(canvas, ground);
    paintReadingSill(canvas, time.value);
  }

  @override
  bool shouldRepaint(_SillPainter old) => old.ground != ground;
}
