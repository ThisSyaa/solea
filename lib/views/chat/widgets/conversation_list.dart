import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../controllers/chat_controller.dart';
import '../../../core/app_theme.dart';
import '../chat_theme.dart';
import 'conversation_tile.dart';

/// Daftar percakapan satu kolom bergaya WhatsApp dengan 3 bagian:
/// - "Disematkan" (SOLEA Assistant, Admin Support)
/// - "Komunitas" (Grup Sneakerheads Lounge)
/// - "Pesan langsung" (DM antar pengguna)
class ConversationList extends StatelessWidget {
  final ChatController controller;
  final String? selectedConversationId;
  final ValueChanged<String> onSelectConversation;
  final VoidCallback? onStartNewDirectChat;

  const ConversationList({
    super.key,
    required this.controller,
    required this.selectedConversationId,
    required this.onSelectConversation,
    this.onStartNewDirectChat,
  });

  String _formatTimeLabel(String conversationId) {
    final timestampMs =
        controller.lastMessageTimestampMs(conversationId);
    if (timestampMs == null) return '';

    final dt =
        DateTime.fromMillisecondsSinceEpoch(timestampMs);
    return DateFormat('HH:mm', 'id_ID').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final all = controller.allConversations;

    final pinnedList = all
        .where(
          (c) =>
              c.section ==
              ChatConversationSection.bantuan,
        )
        .toList();
    final groupList = all
        .where(
          (c) =>
              c.section ==
                  ChatConversationSection.komunitas &&
              c.isGroup,
        )
        .toList();
    final directList = all
        .where(
          (c) =>
              c.section ==
                  ChatConversationSection.komunitas &&
              !c.isGroup,
        )
        .toList();

    final entries = <Object>[
      if (pinnedList.isNotEmpty) ...[
        'Disematkan',
        ...pinnedList,
      ],
      if (groupList.isNotEmpty) ...[
        'Komunitas',
        ...groupList,
      ],
      'Pesan langsung',
      if (controller.directChatsError != null)
        _DirectChatsErrorBanner(
          message: controller.directChatsError!,
        ),
      if (directList.isEmpty)
        _EmptyDirectChatsTile(
          onStartNewDirectChat: onStartNewDirectChat,
        )
      else
        ...directList,
    ];

    final colorScheme = Theme.of(context).colorScheme;

    return ColoredBox(
      color: colorScheme.surface,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final entry = entries[index];
          if (entry is String) {
            final pendingCount =
                controller.incomingFriendRequests.length;
            return _SectionHeader(
              title: entry,
              isFirst: index == 0,
              actionLabel: entry == 'Pesan langsung' &&
                      onStartNewDirectChat != null
                  ? (pendingCount > 0
                      ? 'Teman ($pendingCount baru)'
                      : 'Daftar teman')
                  : null,
              onAction: entry == 'Pesan langsung'
                  ? onStartNewDirectChat
                  : null,
            );
          }
          if (entry is Widget) {
            return entry;
          }

          final item = entry as ChatConversationItem;
          final isSelected =
              selectedConversationId != null &&
                  (item.id == selectedConversationId ||
                      (item.isGroup &&
                          selectedConversationId ==
                              '${item.id}_announcements'));
          final unreadCount = controller
              .unreadCountForConversation(item.id);
          final preview =
              controller.lastMessagePreview(item.id);
          final timeLabel = _formatTimeLabel(item.id);
          final isPinned = item.section ==
              ChatConversationSection.bantuan;
          final targetUid =
              controller.peerUidForConversation(item.id) ??
                  item.id;
          final isBlocked = !item.isGroup &&
              item.section ==
                  ChatConversationSection.komunitas &&
              controller.isUserBlocked(targetUid);
          final isMuted = item.isGroup &&
              controller.isCommunityMuted(item.id);

          return ConversationTile(
            item: item,
            previewText: preview,
            timeLabel: timeLabel,
            unreadCount: unreadCount,
            selected: isSelected,
            isPinnedOfficial: isPinned,
            isBlocked: isBlocked,
            isMuted: isMuted,
            onTap: () => onSelectConversation(item.id),
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final bool isFirst;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _SectionHeader({
    required this.title,
    required this.isFirst,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        isFirst ? 8 : 16,
        16,
        6,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isFirst) ...[
            Divider(
              height: 1,
              color: colorScheme.outline,
            ),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.labelMedium?.copyWith(
                    // Kontras >= 4.5:1 dengan ukuran >= 12 sp
                    fontSize: ChatLayoutTokens.fontCaption,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: context.forestDeep,
                  ),
                ),
              ),
              if (actionLabel != null && onAction != null)
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize:
                        MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    actionLabel!,
                    style: TextStyle(
                      fontSize: ChatLayoutTokens.fontCaption,
                      fontWeight: FontWeight.w800,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyDirectChatsTile extends StatelessWidget {
  final VoidCallback? onStartNewDirectChat;

  const _EmptyDirectChatsTile({
    this.onStartNewDirectChat,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colorScheme.outline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Belum ada pesan pribadi',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: ChatLayoutTokens.fontLabel,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Kenalan & tambahkan teman di komunitas sepatu terlebih dahulu untuk bisa mulai pesan pribadi 1-on-1.',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: ChatLayoutTokens.fontCaption,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (onStartNewDirectChat != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: onStartNewDirectChat,
                icon: const Icon(
                  Icons.people_outline_rounded,
                  size: 16,
                ),
                label: const Text('Lihat teman & permintaan'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorScheme.primary,
                  side: BorderSide(color: colorScheme.primary),
                  minimumSize: const Size(0, 38),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DirectChatsErrorBanner extends StatelessWidget {
  final String message;

  const _DirectChatsErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: colorScheme.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: colorScheme.error.withValues(alpha: 0.3),
          ),
        ),
        child: Text(
          message,
          style: TextStyle(
            fontSize: 11.5,
            color: colorScheme.error,
          ),
        ),
      ),
    );
  }
}
