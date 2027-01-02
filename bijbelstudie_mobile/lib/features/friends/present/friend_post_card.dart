import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/ui/lucide_icon.dart';
import '../../../core/ui/user_avatar.dart';
import '../data/friend_models.dart';
import 'friends_kit.dart';
import '../../../i18n/i18n.dart';

/// A friend's picture or initials: the shared [UserAvatar] at feed size.
class FriendAvatar extends StatelessWidget {
  const FriendAvatar({super.key, required this.name, this.image, this.size = 36});

  final String name;
  final String? image;
  final double size;

  @override
  Widget build(BuildContext context) => UserAvatar(name: name, image: image, size: size);
}

/// The `...` sheet: copy the post's text, report it, or block its author.
///
/// Blocking only appears when the server told us who wrote the post, because
/// `POST /friends/:userId/block` needs that id; [onBlock] is what asks for
/// confirmation (see `showFriendBlockDialog`).
Future<void> showFriendPostMoreSheet(
  BuildContext context, {
  required FriendPost post,
  required VoidCallback onReport,
  VoidCallback? onBlock,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FriendsMenuLine(
              icon: LucideIcons.copy,
              label: tr('friends.friend_post_card.tekst-kopieren'),
              onTap: () {
                final reference = post.reference;
                Clipboard.setData(
                  ClipboardData(
                    text: reference == null || reference.isEmpty
                        ? post.body
                        : '${post.body}\n${refLabel(reference)}',
                  ),
                );
                Navigator.of(sheetContext).pop();
              },
            ),
            const Divider(height: 1),
            FriendsMenuLine(
              icon: LucideIcons.flag,
              label: tr('friends.friend_post_card.melden'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                onReport();
              },
            ),
            if (onBlock != null && post.authorId.isNotEmpty) ...[
              const Divider(height: 1),
              FriendsMenuLine(
                icon: LucideIcons.ban,
                danger: true,
                label: post.authorName.isEmpty
                    ? tr('friends.friend_post_card.deze-persoon-blokkeren')
                    : tr('friends.friend_post_card.blokkeren', {'authorName': post.authorName}),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  onBlock();
                },
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
