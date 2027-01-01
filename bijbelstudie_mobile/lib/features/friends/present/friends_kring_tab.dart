import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import 'friends_kit.dart';
import '../data/friend_models.dart';
import 'friend_list_row.dart';
import 'friend_post_card.dart' show FriendAvatar;
import 'friend_rows.dart' show FriendRequestRow;
import 'friends_error_card.dart';
import 'people_to_add_section.dart';
import 'friends_people_tab.dart' show FriendsNobody;
import 'friends_providers.dart';
import 'friends_screen.dart' show InviteFriendsCard;
import '../../../i18n/i18n.dart';

/// Lowercases and strips the Dutch/Western diacritics so "Joel" finds "Joël".
String foldForSearch(String input) {
  const from = 'àáâãäåçèéêëìíîïñòóôõöùúûüýÿ';
  const to = 'aaaaaaceeeeiiiinooooouuuuyy';
  final out = StringBuffer();
  for (final unit in input.toLowerCase().runes) {
    final ch = String.fromCharCode(unit);
    final i = from.indexOf(ch);
    out.write(i >= 0 ? to[i] : ch);
  }
  return out.toString();
}

/// The "Je vrienden" tab: a request banner, a live name filter and one card
/// with the kring. [outgoing] draws the verzoeken the reader sent and
/// [blocked] the blocked list; both stay owned by the screen.
class FriendsKringTab extends ConsumerStatefulWidget {
  const FriendsKringTab({
    super.key,
    required this.outgoing,
    required this.blocked,
    required this.onDiscover,
  });

  /// Opens the Ontdek tab, for the rest of the people.
  final VoidCallback onDiscover;

  final Widget Function(List<FriendRequestView> rows) outgoing;
  final Widget blocked;

  @override
  ConsumerState<FriendsKringTab> createState() => _FriendsKringTabState();
}

class _FriendsKringTabState extends ConsumerState<FriendsKringTab> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _clear() {
    _controller.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final async = ref.watch(friendsKringProvider);
    final kring = async.value;
    final failed = kring == null && async.hasError;
    final requests = ref.watch(friendsRequestsProvider).value;
    final outgoing = requests?.outgoing ?? const <FriendRequestView>[];
    final incoming = requests?.incoming ?? const <FriendRequestView>[];
    final friends = kring?.friends ?? const <FriendSummary>[];

    final needle = foldForSearch(_query.trim());
    final shown = needle.isEmpty
        ? friends
        : [
            for (final f in friends)
              if (foldForSearch(f.name).contains(needle)) f,
          ];

    return ListView(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 40 + MediaQuery.paddingOf(context).bottom),
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (incoming.isNotEmpty) ...[
          _RequestBanner(incoming: incoming),
          const SizedBox(height: 22),
        ],
        if (failed && !FriendsErrorCard.isQuiet(async.error))
          FriendsErrorCard(
            failure: async.error!,
            onRetry: () async {
              ref.invalidate(friendsKringProvider);
              try {
                await ref.read(friendsKringProvider.future);
              } catch (_) {}
            },
          )
        else if (kring == null && !failed && async.isLoading)
          const Padding(padding: EdgeInsets.all(32), child: AppLoader())
        else if (friends.isNotEmpty) ...[
          _SearchField(
            controller: _controller,
            onChanged: (value) => setState(() => _query = value),
            onClear: _clear,
          ),
          const SizedBox(height: 20),
          FriendsHeading(
            tr('friends.friends_kring_tab.je-kring'),
            trailing: Text(
              shown.length == 1 ? tr('friends.friends_kring_tab.1-vriend') : tr('friends.friends_kring_tab.vrienden', {'shown': shown.length}),
              style: AppTheme.meta.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
          const SizedBox(height: 10),
          if (shown.isEmpty)
            _NoMatch(query: _query.trim(), onClear: _clear)
          else
            FriendsRows(
              children: [
                for (final friend in shown)
                  FriendListRow(key: ValueKey(friend.userId), friend: friend),
              ],
            ),
        ],
        // Not while filtering: then the reader is looking for one name.
        if (needle.isEmpty)
          PeopleToAddSection(gapAbove: friends.isNotEmpty, onDiscover: widget.onDiscover),
        if (outgoing.isNotEmpty) ...[
          const SizedBox(height: 22),
          FriendsHeading(tr('friends.friends_kring_tab.verstuurd')),
          const SizedBox(height: 10),
          widget.outgoing(outgoing),
        ],
        const SizedBox(height: 22),
        InviteFriendsCard(secondary: friends.isNotEmpty),
        widget.blocked,
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: tr('friends.friends_kring_tab.zoek-in-je-vrienden'),
        isDense: true,
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 14, right: 10),
          child: LucideIcon(LucideIcons.search, size: 19, color: AppTheme.inkMuted),
        ),
        prefixIconConstraints: const BoxConstraints(minHeight: 44),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: tr('friends.friends_kring_tab.zoekopdracht-wissen'),
                  icon: LucideIcon(LucideIcons.x, size: 18, color: AppTheme.inkMuted),
                  onPressed: onClear,
                ),
        ),
      ),
    );
  }
}

