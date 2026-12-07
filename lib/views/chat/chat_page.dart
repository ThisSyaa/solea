import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart'
    as types;
import 'package:flutter_chat_ui/flutter_chat_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../controllers/chat_controller.dart';
import '../../core/app_routes.dart';
import 'chat_theme.dart';
import 'widgets/chat_header.dart';
import 'widgets/community_info_view.dart';
import 'widgets/conversation_list.dart';
import 'widgets/moderation_sheet.dart';
import 'widgets/new_dm_sheet.dart';
import 'widgets/photo_caption_page.dart';
import 'widgets/quick_prompt_bar.dart';

export 'chat_theme.dart' show senderNameColor;

/// Entry point SOLEA Chat dengan pola navigasi mirip WhatsApp:
/// - Rute `/chat` (`conversationId == null`):
///   - Layar sempit (< 840 dp): menampilkan `ChatListPage` (daftar percakapan).
///     Ketuk item -> `Navigator.pushNamed('/chat/$id')`.
///   - Layar lebar (>= 840 dp): master-detail (daftar kiri 320 dp + ruang chat kanan maks 720 dp).
/// - Rute `/chat/:id` (`conversationId != null`):
///   - Layar sempit (< 840 dp): menampilkan `ChatRoomPage` penuh dengan tombol kembali ke daftar.
///   - Layar lebar (>= 840 dp): master-detail dengan percakapan `:id` terpilih.
class ChatPage extends StatefulWidget {
  final SoleaChatChannel initialChannel;
  final String? conversationId;

