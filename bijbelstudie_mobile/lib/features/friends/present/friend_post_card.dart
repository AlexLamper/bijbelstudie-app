import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/ui/user_avatar.dart';
import '../data/friend_models.dart';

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
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.copy_outlined),
            title: const Text('Tekst kopieren'),
            onTap: () {
              final reference = post.reference;
              Clipboard.setData(
                ClipboardData(
                  text: reference == null || reference.isEmpty
                      ? post.body
                      : '${post.body}\n$reference',
                ),
              );
              Navigator.of(sheetContext).pop();
            },
          ),
          ListTile(
            leading: const Icon(Icons.flag_outlined),
            title: const Text('Melden'),
            onTap: () {
              Navigator.of(sheetContext).pop();
              onReport();
            },
          ),
          if (onBlock != null && post.authorId.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.block_outlined),
              title: Text(
                post.authorName.isEmpty
                    ? 'Deze persoon blokkeren'
                    : '${post.authorName} blokkeren',
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                onBlock();
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}
