import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../commentary/present/commentary_jump.dart';
import '../../study/present/study_pane_controller.dart';
import '../domain/bible_models.dart';
import '../domain/version_catalog.dart';
import 'bible_providers.dart';
import 'reader_chrome.dart';
import 'source_picker_sheet.dart';
import '../../../i18n/i18n.dart';

/// The first row of the header both halves of `/studie` share: where you are,
/// and which half you are looking at.
///
/// While the half on screen is scrolled down ([readerChromeVisibleProvider],
/// [materialsChromeVisibleProvider]) the row gets lower: a small title and a
/// slightly smaller switch. Beside the bible text the title then also names the
/// translation, "Genesis 12 | HSV".
class ReaderTitleBar extends ConsumerWidget {
  const ReaderTitleBar({
    super.key,
    required this.showMaterials,
    this.embedded = true,
  });

  /// Which segment reads as active. Only meaningful when [embedded] is true -
  /// see below.
  final bool showMaterials;

  /// True inside `/studie`, where both panes exist and the switch only flips
  /// [studyPaneProvider]. False for the standalone reader at `/read`, which
  /// has to go to `/studie` to show the other half.
  ///
  /// [studyPaneProvider] is global and sticky: leaving `/studie` on the
  /// Studie pane and then opening `/read` (e.g. from a note) would otherwise
  /// carry that flag over and light up "Studie" on a screen that is plainly
  /// showing bible text. `/read` IS the bible, so when not embedded this
  /// widget ignores [showMaterials] and always reads as "Bijbel" - tapping
  /// "Studie" still navigates to `/studie` as before.
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final location = ref.watch(readerLocationProvider);
    final materials = embedded && showMaterials;
    final low = !ref.watch(
      materials ? materialsChromeVisibleProvider : readerChromeVisibleProvider,
    );
    final versionName =
        (ref.watch(bibleVersionsProvider).value ?? const <BibleSource>[])
            .where((v) => v.id == location.versionId)
            .firstOrNull
            ?.name ??
        location.versionId;
    final code = VersionCatalog.shortCodeFor(id: location.versionId, name: versionName);
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    final control = AppSegmentedControl(
      labels: [tr('bible.reader_header.bijbel'), tr('bible.reader_header.studie')],
      selectedIndex: materials ? 1 : 0,
      onChanged: (index) {
        final controller = ref.read(studyPaneProvider.notifier);
        if (index == 0) {
          controller.showReader();
          return;
        }
        // Line the commentary up with where the reader is - only if the
        // reader moved since the last time, so flipping back and forth
        // never pulls the commentary away from where it was left.
        if (!materials) {
          ref.read(pendingCommentaryVerseProvider.notifier).syncToReader();
        }
        controller.showMaterials();
        // The standalone reader has no materials pane to reveal, so the
        // switch is the way into the split screen rather than a toggle.
        if (!embedded) context.push('/study');
      },
    );

    return TweenAnimationBuilder<double>(
      tween: Tween(end: low ? 1 : 0),
      duration: still ? Duration.zero : ReaderChromeReveal.duration,
      curve: Curves.easeOutCubic,
      builder: (context, t, _) {
        final size = lerpDouble(22, 15, t)!;
        return Padding(
          padding: EdgeInsets.only(top: lerpDouble(8, 0, t)!),
          child: SizedBox(
            height: lerpDouble(40, 34, t),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    header: true,
                    label: tr('bible.reader_header.boek-en-hoofdstuk-kiezen', {'book': location.book, 'chapter': location.chapter}),
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => showBookPickerSheet(context, ref),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        // Smaller rather than cut off: the longest book names
                        // are the ones a reader has to be able to tell apart.
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            children: [
                              Text(
                                refLabel('${location.book} ${location.chapter}'),
                                maxLines: 1,
                                style: AppTheme.h1.copyWith(
                                  fontSize: size,
                                  height: 1.3,
                                  letterSpacing: lerpDouble(-0.4, -0.1, t),
                                ),
                              ),
                              if (t > 0 && !materials)
                                ClipRect(
                                  child: Align(
                                    widthFactor: t,
                                    alignment: Alignment.centerLeft,
                                    child: Opacity(
                                      opacity: t,
                                      child: Text.rich(
                                        TextSpan(
                                          children: [
                                            TextSpan(
                                              text: ' | ',
                                              style: TextStyle(color: AppTheme.ruleStrong),
                                            ),
                                            TextSpan(text: code),
                                          ],
                                        ),
                                        maxLines: 1,
                                        style: AppTheme.h1.copyWith(
                                          fontSize: size,
                                          height: 1.3,
                                          letterSpacing: -0.1,
                                          color: AppTheme.tealStrong,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              SizedBox(width: lerpDouble(6, 4, t)),
                              LucideIcon(
                                LucideIcons.chevronDown,
                                size: lerpDouble(18, 14, t)!,
                                color: AppTheme.inkMuted,
                                strokeWidth: 2.4,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // 40 high with the header at rest, 34 while it is low.
                SizedBox(
                  height: lerpDouble(40, 34, t),
                  child: FittedBox(alignment: Alignment.centerRight, child: control),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
