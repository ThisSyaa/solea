import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart'
    as types;
import 'package:intl/intl.dart';

import '../../../controllers/auth_controller.dart';
import '../../../controllers/chat_controller.dart';
import '../../../core/app_theme.dart';
import '../../../core/url_launcher_helper.dart';
import 'moderation_sheet.dart';

/// Panel / halaman Info Komunitas bergaya WhatsApp dengan 2 tab:
/// - "Komunitas": akses grup & pengumuman, serta daftar anggota dengan ikon tambah/status pertemanan.
/// - "Pengumuman": info pengumuman khusus admin, Media & Tautan, Senyapkan notifikasi, dan semua laporan komunitas.
class CommunityInfoView extends StatefulWidget {
  final ChatController controller;
  final ShoeCommunityInfo community;
  final VoidCallback onClose;
  final VoidCallback onOpenGroupChat;
  final VoidCallback onOpenAnnouncementRoom;
  final ValueChanged<String> onOpenDirectChat;
  final bool asFullPage;

  const CommunityInfoView({
    super.key,
    required this.controller,
    required this.community,
    required this.onClose,
    required this.onOpenGroupChat,
    required this.onOpenAnnouncementRoom,
    required this.onOpenDirectChat,
    this.asFullPage = false,
  });

  @override
  State<CommunityInfoView> createState() =>
      _CommunityInfoViewState();
}

class _CommunityInfoViewState extends State<CommunityInfoView> {
  final TextEditingController _memberSearchController =
      TextEditingController();
  bool _showMemberSearch = false;

  @override
  void initState() {
    super.initState();
    widget.controller.subscribeCommunityInfo(
      widget.community.id,
    );
  }

