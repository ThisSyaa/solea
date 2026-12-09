import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/voucher.dart';

class VoucherService {
  final FirebaseFirestore _firestore;

  VoucherService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _vouchers =>
      _firestore.collection('vouchers');

  String _normalizeCode(String code) =>
      code.trim().toUpperCase();

  // Mencari dokumen berdasarkan kode, termasuk dokumen lama dengan ID acak.
  Future<QueryDocumentSnapshot<Map<String, dynamic>>?> _findByCode(
    String code,
  ) async {
    final snapshot = await _vouchers
        .where('code', isEqualTo: _normalizeCode(code))
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) return null;
    return snapshot.docs.first;
  }

  // Membaca seluruh voucher secara realtime.
  Stream<List<Voucher>> watchAllVouchers() {
    return _vouchers.snapshots().map((snapshot) {
      final vouchers = snapshot.docs
          .map((doc) => Voucher.fromDoc(doc))
          .toList();

      vouchers.sort((a, b) => a.code.compareTo(b.code));
      return vouchers;
    });
  }

  // Membaca voucher yang aktif dan masih tersedia secara realtime untuk sisi user.
  Stream<List<Voucher>> watchAvailableVouchers() {
    return _vouchers
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      final now = DateTime.now();
      final available = <Voucher>[];

      for (final doc in snapshot.docs) {
        try {
          final voucher = Voucher.fromDoc(doc);
          final isAvailable = voucher.isActive &&
              !now.isBefore(voucher.startAt) &&
              !now.isAfter(voucher.endAt) &&
              voucher.usedCount < voucher.usageLimit;
          if (isAvailable) {
            available.add(voucher);
          }
        } catch (_) {
          // Lewati dokumen voucher dengan format field tidak valid.
        }
      }

      // Urutkan berdasarkan masa berlaku paling cepat berakhir, lalu nilai diskon terbesar.
      available.sort((a, b) {
        final endCompare = a.endAt.compareTo(b.endAt);
        if (endCompare != 0) return endCompare;
        return b.discountValue.compareTo(a.discountValue);
      });
      return available;
    });
  }

  // Menambahkan voucher baru dengan ID dokumen berupa kode voucher.
  Future<void> addVoucher(Voucher voucher) async {
    final code = _normalizeCode(voucher.code);

    if (code.isEmpty) {
      throw ArgumentError('Kode voucher tidak boleh kosong.');
    }

    if (voucher.usedCount != 0) {
      throw ArgumentError('Voucher baru harus memiliki usedCount = 0.');
    }

    final existing = await _findByCode(code);

    if (existing != null) {
      throw StateError('Kode voucher sudah digunakan.');
    }

    final data = voucher.toMap();
    data['code'] = code;

    await _vouchers.doc(code).set(data);
  }

  // Mencari voucher berdasarkan kode.
  Future<Voucher?> getVoucherByCode(String code) async {
    final doc = await _findByCode(code);

    if (doc == null) return null;
    return Voucher.fromDoc(doc);
  }

  // Mengambil voucher yang masih tersedia.
  Future<Voucher?> getAvailableVoucher(String code) async {
    try {
      Voucher? voucher;

      try {
        final direct = await _vouchers.doc(_normalizeCode(code)).get();
        if (direct.exists) voucher = Voucher.fromDoc(direct);
      } on FirebaseException catch (e) {
        if (e.code != 'permission-denied') rethrow;
      }

      voucher ??= await getVoucherByCode(code);

      if (voucher == null) return null;

      final now = DateTime.now();

      final isAvailable = voucher.isActive &&
          !now.isBefore(voucher.startAt) &&
          !now.isAfter(voucher.endAt) &&
          voucher.usedCount < voucher.usageLimit;

      return isAvailable ? voucher : null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return null;
      rethrow;
    }
  }

  // Memperbarui voucher. Dokumen lama dimigrasikan ke ID kode voucher.
  Future<void> updateVoucher(Voucher voucher) async {
    final code = _normalizeCode(voucher.code);
    final existing = await _findByCode(code);

    if (existing == null) {
      throw StateError('Voucher tidak ditemukan.');
    }

    final data = voucher.toMap();
    data['code'] = code;
    data['createdAt'] = existing.data()['createdAt'];
    data['updatedAt'] = FieldValue.serverTimestamp();

    final targetRef = _vouchers.doc(code);
    final batch = _firestore.batch();

    batch.set(targetRef, data);

    if (existing.id != code) {
      batch.delete(existing.reference);
    }

    await batch.commit();
  }

  // Mengaktifkan atau menonaktifkan voucher.
  Future<void> toggleVoucherStatus(
    String code,
    bool isActive,
  ) async {
    final voucher = await getVoucherByCode(code);

    if (voucher == null) {
      throw StateError('Voucher tidak ditemukan.');
    }

    final updatedVoucher = Voucher(
      id: code,
      code: voucher.code,
      discountType: voucher.discountType,
      discountValue: voucher.discountValue,
      startAt: voucher.startAt,
      endAt: voucher.endAt,
      usageLimit: voucher.usageLimit,
      usedCount: voucher.usedCount,
      isActive: isActive,
      createdAt: voucher.createdAt,
      updatedAt: DateTime.now(),
    );

    await updateVoucher(updatedVoucher);
  }

  // Menghapus voucher berdasarkan kode.
  Future<void> deleteVoucher(String code) async {
    final existing = await _findByCode(code);

    if (existing == null) {
      throw StateError('Voucher tidak ditemukan.');
    }

    await existing.reference.delete();
  }
}