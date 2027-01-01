import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/user_avatar.dart';
import '../../friends/present/friends_kit.dart';
import '../data/groups_repository.dart';
import '../../../i18n/i18n.dart';

/// `/groepen/[id]` - the group's wall, its roster, and the invite code.
class GroupDetailScreen extends ConsumerStatefulWidget {
  const GroupDetailScreen({super.key, required this.groupId});

  final String groupId;

  @override
  ConsumerState<GroupDetailScreen> createState() => _GroupDetailScreenState();
}

class _GroupDetailScreenState extends ConsumerState<GroupDetailScreen> {
  final _composer = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _composer.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final content = _composer.text.trim();
    if (content.isEmpty || _sending) return;

    setState(() => _sending = true);
    try {
      await ref.read(groupsRepositoryProvider).postMessage(widget.groupId, content);
      _composer.clear();
      ref.invalidate(groupMessagesProvider(widget.groupId));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('groups.group_detail_screen.bericht-niet-verstuurd'))),
        );
      }
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _leave() async {
    final failure = await ref.read(groupsRepositoryProvider).leave(widget.groupId);
    if (!mounted) return;
    if (failure != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failure)));
      return;
    }
    ref.invalidate(groupsProvider);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final detail = ref.watch(groupDetailProvider(widget.groupId));
    final messages = ref.watch(groupMessagesProvider(widget.groupId));

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: FriendsHeader(
        title: detail.value?.group.name ?? tr('groups.group_detail_screen.groep'),
        actions: [
          PopupMenuButton<String>(
            tooltip: tr('groups.group_detail_screen.meer'),
            icon: LucideIcon(LucideIcons.ellipsis, size: 20, color: AppTheme.inkMuted),
            position: PopupMenuPosition.under,
            color: AppTheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: AppTheme.rule),
            ),
            onSelected: (value) {
              if (value == 'leave') _leave();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'leave',
                child: Row(
                  children: [
                    LucideIcon(LucideIcons.logOut, size: 19, color: AppTheme.inkMuted),
                    const SizedBox(width: 12),
                    Text(tr('groups.group_detail_screen.groep-verlaten')),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: detail.when(
        loading: () => const AppLoader(),
        error: (error, _) => AppEmptyState(
          icon: Icons.wifi_off_outlined,
          title: tr('groups.group_detail_screen.groep-niet-geladen'),
          description: '$error',
        ),
        data: (data) => Column(
          children: [
            _GroupHeader(detail: data),
            const RuleLine(),
            Expanded(
              child: messages.when(
                loading: () => const AppLoader(),
                error: (_, __) => AppEmptyState(
                  icon: Icons.forum_outlined,
                  title: tr('groups.group_detail_screen.berichten-niet-geladen'),
                  description: tr('groups.group_detail_screen.controleer-je-verbinding'),
                ),
                data: (list) => list.isEmpty
                    ? AppEmptyState(
                        icon: Icons.forum_outlined,
                        title: tr('groups.group_detail_screen.nog-geen-berichten'),
                        description: tr('groups.group_detail_screen.schrijf-het-eerste-bericht-van-deze'),
                      )
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        itemCount: list.length,
                        itemBuilder: (context, index) =>
                            _MessageBubble(message: list[index]),
                      ),
              ),
            ),
            const RuleLine(),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _composer,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: tr('groups.group_detail_screen.schrijf-een-bericht'),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    AppButton(
                      label: tr('groups.group_detail_screen.plaatsen'),
                      expand: false,
                      onPressed: _sending ? null : _send,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.detail});

  final GroupDetail detail;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final scheme = Theme.of(context).colorScheme;
    final group = detail.group;

    return Container(
      width: double.infinity,
      color: scheme.surface,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (group.description.isNotEmpty) ...[
            Text(group.description, style: AppTheme.body),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SiteBadge.neutral(
                '${group.memberCount} '
                '${group.memberCount == 1 ? tr('groups.group_detail_screen.lid') : tr('groups.group_detail_screen.leden')}',
              ),
              if (group.assignment != null)
                SiteBadge.teal(
                  tr('groups.group_detail_screen.deze-week', {'assignment': group.assignment}),
                  icon: Icons.assignment_outlined,
                ),
              if (group.inviteCode != null)
                // Tapping copies it - an invite code is meant to be passed on.
                InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: group.inviteCode!));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(tr('groups.group_detail_screen.uitnodigingscode-gekopieerd'))),
                    );
                  },
                  borderRadius: BorderRadius.circular(AppTheme.radiusPill),
                  child: SiteBadge(
                    tr('groups.group_detail_screen.code', {'inviteCode': group.inviteCode}),
                    icon: Icons.copy_outlined,
                    foreground: AppTheme.inkMuted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: detail.members.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final member = detail.members[index];
                return Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: UserAvatar(
                    name: member.name,
                    image: member.image,
                    size: 24,
                  ),
                  label: Text(member.isSelf ? tr('groups.group_detail_screen.jij') : member.name),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final GroupMessage message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isPrayer = message.type == 'gebedsverzoek';
    final isAnnouncement = message.type == 'aankondiging';

    return Align(
      alignment: message.isSelf ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
        ),
        decoration: BoxDecoration(
          color: message.isSelf ? AppTheme.tealFill : scheme.surface,
          border: message.isSelf ? null : Border.all(color: scheme.outline),
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!message.isSelf)
              Text(
                message.authorName,
                style: AppTheme.meta.copyWith(
                  color: AppTheme.tealStrong,
                  fontWeight: FontWeight.w700,
                ),
              ),
            if (isPrayer || isAnnouncement)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 4),
                child: Text(
                  isPrayer ? tr('groups.group_detail_screen.gebedsverzoek') : tr('groups.group_detail_screen.aankondiging'),
                  style: AppTheme.overline.copyWith(
                    color: message.isSelf
                        ? Colors.white.withValues(alpha: 0.85)
                        : AppTheme.flame,
                  ),
                ),
              ),
            Text(
              message.content,
              style: TextStyle(
                fontFamily: AppTheme.sansFontName,
                fontSize: 14,
                height: 1.5,
                color: message.isSelf ? Colors.white : scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
