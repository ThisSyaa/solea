import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../controllers/auth_controller.dart';
import '../controllers/chat_controller.dart';

class AdminSupportMessage {
  final String id;
  final String customerUid;
  final String authorId;
  final String authorName;
  final bool isAdminSender;
  final String text;
  final String type;
  final String? imageUri;
  final DateTime createdAt;

  const AdminSupportMessage({
    required this.id,
    required this.customerUid,
    required this.authorId,
    required this.authorName,
    required this.isAdminSender,
    required this.text,
    required this.type,
    this.imageUri,
    required this.createdAt,
  });

  factory AdminSupportMessage.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data();
    final customerUid = doc.reference.parent.parent?.id ?? '';
    final authorId = d['authorId']?.toString() ?? '';
    final isAdmin =
        d['isAdminSender'] == true || authorId == 'solea_admin';
    final first = d['authorFirstName']?.toString().trim() ?? '';
    final last = d['authorLastName']?.toString().trim() ?? '';
    final fullName =
        [first, last].where((s) => s.isNotEmpty).join(' ').trim();

    DateTime createdAt;
    final rawMs = d['createdAtMs'];
    final rawTs = d['createdAt'];
    if (rawMs is num) {
      createdAt = DateTime.fromMillisecondsSinceEpoch(rawMs.toInt());
    } else if (rawTs is Timestamp) {
      createdAt = rawTs.toDate();
    } else {
      createdAt = DateTime.now();
    }

    return AdminSupportMessage(
      id: doc.id,
      customerUid: customerUid,
      authorId: authorId,
      authorName: fullName.isEmpty
          ? (isAdmin ? 'Admin SOLEA' : 'Pelanggan SOLEA')
          : fullName,
      isAdminSender: isAdmin,
      text: d['text']?.toString() ?? '',
      type: d['type']?.toString() ?? 'text',
      imageUri: d['uri']?.toString(),
      createdAt: createdAt,
    );
  }
}

class AdminSupportThread {
  final String customerUid;
  final List<AdminSupportMessage> messages; // terbaru di index 0

  const AdminSupportThread({
    required this.customerUid,
    required this.messages,
  });

  AdminSupportMessage get latest => messages.first;

  /// Jumlah pesan pelanggan terbaru sejak balasan admin terakhir.
  int get unrepliedCount {
    var count = 0;
    for (final m in messages) {
      if (m.isAdminSender) break;
      count++;
    }
    return count;
  }

  bool get needsReply => unrepliedCount > 0;
}

class AdminCommunityReport {
  final String id;
  final String reporterUid;
  final String targetUserId;
  final String targetUserName;
  final String roomId;
  final String messageId;
  final String messageText;
  final String reason;
  final String status; // 'open' | 'actioned' | 'dismissed'
  final String adminNote;
  final String actionTaken;
  final String resolvedBy;
  final DateTime createdAt;
  final DateTime? resolvedAt;

  const AdminCommunityReport({
    required this.id,
    required this.reporterUid,
    required this.targetUserId,
    required this.targetUserName,
    required this.roomId,
    required this.messageId,
    required this.messageText,
    required this.reason,
    required this.status,
    this.adminNote = '',
    this.actionTaken = '',
    this.resolvedBy = '',
    required this.createdAt,
    this.resolvedAt,
  });

  String get shortCode {
    final clean = id.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
    final suffix = clean.length > 6 ? clean.substring(0, 6) : clean;
    return '#RPT-$suffix';
  }

  String get categoryLabel {
    final lower = reason.toLowerCase();
    if (lower.contains('gambar') || lower.contains('foto')) {
      return 'Gambar';
    }
    if (lower.contains('spam') || lower.contains('promosi')) {
      return 'Spam';
    }
    if (lower.contains('kasar') || lower.contains('pelecehan')) {
      return 'Kata Kasar';
    }
    if (lower.contains('penipuan') || lower.contains('scam')) {
      return 'Penipuan';
    }
    return 'Konten';
  }

  String get statusLabel {
    switch (status) {
      case 'actioned':
        return 'Ditindak';
      case 'dismissed':
        return 'Diabaikan';
      default:
        return 'Menunggu';
    }
  }

  String get roomName {
    final community = ChatController.communityForRoomId(roomId);
    if (community != null) return community.name;
    if (ChatController.isDirectRoomId(roomId)) return 'Pesan Pribadi (DM)';
    return roomId.isEmpty ? 'Komunitas SOLEA' : roomId;
  }

  factory AdminCommunityReport.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data();
    DateTime createdAt;
    final rawTs = d['createdAt'];
    final rawMs = d['createdAtMs'];
    if (rawTs is Timestamp) {
      createdAt = rawTs.toDate();
    } else if (rawMs is num) {
      createdAt = DateTime.fromMillisecondsSinceEpoch(rawMs.toInt());
    } else {
      createdAt = DateTime.now();
    }

