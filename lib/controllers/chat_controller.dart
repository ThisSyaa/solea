import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_chat_types/flutter_chat_types.dart'
    as types;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_helpers.dart';
import '../services/ai_chat_service.dart';
import '../models/product.dart';
import 'auth_controller.dart';
import 'cart_controller.dart';
import 'order_controller.dart';
import 'product_controller.dart';
import 'wishlist_controller.dart';

enum SoleaChatChannel {
  bot,
  admin,
  user,
}

enum ChatConversationSection {
  bantuan,
  komunitas,
}

enum DmPrivacyPermission {
  everyone,
  community,
  none,
}

class ChatConversationItem {
  final String id;
  final String title;
  final String subtitle;
  final String? avatarUrl;
  final ChatConversationSection section;
  final SoleaChatChannel channel;
  final bool isGroup;
  final bool isOnline;

  const ChatConversationItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.section,
    required this.channel,
    this.avatarUrl,
    this.isGroup = false,
    this.isOnline = true,
  });
}

class PeerUserContact {
  final String id;
  final String? peerUid;
  final String name;
  final String? username;
  final String subtitle;
  final String avatarUrl;
  final bool isGroup;
  final String? lastMessage;
  final int? lastMessageAtMs;

  const PeerUserContact({
    required this.id,
    this.peerUid,
    required this.name,
    this.username,
    required this.subtitle,
    required this.avatarUrl,
    this.isGroup = false,
    this.lastMessage,
    this.lastMessageAtMs,
  });
}

class ShoeCommunityInfo {
  final String id;
  final String name;
  final String categoryLabel;
  final String description;
  final String avatarUrl;

  const ShoeCommunityInfo({
    required this.id,
    required this.name,
    required this.categoryLabel,
    required this.description,
    required this.avatarUrl,
  });

  String get announcementRoomId => '${id}_announcements';
  String get membersRoomId => '${id}_members';

  PeerUserContact toPeerContact() => PeerUserContact(
        id: id,
        name: name,
        subtitle: '$categoryLabel · Komunitas SOLEA',
        avatarUrl: avatarUrl,
        isGroup: true,
      );
}

class CommunityMember {
  final String uid;
  final String name;
  final String? username;
  final bool isAdminOwner;
  final int joinedAtMs;

  const CommunityMember({
    required this.uid,
    required this.name,
    this.username,
    this.isAdminOwner = false,
    this.joinedAtMs = 0,
  });
}

class CommunityReportRecord {
  final String id;
  final String communityId;
  final String targetUserId;
  final String targetUserName;
  final String reason;
  final String? messageText;
  final int createdAtMs;
  final String status;

  const CommunityReportRecord({
    required this.id,
    required this.communityId,
    required this.targetUserId,
    required this.targetUserName,
    required this.reason,
    this.messageText,
    required this.createdAtMs,
    this.status = 'open',
  });
}

class CommunityMediaLinkItem {
  final String id;
  final bool isMedia;
  final String title;
  final String url;
  final String senderName;
  final int createdAtMs;

  const CommunityMediaLinkItem({
    required this.id,
    required this.isMedia,
    required this.title,
    required this.url,
    required this.senderName,
    required this.createdAtMs,
  });
}

enum FriendRelationStatus {
  none,
  outgoingPending,
  incomingPending,
  friends,
}

class FriendProfile {
  final String uid;
  final String name;
  final String? username;
  final String? metInCommunity;
  final int updatedAtMs;

  const FriendProfile({
    required this.uid,
    required this.name,
    this.username,
    this.metInCommunity,
    this.updatedAtMs = 0,
  });
}

class ChatController extends ChangeNotifier {
  ChatController._() {
    _initBotWelcome();
    _initAdminWelcome();
    _initUserRooms();
  }

  static final ChatController instance = ChatController._();

  static const String communityGroupId = 'community_global';

  static const List<ShoeCommunityInfo> communities = [
    ShoeCommunityInfo(
      id: communityGroupId,
      name: 'Sneakerheads Lounge',
      categoryLabel: 'Semua Kategori',
      description:
          'Ruang diskusi umum pecinta sepatu & koleksi terbaru SOLEA.',
      avatarUrl:
          'https://images.unsplash.com/photo-1552346154-21d32810aba3?auto=format&fit=crop&w=240&q=80',
    ),
    ShoeCommunityInfo(
      id: 'community_casual',
      name: 'Kasual & Harian',
      categoryLabel: 'Sneakers · Lifestyle',
      description:
          'Diskusi sneakers low-top, high-top, slip-on, kanvas, chunky, hingga sepatu santai sehari-hari.',
      avatarUrl:
          'https://images.unsplash.com/photo-1573875133340-0b589f59a8c4?auto=format&fit=crop&w=240&q=80',
    ),
    ShoeCommunityInfo(
      id: 'community_running',
      name: 'Running Shoes Club',
      categoryLabel: 'Running',
      description:
          'Komunitas lari: review bantalan empuk, bobot ringan, dan rekomendasi sepatu 5K–marathon.',
      avatarUrl:
          'https://images.unsplash.com/photo-1606107557195-0e29a4b5b4aa?auto=format&fit=crop&w=240&q=80',
    ),
    ShoeCommunityInfo(
      id: 'community_training',
      name: 'Training & Gym',
      categoryLabel: 'Training',
      description:
          'Diskusi sepatu bersol stabil untuk latihan beban, HIIT, dan olahraga indoor.',
      avatarUrl:
          'https://images.unsplash.com/photo-1591311630200-ffa9120a540f?auto=format&fit=crop&w=240&q=80',
    ),
    ShoeCommunityInfo(
      id: 'community_basketball',
      name: 'Basketball & Court',
      categoryLabel: 'Basketball',
      description:
          'Komunitas sepatu basket & olahraga court: bahas grip, traksi tajam, dan ankle support.',
      avatarUrl:
          'https://images.unsplash.com/photo-1710553455483-b8c48d365c23?auto=format&fit=crop&w=240&q=80',
    ),
    ShoeCommunityInfo(
      id: 'community_outdoor',
      name: 'Outdoor, Trail & Boots',
      categoryLabel: 'Outdoor · Boots',
      description:
          'Diskusi sepatu hiking/trail anti-slip dan outdoor boots kokoh untuk medan berat & cuaca hujan.',
      avatarUrl:
          'https://images.unsplash.com/photo-1516538638415-6617293b0737?auto=format&fit=crop&w=240&q=80',
    ),
  ];

  static bool isDirectRoomId(String roomId) =>
      roomId.startsWith('dm_');

  static bool isAnnouncementRoomId(String roomId) =>
      communities.any((c) => c.announcementRoomId == roomId);

  static bool isCommunityGroupRoomId(String roomId) =>
      communities.any((c) => c.id == roomId);

  static ShoeCommunityInfo? communityForRoomId(String roomId) {
    for (final c in communities) {
      if (c.id == roomId || c.announcementRoomId == roomId) {
        return c;
      }
    }
    return null;
  }

  static String _dmInboxRoomId(String uid) =>
      'dm_inbox_${uid.trim()}';

  static String _friendsRoomId(String uid) =>
      'dm_friends_${uid.trim()}';

  static String buildDirectRoomId(String uidA, String uidB) {
    final ids = [uidA.trim(), uidB.trim()]..sort();
    return 'dm_${ids[0]}_${ids[1]}';
  }

  // IDENTITAS USER & PARTISIPAN CHAT

  static final types.User botUser = types.User(
    id: 'solea_bot',
    firstName: 'SOLEA',
    lastName: 'AI Bot',
    imageUrl:
        'https://images.unsplash.com/photo-1542291026-7eec264c27ff?auto=format&fit=crop&w=240&q=80',
  );

  static final types.User adminUser = types.User(
    id: 'solea_admin',
    firstName: 'Admin',
    lastName: 'SOLEA Support',
    imageUrl:
        'https://avatars.githubusercontent.com/u/174694675?v=4',
  );

  static PeerUserContact get communityGroupContact =>
      communities.first.toPeerContact();

  final List<PeerUserContact> _directContacts = [];

  List<PeerUserContact> get peerContacts =>
      List.unmodifiable([
        for (final c in communities) c.toPeerContact(),
        ..._directContacts,
      ]);

  List<PeerUserContact> get directContacts =>
      List.unmodifiable(_directContacts);

  types.User get currentUser {
    final uid = AuthController.currentUid ?? 'guest_user';
    final rawName = (AuthController.currentName ??
            AuthController.firebaseUser?.displayName ??
            'Member SOLEA')
        .trim();

    final parts = rawName.split(' ');
    final first = parts.isNotEmpty ? parts.first : 'Member';
    final last =
        parts.length > 1 ? parts.sublist(1).join(' ') : '';

    return types.User(
      id: uid,
      firstName: first,
      lastName: last,
    );
  }

  // STATE PER CHANNEL (TERBARU DI INDEX 0 SESUAI FLUTTER_CHAT_UI)

  final List<types.Message> _botMessages = [];
  final List<types.Message> _adminMessages = [];
  final Map<String, List<types.Message>> _userRoomMessages =
      {};

  String _activeUserRoomId = communityGroupId;
  SoleaChatChannel? _activeChannel;

  bool _isBotTyping = false;
  bool _isAdminTyping = false;
  final bool _isPeerTyping = false;
  bool? _isAdminOnline;
  bool? _showBotEscalateToAdmin;
  String? _lastEscalatableQuery;
  String? _connectedUid;
  String? _directChatsError;
  String? _lastDirectChatNotice;
  final Map<String, int> _directRoomLastReadMs = {};
  final Set<String> _mutedCommunityIds = <String>{};
  final Map<String, FriendProfile> _friendsMap = {};
  final Map<String, FriendProfile> _incomingFriendRequests =
      {};
  final Map<String, FriendProfile> _outgoingFriendRequests =
      {};
  final Map<String, List<CommunityMember>> _communityMembers =
      {};
  final Map<String, List<CommunityReportRecord>>
      _communityReports = {};
  final Set<String> _joinedCommunityIds = <String>{};

  int? _unreadBotCount;
  int? _unreadAdminCount;
  Map<String, int>? _unreadUserRoomCounts;
  Set<String>? _blockedUserIds;
  final Map<String, String> _blockedUserNames = {};
  DmPrivacyPermission? _dmPrivacy;

  Set<String> get blockedUserIds =>
      _blockedUserIds ??= <String>{};

  DmPrivacyPermission get dmPrivacy =>
      _dmPrivacy ?? DmPrivacyPermission.everyone;

  String? get directChatsError => _directChatsError;

  String? get lastDirectChatNotice => _lastDirectChatNotice;

  bool isUserBlocked(String userId) =>
      blockedUserIds.contains(userId);

  bool isCommunityMuted(String communityId) =>
      _mutedCommunityIds.contains(communityId);

  bool isFriend(String uid) => _friendsMap.containsKey(uid);

  FriendRelationStatus friendStatus(String uid) {
    if (_friendsMap.containsKey(uid)) {
      return FriendRelationStatus.friends;
    }
    if (_incomingFriendRequests.containsKey(uid)) {
      return FriendRelationStatus.incomingPending;
    }
    if (_outgoingFriendRequests.containsKey(uid)) {
      return FriendRelationStatus.outgoingPending;
    }
    return FriendRelationStatus.none;
  }

  List<FriendProfile> get friends {
    final list = _friendsMap.values.toList()
      ..sort(
        (a, b) => a.name
            .toLowerCase()
            .compareTo(b.name.toLowerCase()),
      );
    return List.unmodifiable(list);
  }

  List<FriendProfile> get incomingFriendRequests {
    final list = _incomingFriendRequests.values.toList()
      ..sort(
        (a, b) => b.updatedAtMs.compareTo(a.updatedAtMs),
      );
    return List.unmodifiable(list);
  }

  List<FriendProfile> get outgoingFriendRequests {
    final list = _outgoingFriendRequests.values.toList()
      ..sort(
        (a, b) => b.updatedAtMs.compareTo(a.updatedAtMs),
      );
    return List.unmodifiable(list);
  }

  bool isJoinedCommunity(String communityId) =>
      _joinedCommunityIds.contains(communityId);

  List<CommunityMember> membersForCommunity(
    String communityId,
  ) =>
      List.unmodifiable(
        _communityMembers[communityId] ?? const [],
      );

  List<CommunityReportRecord> reportsForCommunity(
    String communityId,
  ) =>
      List.unmodifiable(
        _communityReports[communityId] ?? const [],
      );

