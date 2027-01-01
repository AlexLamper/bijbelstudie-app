import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/page_header.dart';
import '../../../core/ui/skeleton.dart';
import '../../learn/present/path_art/path_art_view.dart';
import '../domain/bronnen_models.dart';
import 'bronnen_parts.dart';
import 'bronnen_providers.dart';
import 'bronnen_toc.dart';
import '../../../i18n/i18n.dart';

/// `/bronnen/:slug` - one work: what it is, where to start or resume, the
/// table of contents and where the text comes from.
class BronWorkScreen extends ConsumerWidget {
  const BronWorkScreen({super.key, required this.slug});

  final String slug;

  void _openSection(BuildContext context, String sectionId) {
    context.push('/bronnen/$slug/${Uri.encodeComponent(sectionId)}');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final work = ref.watch(bronWorkProvider(slug));
    final position = ref.watch(bronPositionProvider(slug)).value;

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      body: Column(
        children: [
          PageHeader(
            title: work.value?.shortTitle ?? tr('bronnen.work_screen.bibliotheek'),
            surface: true,
            hairline: true,
            topInset: MediaQuery.paddingOf(context).top,
            onBack: () => context.canPop() ? context.pop() : context.go('/bronnen'),
          ),
          Expanded(
            child: work.when(
              loading: () => const SkeletonList(rows: 6),
              error: (error, _) => AppEmptyState(
                icon: Icons.wifi_off_outlined,
                title: tr('bronnen.work_screen.tekst-niet-geladen'),
                description: '$error'.replaceFirst('Exception: ', ''),
                action: AppButton(
                  label: tr('bronnen.work_screen.opnieuw-proberen'),
                  expand: false,
                  onPressed: () => ref.invalidate(bronWorkProvider(slug)),
                ),
              ),
              data: (work) {
                final resume = position == null ? null : work.section(position);
                final heads = [for (final s in work.sections) s.head];
                void start() => _openSection(context, work.sections.first.id);
                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    44 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    Center(child: ArtPicture(artForWork(work.slug), size: 176)),
                    const SizedBox(height: 8),
                    Semantics(
                      header: true,
                      child: Text(work.title, textAlign: TextAlign.center, style: AppTheme.h1),
                    ),
                    if (work.byline.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(work.byline, textAlign: TextAlign.center, style: AppTheme.meta),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      work.countLabel,
                      textAlign: TextAlign.center,
                      style: AppTheme.meta.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (work.description.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(work.description, style: AppTheme.body),
                    ],
                    const SizedBox(height: 18),
                    if (resume != null) ...[
                      AppButton(
                        label: tr('bronnen.work_screen.verder-lezen', {'label': resume.label}),
                        onPressed: () => _openSection(context, resume.id),
                      ),
                      const SizedBox(height: 8),
                      AppButton(
                        label: tr('bronnen.work_screen.begin-met-lezen'),
                        kind: AppButtonKind.secondary,
                        onPressed: start,
                      ),
                    ] else
                      AppButton(label: tr('bronnen.work_screen.begin-met-lezen'), onPressed: start),
                    const SizedBox(height: 24),
                    Semantics(header: true, child: Text(tr('bronnen.work_screen.inhoud'), style: AppTheme.h2)),
                    const SizedBox(height: 12),
                    BronToc(
                      sections: heads,
                      currentId: resume?.id,
                      onOpen: (id) => _openSection(context, id),
                    ),
                    const SizedBox(height: 24),
                    _AboutText(work: work),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutText extends StatelessWidget {
  const _AboutText({required this.work});

  final BronWork work;

  Future<void> _openSource() async {
    final uri = Uri.tryParse(work.source.url);
    if (uri == null || !uri.hasScheme) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final hasUrl = work.source.url.isNotEmpty;
    final small = AppTheme.small.copyWith(height: 1.55);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: AppTheme.sunken,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: AppTheme.rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('bronnen.work_screen.over-deze-tekst'), style: AppTheme.h3),
          if (work.rights.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(work.rights, style: small),
          ],
          if (work.source.name.isNotEmpty)
            Semantics(
              link: hasUrl,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: hasUrl ? _openSource : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    tr('bronnen.work_screen.bron', {'name': work.source.name}),
                    style: small.copyWith(
                      fontWeight: FontWeight.w600,
                      color: hasUrl ? AppTheme.tealStrong : AppTheme.inkMuted,
                    ),
                  ),
                ),
              ),
            )
          else
            const SizedBox(height: 8),
          Text(tr('bronnen.work_screen.schriftteksten-uit-de-statenvertaling'), style: AppTheme.small),
        ],
      ),
    );
  }
}