    DateTime? resolvedAt;
    final rawResolved = d['resolvedAt'];
    if (rawResolved is Timestamp) {
      resolvedAt = rawResolved.toDate();
    }

    return AdminCommunityReport(
      id: doc.id,
      reporterUid: d['reporterUid']?.toString() ?? '',
      targetUserId: d['targetUserId']?.toString() ?? '',
      targetUserName: d['targetUserName']?.toString() ?? 'Pengguna SOLEA',
      roomId: d['roomId']?.toString() ?? '',
      messageId: d['messageId']?.toString() ?? '',
      messageText: d['messageText']?.toString() ?? '',
      reason: d['reason']?.toString() ?? 'Laporan pelanggaran',
      status: d['status']?.toString() ?? 'open',
      adminNote: d['adminNote']?.toString() ?? '',
      actionTaken: d['actionTaken']?.toString() ?? '',
      resolvedBy: d['resolvedBy']?.toString() ?? '',
      createdAt: createdAt,
      resolvedAt: resolvedAt,
    );
  }
}

/// Hasil eksekusi tindakan moderasi. [warnings] berisi langkah non-kritis
/// (mis. pemberitahuan ke pelapor/terlapor) yang gagal, agar admin tahu.
class ModerationResult {
  final List<String> warnings;

  const ModerationResult({this.warnings = const <String>[]});

  bool get hasWarnings => warnings.isNotEmpty;
}

/// Dilempar bila tindakan moderasi inti (hapus pesan / sanksi / status
/// laporan) gagal disimpan. Karena memakai batch atomik, tidak ada perubahan
/// parsial yang tersimpan saat ini dilempar.
class ModerationException implements Exception {
  final String message;
  final Object? cause;

  const ModerationException(this.message, [this.cause]);

  @override
  String toString() => message;
}

class AdminChatService {
  AdminChatService._();

  /// Jumlah pesan terbaru yang dimuat per langkah untuk daftar dukungan.
  static const int supportPageSize = 200;

