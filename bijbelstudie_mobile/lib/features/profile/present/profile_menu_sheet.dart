import 'package:flutter/material.dart';
import '../../../i18n/content.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../admin/present/admin_providers.dart';
import '../../auth/domain/display_name.dart';
import '../../auth/present/auth_controller.dart';
import '../../dashboard/present/dashboard_providers.dart';
import '../../feedback/present/feedback_sheet.dart';
import '../../feedback/present/rate_app.dart';
import '../../premium/domain/store_copy.dart';
import '../data/profile_model.dart';
import '../data/profile_repository.dart';
import 'profile_provider.dart';
import 'profile_ui.dart';
import '../../premium/present/pro_access_provider.dart';
import '../../premium/present/paywall_route.dart';
import '../../../i18n/i18n.dart';

/// The hamburger menu: everything the profile screen used to list as sections.
///
/// The screen itself is now the reader's numbers and activity, so the plain
/// navigation moved in here. Only destinations that exist are listed - Groepen
/// is absent because `/groups` redirects away for the MVP.
Future<void> showProfileMenuSheet(
  BuildContext context,
  WidgetRef ref,
  ProfileModel profile,
) {
  final isAdmin = ref.read(isAdminProvider);
  final isPro = profile.isPro || ref.read(hasProProvider);

  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: const Color(0x80000000),
    builder: (sheetContext) {
      // Navigating has to outlive the sheet: pop first, then use the screen's
      // context, or go_router rebuilds under a route that is being removed.
      void go(void Function() action) {
        Navigator.of(sheetContext).pop();
        action();
      }

      // A plain scroll view swallowed the downward drag, so the sheet could
      // only be closed by finding the barrier above it. The draggable sheet
      // takes the drag itself once the list is at the top, and pulling it
      // down to minChildSize dismisses it; the close button is for whoever
      // does not discover that.
      //
      // The builder's own context is deliberately unnamed: the row callbacks
      // must keep capturing the screen's `context`, not the sheet's.
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: .92,
        minChildSize: .4,
        maxChildSize: .92,
        builder: (_, scrollController) => ProfileSheetBody(
          controller: scrollController,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ProfileSheetTitle(tr('profile.profile_menu_sheet.menu')),
              ProfileRowGroup(
                children: [
                  _row(
                    LucideIcons.notebookPen,
                    tr('profile.profile_menu_sheet.notities-en-markeringen'),
                    () => go(() => context.go('/notes')),
                  ),
                  _row(
                    LucideIcons.heart,
                    tr('profile.profile_menu_sheet.favoriete-teksten'),
                    () => go(() => context.push('/profile/favorieten')),
                  ),
                  if (content.dutchExtras) _row(
                    LucideIcons.library,
                    tr('profile.profile_menu_sheet.bibliotheek'),
                    () => go(() => context.go('/bronnen')),
                  ),
                  _row(
                    LucideIcons.search,
                    tr('profile.profile_menu_sheet.zoeken'),
                    () => go(() => context.push('/search')),
                  ),
                  // Guideline 3.1.1: a subscriber - certainly a web
                  // subscriber - is never pointed at the paywall. They get
                  // their status instead: /premium shows a subscriber that
                  // Pro is active, with the manage-subscription link.
                  if (isPro)
                    _row(
                      LucideIcons.award,
                      tr('profile.profile_menu_sheet.abonnement'),
                      () => go(() => context.push('/premium')),
                    )
                  else
                    _row(
                      LucideIcons.award,
                      tr('profile.profile_menu_sheet.bijbelstudie-pro'),
                      () => go(() => openPaywall(context, source: 'app_profile')),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              ProfileRowGroup(
                children: [
                  // Beheer is invisible to everyone else; /api/v1/admin/*
                  // re-checks the account server-side regardless.
                  if (isAdmin)
                    _row(
                      LucideIcons.shield,
                      tr('profile.profile_menu_sheet.beheer'),
                      () => go(() => context.push('/admin')),
                    ),
                  _row(
                    LucideIcons.slidersHorizontal,
                    tr('profile.profile_menu_sheet.lezen-en-meldingen'),
                    () => go(() => context.push('/settings')),
                  ),
                  _row(
                    LucideIcons.compass,
                    tr('profile.profile_menu_sheet.rondleiding-opnieuw-bekijken'),
                    () => go(() => context.push('/tour')),
                  ),
                  _row(
                    LucideIcons.messageSquare,
                    tr('profile.profile_menu_sheet.feedback-geven'),
                    () => go(() => showFeedbackSheet(context, ref)),
                  ),
                  // The one place the app may send someone to the store
                  // listing. A row the reader taps themselves is not a
                  // prompt, so this is allowed where an automatic hand-off
                  // would not be - and it is the only way in for someone
                  // whose system quota for the native sheet is spent. The
                  // store is named because the row leaves the app.
                  _row(
                    LucideIcons.star,
                    tr('profile.profile_menu_sheet.beoordeel-de-app-in', {'storeInSentence': StoreCopy.storeInSentence}),
                    () => go(() => openStoreListingForReview(ref)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ProfileRowGroup(
                children: [
                  _row(
                    LucideIcons.shieldCheck,
                    tr('profile.profile_menu_sheet.privacybeleid'),
                    () => go(() => _open(AppConfig.privacyPolicyUrl)),
                  ),
                  _row(
                    LucideIcons.fileText,
                    tr('profile.profile_menu_sheet.gebruiksvoorwaarden'),
                    () => go(() => _open(AppConfig.termsOfUseUrl)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ProfileRowGroup(
                children: [
                  // An action on the account rather than a destination: red,
                  // and no chevron promising a screen that never opens.
                  ProfileRow(
                    icon: LucideIcons.logOut,
                    label: tr('profile.profile_menu_sheet.uitloggen'),
                    danger: true,
                    onTap: () => go(() => _logout(context, ref)),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

ProfileRow _row(String icon, String label, VoidCallback onTap) =>
    ProfileRow(icon: icon, label: label, onTap: onTap, chevron: true);

/// Signs out the same way the profile screen does: clear the session, then
/// send the router to `/login`. `go` has already popped the sheet, so the
/// redirect lands on a route that is still mounted.
Future<void> _logout(BuildContext context, WidgetRef ref) async {
  await ref.read(authControllerProvider.notifier).logout();
  if (context.mounted) context.go('/login');
}

Future<void> _open(String url) async {
  final uri = Uri.tryParse(url);
  if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// The rename dialog, opened from the pencil beside the name.
///
/// The profile photo has its own flow (`profile_avatar_editor.dart`, backed by
/// `POST /me/avatar`); this one edits the name via `PATCH /me`.
Future<void> showProfileNameDialog(
  BuildContext context,
  WidgetRef ref,
  ProfileModel profile,
) async {
  final isPlaceholder = isPlaceholderName(profile.name, profile.email);
  final controller = TextEditingController(
    text: isPlaceholder ? '' : profile.name,
  );
  final name = await showDialog<String>(
    context: context,
    builder: (dialogContext) {
      AppTheme.dependOn(dialogContext);
      void save() => Navigator.of(dialogContext).pop(controller.text.trim());
      return ProfileDialogFrame(
        maxWidth: 334,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tr('profile.profile_menu_sheet.naam-wijzigen'), style: AppTheme.h2),
            const SizedBox(height: 14),
            Text(
              tr('profile.profile_menu_sheet.je-naam'),
              style: AppTheme.meta.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Semantics(
              label: tr('profile.profile_menu_sheet.je-naam'),
              child: TextField(
                controller: controller,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  hintText: isPlaceholder ? tr('profile.profile_menu_sheet.vul-je-naam-in') : null,
                ),
                onSubmitted: (_) => save(),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Flexible(
                  child: AppButton(
                    label: tr('profile.profile_menu_sheet.annuleren'),
                    kind: AppButtonKind.text,
                    expand: false,
                    onPressed: () => Navigator.of(dialogContext).pop(),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: AppButton(label: tr('profile.profile_menu_sheet.opslaan'), expand: false, onPressed: save),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
  controller.dispose();

  if (name == null || name.isEmpty || name == profile.name) return;

  try {
    await ref.read(profileRepositoryProvider).updateProfile(name: name);
    ref.invalidate(profileProvider);
    ref.invalidate(dashboardProvider);
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(tr('profile.profile_menu_sheet.naam-opslaan-mislukt-probeer-het-opnieuw')),
      ),
    );
  }
}