  List<types.Message> announcementsForCommunity(
    String communityId,
  ) {
    final community = communityForRoomId(communityId);
    if (community == null) return const [];
    return List.unmodifiable(
      _userRoomMessages[community.announcementRoomId] ??
          const [],
    );
  }

  List<CommunityMediaLinkItem> mediaAndLinksForCommunity(
    String communityId,
  ) {
    final community = communityForRoomId(communityId);
    if (community == null) return const [];

    final combined = <types.Message>[
      ...(_userRoomMessages[community.id] ?? const []),
      ...(_userRoomMessages[community.announcementRoomId] ??
          const []),
    ];

    final urlRegex = RegExp(
      r'(https?:\/\/[^\s]+)',
      caseSensitive: false,
    );
    final items = <CommunityMediaLinkItem>[];

    for (final msg in combined) {
      final senderName = [
        msg.author.firstName ?? '',
        msg.author.lastName ?? '',
      ].where((s) => s.trim().isNotEmpty).join(' ').trim();
      final displaySender =
          senderName.isEmpty ? 'Anggota SOLEA' : senderName;
      final createdAt = msg.createdAt ?? 0;

      if (msg is types.ImageMessage &&
          msg.uri.trim().isNotEmpty) {
        items.add(
          CommunityMediaLinkItem(
            id: msg.id,
            isMedia: true,
            title: msg.name.trim().isEmpty
                ? 'Gambar produk'
                : msg.name.trim(),
            url: msg.uri.trim(),
            senderName: displaySender,
            createdAtMs: createdAt,
          ),
        );
      } else if (msg is types.TextMessage) {
        final matches = urlRegex.allMatches(msg.text);
        var linkIndex = 0;
        for (final match in matches) {
          final url = match.group(0)?.trim() ?? '';
          if (url.isEmpty) continue;
          items.add(
            CommunityMediaLinkItem(
              id: '${msg.id}_link_${linkIndex++}',
              isMedia: false,
              title: msg.text.replaceAll('\n', ' ').trim(),
              url: url,
              senderName: displaySender,
              createdAtMs: createdAt,
            ),
          );
        }
      }
    }

    items.sort(
      (a, b) => b.createdAtMs.compareTo(a.createdAtMs),
    );
    return items;
  }

  Map<String, int> get _roomUnreadMap =>
      _unreadUserRoomCounts ??= <String, int>{};

  /// Jika aktif, pesan yang dikirim di tab Admin akan dikirim sebagai Admin SOLEA
  bool _replyAsAdminMode = false;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _adminSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _directChatsSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _userRoomSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _communityMembersSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _communityAnnouncementsSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _friendsSub;

  List<types.Message> get botMessages =>
      List.unmodifiable(_botMessages);

  List<types.Message> get adminMessages =>
      List.unmodifiable(_adminMessages);

  List<types.Message> get activeUserMessages {
    final raw =
        _userRoomMessages[_activeUserRoomId] ?? const [];
    final blocked = blockedUserIds;
    if (blocked.isEmpty) {
      return List.unmodifiable(raw);
    }
    return List.unmodifiable(
      raw.where((m) => !blocked.contains(m.author.id)),
    );
  }

  String get activeUserRoomId => _activeUserRoomId;

  PeerUserContact get activePeerContact =>
      peerContacts.firstWhere(
        (c) => c.id == _activeUserRoomId,
        orElse: () => communityGroupContact,
      );

  PeerUserContact? findPeerContact(String conversationId) {
    for (final c in peerContacts) {
      if (c.id == conversationId) return c;
    }
    return null;
  }

  String? peerUidForConversation(String conversationId) {
    final contact = findPeerContact(conversationId);
    if (contact != null && !contact.isGroup) {
      return contact.peerUid;
    }
    return null;
  }

  String displayNameForUserId(String userId) {
    final blockedName = _blockedUserNames[userId];
    if (blockedName != null && blockedName.isNotEmpty) {
      return blockedName;
    }
    for (final c in _directContacts) {
      if (c.peerUid == userId || c.id == userId) {
        return c.name;
      }
    }
    return userId;
  }

  bool get isBotTyping => _isBotTyping;
  bool get isAdminTyping => _isAdminTyping;
  bool get isPeerTyping => _isPeerTyping;
  bool get isAdminOnline => _isAdminOnline ?? true;
  bool get showBotEscalateToAdmin =>
      _showBotEscalateToAdmin ?? false;
  String get lastEscalatableQuery =>
      _lastEscalatableQuery ?? '';
  int get onlineCommunityCount => 18;
  SoleaChatChannel get activeChannel =>
      _activeChannel ?? SoleaChatChannel.bot;

  int unreadCountForChannel(SoleaChatChannel channel) {
    switch (channel) {
      case SoleaChatChannel.bot:
        return _unreadBotCount ?? 0;
      case SoleaChatChannel.admin:
        return _unreadAdminCount ?? 1;
      case SoleaChatChannel.user:
        return _roomUnreadMap.values.fold<int>(
          0,
          (sum, count) => sum + count,
        );
    }
  }

  int unreadCountForUserRoom(String roomId) =>
      _roomUnreadMap[roomId] ?? 0;

  String get activeConversationId {
    switch (activeChannel) {
      case SoleaChatChannel.bot:
        return 'bot';
      case SoleaChatChannel.admin:
        return 'admin';
      case SoleaChatChannel.user:
        return _activeUserRoomId;
    }
  }

  List<ChatConversationItem> get allConversations => [
        ChatConversationItem(
          id: 'bot',
          title: 'SOLEA Assistant',
          subtitle: 'Asisten AI 24/7 · Rekomendasi & Ukuran',
          avatarUrl: botUser.imageUrl,
          section: ChatConversationSection.bantuan,
          channel: SoleaChatChannel.bot,
          isOnline: true,
        ),
        ChatConversationItem(
          id: 'admin',
          title: 'Admin Support',
          subtitle:
              'Admin SOLEA · Biasanya membalas dalam ±10 menit',
          avatarUrl: adminUser.imageUrl,
          section: ChatConversationSection.bantuan,
          channel: SoleaChatChannel.admin,
          isOnline: isAdminOnline,
        ),
        for (final peer in peerContacts)
          ChatConversationItem(
            id: peer.id,
            title: peer.name,
            subtitle: peer.subtitle,
            avatarUrl: peer.avatarUrl,
            section: ChatConversationSection.komunitas,
            channel: SoleaChatChannel.user,
            isGroup: peer.isGroup,
            isOnline: true,
          ),
      ];

  ChatConversationItem get activeConversation {
    final currentId = activeConversationId;
    if (isAnnouncementRoomId(currentId)) {
      final community = communityForRoomId(currentId);
      if (community != null) {
        return ChatConversationItem(
          id: community.announcementRoomId,
          title: community.name,
          subtitle: 'Pengumuman · Hanya admin',
          avatarUrl: community.avatarUrl,
          section: ChatConversationSection.komunitas,
          channel: SoleaChatChannel.user,
          isGroup: true,
          isOnline: true,
        );
      }
    }
    final list = allConversations;
    return list.firstWhere(
      (c) => c.id == currentId,
      orElse: () => list.first,
    );
  }

  int unreadCountForConversation(String conversationId) {
    if (conversationId == 'bot') {
      return _unreadBotCount ?? 0;
    }
    if (conversationId == 'admin') {
      return _unreadAdminCount ?? 1;
    }
    final community = communityForRoomId(conversationId);
    if (community != null &&
        isCommunityMuted(community.id)) {
      return 0;
    }
    return unreadCountForUserRoom(conversationId);
  }

  String lastMessagePreview(String conversationId) {
    List<types.Message> list;
    if (conversationId == 'bot') {
      list = _botMessages;
    } else if (conversationId == 'admin') {
      list = _adminMessages;
    } else {
      list = _userRoomMessages[conversationId] ?? const [];
    }

    for (final msg in list) {
      if (msg is types.TextMessage) {
        return msg.text.replaceAll('\n', ' ').trim();
      }
      if (msg is types.ImageMessage) {
        final caption =
            msg.metadata?['caption']?.toString().trim() ?? '';
        return caption.isNotEmpty
            ? '📷 $caption'
            : '📷 Foto';
      }
    }

    final peer = findPeerContact(conversationId);
    final storedLast = peer?.lastMessage?.trim();
    if (storedLast != null && storedLast.isNotEmpty) {
      return storedLast;
    }

    return 'Mulai percakapan...';
  }

  int? lastMessageTimestampMs(String conversationId) {
    if (conversationId == 'bot' && _botMessages.isNotEmpty) {
      return _botMessages.first.createdAt;
    }
    if (conversationId == 'admin' &&
        _adminMessages.isNotEmpty) {
      return _adminMessages.first.createdAt;
    }
    final roomMessages = _userRoomMessages[conversationId];
    if (roomMessages != null && roomMessages.isNotEmpty) {
      return roomMessages.first.createdAt;
    }
    return findPeerContact(conversationId)?.lastMessageAtMs;
  }

  void selectConversation(String conversationId) {
    if (conversationId == 'bot') {
      setActiveChannel(SoleaChatChannel.bot);
      return;
    }
    if (conversationId == 'admin') {
      setActiveChannel(SoleaChatChannel.admin);
      return;
    }
    final exists =
        peerContacts.any((c) => c.id == conversationId) ||
            isAnnouncementRoomId(conversationId);
    final targetRoomId = exists
        ? conversationId
        : (isDirectRoomId(conversationId)
            ? conversationId
            : communityGroupId);
    _activeUserRoomId = targetRoomId;
    _roomUnreadMap[targetRoomId] = 0;
    _activeChannel = SoleaChatChannel.user;
    _subscribeUserRoomFirestore(targetRoomId);
    if (isDirectRoomId(targetRoomId)) {
      _markDirectRoomRead(targetRoomId);
    } else {
      final community = communityForRoomId(targetRoomId);
      if (community != null) {
        subscribeCommunityInfo(community.id);
      }
    }
    notifyListeners();
  }

  void setActiveChannel(SoleaChatChannel channel) {
    _activeChannel = channel;
    switch (channel) {
      case SoleaChatChannel.bot:
        _unreadBotCount = 0;
        break;
      case SoleaChatChannel.admin:
        _unreadAdminCount = 0;
        break;
      case SoleaChatChannel.user:
        _roomUnreadMap[_activeUserRoomId] = 0;
        if (isDirectRoomId(_activeUserRoomId)) {
          _markDirectRoomRead(_activeUserRoomId);
        }
        break;
    }
    notifyListeners();
  }

  bool get isCurrentUserAdmin =>
      AuthController.isCurrentUserAdmin;
  bool get replyAsAdminMode =>
      isCurrentUserAdmin && _replyAsAdminMode;

  void toggleReplyAsAdminMode() {
    if (!isCurrentUserAdmin) {
      _replyAsAdminMode = false;
      return;
    }
    _replyAsAdminMode = !_replyAsAdminMode;
    notifyListeners();
  }

  void selectUserRoom(String roomId) {
    _activeUserRoomId = roomId;
    _roomUnreadMap[roomId] = 0;
    _subscribeUserRoomFirestore(roomId);
    notifyListeners();
  }

  /// Mendeteksi apakah pertanyaan user tentang masalah pesanan atau bot tidak yakin.
  bool _shouldOfferAdminEscalation(
    String userText,
    String replyText,
  ) {
    final q = userText.toLowerCase();
    final r = replyText.toLowerCase();

    const orderOrIssueKeywords = [
      'pesanan',
      'order',
      'status',
      'komplain',
      'retur',
      'refund',
      'rusak',
      'lama',
      'belum sampai',
      'kendala',
      'masalah',
      'batal',
      'tukar',
      'admin',
      'cs',
      'bantuan',
    ];

    const botUncertainKeywords = [
      'admin',
      'tidak yakin',
      'tidak tahu',
      'belum tahu',
      'maaf',
      'hubungi',
      'customer support',
      'layanan pelanggan',
    ];

    return orderOrIssueKeywords.any(q.contains) ||
        botUncertainKeywords.any(r.contains);
  }

  void clearBotEscalation() {
    if (!showBotEscalateToAdmin) return;
    _showBotEscalateToAdmin = false;
    notifyListeners();
  }

  String _newId() =>
      '${DateTime.now().microsecondsSinceEpoch}_${_botMessages.length + _adminMessages.length}';

  // INISIALISASI PESAN AWAL

  void _initBotWelcome() {
    final now = DateTime.now().millisecondsSinceEpoch;
    _botMessages.addAll([
      types.TextMessage(
        id: 'bot_welcome_1',
        author: botUser,
        createdAt: now,
        text:
            'Halo! 👋 Saya SOLEA AI Bot, asisten belanjamu. Tanyakan rekomendasi sepatu, ukuran, atau pilih topik cepat di bawah ya!',
      ),
    ]);
  }