  const ChatPage({
    super.key,
    this.initialChannel = SoleaChatChannel.bot,
    this.conversationId,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final ChatController _controller =
      ChatController.instance;
  bool _showCommunityInfoPanel = false;

  @override
  void initState() {
    super.initState();

    final initialConvId = widget.conversationId?.trim();
    if (initialConvId != null && initialConvId.isNotEmpty) {
      _controller.selectConversation(initialConvId);
    } else if (widget.initialChannel !=
        SoleaChatChannel.bot) {
      final targetId =
          widget.initialChannel == SoleaChatChannel.admin
              ? 'admin'
              : _controller.activeUserRoomId;
      _controller.selectConversation(targetId);
    }

    _controller.connectRealtimeStreams();
  }

  @override
  void didUpdateWidget(covariant ChatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newId = widget.conversationId?.trim();
    if (newId != null &&
        newId.isNotEmpty &&
        newId != oldWidget.conversationId) {
      _controller.selectConversation(newId);
    }
  }

  void _handleSelectConversation(
    String conversationId, {
    required bool isWide,
  }) {
    _controller.selectConversation(conversationId);
    final isCommunity =
        ChatController.communityForRoomId(conversationId) !=
            null;
    if (!isCommunity && _showCommunityInfoPanel) {
      setState(() {
        _showCommunityInfoPanel = false;
      });
    }
    if (!isWide) {
      Navigator.of(context).pushNamed(
        AppRoutes.chatConversation(conversationId),
      );
    }
  }

  void _openCommunityInfo({
    required ShoeCommunityInfo community,
    required bool canShowSidePanel,
    required bool isWide,
  }) {
    _controller.subscribeCommunityInfo(community.id);
    if (canShowSidePanel) {
      setState(() {
        _showCommunityInfoPanel = !_showCommunityInfoPanel;
      });
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (pageContext) => CommunityInfoView(
          controller: _controller,
          community: community,
          asFullPage: true,
          onClose: () => Navigator.of(pageContext).pop(),
          onOpenGroupChat: () {
            Navigator.of(pageContext).pop();
            _handleSelectConversation(
              community.id,
              isWide: isWide,
            );
          },
          onOpenAnnouncementRoom: () {
            Navigator.of(pageContext).pop();
            _handleSelectConversation(
              community.announcementRoomId,
              isWide: isWide,
            );
          },
          onOpenDirectChat: (roomId) {
            Navigator.of(pageContext).pop();
            _handleSelectConversation(
              roomId,
              isWide: isWide,
            );
          },
        ),
      ),
    );
  }

  void _openPrivacySettings() {
    showCommunityPrivacyAndBlockedSheet(
      context: context,
      controller: _controller,
    );
  }

  void _openNewDirectChat({required bool isWide}) {
    showNewDirectChatSheet(
      context: context,
      controller: _controller,
      onChatStarted: (roomId) {
        _handleSelectConversation(roomId, isWide: isWide);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >=
                ChatLayoutTokens.wideBreakpoint;
            final hasExplicitRoomRoute =
                widget.conversationId != null &&
                    widget.conversationId!
                        .trim()
                        .isNotEmpty;

            // 1. Layar lebar (>= 840 dp): Master-Detail tanpa tab
            if (isWide) {
              final activeCommunity =
                  ChatController.communityForRoomId(
                _controller.activeConversationId,
              );
              final canShowSidePanel =
                  constraints.maxWidth >= 1120;
              final showSideInfo = canShowSidePanel &&
                  _showCommunityInfoPanel &&
                  activeCommunity != null;

              return Scaffold(
                backgroundColor:
                    theme.scaffoldBackgroundColor,
                appBar: ChatListAppBar(
                  onOpenPrivacySettings:
                      _openPrivacySettings,
                  onStartNewDirectChat: () =>
                      _openNewDirectChat(isWide: true),
                  pendingFriendRequestsCount: _controller
                      .incomingFriendRequests.length,
                ),
                body: SafeArea(
                  child: Row(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width:
                            ChatLayoutTokens.sidebarWidth,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: colorScheme.surface,
                            border: Border(
                              right: BorderSide(
                                color: colorScheme.outline,
                              ),
                            ),
                          ),
                          child: ConversationList(
                            controller: _controller,
                            selectedConversationId:
                                _controller
                                    .activeConversationId,
                            onSelectConversation: (id) =>
                                _handleSelectConversation(
                              id,
                              isWide: true,
                            ),
                            onStartNewDirectChat: () =>
                                _openNewDirectChat(
                              isWide: true,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: ChatRoomView(
                          controller: _controller,
                          conversationId: _controller
                              .activeConversationId,
                          showBackButton: false,
                          isWideLayout: true,
                          onOpenCommunityInfo:
                              activeCommunity != null
                                  ? () => _openCommunityInfo(
                                        community:
                                            activeCommunity,
                                        canShowSidePanel:
                                            canShowSidePanel,
                                        isWide: true,
                                      )
                                  : null,
                          onSwitchRoom: (roomId) =>
                              _handleSelectConversation(
                            roomId,
                            isWide: true,
                          ),
                        ),
                      ),
                      if (showSideInfo)
                        SizedBox(
                          width: 340,
                          child: CommunityInfoView(
                            controller: _controller,
                            community: activeCommunity,
                            onClose: () => setState(() {
                              _showCommunityInfoPanel = false;
                            }),
                            onOpenGroupChat: () =>
                                _handleSelectConversation(
                              activeCommunity.id,
                              isWide: true,
                            ),
                            onOpenAnnouncementRoom: () =>
                                _handleSelectConversation(
                              activeCommunity
                                  .announcementRoomId,
                              isWide: true,
                            ),
                            onOpenDirectChat: (roomId) =>
                                _handleSelectConversation(
                              roomId,
                              isWide: true,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }

            // 2. Layar sempit (< 840 dp) pada rute /chat/:id -> ChatRoomPage
            if (hasExplicitRoomRoute) {
              final activeCommunity =
                  ChatController.communityForRoomId(
                _controller.activeConversationId,
              );
              return Scaffold(
                backgroundColor:
                    theme.scaffoldBackgroundColor,
                body: SafeArea(
                  child: ChatRoomView(
                    controller: _controller,
                    conversationId:
                        _controller.activeConversationId,
                    showBackButton: true,
                    isWideLayout: false,
                    onOpenCommunityInfo: activeCommunity != null
                        ? () => _openCommunityInfo(
                              community: activeCommunity,
                              canShowSidePanel: false,
                              isWide: false,
                            )
                        : null,
                    onSwitchRoom: (roomId) {
                      _controller.selectConversation(roomId);
                      Navigator.of(context)
                          .pushReplacementNamed(
                        AppRoutes.chatConversation(roomId),
                      );
                    },
                  ),
                ),
              );
            }

            // 3. Layar sempit (< 840 dp) pada rute /chat -> ChatListPage
            return Scaffold(
              backgroundColor: colorScheme.surface,
              appBar: ChatListAppBar(
                onOpenPrivacySettings: _openPrivacySettings,
                onStartNewDirectChat: () =>
                    _openNewDirectChat(isWide: false),
                pendingFriendRequestsCount: _controller
                    .incomingFriendRequests.length,
              ),
              body: SafeArea(
                child: ConversationList(
                  controller: _controller,
                  selectedConversationId: null,
                  onSelectConversation: (id) =>
                      _handleSelectConversation(
                    id,
                    isWide: false,
                  ),
                  onStartNewDirectChat: () =>
                      _openNewDirectChat(isWide: false),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Ruang percakapan tunggal (`ChatRoomPage` / panel kanan Master-Detail).
class ChatRoomView extends StatelessWidget {
  final ChatController controller;
  final String conversationId;
  final bool showBackButton;
  final bool isWideLayout;
  final VoidCallback? onOpenCommunityInfo;
  final ValueChanged<String>? onSwitchRoom;

  const ChatRoomView({
    super.key,
    required this.controller,
    required this.conversationId,
    required this.showBackButton,
    required this.isWideLayout,
    this.onOpenCommunityInfo,
    this.onSwitchRoom,
  });

  List<types.Message> get _messages {
    if (conversationId == 'bot') {
      return controller.botMessages;
    }
    if (conversationId == 'admin') {
      return controller.adminMessages;
    }
    return controller.activeUserMessages;
  }

  types.User get _activeSenderUser {
    if (conversationId == 'admin' &&
        controller.replyAsAdminMode) {
      return ChatController.adminUser;
    }
    return controller.currentUser;
  }

  List<types.User> _typingUsers(ChatKind kind) {
    switch (kind) {
      case ChatKind.bot:
        return controller.isBotTyping
            ? [ChatController.botUser]
            : const [];
      case ChatKind.admin:
        return controller.isAdminTyping
            ? [ChatController.adminUser]
            : const [];
      case ChatKind.group:
      case ChatKind.announcement:
      case ChatKind.direct:
        if (!controller.isPeerTyping) return const [];
        final contact = controller.activePeerContact;
        return [
          types.User(
            id: contact.id,
            firstName: contact.name.split(' ').first,
          ),
        ];
    }
  }

  void _handleSend(ChatKind kind, String rawText) {
    final text = rawText.trim();
    if (text.isEmpty) return;

    switch (kind) {
      case ChatKind.bot:
        controller.sendBotMessage(text);
        break;
      case ChatKind.admin:
        controller.sendAdminChannelMessage(text);
        break;
      case ChatKind.group:
      case ChatKind.announcement:
      case ChatKind.direct:
        controller.sendUserChannelMessage(text);
        break;
    }
  }

  void _handleEscalateBotToAdmin(BuildContext context) {
    final lastQuery =
        controller.lastEscalatableQuery.trim();
    controller.clearBotEscalation();

    // C.4: Format teks eskalasi yang natural (tidak robotik untuk query pendek)
    final escalationMessage = lastQuery.length < 8
        ? 'Halo Admin, saya butuh bantuan dengan pesanan/produk saya.'
        : 'Halo Admin, saya butuh bantuan: "$lastQuery"';

    controller.selectConversation('admin');
    controller.sendAdminChannelMessage(escalationMessage);

    if (!isWideLayout) {
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.chatConversation('admin'),
      );
    }
  }

  types.User _peerUserForDirectRoom() {
    final contact = controller.activePeerContact;
    final parts = contact.name.split(' ');
    return types.User(
      id: contact.peerUid ?? contact.id,
      firstName: parts.first,
      lastName:
          parts.length > 1 ? parts.sublist(1).join(' ') : '',
      imageUrl: contact.avatarUrl.isEmpty
          ? null
          : contact.avatarUrl,
    );
  }

  Future<void> _startDmWithAuthor(
    BuildContext context,
    types.User author,
  ) async {
    final fullName = [
      author.firstName ?? '',
      author.lastName ?? '',
    ].where((s) => s.trim().isNotEmpty).join(' ').trim();

    final roomId = await controller.startDirectChatWith(
      targetUid: author.id,
      targetName:
          fullName.isEmpty ? 'Pengguna SOLEA' : fullName,
      targetAvatarUrl: author.imageUrl,
    );

    if (roomId == null) {
      final notice = controller.lastDirectChatNotice;
      if (notice != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(notice)),
        );
      }
      return;
    }

    if (!isWideLayout && context.mounted) {
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.chatConversation(roomId),
      );
    }
  }

  bool _canModerateAuthor(
    ChatKindConfig config,
    types.User author,
  ) {
    if (!config.canModerate) return false;
    if (author.id == 'solea_bot' ||
        author.id == 'solea_admin' ||
        author.id == controller.currentUser.id) {
      return false;
    }
    return true;
  }

  Future<void> _sendFriendRequestToAuthor(
    BuildContext context,
    types.User author,
  ) async {
    final fullName = [
      author.firstName ?? '',
      author.lastName ?? '',
    ].where((s) => s.trim().isNotEmpty).join(' ').trim();
    final community =
        ChatController.communityForRoomId(conversationId);
    final msg = await controller.sendFriendRequest(
      targetUid: author.id,
      targetName:
          fullName.isEmpty ? 'Pengguna SOLEA' : fullName,
      communityName: community?.name,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
    }
  }

  Future<void> _acceptFriendRequestFromAuthor(
    BuildContext context,
    types.User author,
  ) async {
    final fullName = [
      author.firstName ?? '',
      author.lastName ?? '',
    ].where((s) => s.trim().isNotEmpty).join(' ').trim();
    await controller.acceptFriendRequest(author.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sekarang kamu berteman dengan ${fullName.isEmpty ? 'Pengguna SOLEA' : fullName}.',
          ),
        ),
      );
    }
  }

  String _messagePreviewForAction(types.Message message) {
    if (message is types.TextMessage) return message.text;
    if (message is types.ImageMessage) {
      final caption =
          message.metadata?['caption']?.toString().trim() ?? '';
      return caption.isNotEmpty
          ? '📷 Foto: $caption'
          : '📷 Foto';
    }
    return '';
  }

  Future<void> _confirmAndDeleteMessage(
    BuildContext context,
    types.Message message,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await controller.deleteMessageForEveryone(
      conversationId: conversationId,
      message: message,
    );
    if (!context.mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          error ?? 'Pesan dihapus untuk semua orang.',
        ),
      ),
    );
  }

  void _onMessageLongPress(
    BuildContext context,
    ChatKindConfig config,
    types.Message message,
  ) {
    final isOwnMessage =
        message.author.id == _activeSenderUser.id;
    if (isOwnMessage &&
        controller.canDeleteMessage(conversationId, message)) {
      showDeleteMessageSheet(
        context: context,
        previewText: _messagePreviewForAction(message),
        onConfirmDelete: () =>
            _confirmAndDeleteMessage(context, message),
      );
      return;
    }

    if (!_canModerateAuthor(config, message.author)) {
      return;
    }

    final isImage = message is types.ImageMessage;
    final msgText = _messagePreviewForAction(message);

    showUserProfileModerationSheet(
      context: context,
      controller: controller,
      author: message.author,
      messageId: message.id,
      messageText: msgText,
      isImageMessage: isImage,
      onDeleteMessage:
          controller.canDeleteMessage(conversationId, message)
              ? () => showDeleteMessageSheet(
                    context: context,
                    previewText: msgText,
                    onConfirmDelete: () =>
                        _confirmAndDeleteMessage(
                      context,
                      message,
                    ),
                  )
              : null,
      friendStatus: config.kind == ChatKind.group
          ? controller.friendStatus(message.author.id)
          : null,
      onStartDirectChat: config.kind == ChatKind.group
          ? () => _startDmWithAuthor(context, message.author)
          : null,
      onSendFriendRequest: config.kind == ChatKind.group
          ? () => _sendFriendRequestToAuthor(
                context,
                message.author,
              )
          : null,
      onAcceptFriendRequest: config.kind == ChatKind.group
          ? () => _acceptFriendRequestFromAuthor(
                context,
                message.author,
              )
          : null,
    );
  }

  void _onAvatarTap(
    BuildContext context,
    ChatKindConfig config,
    types.User author,
  ) {
    if (!_canModerateAuthor(config, author)) return;
    showUserProfileModerationSheet(
      context: context,
      controller: controller,
      author: author,
      friendStatus: config.kind == ChatKind.group
          ? controller.friendStatus(author.id)
          : null,
      onStartDirectChat: config.kind == ChatKind.group
          ? () => _startDmWithAuthor(context, author)
          : null,
      onSendFriendRequest: config.kind == ChatKind.group
          ? () => _sendFriendRequestToAuthor(context, author)
          : null,
      onAcceptFriendRequest: config.kind == ChatKind.group
          ? () =>
              _acceptFriendRequestFromAuthor(context, author)
          : null,
    );
  }

  Future<void> _pickAndSendPhoto({
    required BuildContext context,
    required ImageSource source,
    required ChatKind kind,
    required String recipientTitle,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final targetChannel = kind == ChatKind.bot
        ? SoleaChatChannel.bot
        : kind == ChatKind.admin
            ? SoleaChatChannel.admin
            : SoleaChatChannel.user;

    XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 960,
        maxHeight: 960,
        imageQuality: 72,
      );
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            source == ImageSource.camera
                ? 'Kamera tidak tersedia atau izin kamera ditolak.'
                : 'Gagal membuka galeri foto.',
          ),
        ),
      );
      return;
    }

    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    if (!context.mounted) return;

    if (bytes.length > ChatController.maxChatPhotoBytes) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Ukuran foto terlalu besar (maksimal 500 KB). Pilih foto lain.',
          ),
        ),
      );
      return;
    }

    final caption = await navigator.push<String>(
      MaterialPageRoute<String>(
        builder: (_) => PhotoCaptionPage(
          imageBytes: bytes,
          fileName: picked!.name,
          recipientTitle: recipientTitle,
        ),
      ),
    );

    if (caption == null) return; // dibatalkan dari halaman caption

    final error = await controller.sendPhotoToChannel(
      channel: targetChannel,
      bytes: bytes,
      fileName: picked.name,
      caption: caption,
    );

    if (error != null && context.mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text(error)),
      );
    }
  }

  void _openPhotoSourcePicker(
    BuildContext context,
    ChatKind kind,
    String recipientTitle,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              20,
              18,
              20,
              16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.add_photo_alternate_outlined,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Kirim Foto',
                        style: theme.textTheme.titleMedium
                            ?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: () =>
                          Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Pilih sumber foto, lalu tambahkan caption sebelum mengirim.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: ChatLayoutTokens.fontLabel,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: colorScheme.primary
                        .withValues(alpha: 0.14),
                    child: Icon(
                      Icons.photo_library_outlined,
                      color: colorScheme.primary,
                    ),
                  ),
                  title: const Text(
                    'Pilih dari Galeri',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    'Ambil foto dari penyimpanan perangkat',
                    style: TextStyle(
                      fontSize: ChatLayoutTokens.fontCaption,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickAndSendPhoto(
                      context: context,
                      source: ImageSource.gallery,
                      kind: kind,
                      recipientTitle: recipientTitle,
                    );
                  },
                ),
                Divider(height: 1, color: colorScheme.outline),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: colorScheme.primary
                        .withValues(alpha: 0.14),
                    child: Icon(
                      Icons.photo_camera_outlined,
                      color: colorScheme.primary,
                    ),
                  ),
                  title: const Text(
                    'Ambil dari Kamera',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    'Foto langsung menggunakan kamera perangkat',
                    style: TextStyle(
                      fontSize: ChatLayoutTokens.fontCaption,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickAndSendPhoto(
                      context: context,
                      source: ImageSource.camera,
                      kind: kind,
                      recipientTitle: recipientTitle,
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Uint8List? _decodeDataImageUri(String uri) {
    if (!uri.startsWith('data:image')) return null;
    final commaIdx = uri.indexOf(',');
    if (commaIdx == -1) return null;
    try {
      return base64Decode(uri.substring(commaIdx + 1));
    } catch (_) {
      return null;
    }
  }

  void _openFullImageViewer(
    BuildContext context,
    types.ImageMessage message,
    Uint8List? memoryBytes,
  ) {
    final caption =
        message.metadata?['caption']?.toString().trim() ?? '';
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.9),
      builder: (dialogContext) {
        return Dialog.fullscreen(
          backgroundColor: Colors.transparent,
          child: SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    tooltip: 'Tutup pratinjau',
                    onPressed: () =>
                        Navigator.pop(dialogContext),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),
                Expanded(
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4.0,
                    child: Center(
                      child: memoryBytes != null
                          ? Image.memory(
                              memoryBytes,
                              fit: BoxFit.contain,
                            )
                          : Image.network(
                              message.uri,
                              fit: BoxFit.contain,
                            ),
                    ),
                  ),
                ),
                if (caption.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      20,
                      10,
                      20,
                      20,
                    ),
                    child: Text(
                      caption,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildImageMessage(
    BuildContext context,
    types.ImageMessage message, {
    required int messageWidth,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isSentByMe =
        message.author.id == _activeSenderUser.id;
    final caption =
        message.metadata?['caption']?.toString().trim() ?? '';
    final memoryBytes = _decodeDataImageUri(message.uri);
    final maxImgWidth = messageWidth.toDouble().clamp(180.0, 280.0);

    Widget brokenFallback() => Container(
          width: maxImgWidth,
          height: 180,
          color: colorScheme.surfaceContainerHighest,
          child: Icon(
            Icons.broken_image_outlined,
            color: colorScheme.onSurfaceVariant,
          ),
        );

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxImgWidth),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: () => _openFullImageViewer(
              context,
              message,
              memoryBytes,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: maxImgWidth,
                  maxHeight: 280,
                ),
                child: memoryBytes != null
                    ? Image.memory(
                        memoryBytes,
                        width: maxImgWidth,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            brokenFallback(),
                      )
                    : Image.network(
                        message.uri,
                        width: maxImgWidth,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            brokenFallback(),
                      ),
              ),
            ),
          ),
          if (caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                12,
                8,
                12,
                4,
              ),
              child: Text(
                caption,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: ChatLayoutTokens.fontBody,
                  height: 1.4,
                  color: isSentByMe
                      ? colorScheme.onPrimary
                      : colorScheme.onSurface,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Custom bubble builder:
  /// - Memisahkan bubble pesan diterima (#FFFFFF + border tipis outline) dari latar krem (#F7F5F0)
  /// - Menampilkan nama pengirim secara konsisten di setiap pesan grup (D.5),
  ///   dan menyembunyikan nama pengirim di chat 1-lawan-1 (bot/admin/DM)
  /// - Menampilkan jam kecil "HH:mm" berbahasa Indonesia di tiap pesan (D.1).
  Widget _buildCustomBubble(
    BuildContext context,
    Widget child, {
    required types.Message message,
    required bool nextMessageInGroup,
    required ChatKindConfig config,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isSentByMe =
        message.author.id == _activeSenderUser.id;
    final showAuthorHeader =
        config.showSenderNames && !isSentByMe;

    final authorName = [
      message.author.firstName ?? '',
      message.author.lastName ?? '',
    ].where((s) => s.trim().isNotEmpty).join(' ').trim();

    final createdAtMs = message.createdAt;
    final timeStr = createdAtMs != null
        ? DateFormat('HH:mm', 'id_ID').format(
            DateTime.fromMillisecondsSinceEpoch(
              createdAtMs,
            ),
          )
        : '';

    return GestureDetector(
      onSecondaryTap: () =>
          _onMessageLongPress(context, config, message),
      child: DecoratedBox(
      decoration: BoxDecoration(
        color: isSentByMe
            ? colorScheme.primary
            : colorScheme.surface,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(
            ChatLayoutTokens.bubbleRadius,
          ),
          topRight: const Radius.circular(
            ChatLayoutTokens.bubbleRadius,
          ),
          bottomLeft: Radius.circular(
            isSentByMe ? ChatLayoutTokens.bubbleRadius : 4,
          ),
          bottomRight: Radius.circular(
            isSentByMe ? 4 : ChatLayoutTokens.bubbleRadius,
          ),
        ),
        border: isSentByMe
            ? null
            : Border.all(
                color: colorScheme.outline,
                width: 1,
              ),
      ),
      child: Column(
        crossAxisAlignment: isSentByMe
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showAuthorHeader &&
              authorName.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                14,
                10,
                14,
                0,
              ),
              child: Text(
                authorName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontSize: ChatLayoutTokens.fontCaption,
                  fontWeight: FontWeight.w800,
                  color: senderNameColor(
                    message.author.id,
                    brightness: theme.brightness,
                  ),
                ),
              ),
            ),
          ],
          child,
          if (timeStr.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                12,
                0,
                12,
                6,
              ),
              child: Text(
                timeStr,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: ChatLayoutTokens.fontCaption,
                  color: isSentByMe
                      ? colorScheme.onPrimary
                          .withValues(alpha: 0.82)
                      : colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    ),
    );
  }

  Widget? _buildListBottomWidget(
    BuildContext context,
    ChatKindConfig config,
    List<types.Message> messages,
    bool isBlocked,
  ) {
    if (isBlocked) return null;

    // A.6: Kartu eskalasi tunggal "Hubungi Admin" di bawah balasan Bot
    final showEscalationCard =
        config.kind == ChatKind.bot &&
            controller.showBotEscalateToAdmin &&
            controller.lastEscalatableQuery
                .trim()
                .isNotEmpty;

    // C.3: Quick-prompt chip tampil HANYA saat percakapan baru dimulai (<= 2 pesan)
    // dan HANYA untuk Bot/Admin (config.quickPrompts tidak kosong)
    final showQuickPrompts =
        config.quickPrompts.isNotEmpty &&
            messages.length <= 2;

    if (!showEscalationCard && !showQuickPrompts) {
      return null;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showEscalationCard)
          BotAdminEscalationCard(
            onContactAdmin: () =>
                _handleEscalateBotToAdmin(context),
          ),
        if (showQuickPrompts)
          QuickPromptBar(
            prompts: config.quickPrompts,
            onPromptSelected: (prompt) =>
                _handleSend(config.kind, prompt),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final conversation = controller.activeConversation;
    final config =
        ChatKindConfig.forConversationId(conversation.id);
    final messages = _messages;
    final directPeerUid =
        controller.peerUidForConversation(conversation.id) ??
            conversation.id;
    final isBlockedDirect =
        config.kind == ChatKind.direct &&
            controller.isUserBlocked(directPeerUid);
    final isNotFriendDirect =
        config.kind == ChatKind.direct &&
            !isBlockedDirect &&
            !controller.isFriend(directPeerUid);
    final isAdminOnlyAnnouncement =
        config.kind == ChatKind.announcement &&
            !controller.isCurrentUserAdmin;
    final currentCommunity =
        ChatController.communityForRoomId(conversation.id);

    final emptyPlaceholder = isBlockedDirect
        ? 'Pesan dari pengguna ini disembunyikan.'
        : (config.kind == ChatKind.announcement
            ? 'Belum ada pengumuman dari Admin komunitas ini.'
            : 'Belum ada pesan. Sapa dulu yuk!');

    return Column(
      children: [
        // 1. HEADER SATU BARIS (TANPA TAB & TANPA BANNER KOTAK)
        ChatRoomHeader(
          conversation: conversation,
          config: config,
          controller: controller,
          showBackButton: showBackButton,
          onOpenCommunityInfo: onOpenCommunityInfo,
          onToggleAnnouncementRoom:
              currentCommunity != null && onSwitchRoom != null
                  ? () {
                      final target =
                          config.kind == ChatKind.announcement
                              ? currentCommunity.id
                              : currentCommunity
                                  .announcementRoomId;
                      onSwitchRoom!(target);
                    }
                  : null,
          onOpenPeerProfile: () {
            if (config.kind == ChatKind.direct) {
              showUserProfileModerationSheet(
                context: context,
                controller: controller,
                author: _peerUserForDirectRoom(),
              );
            }
          },
          onReportPeer: () {
            if (config.kind == ChatKind.direct) {
              final peer = _peerUserForDirectRoom();
              showReportReasonDialog(
                context: context,
                controller: controller,
                targetUserId: peer.id,
                targetUserName: conversation.title,
              );
            }
          },
          onToggleBlockPeer: () async {
            if (config.kind != ChatKind.direct) return;
            final messenger = ScaffoldMessenger.of(context);
            if (isBlockedDirect) {
              await controller
                  .unblockUser(directPeerUid);
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    'Blokir ${conversation.title} telah dibuka.',
                  ),
                ),
              );
            } else {
              await controller.blockUser(
                targetUserId: directPeerUid,
                targetUserName: conversation.title,
                reason: 'Diblokir dari ruang DM SOLEA',
              );
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    '${conversation.title} telah diblokir. Pesannya disembunyikan.',
                  ),
                ),
              );
            }
          },
          onOpenPrivacySettings: () {
            showCommunityPrivacyAndBlockedSheet(
              context: context,
              controller: controller,
            );
          },
        ),

        // Banner deskripsi khusus ruang Pengumuman (seperti WhatsApp)
        if (config.kind == ChatKind.announcement &&
            currentCommunity != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(
                bottom: BorderSide(
                  color: theme.colorScheme.outline,
                ),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.campaign_rounded,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Pengumuman ${currentCommunity.name} · Dapatkan informasi terbaru dari Admin komunitas ini.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),

        // 2. AREA PESAN DATAR (TANPA CLIPRRECT & PADDING LUAR 12 DP)
        Expanded(
          child: Chat(
            key: ValueKey<String>(
              '${conversation.id}_${isBlockedDirect}_${isNotFriendDirect}_$isAdminOnlyAnnouncement',
            ),
            messages: messages,
            onSendPressed: (partial) =>
                _handleSend(config.kind, partial.text),
            onAttachmentPressed: () =>
                _openPhotoSourcePicker(
              context,
              config.kind,
              conversation.title,
            ),
            imageMessageBuilder: (
              imageMessage, {
              required messageWidth,
            }) =>
                _buildImageMessage(
              context,
              imageMessage,
              messageWidth: messageWidth,
            ),
            // C.1: onMessageTap dihapus; hanya onMessageLongPress & onAvatarTap
            onMessageLongPress: (_, msg) =>
                _onMessageLongPress(
              context,
              config,
              msg,
            ),
            onAvatarTap: (author) => _onAvatarTap(
              context,
              config,
              author,
            ),
            user: _activeSenderUser,
            showUserAvatars:
                config.kind == ChatKind.group,
            showUserNames: false,
            bubbleBuilder: (
              child, {
              required message,
              required nextMessageInGroup,
            }) =>
                _buildCustomBubble(
              context,
              child,
              message: message,
              nextMessageInGroup: nextMessageInGroup,
              config: config,
            ),
            // D.1: Format tanggal & jam bahasa Indonesia ("21 November", "HH:mm")
            dateLocale: 'id_ID',
            dateFormat: DateFormat('d MMMM', 'id_ID'),
            timeFormat: DateFormat('HH:mm', 'id_ID'),
            typingIndicatorOptions:
                TypingIndicatorOptions(
              typingUsers: _typingUsers(config.kind),
            ),
            inputOptions: const InputOptions(
              sendButtonVisibilityMode:
                  SendButtonVisibilityMode.always,
            ),
            customBottomWidget: isBlockedDirect
                ? BlockedUserBottomNotice(
                    userName: conversation.title,
                    onUnblock: () => controller
                        .unblockUser(directPeerUid),
                  )
                : (isNotFriendDirect
                    ? Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          border: Border(
                            top: BorderSide(
                              color: theme.colorScheme.outline,
                            ),
                          ),
                        ),
                        child: Text(
                          'Kamu belum berteman dengan ${conversation.title}. Tambahkan pertemanan di komunitas untuk mengirim pesan pribadi.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: theme
                                .colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : (isAdminOnlyAnnouncement
                    ? Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          border: Border(
                            top: BorderSide(
                              color: theme.colorScheme.outline,
                            ),
                          ),
                        ),
                        child: Text(
                          'Hanya admin komunitas yang bisa mengirim pesan',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: theme
                                .colorScheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    : null)),
            listBottomWidget: _buildListBottomWidget(
              context,
              config,
              messages,
              isBlockedDirect,
            ),
            l10n: ChatL10nEn(
              attachmentButtonAccessibilityLabel:
                  'Kirim foto dari galeri atau kamera',
              sendButtonAccessibilityLabel: 'Kirim pesan',
              inputPlaceholder:
                  'Tulis pesan atau pertanyaanmu di sini...',
              emptyChatPlaceholder: emptyPlaceholder,
            ),
            theme: buildSoleaChatTheme(theme),
          ),
        ),
      ],
    );
  }
}
