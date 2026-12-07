import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:flutter/foundation.dart';

import 'auth_controller.dart';
import '../models/cart_item.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/voucher.dart';

class OrderController extends ChangeNotifier {
  OrderController._();

  static final OrderController instance = OrderController._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final List<Order> _orders = [];

  String? _loadedUid;
  String? _lastError;

  bool _isLoading = false;
  bool _hasLoaded = false;

  List<Order> get orders {
    if (_loadedUid == null ||
        _loadedUid != AuthController.currentUid) {
      return const <Order>[];
    }

    return List<Order>.unmodifiable(_orders);
  }

  bool get isLoading => _isLoading;

  String? get lastError => _lastError;

  // =========================================================
  // MEMUAT PESANAN DARI FIRESTORE
  // =========================================================

  Future<void> loadOrders({
    bool forceRefresh = false,
  }) async {
    final user = AuthController.firebaseUser;

    if (user == null) {
      _orders.clear();
      _loadedUid = null;
      _hasLoaded = false;
      _isLoading = false;
      _lastError = 'Silakan login untuk melihat pesanan.';
      notifyListeners();
      return;
    }

    if (!AuthController.isVerified(user)) {
      _orders.clear();
      _loadedUid = null;
      _hasLoaded = false;
      _isLoading = false;
      _lastError = 'Verifikasi email terlebih dahulu.';
      notifyListeners();
      return;
    }

    if (_isLoading) return;

    if (!forceRefresh &&
        _hasLoaded &&
        _loadedUid == user.uid) {
      return;
    }

    if (_loadedUid != user.uid) {
      _orders.clear();
    }

    _loadedUid = user.uid;
    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      final snapshot = await _db
          .collection('users')
          .doc(user.uid)
          .collection('orders')
          .orderBy('createdAt', descending: true)
          .get();

      if (AuthController.currentUid != user.uid) {
        _orders.clear();
        _loadedUid = null;
        _hasLoaded = false;
        return;
      }

      final loadedOrders = snapshot.docs
          .map(_orderFromDocument)
          .toList();

      _orders
        ..clear()
        ..addAll(loadedOrders);

      _hasLoaded = true;
      _lastError = null;
    } on FirebaseException catch (e) {
      _hasLoaded = false;

      if (e.code == 'permission-denied') {
        _lastError =
            'Akses pesanan ditolak. Periksa Firestore Rules.';
      } else if (e.code == 'unavailable') {
        _lastError =
            'Firestore tidak tersedia. Periksa koneksi internet.';
      } else {
        _lastError = 'Gagal memuat pesanan (${e.code}).';
      }
    } catch (_) {
      _hasLoaded = false;
      _lastError = 'Terjadi kesalahan saat memuat pesanan.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // =========================================================
  // MEMBUAT PESANAN
  // =========================================================

  
Future<String?> createOrder({
  required List<CartItem> items,
  required int shippingCost,
  required String customerName,
  required String phone,
  required String address,
  required String paymentMethod,
  String? voucherCode,
  int discountAmount = 0,
}) async {
  final user = AuthController.firebaseUser;

  if (user == null) {
    return 'Sesi login tidak ditemukan. Silakan login kembali.';
  }

  if (!AuthController.isVerified(user)) {
    return 'Verifikasi email terlebih dahulu.';
  }

  if (items.isEmpty) {
    return 'Keranjang kamu masih kosong.';
  }

  if (items.length > 30) {
    return 'Jumlah jenis produk dalam pesanan terlalu banyak.';
  }

  final cleanName = customerName.trim();
  final cleanPhone = phone.trim();
  final cleanAddress = address.trim();
  final cleanVoucherCode = voucherCode?.trim().toUpperCase();

  if (cleanName.length < 3) {
    return 'Nama penerima minimal 3 karakter.';
  }

  if (cleanPhone.replaceAll(RegExp(r'\D'), '').length < 8) {
    return 'Nomor HP belum valid.';
  }

  if (cleanAddress.length < 10) {
    return 'Alamat lengkap minimal 10 karakter.';
  }

  if (shippingCost != 15000) {
    return 'Biaya pengiriman tidak valid.';
  }

  if (discountAmount < 0) {
    return 'Nominal diskon tidak valid.';
  }

  if (!['Transfer Bank', 'E-Wallet'].contains(paymentMethod)) {
    return 'Metode pembayaran tidak valid.';
  }

  for (final item in items) {
    if (item.quantity < 1 || item.size < 1) {
      return 'Data produk dalam keranjang tidak valid.';
    }

    if (item.product.name.trim().isEmpty) {
      return 'Nama produk tidak valid.';
    }
  }

  // Hitung subtotal dari isi keranjang.
  final subtotal = items.fold<int>(0, (sum, item) => sum + item.subtotal);

  if (subtotal <= 0) {
    return 'Total belanja tidak valid.';
  }

  final voucherCodeValue = cleanVoucherCode ?? '';
  DocumentReference<Map<String, dynamic>>? voucherRef;
  var discount = 0;

  if (voucherCodeValue.isNotEmpty) {
    if (!RegExp(r'^[A-Z0-9_-]{3,30}$').hasMatch(voucherCodeValue)) {
      return 'Format kode voucher tidak valid.';
    }

    try {
      final ref = _db.collection('vouchers').doc(voucherCodeValue);
      final snap = await ref.get();

      if (!snap.exists) {
        return 'Kode voucher tidak ditemukan.';
      }

      final voucher = Voucher.fromDoc(snap);
      final now = DateTime.now();

      final available = voucher.isActive &&
          !now.isBefore(voucher.startAt) &&
          !now.isAfter(voucher.endAt) &&
          voucher.usedCount < voucher.usageLimit;

      if (!available) {
        return 'Voucher tidak aktif, kedaluwarsa, atau kuotanya habis.';
      }

      if (voucher.discountType == 'percentage') {
        discount = (subtotal * voucher.discountValue / 100).round();
        if (discount < 1) discount = 1;
      } else if (voucher.discountType == 'fixed') {
        discount = voucher.discountValue;
      } else {
        return 'Jenis diskon voucher tidak dikenal.';
      }

      if (discount > subtotal) discount = subtotal;

      if (discount < 1) {
        return 'Nilai diskon tidak valid.';
      }

      voucherRef = ref;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'Voucher tidak tersedia, kedaluwarsa, atau kuotanya habis.';
      }
      return 'Gagal memeriksa voucher (${e.code}).';
    } catch (_) {
      return 'Data voucher tidak valid.';
    }
  }

  final total = subtotal + shippingCost - discount;

  try {
    final orderRef = _db
        .collection('users')
        .doc(user.uid)
        .collection('orders')
        .doc('SL-${DateTime.now().microsecondsSinceEpoch}');

    final orderData = <String, dynamic>{
      'id': orderRef.id,
      'uid': user.uid,
      'items': [
        for (final item in items)
          {
            'product': {
              'name': item.product.name,
              'category': item.product.category,
              'price': item.product.price,
              'imageUrl': item.product.imageUrl,
              'rating': item.product.rating,
              'description': item.product.description,
              'sizes': item.product.sizes,
            },
            'size': item.size,
            'quantity': item.quantity,
            'subtotal': item.subtotal,
          },
      ],
      'subtotal': subtotal,
      'shippingCost': shippingCost,
      'voucherCode': voucherCodeValue,
      'discountAmount': discount,
      'total': total,
      'customerName': cleanName,
      'phone': cleanPhone,
      'address': cleanAddress,
      'paymentMethod': paymentMethod,
      'status': 'Diproses',
      'createdAt': FieldValue.serverTimestamp(),
    };

    // Pesanan dan pemakaian voucher disimpan dalam satu batch, jadi
    // kalau salah satunya ditolak, dua-duanya dibatalkan.
    final batch = _db.batch();
    batch.set(orderRef, orderData);

    if (voucherRef != null) {
      batch.update(voucherRef, {
        'usedCount': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();

    // Ambil ulang pesanan dari Firestore setelah tersimpan.
    if (AuthController.currentUid == user.uid) {
      await loadOrders(forceRefresh: true);
    }

    return null;
  } on FirebaseException catch (e) {
    if (e.code == 'permission-denied') {
      return voucherRef != null
          ? 'Pesanan ditolak. Voucher mungkin baru saja habis atau Firestore Rules belum diperbarui.'
          : 'Akses pesanan ditolak. Periksa Firestore Rules.';
    }

    if (e.code == 'unavailable') {
      return 'Koneksi internet bermasalah. Coba lagi.';
    }

    return 'Gagal membuat pesanan (${e.code}).';
  } catch (_) {
    return 'Terjadi kesalahan saat membuat pesanan.';
  }
}


  // =========================================================
  // KONVERSI DATA FIRESTORE KE MODEL ORDER
  // =========================================================

  Order _orderFromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();

    final rawCreatedAt = data['createdAt'];

    final DateTime createdAt;

    if (rawCreatedAt is Timestamp) {
      createdAt = rawCreatedAt.toDate();
    } else if (rawCreatedAt is DateTime) {
      createdAt = rawCreatedAt;
    } else {
      createdAt = DateTime.now();
    }

    final rawItems = data['items'];
    final items = <CartItem>[];

    if (rawItems is List) {
      for (final rawItem in rawItems) {
        if (rawItem is! Map) continue;

        final itemData =
            Map<String, dynamic>.from(rawItem);

        final rawProduct = itemData['product'];

        if (rawProduct is! Map) continue;

        final productData =
            Map<String, dynamic>.from(rawProduct);

        final rawSizes = productData['sizes'];

        final sizes = rawSizes is List
            ? rawSizes
                .whereType<num>()
                .map((size) => size.toInt())
                .toList()
            : <int>[39, 40, 41, 42, 43];

        final quantity = _toInt(
          itemData['quantity'],
          fallback: 1,
        );

        if (quantity < 1) continue;

        final product = Product(
          name: productData['name']?.toString() ?? '',
          category:
              productData['category']?.toString() ?? '',
          price: _toInt(productData['price']),
          imageUrl:
              productData['imageUrl']?.toString() ?? '',
          rating: _toDouble(productData['rating']),
          description:
              productData['description']?.toString() ?? '',
          sizes: sizes,
        );

        items.add(
          CartItem(
            product: product,
            size: _toInt(
              itemData['size'],
              fallback: 39,
            ),
            quantity: quantity,
          ),
        );
      }
    }

    return Order(
      id: data['id']?.toString() ?? document.id,
      createdAt: createdAt,
      items: items,
      shippingCost: _toInt(data['shippingCost']),
      total: _toInt(data['total']),
      customerName:
          data['customerName']?.toString() ?? '',
      phone: data['phone']?.toString() ?? '',
      address: data['address']?.toString() ?? '',
      paymentMethod:
          data['paymentMethod']?.toString() ?? '',
      voucherCode: (data['voucherCode']?.toString().isNotEmpty ?? false)
          ? data['voucherCode'].toString()
          : null,
      discountAmount: _toInt(data['discountAmount']),
      status: data['status']?.toString() ?? 'Diproses',
    );
  }

  int _toInt(
    dynamic value, {
    int fallback = 0,
  }) {
    if (value is int) return value;
    if (value is num) return value.toInt();

    return int.tryParse(value?.toString() ?? '') ??
        fallback;
  }

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();

    return double.tryParse(value?.toString() ?? '') ?? 0;
  }
}