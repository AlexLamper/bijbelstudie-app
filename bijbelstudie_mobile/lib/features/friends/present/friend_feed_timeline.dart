import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_widgets.dart';
import '../../../core/ui/lucide_icon.dart';
import 'friends_kit.dart';
import '../data/friend_models.dart';
import 'friend_block_action.dart';
import 'friend_comments_sheet.dart';
import 'friend_milestone_tile.dart';
import 'friend_post_card.dart';
import 'friend_profile_screen.dart' show openFriendProfile;
import 'friend_report_sheet.dart';
import 'friend_tap_target.dart';
import 'friends_providers.dart';
import '../../../i18n/format.dart';
import '../../../i18n/i18n.dart';

/// "Vandaag" / "Gisteren" / weekday, for the heading above one day's card.
String friendFeedDayTitle(DateTime day, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final diff = DateTime(today.year, today.month, today.day)
      .difference(DateTime(day.year, day.month, day.day))
      .inDays;
  if (diff == 0) return tr('friends.friend_feed_timeline.vandaag');
  if (diff == 1) return tr('friends.friend_feed_timeline.gisteren');
  final name = weekdayName(day.weekday);
  return '${name[0].toUpperCase()}${name.substring(1)}';
}

/// "zondag 20 december".
String friendFeedDayDate(DateTime day) => weekdayDayMonth(day);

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
          if (entry.key != days.keys.first) const SizedBox(height: 18),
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
    return FriendsHeading(
      friendFeedDayTitle(day),
      trailing: Text(friendFeedDayDate(day), style: AppTheme.meta),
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
    final name = post.authorName.trim().isEmpty ? tr('friends.friend_feed_timeline.een-vriend') : post.authorName.trim();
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
              padding: const EdgeInsets.fromLTRB(0, 14, 12, 4),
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
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                TextSpan(text: ' $sentence'),
                              ],
                            ),
                            style: AppTheme.body.copyWith(height: 1.4),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        _clock(post.createdAt.toLocal()),
                        style: AppTheme.meta.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  _Content(post: post),
                  const SizedBox(height: 4),
                  // Pulled left so the heart lines up with the text above.
                  Transform.translate(
                    offset: const Offset(-8, 0),
                    child: Row(
                      children: [
                        _Reaction(
                          icon: _Heart(liked: post.likedByMe),
                          count: post.likeCount,
                          tooltip: post.likedByMe ? tr('friends.friend_feed_timeline.hart-weghalen') : tr('friends.friend_feed_timeline.hart-geven'),
                          onPressed: onLike,
                        ),
                        _Reaction(
                          icon: LucideIcon(
                            LucideIcons.messageCircle,
                            size: 19,
                            color: AppTheme.inkMuted,
                          ),
                          count: post.commentCount,
                          tooltip: tr('friends.friend_feed_timeline.reageren'),
                          onPressed: onComment,
                        ),
                        const Spacer(),
                        FriendsIconButton(
                          icon: LucideIcons.ellipsis,
                          tooltip: tr('friends.friend_feed_timeline.meer'),
                          onPressed: onMore,
                        ),
                      ],
                    ),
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
        return tr('friends.friend_feed_timeline.deelde-een-tekst');
      case FriendPostKind.note:
        final ref = post.reference;
        return ref == null || ref.isEmpty ? tr('friends.friend_feed_timeline.deelde-een-notitie') : tr('friends.friend_feed_timeline.deelde-een-notitie-bij', {'ref': ref});
      case FriendPostKind.milestone:
        if (source == 'badge:premium') return tr('friends.friend_feed_timeline.is-nu-pro-lid');
        if (source.startsWith('badge:')) return tr('friends.friend_feed_timeline.verdiende-een-badge');
        if (source.startsWith('streak:')) return tr('friends.friend_feed_timeline.houdt-de-leesreeks-vol');
        if (source.startsWith('study:')) return tr('friends.friend_feed_timeline.rondde-een-studie-af');
        return tr('friends.friend_feed_timeline.bereikte-een-mijlpaal');
      case FriendPostKind.other:
        return tr('friends.friend_feed_timeline.deelde-iets');
    }
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.post});

  final FriendPost post;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final reference = post.reference?.trim() ?? '';
    final body = post.body.trim();

    switch (post.kind) {
      case FriendPostKind.verse:
        if (body.isEmpty && reference.isEmpty) return const SizedBox.shrink();
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 10, right: 4),
          padding: const EdgeInsets.fromLTRB(14, 2, 0, 2),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: AppTheme.lightTeal, width: 3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (body.isNotEmpty)
                Text(
                  body,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppTheme.serifFontName,
                    fontSize: 16,
                    height: 1.6,
                    color: AppTheme.ink,
                  ),
                ),
              if (reference.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  refLabel(reference),
                  style: AppTheme.meta.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.tealStrong,
                  ),
                ),
              ],
            ],
          ),
        );
      case FriendPostKind.milestone:
        return FriendMilestoneTile(post: post);
      case FriendPostKind.note:
      case FriendPostKind.other:
        if (body.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            body,
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.body.copyWith(color: AppTheme.ink),
          ),
        );
    }
  }
}

/// `.rx`: heart and reactions under a post, 40 high.
class _Reaction extends StatelessWidget {
  const _Reaction({
    required this.icon,
    required this.tooltip,
    required this.count,
    this.onPressed,
  });

  final Widget icon;
  final String tooltip;
  final int count;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 40,
          constraints: const BoxConstraints(minWidth: 40),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(width: 6),
              Text(
                '$count',
                style: AppTheme.meta.copyWith(
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The heart: red and filled when given, with a pop and a ring at the tap.
class _Heart extends StatefulWidget {
  const _Heart({required this.liked});

  final bool liked;

  @override
  State<_Heart> createState() => _HeartState();
}

class _HeartState extends State<_Heart> with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );

  @override
  void didUpdateWidget(_Heart old) {
    super.didUpdateWidget(old);
    if (widget.liked && !old.liked && !MediaQuery.disableAnimationsOf(context)) {
      _pop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  static const _red = Color(0xFFDC2626);

  static const _filled =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="#DC2626" '
      'stroke="#DC2626" stroke-width="2" stroke-linejoin="round">'
      '${LucideIcons.heart}</svg>';

  @override
  Widget build(BuildContext context) {
    AppTheme.dependOn(context);
    final heart = widget.liked
        ? SvgPicture.string(_filled, width: 19, height: 19)
        : LucideIcon(LucideIcons.heart, size: 19, color: AppTheme.inkMuted);
    return AnimatedBuilder(
      animation: _pop,
      builder: (context, child) {
        final t = _pop.value;
        final running = _pop.isAnimating;
        final ring = Curves.easeOut.transform(t);
        final scale = !running
            ? 1.0
            : t < .4
            ? 1 + .24 * Curves.ease.transform(t / .4)
            : 1.24 - .24 * Curves.ease.transform((t - .4) / .6);
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (running)
              Transform.scale(
                scale: 1 + 1.2 * ring,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: _red.withValues(alpha: .6 * (1 - ring)), width: 2),
                  ),
                ),
              ),
            Transform.scale(scale: scale, child: child),
          ],
        );
      },
      child: heart,
    );
  }
}
