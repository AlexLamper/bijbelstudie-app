import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../data/friend_models.dart';
import 'friend_block_action.dart';
import 'friend_comments_sheet.dart';
import 'friend_post_card.dart';
import 'friend_profile_screen.dart' show openFriendProfile;
import 'friend_report_sheet.dart';
import 'friend_tap_target.dart';
import 'friends_providers.dart';

const _weekdays = [
  'maandag', 'dinsdag', 'woensdag', 'donderdag', 'vrijdag', 'zaterdag', 'zondag',
];
const _months = [
  'januari', 'februari', 'maart', 'april', 'mei', 'juni',
  'juli', 'augustus', 'september', 'oktober', 'november', 'december',
];

/// "Vandaag" / "Gisteren" / weekday, for the heading above one day's card.
String friendFeedDayTitle(DateTime day, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final diff = DateTime(today.year, today.month, today.day)
      .difference(DateTime(day.year, day.month, day.day))
      .inDays;
  if (diff == 0) return 'Vandaag';
  if (diff == 1) return 'Gisteren';
  final name = _weekdays[day.weekday - 1];
  return '${name[0].toUpperCase()}${name.substring(1)}';
}

/// "zondag 20 december".
String friendFeedDayDate(DateTime day) =>
    '${_weekdays[day.weekday - 1]} ${day.day} ${_months[day.month - 1]}';

String _clock(DateTime when) =>
    '${when.hour.toString().padLeft(2, '0')}:${when.minute.toString().padLeft(2, '0')}';

/// The Vriendenkring feed as a calm timeline: one heading per day, one white
/// card per day, one row per post. Wired to [friendsFeedProvider] for hearts,
/// comments, report and block exactly like the old card list was.
class FriendFeedTimeline extends ConsumerWidget {
  const FriendFeedTimeline({super.key, required this.posts});

  final List<FriendPost> posts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Posts arrive newest first; group them by local calendar day, in order.
    final days = <DateTime, List<FriendPost>>{};
    for (final post in posts) {
      final local = post.createdAt.toLocal();
      days.putIfAbsent(DateTime(local.year, local.month, local.day), () => []).add(post);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in days.entries) ...[
          if (entry.key != days.keys.first) const SizedBox(height: 16),
          _DayHeader(day: entry.key),
          const SizedBox(height: 10),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < entry.value.length; i++)
                  _PostRow(
                    key: ValueKey(entry.value[i].id),
                    post: entry.value[i],
                    isLast: i == entry.value.length - 1,
                    onAuthorTap: () => openFriendProfile(context, entry.value[i].authorId),
                    onLike: () =>
                        ref.read(friendsFeedProvider.notifier).toggleLike(entry.value[i].id),
                    onComment: () => showFriendCommentsSheet(context, post: entry.value[i]),
                    onMore: () => showFriendPostMoreSheet(
                      context,
                      post: entry.value[i],
                      onReport: () => showFriendReportSheet(
                        context,
                        postId: entry.value[i].id,
                        authorName: entry.value[i].authorName,
                      ),
                      onBlock: () => confirmAndBlockFriend(
                        context,
                        ref,
                        userId: entry.value[i].authorId,
                        name: entry.value[i].authorName,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              friendFeedDayTitle(day),
              style: AppTheme.bodyStrong.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
          ),
          Text(friendFeedDayDate(day), style: AppTheme.caption.copyWith(fontSize: 13)),
        ],
      ),
    );
  }
}

class _PostRow extends StatelessWidget {
  const _PostRow({
    super.key,
    required this.post,
    required this.isLast,
    this.onAuthorTap,
    this.onLike,
    this.onComment,
    this.onMore,
  });

