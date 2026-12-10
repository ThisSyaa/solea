part of '../admin_chat_moderation_page.dart';

/// Tab "Pengumuman": daftar komunitas dan editor pengumuman resmi.
extension _AnnouncementTab on _AdminChatModerationPageState {
  Widget _buildCommunityAnnouncementList({required String query}) {
    final list = ChatController.communities.where((c) {
      if (query.isEmpty) return true;
      return c.name.toLowerCase().contains(query) ||
          c.categoryLabel.toLowerCase().contains(query);
    }).toList();

    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, color: AdminColors.line),
      itemBuilder: (context, idx) {
        final c = list[idx];
        final isSelected = _selectedCommunityId == c.id;
        return InkWell(
          onTap: () => _update(() {
            _selectedCommunityId = c.id;
            _mobileInDetail = true;
          }),
          child: Container(
            decoration: BoxDecoration(
              color: isSelected ? AdminColors.peachSoft : Colors.transparent,
              border: Border(
                left: BorderSide(
                  color: isSelected ? AdminColors.orange : Colors.transparent,
                  width: 3,
                ),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(13, 12, 14, 12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AdminColors.peach,
                  backgroundImage: NetworkImage(c.avatarUrl),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: AdminColors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        c.categoryLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AdminColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.campaign_outlined,
                  size: 18,
                  color: AdminColors.orange,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAnnouncementDetail({required bool isDesktop}) {
    final community = ChatController.communityForRoomId(_selectedCommunityId) ??
        ChatController.communities.first;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: const BoxDecoration(
            color: AdminColors.bg,
            border: Border(bottom: BorderSide(color: AdminColors.line)),
          ),
          child: Row(
            children: [
              if (!isDesktop) ...[
                IconButton(
                  onPressed: () => _update(() => _mobileInDetail = false),
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                ),
                const SizedBox(width: 4),
              ],
              CircleAvatar(
                radius: 19,
                backgroundImage: NetworkImage(community.avatarUrl),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pengumuman · ${community.name}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AdminColors.ink,
                      ),
                    ),
                    Text(
                      'Hanya Admin yang dapat mengirim pengumuman ke komunitas ini.',
                      style: kMutedText,
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pushNamed(
                  AppRoutes.chatConversation(community.announcementRoomId),
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 15),
                label: const Text('Buka Ruang'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AdminColors.ink,
                  side: const BorderSide(color: AdminColors.line),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: AdminChatService.communityAnnouncementsStream(
              community.announcementRoomId,
            ),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: AdminColors.orange),
                );
              }
              final items = snap.data!;
              if (items.isEmpty) {
                return const Center(
                  child: Text(
                    'Belum ada pengumuman di komunitas ini. Tulis pengumuman pertama di bawah!',
                    style: kMutedText,
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(18),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, idx) {
                  final m = items[idx];
                  final ms = m['createdAtMs'] is num
                      ? (m['createdAtMs'] as num).toInt()
                      : 0;
                  final timeStr = ms > 0
                      ? DateFormat('d MMM yyyy · HH:mm', 'id_ID')
                          .format(DateTime.fromMillisecondsSinceEpoch(ms))
                      : '';
                  return Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AdminColors.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AdminColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const _TinyTag(
                              label: 'Pengumuman Admin',
                              bg: AdminColors.peachSoft,
                              fg: AdminColors.orange,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(timeStr, style: kMutedText),
                            ),
                            IconButton(
                              tooltip: 'Hapus pengumuman',
                              onPressed: () =>
                                  AdminChatService.deleteCommunityAnnouncement(
                                announcementRoomId:
                                    community.announcementRoomId,
                                messageId: m['id'].toString(),
                              ),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: AdminColors.red,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          m['text']?.toString() ?? '',
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 1.5,
                            color: AdminColors.ink,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: const BoxDecoration(
            color: AdminColors.bg,
            border: Border(top: BorderSide(color: AdminColors.line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _announcementCtrl,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Tulis pengumuman resmi untuk anggota komunitas...',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                onPressed: _isSendingAnnouncement
                    ? null
                    : () async {
                        final text = _announcementCtrl.text.trim();
                        if (text.isEmpty) return;
                        _update(() => _isSendingAnnouncement = true);
                        try {
                          await AdminChatService.publishCommunityAnnouncement(
                            community: community,
                            text: text,
                          );
                          _announcementCtrl.clear();
                          _snack('Pengumuman berhasil dikirim ke ${community.name}.');
                        } catch (e) {
                          _snack('Gagal mengirim pengumuman: $e');
                        } finally {
                          if (mounted) {
                            _update(() => _isSendingAnnouncement = false);
                          }
                        }
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: AdminColors.orange,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 46),
                ),
                icon: const Icon(Icons.campaign_rounded, size: 18),
                label: const Text('Kirim'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
