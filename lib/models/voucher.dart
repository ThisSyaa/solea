import 'package:cloud_firestore/cloud_firestore.dart';

class Voucher {
  final String id;
  final String code;
  final String discountType;
  final int discountValue;
  final DateTime startAt;
  final DateTime endAt;
  final int usageLimit;
  final int usedCount;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Voucher({
    this.id = '',
    required this.code,
    required this.discountType,
    required this.discountValue,
    required this.startAt,
    required this.endAt,
    required this.usageLimit,
    required this.usedCount,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  static DateTime _readDate(
    Map<String, dynamic> data,
    String primary,
    [String? legacy]
  ) {
    final value = data[primary] ?? (legacy == null ? null : data[legacy]);

    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;

    throw FormatException(
      'Field "$primary" kosong atau bukan Timestamp.',
    );
  }

  factory Voucher.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};

    final rawType = data['discountType']?.toString() ?? 'percentage';

    return Voucher(
      id: doc.id,
      code: data['code']?.toString() ?? doc.id,
      discountType: rawType == 'percent' ? 'percentage' : rawType,
      discountValue: (data['discountValue'] as num?)?.toInt() ?? 0,
      startAt: _readDate(data, 'startAt'),
      endAt: _readDate(data, 'endAt', 'expiresAt'),
      usageLimit: (data['usageLimit'] as num?)?.toInt() ??
          (data['quota'] as num?)?.toInt() ?? 0,
      usedCount: (data['usedCount'] as num?)?.toInt() ?? 0,
      isActive: data['isActive'] as bool? ?? false,
      createdAt: _readDate(data, 'createdAt'),
      updatedAt: _readDate(data, 'updatedAt'),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'code': code,
      'discountType': discountType,
      'discountValue': discountValue,
      'startAt': Timestamp.fromDate(startAt),
      'endAt': Timestamp.fromDate(endAt),
      'usageLimit': usageLimit,
      'usedCount': usedCount,
      'isActive': isActive,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  bool get isAvailable {
    final now = DateTime.now();

    return isActive &&
        now.isAfter(startAt) &&
        now.isBefore(endAt) &&
        usedCount < usageLimit;
  }

  int calculateDiscount(int subtotal) {
    if (subtotal <= 0) return 0;

    if (discountType == 'percentage') {
      if (discountValue < 1 || discountValue > 100) {
        return 0;
      }

      return (subtotal * discountValue / 100)
          .round()
          .clamp(1, subtotal);
    }

    if (discountType == 'fixed') {
      if (discountValue <= 0) return 0;

      return discountValue.clamp(0, subtotal);
    }

    return 0;
  }
}