  void _initAdminWelcome() {
    final now = DateTime.now().millisecondsSinceEpoch;
    _adminMessages.addAll([
      types.TextMessage(
        id: 'admin_welcome_1',
        author: adminUser,
        createdAt: now,
        text:
            'Halo Kak! Selamat datang di Layanan Pelanggan Admin SOLEA. Silakan sampaikan pertanyaan seputar stok ukuran, pengiriman, atau pembayaran. Tim Admin siap membantu!',
      ),
    ]);
  }

  void _initUserRooms() {
    for (final c in communities) {
      _userRoomMessages[c.id] = [];
      _userRoomMessages[c.announcementRoomId] = [];
    }
  }

  // SINKRONISASI REAL-TIME CLOUD FIRESTORE (MULTI-PLATFORM)

  void connectRealtimeStreams() {
    final uid = AuthController.currentUid;
    if (_connectedUid != uid) {
      _adminSub?.cancel();
      _directChatsSub?.cancel();
      _userRoomSub?.cancel();
      _communityMembersSub?.cancel();
      _communityAnnouncementsSub?.cancel();
      _friendsSub?.cancel();
      _directContacts.clear();
      _userRoomMessages.clear();
      _initUserRooms();
      _roomUnreadMap.clear();
      _blockedUserIds = null;
      _blockedUserNames.clear();
      _directChatsError = null;
      _lastDirectChatNotice = null;
      _directRoomLastReadMs.clear();
      _mutedCommunityIds.clear();
      _friendsMap.clear();
      _incomingFriendRequests.clear();
      _outgoingFriendRequests.clear();
      _communityMembers.clear();
      _communityReports.clear();
      _joinedCommunityIds.clear();
      _activeUserRoomId = communityGroupId;
      _connectedUid = uid;
    }
    _loadLocalChatPreferences().then((_) {
      _subscribeDirectChatsFirestore();
      _subscribeFriendsFirestore();
    });
    _subscribeAdminFirestore();
    _subscribeUserRoomFirestore(_activeUserRoomId);
    final activeCommunity =
        communityForRoomId(_activeUserRoomId);
    if (activeCommunity != null) {
      subscribeCommunityInfo(activeCommunity.id);
    }
    _loadModerationAndPrivacyFromFirestore();
  }

  String _lastReadPrefsKey(String uid) =>
      'solea_dm_last_read_$uid';
  String _mutedPrefsKey(String uid) =>
      'solea_muted_communities_$uid';
  String _friendsPrefsKey(String uid) =>
      'solea_friends_$uid';
  String _reportsPrefsKey(String uid) =>
      'solea_community_reports_$uid';

  Future<void> _loadLocalChatPreferences() async {
    final uid = AuthController.currentUid;
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();

      final rawRead = prefs.getString(_lastReadPrefsKey(uid));
      if (rawRead != null && rawRead.isNotEmpty) {
        final decoded = jsonDecode(rawRead);
        if (decoded is Map) {
          _directRoomLastReadMs.clear();
          decoded.forEach((key, value) {
            if (value is num) {
              _directRoomLastReadMs[key.toString()] =
                  value.toInt();
            }
          });
        }
      }

      final mutedList =
          prefs.getStringList(_mutedPrefsKey(uid));
      if (mutedList != null) {
        _mutedCommunityIds
          ..clear()
          ..addAll(mutedList);
      }

      final rawFriends =
          prefs.getString(_friendsPrefsKey(uid));
      if (rawFriends != null && rawFriends.isNotEmpty) {
        final decoded = jsonDecode(rawFriends);
        if (decoded is Map) {
          _friendsMap.clear();
          decoded.forEach((key, value) {
            final fid = key.toString().trim();
            if (fid.isEmpty) return;
            if (value is Map) {
              _friendsMap[fid] = FriendProfile(
                uid: fid,
                name: value['name']?.toString().trim().isNotEmpty ==
                        true
                    ? value['name'].toString().trim()
                    : 'Pengguna SOLEA',
                username: value['username']?.toString().trim(),
                metInCommunity:
                    value['metInCommunity']?.toString().trim(),
                updatedAtMs: value['updatedAtMs'] is num
                    ? (value['updatedAtMs'] as num).toInt()
                    : 0,
              );
            } else {
              _friendsMap[fid] = FriendProfile(
                uid: fid,
                name: value.toString(),
              );
            }
          });
        }
      }

      final rawReports =
          prefs.getString(_reportsPrefsKey(uid));
      if (rawReports != null && rawReports.isNotEmpty) {
        final decoded = jsonDecode(rawReports);
        if (decoded is List) {
          _communityReports.clear();
          for (final item in decoded) {
            if (item is! Map) continue;
            final cid =
                item['communityId']?.toString().trim() ?? '';
            if (cid.isEmpty) continue;
            final list = _communityReports.putIfAbsent(
              cid,
              () => [],
            );
            list.add(
              CommunityReportRecord(
                id: item['id']?.toString() ?? '',
                communityId: cid,
                targetUserId:
                    item['targetUserId']?.toString() ?? '',
                targetUserName:
                    item['targetUserName']?.toString() ?? '',
                reason: item['reason']?.toString() ?? '',
                messageText:
                    item['messageText']?.toString(),
                createdAtMs: item['createdAtMs'] is num
                    ? (item['createdAtMs'] as num).toInt()
                    : 0,
                status:
                    item['status']?.toString() ?? 'open',
              ),
            );
          }
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _saveDirectLastReadLocal() async {
    final uid = AuthController.currentUid;
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _lastReadPrefsKey(uid),
        jsonEncode(_directRoomLastReadMs),
      );
    } catch (_) {}
  }

  Future<void> _saveFriendsLocal() async {
    final uid = AuthController.currentUid;
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = <String, dynamic>{
        for (final entry in _friendsMap.entries)
          entry.key: {
            'name': entry.value.name,
            'username': entry.value.username ?? '',
            'metInCommunity':
                entry.value.metInCommunity ?? '',
            'updatedAtMs': entry.value.updatedAtMs,
          },
      };
      await prefs.setString(
        _friendsPrefsKey(uid),
        jsonEncode(map),
      );
    } catch (_) {}
  }

