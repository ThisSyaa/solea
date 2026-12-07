import 'package:flutter/material.dart';

import '../../../controllers/chat_controller.dart';
import '../chat_theme.dart';

/// Bottom sheet "Pertemanan & Pesan Pribadi":
/// - Tab "Teman": hanya pengguna yang sudah berteman (dari komunitas) yang dapat diajak DM 1-on-1.
/// - Tab "Permintaan": menerima/menolak permintaan pertemanan masuk dan melihat permintaan terkirim.
Future<void> showNewDirectChatSheet({
  required BuildContext context,
  required ChatController controller,
  required ValueChanged<String> onChatStarted,
}) {
  final colorScheme = Theme.of(context).colorScheme;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(24),
      ),
    ),
    builder: (sheetContext) {
      return _FriendsAndDmSheetBody(
        controller: controller,
        onChatStarted: (roomId) {
          Navigator.pop(sheetContext);
          onChatStarted(roomId);
        },
      );
    },
  );
}

class _FriendsAndDmSheetBody extends StatefulWidget {
  final ChatController controller;
  final ValueChanged<String> onChatStarted;

  const _FriendsAndDmSheetBody({
    required this.controller,
    required this.onChatStarted,
  });

  @override
  State<_FriendsAndDmSheetBody> createState() =>
      _FriendsAndDmSheetBodyState();
}