  final FriendPost post;
  final bool isLast;
  final VoidCallback? onAuthorTap;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final scheme = Theme.of(context).colorScheme;
    final name = post.authorName.trim().isEmpty ? 'Een vriend' : post.authorName.trim();
    final sentence = _sentence(post);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, top: 12),
            child: SizedBox(
              width: 44,
              child: Column(
                children: [
                  FriendTapTarget(
                    circle: true,
                    onTap: onAuthorTap,
                    child: FriendAvatar(name: post.authorName, image: post.authorImage, size: 44),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(
                        width: 2,
                        margin: const EdgeInsets.only(top: 8),
                        decoration: BoxDecoration(
                          color: AppTheme.rule,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(0, 14, 16, isLast ? 4 : 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onAuthorTap,
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: name,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: scheme.onSurface,
                                  ),
                                ),
                                TextSpan(text: ' $sentence'),
                              ],
                            ),
                            style: AppTheme.bodyStrong.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w400,
                              height: 1.4,
                              color: AppTheme.inkSoft,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        _clock(post.createdAt.toLocal()),
                        style: AppTheme.caption.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  _Content(post: post),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      _Reaction(
                        icon: post.likedByMe ? Icons.favorite : Icons.favorite_border,
                        color: post.likedByMe ? AppTheme.flame : null,
                        count: post.likeCount,
                        tooltip: post.likedByMe ? 'Hart weghalen' : 'Hart geven',
                        onPressed: onLike,
                      ),
                      const SizedBox(width: 6),
                      _Reaction(
                        icon: Icons.chat_bubble_outline,
                        count: post.commentCount,
                        tooltip: 'Reageren',
                        onPressed: onComment,
                      ),
                      const Spacer(),
                      _Reaction(
                        icon: Icons.more_horiz,
                        tooltip: 'Meer',
                        onPressed: onMore,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _sentence(FriendPost post) {
    final source = post.sourceId ?? '';
    switch (post.kind) {
      case FriendPostKind.verse:
        return 'deelde een tekst';
      case FriendPostKind.note:
        final ref = post.reference;
        return ref == null || ref.isEmpty ? 'deelde een notitie' : 'deelde een notitie bij $ref';
      case FriendPostKind.milestone:
        if (source.startsWith('badge:')) return 'behaalde een nieuwe badge';
        if (source.startsWith('streak:')) return 'houdt de leesreeks vol';
        if (source.startsWith('study:')) return 'rondde een studie af';
        return 'bereikte een mijlpaal';
      case FriendPostKind.other:
        return 'deelde iets';
    }
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.post});

  final FriendPost post;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final scheme = Theme.of(context).colorScheme;
    final reference = post.reference?.trim() ?? '';
    final body = post.body.trim();

    switch (post.kind) {
      case FriendPostKind.verse:
        if (body.isEmpty && reference.isEmpty) return const SizedBox.shrink();
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: AppTheme.tealTint,
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: AppTheme.tealSoft),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (body.isNotEmpty)
                Text(
                  '\u201C$body\u201D',
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.serifFontName,
                    fontSize: 16,
                    height: 1.55,
                    color: scheme.onSurface,
                  ),
                ),
              if (reference.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  reference,
                  style: AppTheme.bodyStrong.copyWith(
                    fontSize: 13,
                    color: AppTheme.isDark ? AppTheme.teal : AppTheme.tealStrong,
                  ),
                ),
              ],
            ],
          ),
        );
      case FriendPostKind.milestone:
        return _MilestoneChip(post: post);
      case FriendPostKind.note:
      case FriendPostKind.other:
        if (body.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            body,
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.bodyStrong.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w400,
              height: 1.45,
              color: scheme.onSurface,
            ),
          ),
        );
    }
  }
}

/// The inline milestone chip: a round icon and one bold line.
class _MilestoneChip extends StatelessWidget {
  const _MilestoneChip({required this.post});

  final FriendPost post;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final source = post.sourceId ?? '';
    final reference = post.reference?.trim() ?? '';
    final body = post.body.trim();
    final dark = AppTheme.isDark;

    final IconData icon;
    final Color bg;
    final Color border;
    final Color disc;
    final Color text;
    final String title;
    if (source.startsWith('badge:')) {
      icon = Icons.workspace_premium;
      bg = dark ? const Color(0xFF3A2E10) : const Color(0xFFFFFBEB);
      border = dark ? const Color(0xFF5C4A1A) : const Color(0xFFFDE68A);
      disc = const Color(0xFFF59E0B);
      text = dark ? const Color(0xFFFCD34D) : const Color(0xFF78350F);
      title = reference.isNotEmpty ? reference : body;
    } else if (source.startsWith('streak:')) {
      icon = Icons.local_fire_department;
      bg = AppTheme.flameTint;
      border = dark ? const Color(0xFF5A3A1E) : const Color(0xFFFED7AA);
      disc = const Color(0xFFEA580C);
      text = dark ? const Color(0xFFFDBA74) : const Color(0xFF7C2D12);
      title = body;
    } else if (source.startsWith('study:')) {
      icon = Icons.school_outlined;
      bg = AppTheme.tealTint;
      border = AppTheme.tealSoft;
      disc = AppTheme.tealFill;
      text = dark ? AppTheme.teal : const Color(0xFF134E4A);
      title = reference.isNotEmpty ? reference : body;
    } else {
      icon = Icons.emoji_events_outlined;
      bg = AppTheme.tealTint;
      border = AppTheme.tealSoft;
      disc = AppTheme.tealFill;
      text = dark ? AppTheme.teal : const Color(0xFF134E4A);
      title = body.isEmpty ? 'Een mijlpaal' : body;
    }
    // A badge's line is the badge name; the sentence above already says what
    // happened, so only the title (not the full body) goes in the chip.
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.fromLTRB(5, 5, 14, 5),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppTheme.radiusPill),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: disc, shape: BoxShape.circle),
                child: Icon(icon, size: 18, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStrong.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Reaction extends StatelessWidget {
  const _Reaction({
    required this.icon,
    required this.tooltip,
    this.count,
    this.color,
    this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final int? count;
  final Color? color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? AppTheme.inkMuted;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
        child: Container(
          height: 44,
          constraints: const BoxConstraints(minWidth: 44),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: tint),
              if (count != null) ...[
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: AppTheme.caption.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: tint,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
