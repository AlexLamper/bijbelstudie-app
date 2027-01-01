import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/page_header.dart';
import '../../friends/present/friends_kit.dart';
import '../data/groups_repository.dart';
import '../../premium/present/paywall_route.dart';
import '../../../i18n/i18n.dart';

/// `/groepen` - the study groups the reader is in, plus the public ones.
class GroupsScreen extends ConsumerWidget {
  const GroupsScreen({super.key});

  Future<void> _createGroup(BuildContext context, WidgetRef ref) async {
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();

    final created = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 30, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('groups.groups_screen.nieuwe-groep'), style: AppTheme.h2),
              const SizedBox(height: 14),
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: InputDecoration(labelText: tr('groups.groups_screen.naam')),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descriptionController,
                maxLines: 2,
                decoration: InputDecoration(labelText: tr('groups.groups_screen.omschrijving')),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: tr('groups.groups_screen.annuleren'),
                      kind: AppButtonKind.secondary,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppButton(
                      label: tr('groups.groups_screen.aanmaken'),
                      onPressed: () => Navigator.of(context).pop(true),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (created != true || nameController.text.trim().isEmpty) return;
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    final router = GoRouter.maybeOf(context);

    try {
      await ref
          .read(groupsRepositoryProvider)
          .createGroup(
            name: nameController.text.trim(),
            description: descriptionController.text.trim(),
          );
      ref.invalidate(groupsProvider);
    } on DioException catch (e) {
      // One group can be led for free; a second is Pro. The server says so
      // (`GROUP_LIMIT_REACHED`, same rule as the website) - joining a group
      // is never limited.
      final data = e.response?.data;
      final limit = data is Map && data['error'] == 'GROUP_LIMIT_REACHED';
      final message = data is Map ? data['message'] : null;
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            limit && message is String && message.isNotEmpty
                ? message
                : tr('groups.groups_screen.de-groep-kon-niet-worden-aangemaakt'),
          ),
          action: limit && router != null
              ? SnackBarAction(
                  label: tr('groups.groups_screen.bekijk-pro'),
                  onPressed: () =>
                      openPaywallWith(router, gate: PaywallGate.groups),
                )
              : null,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups = ref.watch(groupsProvider(null));
    AppTheme.dependOn(context);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppTheme.lightTeal,
        foregroundColor: Colors.white,
        elevation: 0,
        tooltip: tr('groups.groups_screen.nieuwe-groep'),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          side: BorderSide(color: AppTheme.tealEdge, width: 2),
        ),
        onPressed: () => _createGroup(context, ref),
        child: const LucideIcon(LucideIcons.plus, size: 24, color: Colors.white),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PageHeader(
              title: tr('groups.groups_screen.groepen'),
              subtitle: tr('groups.groups_screen.lees-samen-en-deel-wat-je'),
              onBack: Navigator.of(context).canPop()
                  ? () => Navigator.of(context).maybePop()
                  : null,
            ),
            Expanded(
              child: groups.when(
                loading: () => const AppLoader(),
                error: (error, _) => AppEmptyState(
                  icon: Icons.wifi_off_outlined,
                  title: tr('groups.groups_screen.groepen-niet-geladen'),
                  description: '$error',
                  action: AppButton(
                    label: tr('groups.groups_screen.opnieuw-proberen'),
                    expand: false,
                    onPressed: () => ref.invalidate(groupsProvider),
                  ),
                ),
                data: (list) {
                  if (list.isEmpty) {
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
                      children: [
                        AppCard(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
                          child: Column(
                            children: [
                              const FriendsArt('house', size: 104),
                              const SizedBox(height: 8),
                              Text(tr('groups.groups_screen.nog-geen-groepen'), style: AppTheme.h3),
                              const SizedBox(height: 4),
                              Text(
                                tr('groups.groups_screen.maak-een-groep-aan-en-nodig'),
                                textAlign: TextAlign.center,
                                style: AppTheme.meta,
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  }

                  final mine = list.where((g) => g.isMember).toList();
                  final others = list.where((g) => !g.isMember).toList();

                  return RefreshIndicator(
                    color: AppTheme.teal,
                    onRefresh: () async => ref.invalidate(groupsProvider),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 90),
                      children: [
                        if (mine.isNotEmpty) ...[
                          FriendsHeading(tr('groups.groups_screen.mijn-groepen')),
                          const SizedBox(height: 10),
                          for (final group in mine) ...[
                            _GroupCard(group: group),
                            const SizedBox(height: 10),
                          ],
                          const SizedBox(height: 12),
                        ],
                        if (others.isNotEmpty) ...[
                          FriendsHeading(tr('groups.groups_screen.openbare-groepen')),
                          const SizedBox(height: 10),
                          for (final group in others) ...[
                            _GroupCard(group: group),
                            const SizedBox(height: 10),
                          ],
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupCard extends ConsumerWidget {
  const _GroupCard({required this.group});

  final StudyGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);

    return AppTile(
      onTap: group.isMember
          ? () => context.push('/groups/${group.id}')
          : () async {
              final failure = await ref
                  .read(groupsRepositoryProvider)
                  .join(group.id);
              if (!context.mounted) return;
              if (failure != null) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(failure)));
                return;
              }
              ref.invalidate(groupsProvider);
            },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              LucideIcon(LucideIcons.users, size: 22, color: AppTheme.inkMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.name,
                      style: AppTheme.h3,
                    ),
                    Text(
                      '${group.memberCount} '
                      '${group.memberCount == 1 ? tr('groups.groups_screen.lid') : tr('groups.groups_screen.leden')}'
                      '${group.isPublic ? '' : tr('groups.groups_screen.besloten')}',
                      style: AppTheme.meta,
                    ),
                  ],
                ),
              ),
              if (group.isLeader) SiteBadge.teal(tr('groups.groups_screen.leider')),
              if (!group.isMember)
                Text(
                  tr('groups.groups_screen.deelnemen'),
                  style: AppTheme.link,
                ),
            ],
          ),
          if (group.description.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(group.description, style: AppTheme.body),
          ],
          if (group.assignment != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.assignment_outlined, size: 14, color: AppTheme.inkMuted),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(tr('groups.groups_screen.deze-week', {'assignment': group.assignment}), style: AppTheme.meta),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