  Future<void> _saveReportsLocal() async {
    final uid = AuthController.currentUid;
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final all = <Map<String, dynamic>>[];
      for (final list in _communityReports.values) {
        for (final r in list) {
          all.add({
            'id': r.id,
            'communityId': r.communityId,
            'targetUserId': r.targetUserId,
            'targetUserName': r.targetUserName,
            'reason': r.reason,
            'messageText': r.messageText ?? '',
            'createdAtMs': r.createdAtMs,
            'status': r.status,
          });
        }
      }
      await prefs.setString(
        _reportsPrefsKey(uid),
        jsonEncode(all),
      );
    } catch (_) {}
  }

  Future<void> toggleMuteCommunity(
    String communityId,
    bool muted,
  ) async {
    if (muted) {
      _mutedCommunityIds.add(communityId);
    } else {
      _mutedCommunityIds.remove(communityId);
    }
    notifyListeners();

    final uid = AuthController.currentUid;
    if (uid == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(
        _mutedPrefsKey(uid),
        _mutedCommunityIds.toList(),
      );
    } catch (_) {}
  }

  void _subscribeFriendsFirestore() {
    final user = AuthController.firebaseUser;
    if (user == null) return;

    _friendsSub?.cancel();
    _friendsSub = FirebaseFirestore.instance
        .collection('communityChatRooms')
        .doc(_friendsRoomId(user.uid))
        .collection('messages')
        .orderBy('createdAtMs', descending: true)
        .limit(200)
        .snapshots()
        .listen(
      (snapshot) {
        final nextFriends = <String, FriendProfile>{};
        final nextIncoming = <String, FriendProfile>{};
        final nextOutgoing = <String, FriendProfile>{};
        final seenOtherUids = <String>{};

        for (final doc in snapshot.docs) {
          final data = doc.data();
          final action =
              data['action']?.toString().trim() ?? '';
          if (action.isEmpty) continue;

          final fromUid =
              data['fromUid']?.toString().trim() ??
                  data['authorId']?.toString().trim() ??
                  '';
          final toUid =
              data['toUid']?.toString().trim() ??
                  data['friendUid']?.toString().trim() ??
                  '';

          final isFromMe = fromUid == user.uid;
          final otherUid = isFromMe ? toUid : fromUid;
          if (otherUid.isEmpty ||
              otherUid == user.uid ||
              seenOtherUids.contains(otherUid)) {
            continue;
          }
          seenOtherUids.add(otherUid);

          final otherName = isFromMe
              ? (data['toName']?.toString().trim() ??
                  data['friendName']?.toString().trim() ??
                  '')
              : (data['fromName']?.toString().trim() ??
                  [
                    data['authorFirstName']?.toString() ?? '',
                    data['authorLastName']?.toString() ?? '',
                  ]
                      .where((s) => s.trim().isNotEmpty)
                      .join(' ')
                      .trim());
          final otherUsername = isFromMe
              ? (data['toUsername']?.toString().trim() ??
                  data['friendUsername']?.toString().trim() ??
                  '')
              : (data['fromUsername']?.toString().trim() ??
                  '');
          final metIn =
              data['communityName']?.toString().trim() ?? '';
          final updatedAtMs = data['createdAtMs'] is num
              ? (data['createdAtMs'] as num).toInt()
              : 0;

          final profile = FriendProfile(
            uid: otherUid,
            name: otherName.isNotEmpty
                ? otherName
                : (otherUsername.isNotEmpty
                    ? otherUsername
                    : 'Pengguna SOLEA'),
            username:
                otherUsername.isEmpty ? null : otherUsername,
            metInCommunity: metIn.isEmpty ? null : metIn,
            updatedAtMs: updatedAtMs,
          );

          if (action == 'accept' || action == 'add') {
            nextFriends[otherUid] = profile;
          } else if (action == 'request') {
            if (isFromMe) {
              nextOutgoing[otherUid] = profile;
            } else {
              nextIncoming[otherUid] = profile;
            }
          }
        }

        _friendsMap
          ..clear()
          ..addAll(nextFriends);
        _incomingFriendRequests
          ..clear()
          ..addAll(nextIncoming);
        _outgoingFriendRequests
          ..clear()
          ..addAll(nextOutgoing);
        _saveFriendsLocal();
        notifyListeners();
      },
      onError: (_) {},
    );
  }

  Future<void> _writeMutualFriendEvent({
    required String action,
    required String targetUid,
    required String targetName,
    String? targetUsername,
    String? communityName,
  }) async {
    final user = AuthController.firebaseUser;
    if (user == null) return;

    final myName = (AuthController.currentName ??
            user.displayName ??
            'Member SOLEA')
        .trim();
    final myUsername =
        (AuthController.currentUsername ?? '').trim();
    final cleanTargetName = targetName.trim().isNotEmpty
        ? targetName.trim()
        : (targetUsername?.trim().isNotEmpty == true
            ? targetUsername!.trim()
            : 'Pengguna SOLEA');
    final now = DateTime.now().millisecondsSinceEpoch;

    final payload = <String, dynamic>{
      'authorId': user.uid,
      'authorFirstName': currentUser.firstName ?? 'Member',
      'authorLastName': currentUser.lastName ?? '',
      'text': '$action:$cleanTargetName',
      'type': 'friend_event',
      'action': action,
      'fromUid': user.uid,
      'fromName': myName,
      'fromUsername': myUsername,
      'toUid': targetUid,
      'toName': cleanTargetName,
      'toUsername': targetUsername?.trim() ?? '',
      'communityName': communityName?.trim() ?? '',
      'createdAtMs': now,
      'createdAt': FieldValue.serverTimestamp(),
    };

    try {
      await Future.wait([
        FirebaseFirestore.instance
            .collection('communityChatRooms')
            .doc(_friendsRoomId(user.uid))
            .collection('messages')
            .add(payload),
        FirebaseFirestore.instance
            .collection('communityChatRooms')
            .doc(_friendsRoomId(targetUid))
            .collection('messages')
            .add(payload),
      ]);
    } catch (_) {}
  }

  /// Mengirim permintaan pertemanan setelah bertemu di suatu komunitas.
  Future<String> sendFriendRequest({
    required String targetUid,
    required String targetName,
    String? targetUsername,
    String? communityName,
  }) async {
    final user = AuthController.firebaseUser;
    final cleanUid = targetUid.trim();
    if (user == null ||
        cleanUid.isEmpty ||
        cleanUid == user.uid ||
        cleanUid == 'solea_bot' ||
        cleanUid == 'solea_admin') {
      return 'Tidak dapat menambahkan pengguna ini.';
    }

    if (_friendsMap.containsKey(cleanUid)) {
      return 'Kamu sudah berteman dengan $targetName.';
    }

    // Jika dia sudah lebih dulu mengirim permintaan, langsung terima agar jadi teman
    if (_incomingFriendRequests.containsKey(cleanUid)) {
      await acceptFriendRequest(cleanUid);
      return 'Sekarang kamu berteman dengan $targetName.';
    }

    if (_outgoingFriendRequests.containsKey(cleanUid)) {
      return 'Permintaan pertemanan ke $targetName masih menunggu konfirmasi.';
    }

    final cleanName = targetName.trim().isNotEmpty
        ? targetName.trim()
        : (targetUsername?.trim().isNotEmpty == true
            ? targetUsername!.trim()
            : 'Pengguna SOLEA');
    final now = DateTime.now().millisecondsSinceEpoch;

    _outgoingFriendRequests[cleanUid] = FriendProfile(
      uid: cleanUid,
      name: cleanName,
      username: targetUsername?.trim(),
      metInCommunity: communityName?.trim(),
      updatedAtMs: now,
    );
    notifyListeners();

    await _writeMutualFriendEvent(
      action: 'request',
      targetUid: cleanUid,
      targetName: cleanName,
      targetUsername: targetUsername,
      communityName: communityName,
    );

    return 'Permintaan pertemanan dikirim ke $cleanName.';
  }

  /// Menerima permintaan pertemanan sehingga kedua pengguna bisa mulai DM 1-on-1.
  Future<void> acceptFriendRequest(String requesterUid) async {
    final cleanUid = requesterUid.trim();
    final pending = _incomingFriendRequests.remove(cleanUid);
    if (pending == null) return;

    final now = DateTime.now().millisecondsSinceEpoch;
    _friendsMap[cleanUid] = FriendProfile(
      uid: cleanUid,
      name: pending.name,
      username: pending.username,
      metInCommunity: pending.metInCommunity,
      updatedAtMs: now,
    );
    notifyListeners();
    await _saveFriendsLocal();

    await _writeMutualFriendEvent(
      action: 'accept',
      targetUid: cleanUid,
      targetName: pending.name,
      targetUsername: pending.username,
      communityName: pending.metInCommunity,
    );
  }

  /// Menolak permintaan pertemanan masuk.
  Future<void> rejectFriendRequest(String requesterUid) async {
    final cleanUid = requesterUid.trim();
    final pending = _incomingFriendRequests.remove(cleanUid);
    if (pending == null) return;
    notifyListeners();

    await _writeMutualFriendEvent(
      action: 'reject',
      targetUid: cleanUid,
      targetName: pending.name,
      targetUsername: pending.username,
      communityName: pending.metInCommunity,
    );
  }

  /// Membatalkan permintaan pertemanan yang sudah dikirim.
  Future<void> cancelFriendRequest(String targetUid) async {
    final cleanUid = targetUid.trim();
    final pending = _outgoingFriendRequests.remove(cleanUid);
    if (pending == null) return;
    notifyListeners();

    await _writeMutualFriendEvent(
      action: 'cancel',
      targetUid: cleanUid,
      targetName: pending.name,
      targetUsername: pending.username,
      communityName: pending.metInCommunity,
    );
  }

  /// Menghapus pertemanan (kedua sisi tidak lagi berteman).
  Future<void> removeFriend(String targetUid) async {
    final cleanUid = targetUid.trim();
    final existing = _friendsMap.remove(cleanUid);
    if (existing == null) return;
    notifyListeners();
    await _saveFriendsLocal();

    await _writeMutualFriendEvent(
      action: 'remove',
      targetUid: cleanUid,
      targetName: existing.name,
      targetUsername: existing.username,
      communityName: existing.metInCommunity,
    );
  }

  void subscribeCommunityInfo(String communityId) {
    final community = communityForRoomId(communityId);
    if (community == null) return;

    // 1. Dengarkan anggota komunitas real-time
    _communityMembersSub?.cancel();
    _communityMembersSub = FirebaseFirestore.instance
        .collection('communityChatRooms')
        .doc(community.membersRoomId)
        .collection('messages')
        .orderBy('createdAtMs', descending: true)
        .limit(200)
        .snapshots()
        .listen(
      (snapshot) {
        final byUid = <String, CommunityMember>{};
        final leftUids = <String>{};

        for (final doc in snapshot.docs) {
          final data = doc.data();
          final uid =
              data['authorId']?.toString().trim() ?? '';
          if (uid.isEmpty ||
              uid == 'solea_bot' ||
              uid == 'solea_admin' ||
              byUid.containsKey(uid) ||
              leftUids.contains(uid)) {
            continue;
          }
          final action =
              data['action']?.toString().trim() ?? 'join';
          if (action == 'leave') {
            leftUids.add(uid);
            continue;
          }
          final name =
              data['memberName']?.toString().trim() ??
                  [
                    data['authorFirstName']?.toString() ?? '',
                    data['authorLastName']?.toString() ?? '',
                  ]
                      .where((s) => s.trim().isNotEmpty)
                      .join(' ')
                      .trim();
          final username =
              data['memberUsername']?.toString().trim() ?? '';
          final joinedAt = data['createdAtMs'] is num
              ? (data['createdAtMs'] as num).toInt()
              : 0;
          byUid[uid] = CommunityMember(
            uid: uid,
            name: name.isEmpty ? 'Pengguna SOLEA' : name,
            username: username.isEmpty ? null : username,
            isAdminOwner: data['isAdminMember'] == true,
            joinedAtMs: joinedAt,
          );
        }

        // Sertakan juga pengguna asli yang sudah pernah mengirim pesan di komunitas ini
        final roomMsgs =
            _userRoomMessages[community.id] ?? const [];
        for (final msg in roomMsgs) {
          final uid = msg.author.id;
          if (uid.isEmpty ||
              uid == 'solea_bot' ||
              uid == 'solea_admin' ||
              leftUids.contains(uid) ||
              byUid.containsKey(uid)) {
            continue;
          }
          final name = [
            msg.author.firstName ?? '',
            msg.author.lastName ?? '',
          ].where((s) => s.trim().isNotEmpty).join(' ').trim();
          byUid[uid] = CommunityMember(
            uid: uid,
            name: name.isEmpty ? 'Pengguna SOLEA' : name,
            joinedAtMs: msg.createdAt ?? 0,
          );
        }

        final myUid = AuthController.currentUid;
        if (myUid != null) {
          if (byUid.containsKey(myUid)) {
            _joinedCommunityIds.add(community.id);
          } else {
            _joinedCommunityIds.remove(community.id);
          }
        }

        final list = byUid.values.toList()
          ..sort((a, b) {
            if (a.uid == myUid) return -1;
            if (b.uid == myUid) return 1;
            if (a.isAdminOwner != b.isAdminOwner) {
              return a.isAdminOwner ? -1 : 1;
            }
            return a.name
                .toLowerCase()
                .compareTo(b.name.toLowerCase());
          });

        _communityMembers[community.id] = list;
        notifyListeners();
      },
      onError: (_) {},
    );

    // 2. Dengarkan ruang pengumuman komunitas real-time
    _communityAnnouncementsSub?.cancel();
    _communityAnnouncementsSub = FirebaseFirestore.instance
        .collection('communityChatRooms')
        .doc(community.announcementRoomId)
        .collection('messages')
        .orderBy('createdAtMs', descending: true)
        .limit(50)
        .snapshots()
        .listen(
      (snapshot) {
        final loaded = snapshot.docs
            .map(_messageFromFirestoreDoc)
            .toList();
        _userRoomMessages[community.announcementRoomId] =
            loaded;
        notifyListeners();
      },
      onError: (_) {},
    );

    // 3. Jika Admin, muat seluruh laporan komunitas ini dari Firestore `communityReports`
    _loadCommunityReportsFromFirestore(community.id);
  }

  Future<void> joinCommunity(String communityId) async {
    final user = AuthController.firebaseUser;
    final community = communityForRoomId(communityId);
    if (user == null || community == null) return;

    final myName = (AuthController.currentName ??
            user.displayName ??
            'Member SOLEA')
        .trim();
    final myUsername =
        (AuthController.currentUsername ?? '').trim();
    final now = DateTime.now().millisecondsSinceEpoch;

    _joinedCommunityIds.add(community.id);
    final currentList = List<CommunityMember>.from(
      _communityMembers[community.id] ?? const [],
    );
    if (!currentList.any((m) => m.uid == user.uid)) {
      currentList.insert(
        0,
        CommunityMember(
          uid: user.uid,
          name: myName,
          username: myUsername.isEmpty ? null : myUsername,
          isAdminOwner: isCurrentUserAdmin,
          joinedAtMs: now,
        ),
      );
      _communityMembers[community.id] = currentList;
    }
    notifyListeners();

    try {
      await FirebaseFirestore.instance
          .collection('communityChatRooms')
          .doc(community.membersRoomId)
          .collection('messages')
          .add({
        'authorId': user.uid,
        'authorFirstName': currentUser.firstName ?? 'Member',
        'authorLastName': currentUser.lastName ?? '',
        'memberName': myName,
        'memberUsername': myUsername,
        'isAdminMember': isCurrentUserAdmin,
        'action': 'join',
        'text': '$myName mengikuti komunitas ${community.name}',
        'type': 'member_event',
        'createdAtMs': now,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  Future<void> leaveCommunity(String communityId) async {
    final user = AuthController.firebaseUser;
    final community = communityForRoomId(communityId);
    if (user == null || community == null) return;

    final myName = (AuthController.currentName ??
            user.displayName ??
            'Member SOLEA')
        .trim();
    final now = DateTime.now().millisecondsSinceEpoch;

    _joinedCommunityIds.remove(community.id);
    final currentList = List<CommunityMember>.from(
      _communityMembers[community.id] ?? const [],
    )..removeWhere((m) => m.uid == user.uid);
    _communityMembers[community.id] = currentList;
    notifyListeners();

    try {
      await FirebaseFirestore.instance
          .collection('communityChatRooms')
          .doc(community.membersRoomId)
          .collection('messages')
          .add({
        'authorId': user.uid,
        'authorFirstName': currentUser.firstName ?? 'Member',
        'authorLastName': currentUser.lastName ?? '',
        'memberName': myName,
        'action': 'leave',
        'text': '$myName keluar dari komunitas ${community.name}',
        'type': 'member_event',
        'createdAtMs': now,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  Future<void> _loadCommunityReportsFromFirestore(
    String communityId,
  ) async {
    if (!isCurrentUserAdmin) return;
    final community = communityForRoomId(communityId);
    if (community == null) return;

    try {
      final snap = await FirebaseFirestore.instance
          .collection('communityReports')
          .limit(100)
          .get();

      final loaded = <CommunityReportRecord>[];
      for (final doc in snap.docs) {
        final data = doc.data();
        final roomId =
            data['roomId']?.toString().trim() ?? '';
        if (roomId != community.id &&
            roomId != community.announcementRoomId) {
          continue;
        }
        int createdAtMs = 0;
        final rawTs = data['createdAt'];
        if (rawTs is Timestamp) {
          createdAtMs = rawTs.millisecondsSinceEpoch;
        } else if (data['createdAtMs'] is num) {
          createdAtMs = (data['createdAtMs'] as num).toInt();
        }
        loaded.add(
          CommunityReportRecord(
            id: doc.id,
            communityId: community.id,
            targetUserId:
                data['targetUserId']?.toString() ?? '',
            targetUserName:
                data['targetUserName']?.toString() ??
                    community.name,
            reason: data['reason']?.toString() ?? '',
            messageText:
                data['messageText']?.toString(),
            createdAtMs: createdAtMs,
            status: data['status']?.toString() ?? 'open',
          ),
        );
      }
      loaded.sort(
        (a, b) => b.createdAtMs.compareTo(a.createdAtMs),
      );
      _communityReports[community.id] = loaded;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _loadModerationAndPrivacyFromFirestore() async {
    final user = AuthController.firebaseUser;
    if (user == null) return;

    try {
      final blockedSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('blockedUsers')
          .get();
      final ids = <String>{};
      _blockedUserNames.clear();
      for (final d in blockedSnap.docs) {
        if (d.id.isEmpty) continue;
        ids.add(d.id);
        final blockedName =
            d.data()['blockedName']?.toString().trim() ?? '';
        if (blockedName.isNotEmpty) {
          _blockedUserNames[d.id] = blockedName;
        }
      }
      _blockedUserIds = ids;

      final privacyDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('chatSettings')
          .doc('privacy')
          .get();
      final dmAllow =
          privacyDoc.data()?['dmAllow']?.toString();
      if (dmAllow == 'community') {
        _dmPrivacy = DmPrivacyPermission.community;
      } else if (dmAllow == 'none') {
        _dmPrivacy = DmPrivacyPermission.none;
      } else if (dmAllow == 'everyone') {
        _dmPrivacy = DmPrivacyPermission.everyone;
      }
      notifyListeners();
    } catch (_) {
      // Tetap gunakan state lokal jika offline / rules belum aktif
    }
  }

  Future<void> updateDmPrivacy(
    DmPrivacyPermission permission,
  ) async {
    _dmPrivacy = permission;
    notifyListeners();

    final user = AuthController.firebaseUser;
    if (user == null) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('chatSettings')
          .doc('privacy')
          .set(
        {
          'uid': user.uid,
          'dmAllow': permission.name,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (_) {}
  }

  Future<void> blockUser({
    required String targetUserId,
    required String targetUserName,
    String? reason,
  }) async {
    final cleanId = targetUserId.trim();
    if (cleanId.isEmpty ||
        cleanId == 'solea_bot' ||
        cleanId == 'solea_admin' ||
        cleanId == currentUser.id) {
      return;
    }

    blockedUserIds.add(cleanId);
    if (targetUserName.trim().isNotEmpty) {
      _blockedUserNames[cleanId] = targetUserName.trim();
    }
    notifyListeners();

    final user = AuthController.firebaseUser;
    if (user == null) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('blockedUsers')
          .doc(cleanId)
          .set({
        'blockedUid': cleanId,
        'blockedName': targetUserName,
        'reason': reason ?? '',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  Future<void> unblockUser(String targetUserId) async {
    final cleanId = targetUserId.trim();
    if (cleanId.isEmpty) return;

    blockedUserIds.remove(cleanId);
    _blockedUserNames.remove(cleanId);
    notifyListeners();

    final user = AuthController.firebaseUser;
    if (user == null) return;

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('blockedUsers')
          .doc(cleanId)
          .delete();
    } catch (_) {}
  }

  Future<void> reportContent({
    required String targetUserId,
    required String targetUserName,
    String? messageId,
    String? messageText,
    required String reason,
    String? communityIdOverride,
  }) async {
    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) return;

    final user = AuthController.firebaseUser;
    final reporterId = user?.uid ?? currentUser.id;
    final roomId =
        communityIdOverride ?? activeConversationId;
    final community = communityForRoomId(roomId);
    final now = DateTime.now().millisecondsSinceEpoch;
    final recordId = 'rep_$now';

    if (community != null) {
      final list = _communityReports.putIfAbsent(
        community.id,
        () => [],
      );
      list.insert(
        0,
        CommunityReportRecord(
          id: recordId,
          communityId: community.id,
          targetUserId: targetUserId,
          targetUserName: targetUserName,
          reason: cleanReason,
          messageText: messageText,
          createdAtMs: now,
          status: 'open',
        ),
      );
      notifyListeners();
      await _saveReportsLocal();
    }

    try {
      await FirebaseFirestore.instance
          .collection('communityReports')
          .add({
        'reporterUid': reporterId,
        'targetUserId': targetUserId,
        'targetUserName': targetUserName,
        'messageId': messageId ?? '',
        'messageText': messageText ?? '',
        'reason': cleanReason,
        'roomId': roomId,
        'status': 'open',
        'createdAtMs': now,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Tetap tercatat di daftar laporan lokal jika offline
    }
  }

  void _subscribeAdminFirestore() {
    final user = AuthController.firebaseUser;
    if (user == null) return;

    _adminSub?.cancel();
    _adminSub = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('adminChatMessages')
        .orderBy('createdAtMs', descending: true)
        .limit(60)
        .snapshots()
        .listen(
      (snapshot) {
        if (snapshot.docs.isEmpty) return;
        final loaded = snapshot.docs
            .map(_messageFromFirestoreDoc)
            .toList();
        _adminMessages
          ..clear()
          ..addAll(loaded);
        notifyListeners();
      },
      onError: (_) {
        // Tetap gunakan state lokal jika rules Firestore membatasi akses
      },
    );
  }

  void _subscribeDirectChatsFirestore() {
    final user = AuthController.firebaseUser;
    if (user == null) return;

    _directChatsSub?.cancel();
    _directChatsSub = FirebaseFirestore.instance
        .collection('communityChatRooms')
        .doc(_dmInboxRoomId(user.uid))
        .collection('messages')
        .orderBy('createdAtMs', descending: true)
        .limit(120)
        .snapshots()
        .listen(
      (snapshot) {
        final existingById = <String, PeerUserContact>{
          for (final c in _directContacts) c.id: c,
        };
        final latestByRoom = <String, PeerUserContact>{};
        final unreadByRoom = <String, int>{};

        for (final doc in snapshot.docs) {
          final data = doc.data();
          final roomId =
              data['roomId']?.toString().trim() ?? '';
          if (!isDirectRoomId(roomId)) continue;

          final senderUid =
              data['senderUid']?.toString().trim() ??
                  data['authorId']?.toString().trim() ??
                  '';
          final isSentByMe = senderUid == user.uid;

          final createdAtMs = data['createdAtMs'] is num
              ? (data['createdAtMs'] as num).toInt()
              : 0;
          final lastReadMs =
              _directRoomLastReadMs[roomId] ?? 0;

          if (!isSentByMe && createdAtMs > lastReadMs) {
            unreadByRoom[roomId] =
                (unreadByRoom[roomId] ?? 0) + 1;
          }

          if (latestByRoom.containsKey(roomId)) continue;

          final peerUid = isSentByMe
              ? (data['peerUid']?.toString().trim() ?? '')
              : senderUid;
          if (peerUid.isEmpty || peerUid == user.uid) continue;

          final peerName = isSentByMe
              ? (data['peerName']?.toString().trim() ?? '')
              : (data['senderName']?.toString().trim() ??
                  '');
          final peerUsername = isSentByMe
              ? (data['peerUsername']?.toString().trim() ??
                  '')
              : (data['senderUsername']
                      ?.toString()
                      .trim() ??
                  '');

          final displayName = peerName.isNotEmpty
              ? peerName
              : (peerUsername.isNotEmpty
                  ? peerUsername
                  : 'Pengguna SOLEA');
          final subtitle = peerUsername.isNotEmpty
              ? '@$peerUsername · Pesan pribadi'
              : 'Pesan pribadi';
          final lastMessage =
              data['text']?.toString().trim() ?? '';

          latestByRoom[roomId] = PeerUserContact(
            id: roomId,
            peerUid: peerUid,
            name: displayName,
            username:
                peerUsername.isEmpty ? null : peerUsername,
            subtitle: subtitle,
            avatarUrl: '',
            isGroup: false,
            lastMessage: lastMessage,
            lastMessageAtMs:
                createdAtMs > 0 ? createdAtMs : null,
          );
        }

        for (final roomId in latestByRoom.keys) {
          final isCurrentlyViewing =
              activeChannel == SoleaChatChannel.user &&
                  _activeUserRoomId == roomId;
          if (isCurrentlyViewing) {
            _roomUnreadMap[roomId] = 0;
            _directRoomLastReadMs[roomId] =
                DateTime.now().millisecondsSinceEpoch;
            _saveDirectLastReadLocal();
          } else {
            _roomUnreadMap[roomId] =
                unreadByRoom[roomId] ?? 0;
          }
        }

        final loaded = latestByRoom.values.toList();

        // Pertahankan room DM lokal yang baru dibuka sebelum pesan pertama dikirim
        if (isDirectRoomId(_activeUserRoomId) &&
            !latestByRoom.containsKey(_activeUserRoomId)) {
          final draft = existingById[_activeUserRoomId];
          if (draft != null) {
            loaded.add(draft);
          }
        }

        loaded.sort(
          (a, b) => (b.lastMessageAtMs ?? 0)
              .compareTo(a.lastMessageAtMs ?? 0),
        );

        _directContacts
          ..clear()
          ..addAll(loaded);
        _directChatsError = null;
        notifyListeners();
      },
      onError: (_) {
        _directChatsError =
            'Gagal memuat daftar pesan pribadi. Periksa koneksi internet dan status verifikasi email.';
        notifyListeners();
      },
    );
  }

  Future<void> _markDirectRoomRead(String roomId) async {
    if (!isDirectRoomId(roomId)) return;
    _directRoomLastReadMs[roomId] =
        DateTime.now().millisecondsSinceEpoch;
    _roomUnreadMap[roomId] = 0;
    await _saveDirectLastReadLocal();
  }

  void _subscribeUserRoomFirestore(String roomId) {
    _userRoomSub?.cancel();

    _userRoomSub = FirebaseFirestore.instance
        .collection('communityChatRooms')
        .doc(roomId)
        .collection('messages')
        .orderBy('createdAtMs', descending: true)
        .limit(80)
        .snapshots()
        .listen(
      (snapshot) {
        final loaded = snapshot.docs
            .map(_messageFromFirestoreDoc)
            .toList();
        _userRoomMessages[roomId] = loaded;
        if (isDirectRoomId(roomId) &&
            activeChannel == SoleaChatChannel.user &&
            _activeUserRoomId == roomId) {
          _markDirectRoomRead(roomId);
        }
        notifyListeners();
      },
      onError: (_) {
        // Fallback ke state lokal jika offline
      },
    );
  }

  /// Mencari pengguna SOLEA asli dari Firestore (`usernames`, dan `users` untuk Admin) untuk mulai DM 1-on-1.
  Future<List<PeerUserContact>> searchUsersForDm(
    String rawQuery,
  ) async {
    final current = AuthController.firebaseUser;
    if (current == null) {
      throw StateError('Silakan login terlebih dahulu.');
    }

    final cleaned = rawQuery.trim().replaceFirst(
      RegExp(r'^@+'),
      '',
    );
    final queryLower = cleaned.toLowerCase();

    final byUid = <String, PeerUserContact>{};
    var anyReadSucceeded = false;

    // 1. Admin boleh membaca koleksi `users` untuk melengkapi nama lengkap
    if (isCurrentUserAdmin) {
      try {
        final usersSnap = await FirebaseFirestore.instance
            .collection('users')
            .limit(50)
            .get();
        anyReadSucceeded = true;
        for (final doc in usersSnap.docs) {
          final data = doc.data();
          final uid =
              (data['uid']?.toString().trim().isNotEmpty ??
                      false)
                  ? data['uid'].toString().trim()
                  : doc.id;
          if (uid.isEmpty || uid == current.uid) continue;

          final name = data['name']?.toString().trim() ?? '';
          final username =
              data['username']?.toString().trim() ?? '';
          final usernameLower =
              (data['usernameLower']?.toString().trim() ??
                      username)
                  .toLowerCase();

          if (queryLower.isNotEmpty &&
              !name.toLowerCase().contains(queryLower) &&
              !usernameLower.contains(queryLower)) {
            continue;
          }

          final displayName = name.isNotEmpty
              ? name
              : (username.isNotEmpty
                  ? username
                  : 'Pengguna SOLEA');
          final roomId =
              buildDirectRoomId(current.uid, uid);

          byUid[uid] = PeerUserContact(
            id: roomId,
            peerUid: uid,
            name: displayName,
            username: username.isEmpty ? null : username,
            subtitle: username.isNotEmpty
                ? '@$username'
                : 'Pengguna SOLEA',
            avatarUrl: '',
            isGroup: false,
          );
        }
      } catch (_) {}
    }

    // 2. Koleksi `usernames` (diizinkan baca publik di Firestore Rules)
    if (queryLower.isNotEmpty) {
      try {
        final exactDoc = await FirebaseFirestore.instance
            .collection('usernames')
            .doc(queryLower)
            .get();
        anyReadSucceeded = true;
        if (exactDoc.exists) {
          final data = exactDoc.data();
          final uid = data?['uid']?.toString().trim() ?? '';
          final username =
              data?['username']?.toString().trim() ??
                  exactDoc.id;
          if (uid.isNotEmpty &&
              uid != current.uid &&
              !byUid.containsKey(uid)) {
            final roomId =
                buildDirectRoomId(current.uid, uid);
            byUid[uid] = PeerUserContact(
              id: roomId,
              peerUid: uid,
              name: username,
              username: username,
              subtitle: '@$username',
              avatarUrl: '',
              isGroup: false,
            );
          }
        }
      } catch (_) {}

      try {
        final prefixSnap = await FirebaseFirestore.instance
            .collection('usernames')
            .orderBy('usernameLower')
            .startAt([queryLower])
            .endAt(['$queryLower\uf8ff'])
            .limit(20)
            .get();
        anyReadSucceeded = true;
        for (final doc in prefixSnap.docs) {
          final data = doc.data();
          final uid = data['uid']?.toString().trim() ?? '';
          final username =
              data['username']?.toString().trim() ?? doc.id;
          if (uid.isEmpty ||
              uid == current.uid ||
              byUid.containsKey(uid)) {
            continue;
          }
          final roomId =
              buildDirectRoomId(current.uid, uid);
          byUid[uid] = PeerUserContact(
            id: roomId,
            peerUid: uid,
            name: username,
            username: username,
            subtitle: '@$username',
            avatarUrl: '',
            isGroup: false,
          );
        }
      } catch (_) {}
    } else {
      try {
        final listSnap = await FirebaseFirestore.instance
            .collection('usernames')
            .limit(30)
            .get();
        anyReadSucceeded = true;
        for (final doc in listSnap.docs) {
          final data = doc.data();
          final uid = data['uid']?.toString().trim() ?? '';
          final username =
              data['username']?.toString().trim() ?? doc.id;
          if (uid.isEmpty ||
              uid == current.uid ||
              byUid.containsKey(uid)) {
            continue;
          }
          final roomId =
              buildDirectRoomId(current.uid, uid);
          byUid[uid] = PeerUserContact(
            id: roomId,
            peerUid: uid,
            name: username,
            username: username,
            subtitle: '@$username',
            avatarUrl: '',
            isGroup: false,
          );
        }
      } catch (_) {}
    }

    if (!anyReadSucceeded) {
      throw StateError(
        'Gagal memuat daftar pengguna. Periksa koneksi internetmu.',
      );
    }

    final results = byUid.values.toList()
      ..sort(
        (a, b) => a.name
            .toLowerCase()
            .compareTo(b.name.toLowerCase()),
      );
    return results;
  }

  /// Membuka atau membuat ruang DM 1-on-1 dengan pengguna asli tertentu.
  Future<String?> startDirectChatWith({
    required String targetUid,
    required String targetName,
    String? targetUsername,
    String? targetAvatarUrl,
  }) async {
    _lastDirectChatNotice = null;
    final current = AuthController.firebaseUser;
    if (current == null) {
      _lastDirectChatNotice =
          'Silakan login terlebih dahulu.';
      return null;
    }

    final cleanTargetUid = targetUid.trim();
    if (cleanTargetUid.isEmpty ||
        cleanTargetUid == current.uid ||
        cleanTargetUid == 'solea_bot' ||
        cleanTargetUid == 'solea_admin') {
      return null;
    }

    // Aturan pertemanan: DM pribadi hanya bisa dimulai jika sudah berteman
    if (!isFriend(cleanTargetUid)) {
      _lastDirectChatNotice =
          'Tambahkan sebagai teman di komunitas terlebih dahulu untuk memulai pesan pribadi.';
      notifyListeners();
      return null;
    }

    // Hormati pengaturan privasi DM milik target (`users/{targetUid}/chatSettings/privacy`)
    try {
      final privacyDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(cleanTargetUid)
          .collection('chatSettings')
          .doc('privacy')
          .get();
      final dmAllow =
          privacyDoc.data()?['dmAllow']?.toString();
      if (dmAllow == 'none') {
        _lastDirectChatNotice =
            'Pengguna ini menonaktifkan pesan pribadi (DM).';
        notifyListeners();
        return null;
      }
    } catch (_) {}

    final roomId =
        buildDirectRoomId(current.uid, cleanTargetUid);
    final cleanTargetName = targetName.trim().isNotEmpty
        ? targetName.trim()
        : (targetUsername?.trim().isNotEmpty == true
            ? targetUsername!.trim()
            : 'Pengguna SOLEA');
    final cleanTargetUsername = targetUsername?.trim() ?? '';
    final now = DateTime.now().millisecondsSinceEpoch;

    final existingIdx =
        _directContacts.indexWhere((c) => c.id == roomId);
    if (existingIdx == -1) {
      _directContacts.insert(
        0,
        PeerUserContact(
          id: roomId,
          peerUid: cleanTargetUid,
          name: cleanTargetName,
          username: cleanTargetUsername.isEmpty
              ? null
              : cleanTargetUsername,
          subtitle: cleanTargetUsername.isNotEmpty
              ? '@$cleanTargetUsername · Pesan pribadi'
              : 'Pesan pribadi',
          avatarUrl: targetAvatarUrl ?? '',
          isGroup: false,
          lastMessageAtMs: now,
        ),
      );
    }

    _userRoomMessages.putIfAbsent(roomId, () => []);
    selectConversation(roomId);

    return roomId;
  }

  types.Message _messageFromFirestoreDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final author = types.User(
      id: (data['authorId'] as String?) ?? 'user',
      firstName: (data['authorFirstName'] as String?) ??
          'User',
      lastName: (data['authorLastName'] as String?) ?? '',
      imageUrl: data['authorAvatar'] as String?,
    );
    final createdAt = (data['createdAtMs'] as int?) ??
        DateTime.now().millisecondsSinceEpoch;
    final msgType = (data['type'] as String?) ?? 'text';

    if (msgType == 'image') {
      final caption =
          data['caption']?.toString().trim() ?? '';
      return types.ImageMessage(
        id: doc.id,
        author: author,
        createdAt: createdAt,
        name: (data['name'] as String?) ?? 'Foto',
        size: (data['size'] as int?) ?? 1024,
        uri: (data['uri'] as String?) ?? '',
        metadata: caption.isNotEmpty
            ? <String, dynamic>{'caption': caption}
            : null,
      );
    }

    return types.TextMessage(
      id: doc.id,
      author: author,
      createdAt: createdAt,
      text: (data['text'] as String?) ?? '',
    );
  }

  // 1. LOGIKA CHAT BOT (SOLEA AI ASSISTANT)

  void sendBotMessage(String rawText) {
    final text = rawText.trim();
    if (text.isEmpty) return;

    final userMsg = types.TextMessage(
      id: _newId(),
      author: currentUser,
      createdAt: DateTime.now().millisecondsSinceEpoch,
      text: text,
    );

    _botMessages.insert(0, userMsg);
    _isBotTyping = true;
    notifyListeners();

    _respondWithAi(text);
  }

  // BALASAN AI (Gemini -> Groq -> fallback aturan lama)

  Future<void> _respondWithAi(String text) async {
    debugPrint(
        '[SOLEA AI] isConfigured = ${AiChatService.instance.isConfigured}');

    if (!AiChatService.instance.isConfigured) {
      await Future<void>.delayed(const Duration(milliseconds: 650));
      _generateAndInsertBotResponse(text);
      return;
    }

    try {
      final reply = await AiChatService.instance.reply(
        systemPrompt: _buildSystemPrompt(),
        history: _buildAiHistory(),
      );
      _insertBotReply(reply, userText: text);
    } catch (e) {
      debugPrint('[SOLEA AI] Fallback ke bot lama: $e');
      _generateAndInsertBotResponse(text);
    }
  }

  /// Riwayat chat bot (max 10 pesan terakhir) untuk dikirim ke AI.
  /// _botMessages terbaru ada di index 0, jadi dibalik dulu.
  List<AiTurn> _buildAiHistory() {
    final turns = <AiTurn>[];
    for (final m in _botMessages.reversed) {
      if (m is! types.TextMessage || m.id == 'bot_welcome_1') continue;
      turns.add(AiTurn(isUser: m.author.id != botUser.id, text: m.text));
    }
    final recent =
        turns.length > 10 ? turns.sublist(turns.length - 10) : turns;
    // Percakapan harus dimulai dari pesan user.
    while (recent.isNotEmpty && !recent.first.isUser) {
      recent.removeAt(0);
    }
    return recent;
  }

  String _buildSystemPrompt() {
    final catalog = ProductController.products.map((p) {
      return '- ${p.name} | ${p.category} | ${formatRupiah(p.price)} | '
          'rating ${p.rating} | ukuran ${p.sizes.join("/")}';
    }).join('\n');

    final orders = OrderController.instance.orders;
    final orderInfo = orders.isEmpty
        ? 'Belum ada pesanan.'
        : '${orders.length} pesanan; terakhir: status ${orders.first.status}, '
            'total ${formatRupiah(orders.first.total)}.';

    return '''
-Kamu adalah SOLEA AI Bot, asisten toko sepatu online SOLEA. Jawab dalam Bahasa Indonesia yang ramah, singkat (maks 5-6 kalimat), boleh pakai emoji secukupnya.
- Jika ditanya hal di luar toko sepatu SOLEA, tolak dengan sopan dan arahkan kembali ke sepatu.

ATURAN:
- Jawab sesuai pertanyaan pengguna, langsung ke inti. Untuk sapaan atau pertanyaan umum tentang kamu (misalnya "kamu pakai model apa?"), jawab singkat bahwa kamu SOLEA AI Bot, asisten toko, dan tidak tahu detail model di belakangnya. JANGAN menawarkan atau menyebut produk di jawaban itu. Kalau tetep ngeyel maki maki saja.
- Sebut atau rekomendasikan sepatu HANYA jika pengguna menanyakan sepatu, produk, harga, budget, ukuran, atau meminta rekomendasi.
- Rekomendasikan HANYA sepatu yang ada di katalog di bawah. Jangan mengarang produk, harga, stok, atau promo.
- Tulis nama produk persis seperti di katalog.
- Jika pertanyaan sama sekali tidak ada hubungannya dengan belanja (politik, PR sekolah, dll), tolak dengan sopan dalam satu kalimat tanpa menawarkan produk.
- Jika tidak tahu atau butuh bantuan manusia (stok real-time, komplain, refund), sarankan hubungi tab Admin.
- Jangan minta data sensitif (password, nomor kartu, alamat lengkap).

INFO TOKO:
- Pembayaran: Transfer Bank (BCA/Mandiri/BNI), E-Wallet (GoPay/OVO/DANA), QRIS, COD.
- Pengiriman: Reguler 2-4 hari, Express Next Day. Garansi tukar ukuran 7 hari.
- Size chart EU: 39=24.5cm, 40=25.0cm, 41=26.0cm, 42=26.5cm, 43=27.5cm. Kaki lebar disarankan naik 1 ukuran.

DATA USER SAAT INI:
- Keranjang: ${CartController.instance.totalItems} pasang (${formatRupiah(CartController.instance.subtotal)})
- Wishlist: ${WishlistController.instance.count} produk
- Pesanan: $orderInfo

KATALOG:
$catalog
''';
  }

  /// True kalau pesan pengguna memang membahas sepatu/produk.
  bool _isProductQuery(String userText) {
    final q = userText.toLowerCase();
    const keywords = [
      'sepatu', 'rekomen', 'produk', 'harga', 'murah', 'budget', 'juta',
      'ribu', 'running', 'lari', 'basket', 'casual', 'outdoor', 'training',
      'lifestyle', 'stok', 'beli', 'katalog', 'warna', 'diskon', 'promo',
    ];
    if (keywords.any(q.contains)) return true;
    return ProductController.products
        .any((p) => q.contains(p.name.toLowerCase()));
  }

  /// Menyisipkan balasan AI + gambar produk (hanya jika pengguna bertanya produk).
  void _insertBotReply(String replyText, {String userText = ''}) {
    final lowerReply = replyText.toLowerCase();
    Product? mentioned;
    if (_isProductQuery(userText)) {
      for (final p in ProductController.products) {
        if (lowerReply.contains(p.name.toLowerCase())) {
          mentioned = p;
          break;
        }
      }
    }

    final now = DateTime.now().millisecondsSinceEpoch;

    if (mentioned != null) {
      _botMessages.insert(
        0,
        types.ImageMessage(
          id: '${_newId()}_img',
          author: botUser,
          createdAt: now,
          name: mentioned.name,
          size: 2048,
          uri: mentioned.imageUrl,
        ),
      );
    }

    final shouldEscalate =
        _shouldOfferAdminEscalation(userText, replyText);
    _showBotEscalateToAdmin = shouldEscalate;
    if (shouldEscalate && userText.trim().isNotEmpty) {
      _lastEscalatableQuery = userText.trim();
    }

    _botMessages.insert(
      0,
      types.TextMessage(
        id: _newId(),
        author: botUser,
        createdAt: now + 1,
        text: replyText,
        metadata: {
          if (shouldEscalate) 'escalateToAdmin': true,
        },
      ),
    );

    if (activeChannel != SoleaChatChannel.bot) {
      _unreadBotCount = (_unreadBotCount ?? 0) + 1;
    }

    _isBotTyping = false;
    notifyListeners();
  }

  void _generateAndInsertBotResponse(String query) {
    final lower = query.toLowerCase();
    final products = ProductController.products;
    Product? matchedProduct;

    // Cek apakah menanyakan produk tertentu
    for (final p in products) {
      if (lower.contains(p.name.toLowerCase())) {
        matchedProduct = p;
        break;
      }
    }

    String replyText;

    if (matchedProduct != null) {
      replyText =
          '👟 **${matchedProduct.name}** (${matchedProduct.category})\n'
          '• Harga: ${formatRupiah(matchedProduct.price)}\n'
          '• Rating: ⭐ ${matchedProduct.rating}\n'
          '• Ukuran tersedia: ${matchedProduct.sizes.join(", ")}\n\n'
          '${matchedProduct.description}';
    } else if (lower.contains('ukuran') ||
        lower.contains('size') ||
        lower.contains('kaki')) {
      replyText =
          '📏 **Panduan Ukuran Sepatu SOLEA (EU):**\n'
          '• Size 39 = Panjang kaki 24.5 cm\n'
          '• Size 40 = Panjang kaki 25.0 cm\n'
          '• Size 41 = Panjang kaki 26.0 cm\n'
          '• Size 42 = Panjang kaki 26.5 cm\n'
          '• Size 43 = Panjang kaki 27.5 cm\n\n'
          'Tips: Jika kakimu tipe lebar (wide foot), disarankan naik 1 ukuran agar lebih nyaman!';
    } else if (lower.contains('pesanan') ||
        lower.contains('order') ||
        lower.contains('status')) {
      final orders = OrderController.instance.orders;
      if (orders.isEmpty) {
        replyText =
            '📦 Kamu belum memiliki pesanan aktif saat ini. Yuk jelajahi katalog SOLEA dan checkout sepatu favoritmu!';
      } else {
        final latest = orders.first;
        replyText =
            '📦 **Status Pesanan Terakhir Kamu:**\n'
            '• Total Pesanan: ${orders.length} transaksi\n'
            '• Metode Bayar: ${latest.paymentMethod}\n'
            '• Total Bayar: ${formatRupiah(latest.total)}\n'
            '• Status: ${latest.status} (Gudang SOLEA).';
      }
    } else if (lower.contains('keranjang') ||
        lower.contains('cart') ||
        lower.contains('wishlist')) {
      final cartCount = CartController.instance.totalItems;
      final wishCount = WishlistController.instance.count;
      replyText =
          '🛍️ **Ringkasan Belanja Kamu:**\n'
          '• Isi Keranjang: $cartCount pasang sepatu (${formatRupiah(CartController.instance.subtotal)})\n'
          '• Wishlist Tersimpan: $wishCount produk.';
    } else if (lower.contains('bayar') ||
        lower.contains('pembayaran') ||
        lower.contains('ongkir') ||
        lower.contains('kirim')) {
      replyText =
          '💳 **Informasi Pembayaran & Pengiriman SOLEA:**\n'
          '• Metode Pembayaran: Transfer Bank (BCA/Mandiri/BNI), E-Wallet (GoPay/OVO/DANA), QRIS, dan COD.\n'
          '• Pengiriman: Reguler (2–4 hari) & Express Next Day.\n'
          '• Garansi tukar ukuran 7 hari sejak barang diterima!';
    } else if (lower.contains('juta') ||
        lower.contains('murah') ||
        lower.contains('budget') ||
        lower.contains('harga')) {
      final affordable = products
          .where((p) => p.price <= 1000000)
          .take(4)
          .toList();
      final listToUse = affordable.isNotEmpty
          ? affordable
          : products.take(3).toList();
      matchedProduct =
          listToUse.isNotEmpty ? listToUse.first : null;
      final lines = listToUse
          .map(
            (p) =>
                '• ${p.name} (${p.category}) — ${formatRupiah(p.price)} ⭐${p.rating}',
          )
          .join('\n');
      replyText =
          '🏷️ **Rekomendasi Sepatu Harga Terbaik di SOLEA:**\n$lines\n\nKetik nama sepatunya untuk melihat detail lengkap!';
    } else {
      // Cek kategori
      String? foundCategory;
      for (final cat in ProductController.categories) {
        if (cat != 'Semua' &&
            lower.contains(cat.toLowerCase())) {
          foundCategory = cat;
          break;
        }
      }

      if (foundCategory != null) {
        final catProducts =
            ProductController.byCategory(foundCategory)
                .take(4)
                .toList();
        matchedProduct = catProducts.isNotEmpty
            ? catProducts.first
            : null;
        final lines = catProducts
            .map(
              (p) =>
                  '• ${p.name} — ${formatRupiah(p.price)} (⭐ ${p.rating})',
            )
            .join('\n');
        replyText =
            '🔥 **Koleksi Kategori $foundCategory di SOLEA:**\n$lines';
      } else {
        // Default rekomendasi produk terpopuler
        final sorted = [...products]
          ..sort((a, b) => b.rating.compareTo(a.rating));
        final top = sorted.take(3).toList();
        matchedProduct =
            top.isNotEmpty ? top.first : null;
        final lines = top
            .map(
              (p) =>
                  '• ${p.name} (${p.category}) — ${formatRupiah(p.price)} ⭐${p.rating}',
            )
            .join('\n');
        replyText =
            '✨ Berikut **3 Sepatu Paling Populer** di SOLEA saat ini:\n$lines\n\nKamu juga bisa tanya berdasarkan kategori (*Running, Lifestyle, Basketball, Casual, Outdoor, Training*), *panduan ukuran*, atau *status pesanan*!';
      }
    }

    final now = DateTime.now().millisecondsSinceEpoch;

    if (matchedProduct != null) {
      _botMessages.insert(
        0,
        types.ImageMessage(
          id: '${_newId()}_img',
          author: botUser,
          createdAt: now,
          name: matchedProduct.name,
          size: 2048,
          uri: matchedProduct.imageUrl,
        ),
      );
    }

    final shouldEscalate =
        _shouldOfferAdminEscalation(query, replyText);
    _showBotEscalateToAdmin = shouldEscalate;
    if (shouldEscalate && query.trim().isNotEmpty) {
      _lastEscalatableQuery = query.trim();
    }

    _botMessages.insert(
      0,
      types.TextMessage(
        id: _newId(),
        author: botUser,
        createdAt: now + 1,
        text: replyText,
        metadata: {
          if (shouldEscalate) 'escalateToAdmin': true,
        },
      ),
    );

    if (activeChannel != SoleaChatChannel.bot) {
      _unreadBotCount = (_unreadBotCount ?? 0) + 1;
    }

    _isBotTyping = false;
    notifyListeners();
  }

  // 2. LOGIKA CHAT ADMIN (LIVE SUPPORT + MODE ADMIN)

  Future<void> sendAdminChannelMessage(
    String rawText,
  ) async {
    final text = rawText.trim();
    if (text.isEmpty) return;

    final actAsAdmin = replyAsAdminMode;
    final sender = actAsAdmin ? adminUser : currentUser;
    final now = DateTime.now().millisecondsSinceEpoch;

    final msg = types.TextMessage(
      id: _newId(),
      author: sender,
      createdAt: now,
      text: text,
    );

    _adminMessages.insert(0, msg);
    notifyListeners();

    // Simpan ke Cloud Firestore jika user login
    final fbUser = AuthController.firebaseUser;
    if (fbUser != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(fbUser.uid)
            .collection('adminChatMessages')
            .add({
          'authorId': sender.id,
          'authorFirstName': sender.firstName ?? '',
          'authorLastName': sender.lastName ?? '',
          'authorAvatar': sender.imageUrl,
          'isAdminSender': actAsAdmin,
          'text': text,
          'type': 'text',
          'createdAtMs': now,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {
        // Abaikan jika gagal simpan ke Firestore
      }
    }

    // Jika dikirim oleh User (bukan sedang mode Admin), berikan balasan responsif Admin
    if (!actAsAdmin) {
      _isAdminTyping = true;
      notifyListeners();

      Future<void>.delayed(
        const Duration(milliseconds: 900),
        () async {
          final replyText = _buildAdminSupportReply(text);
          final replyNow =
              DateTime.now().millisecondsSinceEpoch;
          final adminReply = types.TextMessage(
            id: _newId(),
            author: adminUser,
            createdAt: replyNow,
            text: replyText,
          );

          _adminMessages.insert(0, adminReply);
          if (activeChannel != SoleaChatChannel.admin) {
            _unreadAdminCount =
                (_unreadAdminCount ?? 0) + 1;
          }
          _isAdminTyping = false;
          notifyListeners();

          // Hanya simpan pesan ber-identitas Admin ke Firestore jika user benar-benar Admin
          // sesuai Firestore Security Rules (mencegah spoofing authorId 'solea_admin').
          if (fbUser != null && isCurrentUserAdmin) {
            try {
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(fbUser.uid)
                  .collection('adminChatMessages')
                  .add({
                'authorId': adminUser.id,
                'authorFirstName': adminUser.firstName ?? '',
                'authorLastName': adminUser.lastName ?? '',
                'authorAvatar': adminUser.imageUrl,
                'isAdminSender': true,
                'text': replyText,
                'type': 'text',
                'createdAtMs': replyNow,
                'createdAt': FieldValue.serverTimestamp(),
              });
            } catch (_) {}
          }
        },
      );
    }
  }

  String _buildAdminSupportReply(String userText) {
    final lower = userText.toLowerCase();
    if (lower.contains('stok') ||
        lower.contains('ready') ||
        lower.contains('ukuran')) {
      return 'Halo Kak! Untuk seluruh produk yang tampil di katalog SOLEA saat ini stoknya **Ready Stock** ukuran 39 s/d 43. Silakan langsung dimasukkan ke keranjang ya, atau sebutkan seri sepatu yang Kakak cari agar Admin cekkan di gudang!';
    }
    if (lower.contains('bayar') ||
        lower.contains('transfer') ||
        lower.contains('kendala')) {
      return 'Baik Kak, untuk kendala pembayaran mohon infokan metode pembayaran yang dipilih. Pesanan Kakak akan langsung terverifikasi otomatis begitu checkout selesai.';
    }
    if (lower.contains('retur') ||
        lower.contains('tukar') ||
        lower.contains('komplain')) {
      return 'Tenang Kak, SOLEA memberikan garansi tukar ukuran & pengembalian 7 hari selama tag dan box sepatu masih utuh. Admin siap bantu prosesnya!';
    }
    return 'Terima kasih Kak atas pesannya! Admin SOLEA sudah menerima pesan Kakak: "$userText". Ada lagi detail pesanan atau nomor sepatu yang bisa Admin bantu cek?';
  }

  // 3. LOGIKA CHAT USER (KOMUNITAS & DM PRIBADI 1-ON-1)

  Future<void> _notifyDirectChatInboxes({
    required String roomId,
    required String lastMessage,
    required int timestampMs,
  }) async {
    final current = AuthController.firebaseUser;
    if (current == null || !isDirectRoomId(roomId)) return;

    final contact = findPeerContact(roomId);
    final peerUid = contact?.peerUid;
    if (peerUid == null || peerUid.isEmpty) return;

    final myName = (AuthController.currentName ??
            current.displayName ??
            'Member SOLEA')
        .trim();
    final myUsername =
        (AuthController.currentUsername ?? '').trim();
    final safePreview = lastMessage.trim().isEmpty
        ? 'Pesan baru'
        : (lastMessage.trim().length > 200
            ? lastMessage.trim().substring(0, 200)
            : lastMessage.trim());

    final pingPayload = <String, dynamic>{
      'authorId': current.uid,
      'authorFirstName': currentUser.firstName ?? 'Member',
      'authorLastName': currentUser.lastName ?? '',
      'text': safePreview,
      'type': 'dm_ping',
      'roomId': roomId,
      'senderUid': current.uid,
      'senderName': myName,
      'senderUsername': myUsername,
      'peerUid': peerUid,
      'peerName': contact!.name,
      'peerUsername': contact.username ?? '',
      'createdAtMs': timestampMs,
      'createdAt': FieldValue.serverTimestamp(),
    };

    try {
      await Future.wait([
        FirebaseFirestore.instance
            .collection('communityChatRooms')
            .doc(_dmInboxRoomId(peerUid))
            .collection('messages')
            .add(pingPayload),
        FirebaseFirestore.instance
            .collection('communityChatRooms')
            .doc(_dmInboxRoomId(current.uid))
            .collection('messages')
            .add(pingPayload),
      ]);
    } catch (_) {}
  }

  Future<void> sendUserChannelMessage(
    String rawText,
  ) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return;
    final text = trimmed.length > 2000
        ? trimmed.substring(0, 2000)
        : trimmed;

    final roomId = _activeUserRoomId;
    final isAnnouncement = isAnnouncementRoomId(roomId);
    if (isAnnouncement && !isCurrentUserAdmin) {
      return;
    }

    final isDirect = isDirectRoomId(roomId);
    final peerUid = peerUidForConversation(roomId);
    if (isDirect &&
        peerUid != null &&
        (isUserBlocked(peerUid) || !isFriend(peerUid))) {
      return;
    }

    final sender = isAnnouncement
        ? types.User(
            id: currentUser.id,
            firstName: 'Admin',
            lastName: 'SOLEA',
            imageUrl: adminUser.imageUrl,
          )
        : currentUser;
    final now = DateTime.now().millisecondsSinceEpoch;

    final docRef = FirebaseFirestore.instance
        .collection('communityChatRooms')
        .doc(roomId)
        .collection('messages')
        .doc();

    final msg = types.TextMessage(
      id: docRef.id,
      author: sender,
      createdAt: now,
      text: text,
    );

    final roomList =
        _userRoomMessages.putIfAbsent(roomId, () => []);
    roomList.insert(0, msg);

    if (isDirect) {
      final idx =
          _directContacts.indexWhere((c) => c.id == roomId);
      if (idx != -1) {
        final old = _directContacts[idx];
        _directContacts[idx] = PeerUserContact(
          id: old.id,
          peerUid: old.peerUid,
          name: old.name,
          username: old.username,
          subtitle: old.subtitle,
          avatarUrl: old.avatarUrl,
          isGroup: false,
          lastMessage: text,
          lastMessageAtMs: now,
        );
      }
      _directRoomLastReadMs[roomId] = now;
      _saveDirectLastReadLocal();
    } else if (isCommunityGroupRoomId(roomId) &&
        !isJoinedCommunity(roomId)) {
      joinCommunity(roomId);
    }

    notifyListeners();

    final payload = <String, dynamic>{
      'authorId': sender.id,
      'authorFirstName': sender.firstName ?? 'Member',
      'authorLastName': sender.lastName ?? '',
      'authorAvatar': sender.imageUrl,
      if (isAnnouncement) 'isAdminAnnouncement': true,
      'text': text,
      'type': 'text',
      'createdAtMs': now,
      'createdAt': FieldValue.serverTimestamp(),
    };

    // Sinkronkan ke Firestore menggunakan docRef.id agar langsung bisa dihapus untuk semua orang
    try {
      await docRef.set(payload);
      if (isDirect) {
        await _notifyDirectChatInboxes(
          roomId: roomId,
          lastMessage: text,
          timestampMs: now,
        );
      }
    } catch (_) {
      // Tetap tampil secara lokal jika offline
    }
  }

  /// Khusus Admin: mengirim pengumuman resmi ke ruang pengumuman suatu komunitas.
  Future<bool> sendCommunityAnnouncement({
    required String communityId,
    required String rawText,
  }) async {
    if (!isCurrentUserAdmin) return false;
    final community = communityForRoomId(communityId);
    final trimmed = rawText.trim();
    if (community == null || trimmed.isEmpty) return false;

    final prevRoom = _activeUserRoomId;
    final prevChannel = _activeChannel;
    _activeUserRoomId = community.announcementRoomId;
    _activeChannel = SoleaChatChannel.user;
    await sendUserChannelMessage(trimmed);
    _activeUserRoomId = prevRoom;
    _activeChannel = prevChannel;
    notifyListeners();
    return true;
  }

  // KIRIM FOTO (GALERI / KAMERA) DENGAN CAPTION & HAPUS PESAN UNTUK SEMUA ORANG

  static const int maxChatPhotoBytes = 500 * 1024;

  Future<String?> sendPhotoToChannel({
    required SoleaChatChannel channel,
    required Uint8List bytes,
    required String fileName,
    String caption = '',
  }) async {
    if (bytes.isEmpty) {
      return 'Foto tidak valid.';
    }
    if (bytes.length > maxChatPhotoBytes) {
      return 'Ukuran foto terlalu besar (maksimal 500 KB). Pilih foto lain.';
    }

    final cleanCaption = caption.trim().length > 2000
        ? caption.trim().substring(0, 2000)
        : caption.trim();
    final cleanName =
        fileName.trim().isEmpty ? 'foto.jpg' : fileName.trim();
    final dataUri =
        'data:image/jpeg;base64,${base64Encode(bytes)}';
    final now = DateTime.now().millisecondsSinceEpoch;
    final previewText = cleanCaption.isNotEmpty
        ? '📷 $cleanCaption'
        : '📷 Foto';

    if (channel == SoleaChatChannel.bot) {
      final msg = types.ImageMessage(
        id: _newId(),
        author: currentUser,
        createdAt: now,
        name: cleanName,
        size: bytes.length,
        uri: dataUri,
        metadata: cleanCaption.isNotEmpty
            ? <String, dynamic>{'caption': cleanCaption}
            : null,
      );
      _botMessages.insert(0, msg);
      notifyListeners();
      if (cleanCaption.isNotEmpty) {
        sendBotMessage(cleanCaption);
      }
      return null;
    }

    if (channel == SoleaChatChannel.admin) {
      final fbUser = AuthController.firebaseUser;
      final actAsAdmin = replyAsAdminMode;
      final sender = actAsAdmin ? adminUser : currentUser;
      final docRef = fbUser != null
          ? FirebaseFirestore.instance
              .collection('users')
              .doc(fbUser.uid)
              .collection('adminChatMessages')
              .doc()
          : null;

      final msg = types.ImageMessage(
        id: docRef?.id ?? _newId(),
        author: sender,
        createdAt: now,
        name: cleanName,
        size: bytes.length,
        uri: dataUri,
        metadata: cleanCaption.isNotEmpty
            ? <String, dynamic>{'caption': cleanCaption}
            : null,
      );
      _adminMessages.insert(0, msg);
      notifyListeners();

      if (docRef != null) {
        try {
          await docRef.set({
            'authorId': sender.id,
            'authorFirstName': sender.firstName ?? '',
            'authorLastName': sender.lastName ?? '',
            'authorAvatar': sender.imageUrl,
            'isAdminSender': actAsAdmin,
            'type': 'image',
            'name': cleanName,
            'size': bytes.length,
            'uri': dataUri,
            'caption': cleanCaption,
            'text': previewText,
            'createdAtMs': now,
            'createdAt': FieldValue.serverTimestamp(),
          });
        } catch (_) {}
      }
      return null;
    }

    // Channel user (Komunitas, Pengumuman Admin, atau DM Pribadi)
    final roomId = _activeUserRoomId;
    final isAnnouncement = isAnnouncementRoomId(roomId);
    if (isAnnouncement && !isCurrentUserAdmin) {
      return 'Hanya admin komunitas yang bisa mengirim pesan.';
    }

    final isDirect = isDirectRoomId(roomId);
    final peerUid = peerUidForConversation(roomId);
    if (isDirect &&
        peerUid != null &&
        (isUserBlocked(peerUid) || !isFriend(peerUid))) {
      return 'Tidak dapat mengirim foto ke pengguna ini.';
    }

    final sender = isAnnouncement
        ? types.User(
            id: currentUser.id,
            firstName: 'Admin',
            lastName: 'SOLEA',
            imageUrl: adminUser.imageUrl,
          )
        : currentUser;

    final docRef = FirebaseFirestore.instance
        .collection('communityChatRooms')
        .doc(roomId)
        .collection('messages')
        .doc();

    final msg = types.ImageMessage(
      id: docRef.id,
      author: sender,
      createdAt: now,
      name: cleanName,
      size: bytes.length,
      uri: dataUri,
      metadata: cleanCaption.isNotEmpty
          ? <String, dynamic>{'caption': cleanCaption}
          : null,
    );

    final roomList =
        _userRoomMessages.putIfAbsent(roomId, () => []);
    roomList.insert(0, msg);

    if (isDirect) {
      final idx =
          _directContacts.indexWhere((c) => c.id == roomId);
      if (idx != -1) {
        final old = _directContacts[idx];
        _directContacts[idx] = PeerUserContact(
          id: old.id,
          peerUid: old.peerUid,
          name: old.name,
          username: old.username,
          subtitle: old.subtitle,
          avatarUrl: old.avatarUrl,
          isGroup: false,
          lastMessage: previewText,
          lastMessageAtMs: now,
        );
      }
      _directRoomLastReadMs[roomId] = now;
      _saveDirectLastReadLocal();
    } else if (isCommunityGroupRoomId(roomId) &&
        !isJoinedCommunity(roomId)) {
      joinCommunity(roomId);
    }

    notifyListeners();

    try {
      await docRef.set({
        'authorId': sender.id,
        'authorFirstName': sender.firstName ?? 'Member',
        'authorLastName': sender.lastName ?? '',
        'authorAvatar': sender.imageUrl,
        if (isAnnouncement) 'isAdminAnnouncement': true,
        'type': 'image',
        'name': cleanName,
        'size': bytes.length,
        'uri': dataUri,
        'caption': cleanCaption,
        'text': previewText,
        'createdAtMs': now,
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (isDirect) {
        await _notifyDirectChatInboxes(
          roomId: roomId,
          lastMessage: previewText,
          timestampMs: now,
        );
      }
      return null;
    } on FirebaseException catch (e) {
      // Hapus pesan lokal jika Firestore menolak
      roomList.removeWhere((m) => m.id == msg.id);
      notifyListeners();
      return 'Gagal mengirim foto (${e.code}).';
    } catch (_) {
      return null;
    }
  }

  /// Menentukan apakah user saat ini berhak menghapus pesan untuk semua orang.
  bool canDeleteMessage(
    String conversationId,
    types.Message message,
  ) {
    if (message.id == 'bot_welcome_1' ||
        message.id == 'admin_welcome_1') {
      return false;
    }
    if (conversationId == 'bot') {
      return message.author.id == currentUser.id;
    }
    if (conversationId == 'admin') {
      return isCurrentUserAdmin ||
          message.author.id == currentUser.id;
    }
    return isCurrentUserAdmin ||
        message.author.id == currentUser.id;
  }

  /// Menghapus pesan langsung untuk diri sendiri dan semua orang di ruang chat (real-time Firestore).
  Future<String?> deleteMessageForEveryone({
    required String conversationId,
    required types.Message message,
  }) async {
    if (!canDeleteMessage(conversationId, message)) {
      return 'Kamu tidak memiliki izin untuk menghapus pesan ini.';
    }

    if (conversationId == 'bot') {
      _botMessages.removeWhere((m) => m.id == message.id);
      notifyListeners();
      return null;
    }

    if (conversationId == 'admin') {
      _adminMessages.removeWhere((m) => m.id == message.id);
      notifyListeners();
      final fbUser = AuthController.firebaseUser;
      if (fbUser != null) {
        try {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(fbUser.uid)
              .collection('adminChatMessages')
              .doc(message.id)
              .delete();
        } catch (_) {}
      }
      return null;
    }

    // Komunitas, Pengumuman, atau DM Pribadi
    final roomList = _userRoomMessages[conversationId];
    final backup = roomList != null
        ? List<types.Message>.from(roomList)
        : null;
    roomList?.removeWhere((m) => m.id == message.id);

    if (isDirectRoomId(conversationId)) {
      final idx = _directContacts
          .indexWhere((c) => c.id == conversationId);
      if (idx != -1) {
        final old = _directContacts[idx];
        final nextPreview = lastMessagePreview(conversationId);
        final nextTs = lastMessageTimestampMs(conversationId);
        _directContacts[idx] = PeerUserContact(
          id: old.id,
          peerUid: old.peerUid,
          name: old.name,
          username: old.username,
          subtitle: old.subtitle,
          avatarUrl: old.avatarUrl,
          isGroup: false,
          lastMessage: nextPreview == 'Mulai percakapan...'
              ? ''
              : nextPreview,
          lastMessageAtMs: nextTs ?? old.lastMessageAtMs,
        );
      }
    }

    notifyListeners();

    try {
      await FirebaseFirestore.instance
          .collection('communityChatRooms')
          .doc(conversationId)
          .collection('messages')
          .doc(message.id)
          .delete();
      return null;
    } on FirebaseException catch (e) {
      if (backup != null) {
        _userRoomMessages[conversationId] = backup;
        notifyListeners();
      }
      return 'Gagal menghapus pesan (${e.code}).';
    } catch (_) {
      return null;
    }
  }
}