  @override
  void didUpdateWidget(covariant CommunityInfoView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.community.id != widget.community.id) {
      _memberSearchController.clear();
      _showMemberSearch = false;
      widget.controller.subscribeCommunityInfo(
        widget.community.id,
      );
    }
  }

  @override
  void dispose() {
    _memberSearchController.dispose();
    super.dispose();
  }

  Future<void> _startDmWithMember(
    CommunityMember member,
  ) async {
    final roomId =
        await widget.controller.startDirectChatWith(
      targetUid: member.uid,
      targetName: member.name,
      targetUsername: member.username,
    );
    if (!mounted) return;
    if (roomId == null) {
      final notice = widget.controller.lastDirectChatNotice;
      if (notice != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(notice)),
        );
      }
      return;
    }
    widget.onOpenDirectChat(roomId);
  }

  Future<void> _openWriteAnnouncementDialog() async {
    final textController = TextEditingController();
    final submitted = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        final colorScheme = theme.colorScheme;
        return AlertDialog(
          backgroundColor: colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Tulis Pengumuman Admin',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: TextField(
            controller: textController,
            maxLines: 4,
            minLines: 3,
            decoration: const InputDecoration(
              hintText:
                  'Tulis informasi resmi untuk anggota komunitas...',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                final text = textController.text.trim();
                if (text.isEmpty) return;
                Navigator.pop(dialogContext, text);
              },
              child: const Text('Kirim pengumuman'),
            ),
          ],
        );
      },
    );
    textController.dispose();

    if (submitted == null || submitted.isEmpty || !mounted) {
      return;
    }

    final ok =
        await widget.controller.sendCommunityAnnouncement(
      communityId: widget.community.id,
      rawText: submitted,
    );
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pengumuman berhasil dikirim.'),
        ),
      );
    }
  }

  void _openMediaAndLinksSheet(
    List<CommunityMediaLinkItem> items,
  ) {
    final media = items.where((e) => e.isMedia).toList();
    final links = items.where((e) => !e.isMedia).toList();
    final colorScheme = Theme.of(context).colorScheme;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (sheetContext) {
        return DefaultTabController(
          length: 2,
          child: SafeArea(
            child: SizedBox(
              height:
                  MediaQuery.of(sheetContext).size.height *
                      0.7,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      20,
                      16,
                      12,
                      4,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Media & Tautan · ${widget.community.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(sheetContext)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                        ),
                        IconButton(
                          onPressed: () =>
                              Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  TabBar(
                    labelColor: colorScheme.primary,
                    indicatorColor: colorScheme.primary,
                    tabs: [
                      Tab(text: 'Media (${media.length})'),
                      Tab(text: 'Tautan (${links.length})'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      children: [
                        if (media.isEmpty)
                          Center(
                            child: Text(
                              'Belum ada media produk atau gambar yang dibagikan.',
                              style: TextStyle(
                                color: colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          )
                        else
                          GridView.builder(
                            padding: const EdgeInsets.all(16),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                            ),
                            itemCount: media.length,
                            itemBuilder: (_, index) {
                              final item = media[index];
                              return ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(12),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    _buildMediaImage(
                                      item.url,
                                      colorScheme,
                                    ),
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      child: Container(
                                        padding:
                                            const EdgeInsets
                                                .symmetric(
                                          horizontal: 6,
                                          vertical: 4,
                                        ),
                                        color: Colors.black
                                            .withValues(
                                          alpha: 0.55,
                                        ),
                                        child: Text(
                                          item.title,
                                          maxLines: 1,
                                          overflow:
                                              TextOverflow
                                                  .ellipsis,
                                          style:
                                              const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight:
                                                FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        if (links.isEmpty)
                          Center(
                            child: Text(
                              'Belum ada tautan yang dibagikan di komunitas ini.',
                              style: TextStyle(
                                color: colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          )
                        else
                          ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: links.length,
                            separatorBuilder: (_, _) =>
                                Divider(
                              height: 1,
                              color: colorScheme.outline,
                            ),
                            itemBuilder: (_, index) {
                              final item = links[index];
                              return ListTile(
                                contentPadding:
                                    const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                leading: CircleAvatar(
                                  backgroundColor: colorScheme
                                      .primary
                                      .withValues(alpha: 0.12),
                                  child: Icon(
                                    Icons.link_rounded,
                                    color: colorScheme.primary,
                                  ),
                                ),
                                title: Text(
                                  item.url,
                                  maxLines: 1,
                                  overflow:
                                      TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.primary,
                                    fontSize: 13,
                                  ),
                                ),
                                subtitle: Text(
                                  '${item.senderName} · ${item.title}',
                                  maxLines: 2,
                                  overflow:
                                      TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                                onTap: () =>
                                    openExternalUrl(item.url),
                              );
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final community = widget.community;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final isJoined = widget.controller
            .isJoinedCommunity(community.id);
        final isMuted =
            widget.controller.isCommunityMuted(community.id);
        final members = widget.controller
            .membersForCommunity(community.id);
        final announcements = widget.controller
            .announcementsForCommunity(community.id);
        final mediaLinks = widget.controller
            .mediaAndLinksForCommunity(community.id);
        final reports = widget.controller
            .reportsForCommunity(community.id);

        final content = DefaultTabController(
          length: 2,
          child: Column(
            children: [
              // HEADER INFO KOMUNITAS (seperti WhatsApp: ✕ Info komunitas)
              Container(
                height: 58,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.surface,
                  border: Border(
                    bottom: BorderSide(
                      color: colorScheme.outline,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: widget.asFullPage
                          ? 'Kembali'
                          : 'Tutup info komunitas',
                      onPressed: widget.onClose,
                      icon: Icon(
                        widget.asFullPage
                            ? Icons.arrow_back_ios_new_rounded
                            : Icons.close_rounded,
                        size: widget.asFullPage ? 18 : 22,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Info komunitas',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // PROFIL RINGKAS KOMUNITAS
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(
                  16,
                  16,
                  16,
                  12,
                ),
                color: colorScheme.surface,
                child: Column(
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: colorScheme.primary
                              .withValues(alpha: 0.14),
                          backgroundImage:
                              community.avatarUrl.isNotEmpty
                                  ? NetworkImage(
                                      community.avatarUrl,
                                    )
                                  : null,
                          child: community.avatarUrl.isEmpty
                              ? Icon(
                                  Icons.groups_rounded,
                                  color: colorScheme.primary,
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                community.name,
                                style: theme
                                    .textTheme.titleMedium
                                    ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Container(
                                padding:
                                    const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.primary
                                      .withValues(alpha: 0.12),
                                  borderRadius:
                                      BorderRadius.circular(
                                    999,
                                  ),
                                ),
                                child: Text(
                                  community.categoryLabel,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        community.description,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(
                          fontSize: 12.5,
                          height: 1.45,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: isJoined
                          ? OutlinedButton.icon(
                              onPressed: () => widget.controller
                                  .leaveCommunity(community.id),
                              icon: const Icon(
                                Icons.check_circle_outline_rounded,
                                size: 17,
                              ),
                              label: const Text(
                                'Mengikuti komunitas · Keluar',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor:
                                    colorScheme.primary,
                                side: BorderSide(
                                  color: colorScheme.outline,
                                ),
                              ),
                            )
                          : FilledButton.icon(
                              onPressed: () => widget.controller
                                  .joinCommunity(community.id),
                              icon: const Icon(
                                Icons.group_add_rounded,
                                size: 17,
                              ),
                              label: const Text(
                                'Ikuti komunitas',
                              ),
                            ),
                    ),
                  ],
                ),
              ),

              // 2 TAB: KOMUNITAS & PENGUMUMAN (persis WhatsApp)
              Container(
                color: colorScheme.surface,
                child: TabBar(
                  labelColor: colorScheme.primary,
                  unselectedLabelColor:
                      colorScheme.onSurfaceVariant,
                  indicatorColor: colorScheme.primary,
                  indicatorWeight: 2.5,
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                  tabs: const [
                    Tab(text: 'Komunitas'),
                    Tab(text: 'Pengumuman'),
                  ],
                ),
              ),
              Divider(height: 1, color: colorScheme.outline),

              // ISI TAB
              Expanded(
                child: TabBarView(
                  children: [
                    _buildKomunitasTab(
                      context: context,
                      community: community,
                      members: members,
                      announcementCount: announcements.length,
                    ),
                    _buildPengumumanTab(
                      context: context,
                      community: community,
                      announcements: announcements,
                      mediaLinks: mediaLinks,
                      isMuted: isMuted,
                      reports: reports,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

        if (widget.asFullPage) {
          return Scaffold(
            backgroundColor: theme.scaffoldBackgroundColor,
            body: SafeArea(child: content),
          );
        }

        return DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surface,
            border: Border(
              left: BorderSide(color: colorScheme.outline),
            ),
          ),
          child: content,
        );
      },
    );
  }

  Widget _buildKomunitasTab({
    required BuildContext context,
    required ShoeCommunityInfo community,
    required List<CommunityMember> members,
    required int announcementCount,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final myUid = AuthController.currentUid;
    final query =
        _memberSearchController.text.trim().toLowerCase();

    final filteredMembers = query.isEmpty
        ? members
        : members.where((m) {
            final matchName =
                m.name.toLowerCase().contains(query);
            final matchUser = (m.username ?? '')
                .toLowerCase()
                .contains(query);
            return matchName || matchUser;
          }).toList();

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 10),
      children: [
        ListTile(
          leading: CircleAvatar(
            backgroundColor:
                colorScheme.primary.withValues(alpha: 0.12),
            child: Icon(
              Icons.forum_outlined,
              color: colorScheme.primary,
              size: 20,
            ),
          ),
          title: const Text(
            'Obrolan Komunitas',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
          subtitle: Text(
            'Buka ruang diskusi ${community.name}',
            style: TextStyle(
              fontSize: 12,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: widget.onOpenGroupChat,
        ),
        ListTile(
          leading: CircleAvatar(
            backgroundColor:
                colorScheme.primary.withValues(alpha: 0.12),
            child: Icon(
              Icons.campaign_outlined,
              color: colorScheme.primary,
              size: 20,
            ),
          ),
          title: const Text(
            'Pengumuman',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
          subtitle: Text(
            announcementCount > 0
                ? '$announcementCount pengumuman dari Admin'
                : 'Informasi resmi khusus Admin',
            style: TextStyle(
              fontSize: 12,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: widget.onOpenAnnouncementRoom,
        ),
        Divider(height: 16, color: colorScheme.outline),

        // HEADER ANGGOTA KOMUNITAS + SEARCH
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 8, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Anggota komunitas (${members.length + 1})',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: context.forestDeep,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Cari anggota',
                icon: Icon(
                  _showMemberSearch
                      ? Icons.close_rounded
                      : Icons.search_rounded,
                  size: 20,
                  color: colorScheme.onSurfaceVariant,
                ),
                onPressed: () {
                  setState(() {
                    _showMemberSearch = !_showMemberSearch;
                    if (!_showMemberSearch) {
                      _memberSearchController.clear();
                    }
                  });
                },
              ),
            ],
          ),
        ),
        if (_showMemberSearch)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              controller: _memberSearchController,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                isDense: true,
                hintText: 'Cari nama atau @username...',
                prefixIcon: Icon(Icons.search_rounded, size: 18),
              ),
            ),
          ),

        // ADMIN SOLEA (PEMILIK KOMUNITAS)
        ListTile(
          leading: CircleAvatar(
            backgroundColor:
                colorScheme.primary.withValues(alpha: 0.14),
            backgroundImage: NetworkImage(
              ChatController.adminUser.imageUrl!,
            ),
          ),
          title: const Text(
            'Admin SOLEA',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
          subtitle: Text(
            'Pengelola & pengumuman resmi',
            style: TextStyle(
              fontSize: 12,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          trailing: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color:
                  colorScheme.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Pemilik komunitas',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: colorScheme.primary,
              ),
            ),
          ),
        ),

        // ANGGOTA PENGGUNA ASLI YANG MENGIKUTI KOMUNITAS
        if (filteredMembers.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Text(
              query.isNotEmpty
                  ? 'Anggota "$query" tidak ditemukan.'
                  : 'Belum ada anggota lain yang mengikuti komunitas ini. Tekan "Ikuti komunitas" agar profilmu tampil di sini.',
              style: TextStyle(
                fontSize: 12.5,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          for (final member in filteredMembers)
            _buildMemberTile(
              context: context,
              member: member,
              isMe: member.uid == myUid,
            ),
      ],
    );
  }

  Widget _buildMemberTile({
    required BuildContext context,
    required CommunityMember member,
    required bool isMe,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final status = widget.controller.friendStatus(member.uid);
    final isFriend = status == FriendRelationStatus.friends;
    final initial = member.name.trim().isNotEmpty
        ? member.name.trim()[0].toUpperCase()
        : 'U';

    String subtitleText;
    if (isMe) {
      subtitleText = member.username != null &&
              member.username!.isNotEmpty
          ? '@${member.username} · Anggota komunitas'
          : 'Anggota komunitas';
    } else {
      switch (status) {
        case FriendRelationStatus.friends:
          subtitleText = 'Berteman · Ketuk untuk DM';
          break;
        case FriendRelationStatus.incomingPending:
          subtitleText = 'Mengirim permintaan pertemanan';
          break;
        case FriendRelationStatus.outgoingPending:
          subtitleText = 'Menunggu konfirmasi pertemanan';
          break;
        case FriendRelationStatus.none:
          subtitleText = member.username != null &&
                  member.username!.isNotEmpty
              ? '@${member.username} · Tambahkan teman untuk DM'
              : 'Tambahkan teman untuk DM';
          break;
      }
    }

    Widget? trailing;
    if (!isMe) {
      switch (status) {
        case FriendRelationStatus.friends:
          trailing = IconButton(
            tooltip:
                'Sudah berteman (ketuk untuk hapus pertemanan)',
            onPressed: () async {
              await widget.controller.removeFriend(member.uid);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    '${member.name} dihapus dari daftar pertemanan.',
                  ),
                ),
              );
            },
            icon: Icon(
              Icons.people_alt_rounded,
              color: colorScheme.primary,
              size: 22,
            ),
          );
          break;
        case FriendRelationStatus.incomingPending:
          trailing = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Tolak permintaan pertemanan',
                onPressed: () => widget.controller
                    .rejectFriendRequest(member.uid),
                icon: Icon(
                  Icons.cancel_outlined,
                  color: colorScheme.error,
                  size: 20,
                ),
              ),
              IconButton(
                tooltip: 'Terima permintaan pertemanan',
                onPressed: () async {
                  await widget.controller
                      .acceptFriendRequest(member.uid);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Sekarang kamu berteman dengan ${member.name}.',
                      ),
                    ),
                  );
                },
                icon: Icon(
                  Icons.check_circle_outline_rounded,
                  color: colorScheme.primary,
                  size: 22,
                ),
              ),
            ],
          );
          break;
        case FriendRelationStatus.outgoingPending:
          trailing = IconButton(
            tooltip: 'Menunggu konfirmasi · Ketuk untuk batal',
            onPressed: () async {
              await widget.controller
                  .cancelFriendRequest(member.uid);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Permintaan pertemanan ke ${member.name} dibatalkan.',
                  ),
                ),
              );
            },
            icon: Icon(
              Icons.hourglass_top_rounded,
              color: colorScheme.onSurfaceVariant,
              size: 20,
            ),
          );
          break;
        case FriendRelationStatus.none:
          trailing = IconButton(
            tooltip: 'Tambah pertemanan',
            onPressed: () async {
              final msg =
                  await widget.controller.sendFriendRequest(
                targetUid: member.uid,
                targetName: member.name,
                targetUsername: member.username,
                communityName: widget.community.name,
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(msg)),
              );
            },
            icon: Icon(
              Icons.person_add_alt_1_rounded,
              color: colorScheme.onSurfaceVariant,
              size: 21,
            ),
          );
          break;
      }
    }

    return ListTile(
      leading: CircleAvatar(
        backgroundColor:
            colorScheme.primary.withValues(alpha: 0.14),
        child: Text(
          initial,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: colorScheme.primary,
          ),
        ),
      ),
      title: Text(
        isMe ? 'Anda (${member.name})' : member.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 13.5,
        ),
      ),
      subtitle: Text(
        subtitleText,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12,
          color: isFriend && !isMe
              ? colorScheme.primary
              : colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: trailing,
      onTap: isMe
          ? null
          : () {
              if (isFriend) {
                _startDmWithMember(member);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      status ==
                              FriendRelationStatus
                                  .outgoingPending
                          ? 'Menunggu ${member.name} menerima permintaan pertemanan untuk mulai DM.'
                          : status ==
                                  FriendRelationStatus
                                      .incomingPending
                              ? 'Terima permintaan pertemanan ${member.name} dulu untuk mulai DM.'
                              : 'Tambahkan ${member.name} sebagai teman terlebih dahulu untuk mulai pesan pribadi.',
                    ),
                  ),
                );
              }
            },
    );
  }

  Widget _buildPengumumanTab({
    required BuildContext context,
    required ShoeCommunityInfo community,
    required List<types.Message> announcements,
    required List<CommunityMediaLinkItem> mediaLinks,
    required bool isMuted,
    required List<CommunityReportRecord> reports,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isAdmin = widget.controller.isCurrentUserAdmin;

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 10),
      children: [
        // PENGUMUMAN RESMI KHUSUS ADMIN
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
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
                Row(
                  children: [
                    Icon(
                      Icons.campaign_rounded,
                      size: 19,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Pengumuman Admin',
                        style: theme.textTheme.bodyMedium
                            ?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  announcements.isEmpty
                      ? 'Belum ada pengumuman dari Admin komunitas ini. Hanya Admin yang dapat mengirim informasi di sini.'
                      : _previewAnnouncement(
                          announcements.first,
                        ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12.5,
                    height: 1.45,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: widget.onOpenAnnouncementRoom,
                      icon: const Icon(
                        Icons.open_in_new_rounded,
                        size: 15,
                      ),
                      label: Text(
                        'Buka pengumuman (${announcements.length})',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.primary,
                        side: BorderSide(
                          color: colorScheme.primary,
                        ),
                        minimumSize: const Size(0, 36),
                      ),
                    ),
                    if (isAdmin)
                      FilledButton.icon(
                        onPressed: _openWriteAnnouncementDialog,
                        icon: const Icon(
                          Icons.edit_note_rounded,
                          size: 17,
                        ),
                        label: const Text('Tulis pengumuman'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 36),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // MEDIA, TAUTAN, DAN DOK
        ListTile(
          leading: Icon(
            Icons.perm_media_outlined,
            color: colorScheme.onSurfaceVariant,
          ),
          title: const Text(
            'Media, tautan, dan dok',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13.5,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${mediaLinks.length}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          onTap: () => _openMediaAndLinksSheet(mediaLinks),
        ),

        // SENYAPKAN NOTIFIKASI
        SwitchListTile(
          secondary: Icon(
            isMuted
                ? Icons.notifications_off_outlined
                : Icons.notifications_none_rounded,
            color: colorScheme.onSurfaceVariant,
          ),
          title: const Text(
            'Senyapkan notifikasi',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13.5,
            ),
          ),
          subtitle: Text(
            isMuted
                ? 'Notifikasi komunitas ini disenyapkan'
                : 'Terima badge & pemberitahuan pesan baru',
            style: TextStyle(
              fontSize: 12,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          value: isMuted,
          activeThumbColor: colorScheme.primary,
          onChanged: (value) => widget.controller
              .toggleMuteCommunity(community.id, value),
        ),

        Divider(height: 18, color: colorScheme.outline),

        // LAPORAN TERKAIT KOMUNITAS
        ListTile(
          leading: Icon(
            Icons.thumb_down_off_alt_rounded,
            color: colorScheme.error,
          ),
          title: Text(
            'Laporkan komunitas',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: colorScheme.error,
            ),
          ),
          subtitle: Text(
            'Laporkan pelanggaran di ${community.name} ke Admin',
            style: TextStyle(
              fontSize: 12,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          onTap: () {
            showReportReasonDialog(
              context: context,
              controller: widget.controller,
              targetUserId: community.id,
              targetUserName: community.name,
              communityIdOverride: community.id,
            );
          },
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Text(
            'Laporan terkait komunitas (${reports.length})',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: context.forestDeep,
            ),
          ),
        ),
        if (reports.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
            child: Text(
              'Belum ada laporan untuk komunitas ini. Semua laporan pesan, anggota, atau pengumuman terkait komunitas akan muncul di sini.',
              style: TextStyle(
                fontSize: 12,
                height: 1.45,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          for (final report in reports)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outline),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.flag_outlined,
                          size: 15,
                          color: colorScheme.error,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            report.targetUserName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                        if (report.createdAtMs > 0)
                          Text(
                            DateFormat('d MMM, HH:mm', 'id_ID')
                                .format(
                              DateTime
                                  .fromMillisecondsSinceEpoch(
                                report.createdAtMs,
                              ),
                            ),
                            style: TextStyle(
                              fontSize: 11,
                              color:
                                  colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      report.reason,
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    if (report.messageText != null &&
                        report.messageText!.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '"${report.messageText!.trim()}"',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontStyle: FontStyle.italic,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  String _previewAnnouncement(types.Message msg) {
    if (msg is types.TextMessage) return msg.text;
    if (msg is types.ImageMessage) {
      final caption =
          msg.metadata?['caption']?.toString().trim() ?? '';
      return caption.isNotEmpty ? '📷 $caption' : '📷 Foto';
    }
    return 'Pengumuman terbaru';
  }

  Widget _buildMediaImage(
    String uri,
    ColorScheme colorScheme,
  ) {
    Widget fallback() => Container(
          color: colorScheme.surfaceContainerHighest,
          child: Icon(
            Icons.broken_image_outlined,
            color: colorScheme.onSurfaceVariant,
          ),
        );

    if (uri.startsWith('data:image')) {
      final commaIdx = uri.indexOf(',');
      if (commaIdx != -1) {
        try {
          final bytes =
              base64Decode(uri.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback(),
          );
        } catch (_) {
          return fallback();
        }
      }
    }

    return Image.network(
      uri,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback(),
    );
  }
}