class _NoMatch extends StatelessWidget {
  const _NoMatch({required this.query, required this.onClear});

  final String query;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return FriendsNobody(
      title: tr('friends.friends_kring_tab.geen-vrienden-gevonden-voor', {'query': query}),
      description: tr('friends.friends_kring_tab.controleer-de-spelling-of-zoek-op'),
      action: AppButton(
        label: tr('friends.friends_kring_tab.wis-zoekopdracht'),
        kind: AppButtonKind.secondary,
        expand: false,
        onPressed: onClear,
      ),
    );
  }
}

/// "Vriendschapsverzoeken" banner; tapping opens a sheet with the real
/// accept / decline rows.
class _RequestBanner extends StatelessWidget {
  const _RequestBanner({required this.incoming});

  final List<FriendRequestView> incoming;

  String get _line {
    String first(FriendRequestView r) {
      final n = r.user.name.trim();
      return n.isEmpty ? tr('friends.friends_kring_tab.iemand') : n.split(' ').first;
    }

    if (incoming.length == 1) return tr('friends.friends_kring_tab.wacht-op-je', {'incoming': first(incoming[0])});
    if (incoming.length == 2) {
      return tr('friends.friends_kring_tab.en-wachten-op-je', {'incoming': first(incoming[0]), 'incoming2': first(incoming[1])});
    }
    return tr('friends.friends_kring_tab.en-anderen-wachten-op-je', {'incoming': first(incoming[0]), 'incoming2': first(incoming[1]), 'incoming3': incoming.length - 2});
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final a = incoming[0].user;
    final b = incoming.length > 1 ? incoming[1].user : null;

    return AppTile(
      onTap: () => _showRequestsSheet(context),
      child: Row(
            children: [
              SizedBox(
                width: b == null ? 44 : 70,
                height: 44,
                child: Stack(
                  children: [
                    if (b != null)
                      Positioned(
                        left: 26,
                        child: FriendAvatar(name: b.name, image: b.image, size: 44),
                      ),
                    Positioned(
                      left: 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: b == null ? Colors.transparent : AppTheme.surface,
                            width: 2.5,
                          ),
                        ),
                        child: FriendAvatar(name: a.name, image: a.image, size: 44),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            tr('friends.friends_kring_tab.vriendschapsverzoeken'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: friendNameStyle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          constraints: const BoxConstraints(minWidth: 22),
                          height: 22,
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppTheme.tealFill,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${incoming.length}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      _line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.meta,
                    ),
                  ],
                ),
              ),
              LucideIcon(LucideIcons.chevronRight, size: 20, color: AppTheme.inkMuted),
            ],
          ),
    );
  }

  void _showRequestsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _RequestsSheet(),
    );
  }
}

/// The incoming verzoeken with the existing accept / decline row. Rows drop
/// out as they are answered; the sheet closes itself when the last is gone.
class _RequestsSheet extends ConsumerWidget {
  const _RequestsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    AppTheme.dependOn(context);
    final incoming =
        ref.watch(friendsRequestsProvider).value?.incoming ?? const <FriendRequestView>[];
    ref.listen(friendsRequestsProvider, (_, next) {
      final value = next.value;
      if (value != null && value.incoming.isEmpty && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    });

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
              child: Text(tr('friends.friends_kring_tab.vriendschapsverzoeken-2', {'incoming': incoming.length}), style: AppTheme.h2),
            ),
            for (var i = 0; i < incoming.length; i++) ...[
              if (i > 0)
                Divider(height: 1, thickness: 1, indent: 16, endIndent: 16, color: AppTheme.rule),
              FriendRequestRow(
                key: ValueKey(incoming[i].id),
                request: incoming[i],
                incoming: true,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