class _FriendsAndDmSheetBodyState
    extends State<_FriendsAndDmSheetBody> {
  final TextEditingController _searchController =
      TextEditingController();

  String? _startingUid;
  String? _notice;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _startChat(FriendProfile friend) async {
    if (_startingUid != null) return;
    setState(() {
      _startingUid = friend.uid;
      _notice = null;
    });

    final roomId =
        await widget.controller.startDirectChatWith(
      targetUid: friend.uid,
      targetName: friend.name,
      targetUsername: friend.username,
    );

    if (!mounted) return;

    setState(() {
      _startingUid = null;
    });

    if (roomId != null) {
      widget.onChatStarted(roomId);
    } else if (widget.controller.lastDirectChatNotice != null) {
      setState(() {
        _notice = widget.controller.lastDirectChatNotice;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final viewInsets = MediaQuery.of(context).viewInsets;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final friends = widget.controller.friends;
        final incoming =
            widget.controller.incomingFriendRequests;
        final outgoing =
            widget.controller.outgoingFriendRequests;
        final query =
            _searchController.text.trim().toLowerCase();

        final filteredFriends = query.isEmpty
            ? friends
            : friends.where((f) {
                final matchName =
                    f.name.toLowerCase().contains(query);
                final matchUser = (f.username ?? '')
                    .toLowerCase()
                    .contains(query);
                return matchName || matchUser;
              }).toList();

        final initialTab =
            incoming.isNotEmpty && friends.isEmpty ? 1 : 0;

        return DefaultTabController(
          length: 2,
          initialIndex: initialTab,
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                16 + viewInsets.bottom,
              ),
              child: SizedBox(
                height:
                    MediaQuery.of(context).size.height * 0.68,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.people_alt_outlined,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Pertemanan & Pesan Pribadi',
                            style: theme.textTheme.titleMedium
                                ?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tutup',
                          constraints: const BoxConstraints(
                            minWidth:
                                ChatLayoutTokens.minTapTarget,
                            minHeight:
                                ChatLayoutTokens.minTapTarget,
                          ),
                          onPressed: () =>
                              Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Kenalan dan tambahkan teman di komunitas sepatu terlebih dahulu untuk bisa mulai pesan pribadi (DM).',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(
                        fontSize: ChatLayoutTokens.fontCaption,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TabBar(
                      labelColor: colorScheme.primary,
                      unselectedLabelColor:
                          colorScheme.onSurfaceVariant,
                      indicatorColor: colorScheme.primary,
                      tabs: [
                        Tab(text: 'Teman (${friends.length})'),
                        Tab(
                          text:
                              'Permintaan (${incoming.length + outgoing.length})',
                        ),
                      ],
                    ),
                    if (_notice != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _notice!,
                        style: TextStyle(
                          fontSize: 12,
                          color: colorScheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Expanded(
                      child: TabBarView(
                        children: [
                          _buildFriendsTab(
                            context: context,
                            friends: filteredFriends,
                            totalFriends: friends.length,
                          ),
                          _buildRequestsTab(
                            context: context,
                            incoming: incoming,
                            outgoing: outgoing,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFriendsTab({
    required BuildContext context,
    required List<FriendProfile> friends,
    required int totalFriends,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (totalFriends == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.groups_outlined,
                size: 44,
                color: colorScheme.onSurfaceVariant
                    .withValues(alpha: 0.6),
              ),
              const SizedBox(height: 12),
              Text(
                'Belum ada teman',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Buka salah satu komunitas sepatu → Info komunitas → ketuk ikon tambah pertemanan pada anggota yang kamu temui di sana.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: ChatLayoutTokens.fontLabel,
                  height: 1.45,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            isDense: true,
            hintText: 'Cari di daftar temanmu...',
            prefixIcon: const Icon(
              Icons.search_rounded,
              size: 19,
            ),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 17,
                    ),
                    onPressed: () {
                      setState(() {
                        _searchController.clear();
                      });
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),
        if (friends.isEmpty)
          Expanded(
            child: Center(
              child: Text(
                'Teman "${_searchController.text.trim()}" tidak ditemukan.',
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          )
        else
          Expanded(
            child: ListView.separated(
              itemCount: friends.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, color: colorScheme.outline),
              itemBuilder: (context, index) {
                final friend = friends[index];
                final isStarting = _startingUid == friend.uid;
                final initial = friend.name.trim().isNotEmpty
                    ? friend.name.trim()[0].toUpperCase()
                    : 'T';
                final subtitleParts = <String>[
                  if (friend.username != null &&
                      friend.username!.isNotEmpty)
                    '@${friend.username}',
                  if (friend.metInCommunity != null &&
                      friend.metInCommunity!.isNotEmpty)
                    'Bertemu di ${friend.metInCommunity}',
                ];

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: 4,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: colorScheme.primary
                        .withValues(alpha: 0.14),
                    child: Text(
                      initial,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                  title: Text(
                    friend.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    subtitleParts.isEmpty
                        ? 'Teman SOLEA'
                        : subtitleParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: ChatLayoutTokens.fontCaption,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: ElevatedButton(
                    onPressed: _startingUid != null
                        ? null
                        : () => _startChat(friend),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colorScheme.primary,
                      foregroundColor: colorScheme.onPrimary,
                      minimumSize: const Size(68, 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                      ),
                    ),
                    child: isStarting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Chat'),
                  ),
                  onTap: _startingUid != null
                      ? null
                      : () => _startChat(friend),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildRequestsTab({
    required BuildContext context,
    required List<FriendProfile> incoming,
    required List<FriendProfile> outgoing,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (incoming.isEmpty && outgoing.isEmpty) {
      return Center(
        child: Text(
          'Tidak ada permintaan pertemanan saat ini.',
          style: theme.textTheme.bodySmall?.copyWith(
            fontSize: ChatLayoutTokens.fontLabel,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return ListView(
      children: [
        if (incoming.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Text(
              'Permintaan masuk (${incoming.length})',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: colorScheme.primary,
              ),
            ),
          ),
          for (final req in incoming)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                vertical: 4,
              ),
              leading: CircleAvatar(
                backgroundColor: colorScheme.primary
                    .withValues(alpha: 0.14),
                child: Text(
                  req.name.trim().isNotEmpty
                      ? req.name.trim()[0].toUpperCase()
                      : 'U',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              title: Text(
                req.name,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              subtitle: Text(
                req.metInCommunity != null &&
                        req.metInCommunity!.isNotEmpty
                    ? 'Bertemu di ${req.metInCommunity}'
                    : 'Ingin berteman denganmu',
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Tolak',
                    onPressed: () => widget.controller
                        .rejectFriendRequest(req.uid),
                    icon: Icon(
                      Icons.close_rounded,
                      color: colorScheme.error,
                    ),
                  ),
                  FilledButton(
                    onPressed: () => widget.controller
                        .acceptFriendRequest(req.uid),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(68, 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                      ),
                    ),
                    child: const Text('Terima'),
                  ),
                ],
              ),
            ),
        ],
        if (outgoing.isNotEmpty) ...[
          if (incoming.isNotEmpty)
            Divider(height: 18, color: colorScheme.outline),
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Text(
              'Menunggu konfirmasi (${outgoing.length})',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final req in outgoing)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                vertical: 4,
              ),
              leading: CircleAvatar(
                backgroundColor:
                    colorScheme.surfaceContainerHighest,
                child: Icon(
                  Icons.hourglass_top_rounded,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              title: Text(
                req.name,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              subtitle: Text(
                req.metInCommunity != null &&
                        req.metInCommunity!.isNotEmpty
                    ? 'Bertemu di ${req.metInCommunity} · Menunggu'
                    : 'Menunggu konfirmasi',
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              trailing: OutlinedButton(
                onPressed: () => widget.controller
                    .cancelFriendRequest(req.uid),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(64, 34),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                  ),
                ),
                child: const Text('Batal'),
              ),
            ),
        ],
      ],
    );
  }
}