  static String _describeError(Object e) {
    if (e is FirebaseException) {
      if (e.code == 'permission-denied') {
        return 'izin ditolak oleh Firestore Rules';
      }
      return e.message ?? e.code;
    }
    return '$e';
  }

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Stream percakapan dukungan pelanggan dari [limit] pesan terbaru
  /// (collectionGroup `adminChatMessages`). Dibatasi agar tidak menarik seluruh
  /// riwayat (termasuk foto base64) ke browser dan menghemat kuota baca.
  /// Membutuhkan index collection-group pada `createdAtMs`
  /// (lihat firestore.indexes.json).
  static Stream<List<AdminSupportThread>> supportThreadsStream({
    int limit = supportPageSize,
  }) {
    return _db
        .collectionGroup('adminChatMessages')
        .orderBy('createdAtMs', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) {
      final byUid = <String, List<AdminSupportMessage>>{};
      for (final doc in snap.docs) {
        final msg = AdminSupportMessage.fromDoc(doc);
        if (msg.customerUid.isEmpty) continue;
        byUid
            .putIfAbsent(msg.customerUid, () => <AdminSupportMessage>[])
            .add(msg);
      }

      final threads = <AdminSupportThread>[];
      byUid.forEach((uid, msgs) {
        msgs.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        threads.add(AdminSupportThread(customerUid: uid, messages: msgs));
      });

      threads.sort(
        (a, b) => b.latest.createdAt.compareTo(a.latest.createdAt),
      );
      return threads;
    });
  }

  /// Stream UID pelanggan yang thread dukungannya sudah ditandai "Selesai".
  /// Disimpan di `adminSupportThreads/{customerUid}` agar tidak hilang saat
  /// refresh dan konsisten antar-admin.
  static Stream<Set<String>> resolvedThreadsStream() {
    return _db
        .collection('adminSupportThreads')
        .where('resolved', isEqualTo: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toSet());
  }

  /// Menandai / membuka kembali thread dukungan pelanggan.
  static Future<void> setThreadResolved({
    required String customerUid,
    required bool resolved,
  }) async {
    if (customerUid.trim().isEmpty) return;
    await _db.collection('adminSupportThreads').doc(customerUid).set({
      'resolved': resolved,
      'resolvedAt': FieldValue.serverTimestamp(),
      'resolvedBy': FirebaseAuth.instance.currentUser?.uid ?? '',
    }, SetOptions(merge: true));
  }

  /// Mengirim balasan resmi sebagai Admin SOLEA ke pelanggan tertentu.
  static Future<void> sendAdminReply({
    required String customerUid,
    required String text,
  }) async {
    final clean = text.trim();
    if (clean.isEmpty || customerUid.trim().isEmpty) return;
    final clipped = clean.length > 2000 ? clean.substring(0, 2000) : clean;
    final now = DateTime.now().millisecondsSinceEpoch;

    await _db
        .collection('users')
        .doc(customerUid)
        .collection('adminChatMessages')
        .add({
      'authorId': 'solea_admin',
      'authorFirstName': 'Admin',
      'authorLastName': 'SOLEA Support',
      'authorAvatar': ChatController.adminUser.imageUrl,
      'isAdminSender': true,
      'text': clipped,
      'type': 'text',
      'createdAtMs': now,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Mengirim balasan foto (+ caption opsional) sebagai Admin SOLEA.
  /// Format dokumen sama dengan foto dari pelanggan (data URI base64).
  /// Mengembalikan pesan error validasi, atau `null` jika berhasil.
  static Future<String?> sendAdminImageReply({
    required String customerUid,
    required Uint8List bytes,
    required String fileName,
    String caption = '',
  }) async {
    if (customerUid.trim().isEmpty) return 'Pelanggan tidak valid.';
    if (bytes.isEmpty) return 'Foto tidak valid.';
    if (bytes.length > ChatController.maxChatPhotoBytes) {
      return 'Ukuran foto terlalu besar (maksimal 500 KB). Pilih foto lain.';
    }

    final cleanCaption = caption.trim().length > 2000
        ? caption.trim().substring(0, 2000)
        : caption.trim();
    final cleanName = fileName.trim().isEmpty ? 'foto.jpg' : fileName.trim();
    final now = DateTime.now().millisecondsSinceEpoch;

    await _db
        .collection('users')
        .doc(customerUid)
        .collection('adminChatMessages')
        .add({
      'authorId': 'solea_admin',
      'authorFirstName': 'Admin',
      'authorLastName': 'SOLEA Support',
      'authorAvatar': ChatController.adminUser.imageUrl,
      'isAdminSender': true,
      'type': 'image',
      'name': cleanName,
      'size': bytes.length,
      'uri': 'data:image/jpeg;base64,${base64Encode(bytes)}',
      'caption': cleanCaption,
      'text': cleanCaption.isNotEmpty ? '📷 $cleanCaption' : '📷 Foto',
      'createdAtMs': now,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return null;
  }

  /// Stream semua laporan komunitas dari koleksi `communityReports`.
  static Stream<List<AdminCommunityReport>> reportsStream() {
    return _db.collection('communityReports').snapshots().map((snap) {
      final list = snap.docs.map(AdminCommunityReport.fromDoc).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Eksekusi tindakan moderasi Admin terhadap suatu laporan komunitas.
  ///
  /// Hapus pesan, pembaruan sanksi pengguna, dan status laporan ditulis dalam
  /// SATU batch atomik: bila salah satu ditolak (mis. Firestore Rules), tidak
  /// ada yang tersimpan dan [ModerationException] dilempar, sehingga UI tidak
  /// pernah melaporkan sukses palsu. Pemberitahuan (peringatan ke terlapor,
  /// terima kasih ke pelapor) bersifat non-kritis: kegagalannya dikembalikan
  /// sebagai [ModerationResult.warnings].
  static Future<ModerationResult> executeModerationAction({
    required AdminCommunityReport report,
    required String actionTitle,
    required bool deleteMessage,
    required bool issueWarning,
    int? muteHours,
    bool permanentBan = false,
    bool dismissOnly = false,
    required String adminNote,
    required bool notifyReporter,
  }) async {
    final adminName = (AuthController.currentName ??
            FirebaseAuth.instance.currentUser?.displayName ??
            'Admin SOLEA')
        .trim();
    final warnings = <String>[];
    final batch = _db.batch();

    // 1. Hapus pesan/foto pelanggar dari ruang komunitas jika dipilih
    if (deleteMessage &&
        report.roomId.isNotEmpty &&
        report.messageId.isNotEmpty) {
      batch.delete(
        _db
            .collection('communityChatRooms')
            .doc(report.roomId)
            .collection('messages')
            .doc(report.messageId),
      );
    }

    // 2. Perbarui status moderasi pengguna terlapor di koleksi `users`
    final wantsSanction =
        issueWarning || permanentBan || (muteHours != null && muteHours > 0);
    final isRealUserTarget = report.targetUserId.isNotEmpty &&
        !report.targetUserId.startsWith('community_');
    var sanctionApplied = false;

    if (!dismissOnly && isRealUserTarget) {
      final userRef = _db.collection('users').doc(report.targetUserId);
      bool userExists;
      try {
        userExists = (await userRef.get()).exists;
      } catch (e) {
        throw ModerationException(
          'Gagal memeriksa akun terlapor (${_describeError(e)}). '
          'Tidak ada perubahan yang tersimpan.',
          e,
        );
      }

      if (userExists) {
        final userUpdate = <String, dynamic>{
          'lastModerationNote': adminNote.trim(),
          'lastModerationAction': actionTitle,
          'lastModerationBy': adminName,
          'lastModerationAt': FieldValue.serverTimestamp(),
        };
        if (issueWarning) {
          userUpdate['warningCount'] = FieldValue.increment(1);
          userUpdate['moderationStatus'] = 'warned';
        }
        if (permanentBan) {
          userUpdate['moderationStatus'] = 'banned';
          userUpdate['mutedUntilMs'] = -1;
        } else if (muteHours != null && muteHours > 0) {
          userUpdate['moderationStatus'] = 'muted';
          userUpdate['mutedUntilMs'] = DateTime.now()
              .add(Duration(hours: muteHours))
              .millisecondsSinceEpoch;
        }
        batch.update(userRef, userUpdate);
        sanctionApplied = true;
      } else if (wantsSanction) {
        warnings.add(
          'Akun terlapor tidak ditemukan, sanksi tidak diterapkan.',
        );
      }
    } else if (!dismissOnly && wantsSanction) {
      warnings.add(
        'Terlapor bukan akun pengguna, sanksi tidak dapat diterapkan.',
      );
    }

    // 3. Perbarui dokumen laporan di `communityReports`
    batch.update(_db.collection('communityReports').doc(report.id), {
      'status': dismissOnly ? 'dismissed' : 'actioned',
      'adminNote': adminNote.trim(),
      'actionTaken': actionTitle,
      'resolvedBy': adminName,
      'resolvedAt': FieldValue.serverTimestamp(),
    });

    try {
      await batch.commit();
    } catch (e) {
      throw ModerationException(
        'Tindakan ditolak: ${_describeError(e)}. '
        'Tidak ada perubahan yang tersimpan.',
        e,
      );
    }

    // 4. Pemberitahuan (non-kritis) - kegagalan dilaporkan sebagai peringatan
    if (sanctionApplied && wantsSanction) {
      try {
        await sendAdminReply(
          customerUid: report.targetUserId,
          text:
              'Pemberitahuan Moderasi SOLEA ($actionTitle): Pesan Anda di ${report.roomName} melanggar aturan komunitas (${report.reason}). Mohon patuhi pedoman komunitas SOLEA.',
        );
      } catch (e) {
        warnings.add(
          'Pemberitahuan ke terlapor gagal terkirim (${_describeError(e)}).',
        );
      }
    }

    if (notifyReporter &&
        report.reporterUid.isNotEmpty &&
        report.reporterUid != report.targetUserId) {
      try {
        await sendAdminReply(
          customerUid: report.reporterUid,
          text:
              'Terima kasih atas laporan Anda (${report.shortCode}) di ${report.roomName}. Tim Admin SOLEA telah menindaklanjuti laporan tersebut ($actionTitle).',
        );
      } catch (e) {
        warnings.add(
          'Pemberitahuan ke pelapor gagal terkirim (${_describeError(e)}).',
        );
      }
    }

    return ModerationResult(warnings: warnings);
  }

  /// Stream pengumuman resmi untuk suatu komunitas.
  static Stream<List<Map<String, dynamic>>> communityAnnouncementsStream(
    String announcementRoomId,
  ) {
    return _db
        .collection('communityChatRooms')
        .doc(announcementRoomId)
        .collection('messages')
        .orderBy('createdAtMs', descending: true)
        .limit(40)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => <String, dynamic>{'id': d.id, ...d.data()})
              .toList(),
        );
  }

  /// Mengirim pengumuman resmi dari Admin Panel ke ruang pengumuman komunitas.
  static Future<void> publishCommunityAnnouncement({
    required ShoeCommunityInfo community,
    required String text,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    final clean = text.trim();
    if (user == null || clean.isEmpty) return;
    final clipped = clean.length > 2000 ? clean.substring(0, 2000) : clean;
    final now = DateTime.now().millisecondsSinceEpoch;

    await _db
        .collection('communityChatRooms')
        .doc(community.announcementRoomId)
        .collection('messages')
        .add({
      'authorId': user.uid,
      'authorFirstName': 'Admin',
      'authorLastName': 'SOLEA',
      'authorAvatar': ChatController.adminUser.imageUrl,
      'isAdminAnnouncement': true,
      'text': clipped,
      'type': 'text',
      'createdAtMs': now,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Menghapus pengumuman dari ruang pengumuman komunitas.
  static Future<void> deleteCommunityAnnouncement({
    required String announcementRoomId,
    required String messageId,
  }) async {
    await _db
        .collection('communityChatRooms')
        .doc(announcementRoomId)
        .collection('messages')
        .doc(messageId)
        .delete();
  }
}
