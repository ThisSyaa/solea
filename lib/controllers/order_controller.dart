import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide Order;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import 'auth_controller.dart';
import 'product_controller.dart';
import '../models/cart_item.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/voucher.dart';

class _OrderValidationException implements Exception {
  final String message;
  const _OrderValidationException(this.message);
}

class OrderController extends ChangeNotifier {
  OrderController._();

  static final OrderController instance = OrderController._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseFunctions _functions = FirebaseFunctions.instance;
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

  /// Mencari referensi dokumen `products` berdasarkan `id` atau `name`.
  Future<DocumentReference<Map<String, dynamic>>?> _resolveProductRef(
    Product product,
  ) async {
    if (product.id.isNotEmpty) {
      return _db.collection('products').doc(product.id);
    }

    final cleanName = product.name.trim();
    if (cleanName.isEmpty) return null;

    final querySnap = await _db
        .collection('products')
        .where('name', isEqualTo: cleanName)
        .limit(1)
        .get();

    if (querySnap.docs.isEmpty) return null;
    return querySnap.docs.first.reference;
  }

  // =========================================================
  // MEMBUAT PESANAN (CLOUD FUNCTION + FALLBACK TRANSACTION)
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
    final voucherCodeValue = voucherCode?.trim().toUpperCase() ?? '';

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

      if (ProductController.availableStockFor(item.product) <= 0) {
        return 'Stok "${item.product.name}" sudah habis.';
      }
    }

    if (voucherCodeValue.isNotEmpty &&
        !RegExp(r'^[A-Z0-9_-]{3,30}$').hasMatch(voucherCodeValue)) {
      return 'Format kode voucher tidak valid.';
    }

    // 1. Coba panggil Cloud Function `createOrder` terlebih dahulu
    try {
      final callable = _functions.httpsCallable('createOrder');
      await callable.call({
        'customerName': cleanName,
        'phone': cleanPhone,
        'address': cleanAddress,
        'paymentMethod': paymentMethod,
        if (voucherCodeValue.isNotEmpty) 'voucherCode': voucherCodeValue,
        'items': [
          for (final item in items)
            {
              'id': item.product.id,
              'name': item.product.name,
              'size': item.size,
              'quantity': item.quantity,
            },
        ],
      });

      for (final item in items) {
        ProductController.adjustLocalStock(
          id: item.product.id,
          name: item.product.name,
          delta: -item.quantity,
        );
      }

      if (AuthController.currentUid == user.uid) {
        await Future.wait([
          loadOrders(forceRefresh: true),
          ProductController.load(),
        ]);
      }

      return null;
    } on FirebaseFunctionsException catch (e) {
      final isFunctionUnavailable =
          e.code == 'not-found' ||
          e.code == 'unimplemented' ||
          e.code == 'internal';

      if (!isFunctionUnavailable) {
        if (e.code == 'unauthenticated') {
          return 'Sesi login tidak ditemukan. Silakan login kembali.';
        }

        return e.message ?? 'Gagal membuat pesanan (${e.code}).';
      }

      // Jika Cloud Function belum ter-deploy / tidak terjangkau,
      // lanjut ke runTransaction
    } catch (_) {
      // Lanjut ke runTransaction sebagai fallback
    }

    // 2. Fallback: Transaksi Firestore atomik (runTransaction)
    return _createOrderWithTransaction(
      uid: user.uid,
      items: items,
      shippingCost: shippingCost,
      cleanName: cleanName,
      cleanPhone: cleanPhone,
      cleanAddress: cleanAddress,
      paymentMethod: paymentMethod,
      voucherCodeValue: voucherCodeValue,
    );
  }

  Future<String?> _createOrderWithTransaction({
    required String uid,
    required List<CartItem> items,
    required int shippingCost,
    required String cleanName,
    required String cleanPhone,
    required String cleanAddress,
    required String paymentMethod,
    required String voucherCodeValue,
  }) async {
    final subtotal = items.fold<int>(0, (total, item) => total + item.subtotal);

    if (subtotal <= 0) {
      return 'Total belanja tidak valid.';
    }

    DocumentReference<Map<String, dynamic>>? voucherRef;

    if (voucherCodeValue.isNotEmpty) {
      voucherRef = _db.collection('vouchers').doc(voucherCodeValue);
    }

    final itemRefs =
        <CartItem, DocumentReference<Map<String, dynamic>>>{};

    final requestedQtyByDocId = <String, int>{};

    final docRefById =
        <String, DocumentReference<Map<String, dynamic>>>{};

    final productNameByDocId = <String, String>{};

    try {
      for (final item in items) {
        final ref = await _resolveProductRef(item.product);

        if (ref == null) {
          return 'Produk "${item.product.name}" tidak ditemukan di katalog.';
        }

        itemRefs[item] = ref;
        docRefById[ref.id] = ref;
        productNameByDocId[ref.id] = item.product.name;

        requestedQtyByDocId[ref.id] =
            (requestedQtyByDocId[ref.id] ?? 0) + item.quantity;
      }
    } on FirebaseException catch (e) {
      return 'Gagal memeriksa stok produk (${e.code}).';
    }

    try {
      final orderRef = _db
          .collection('users')
          .doc(uid)
          .collection('orders')
          .doc('SL-${DateTime.now().microsecondsSinceEpoch}');

      await _db.runTransaction((transaction) async {
        final nextStockByDocId = <String, int>{};

        for (final entry in docRefById.entries) {
          final docId = entry.key;
          final ref = entry.value;
          final snap = await transaction.get(ref);

          if (!snap.exists) {
            throw _OrderValidationException(
              'Produk "${productNameByDocId[docId] ?? docId}" sudah tidak tersedia.',
            );
          }

          final data = snap.data() ?? <String, dynamic>{};

          final productName =
              data['name']?.toString() ?? productNameByDocId[docId] ?? 'Produk';

          final hasStock =
              data.containsKey('stock') && data['stock'] != null;

          final currentStock = hasStock ? _toInt(data['stock']) : 20;
          final requestedQty = requestedQtyByDocId[docId] ?? 0;

          if (currentStock <= 0) {
            throw _OrderValidationException('Stok "$productName" sudah habis.');
          }

          if (currentStock < requestedQty) {
            throw _OrderValidationException(
              'Stok "$productName" tidak mencukupi (tersisa $currentStock).',
            );
          }

          nextStockByDocId[docId] = currentStock - requestedQty;
        }

        var appliedDiscount = 0;

        if (voucherRef != null) {
          final voucherSnap = await transaction.get(voucherRef);

          if (!voucherSnap.exists) {
            throw const _OrderValidationException(
              'Kode voucher tidak ditemukan.',
            );
          }

          final voucher = Voucher.fromDoc(voucherSnap);
          final now = DateTime.now();

          final available = voucher.isActive &&
              !now.isBefore(voucher.startAt) &&
              !now.isAfter(voucher.endAt) &&
              voucher.usedCount < voucher.usageLimit;

          if (!available) {
            throw const _OrderValidationException(
              'Voucher tidak aktif, kedaluwarsa, atau kuotanya habis.',
            );
          }

          if (voucher.discountType == 'percentage') {
            appliedDiscount =
                (subtotal * voucher.discountValue / 100).round();

            if (appliedDiscount < 1) appliedDiscount = 1;
          } else if (voucher.discountType == 'fixed') {
            appliedDiscount = voucher.discountValue;
          } else {
            throw const _OrderValidationException(
              'Jenis diskon voucher tidak dikenal.',
            );
          }

          if (appliedDiscount > subtotal) {
            appliedDiscount = subtotal;
          }

          if (appliedDiscount < 1) {
            throw const _OrderValidationException(
              'Nilai diskon tidak valid.',
            );
          }
        }

        final total = subtotal + shippingCost - appliedDiscount;

        final orderData = <String, dynamic>{
          'id': orderRef.id,
          'uid': uid,
          'items': [
            for (final item in items)
              {
                'product': {
                  'id': itemRefs[item]!.id,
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
          'discountAmount': appliedDiscount,
          'total': total,
          'customerName': cleanName,
          'phone': cleanPhone,
          'address': cleanAddress,
          'paymentMethod': paymentMethod,
          'status': 'Diproses',
          'createdAt': FieldValue.serverTimestamp(),
        };

        transaction.set(orderRef, orderData);

        for (final entry in nextStockByDocId.entries) {
          transaction.update(docRefById[entry.key]!, {
            'stock': entry.value,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        if (voucherRef != null) {
          transaction.update(voucherRef, {
            'usedCount': FieldValue.increment(1),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      });

      for (final entry in requestedQtyByDocId.entries) {
        ProductController.adjustLocalStock(
          id: entry.key,
          name: productNameByDocId[entry.key] ?? '',
          delta: -entry.value,
        );
      }

      if (AuthController.currentUid == uid) {
        await Future.wait([
          loadOrders(forceRefresh: true),
          ProductController.load(),
        ]);
      }

      return null;
    } on _OrderValidationException catch (e) {
      return e.message;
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
  // MEMBATALKAN PESANAN & MENGEMBALIKAN STOK OTOMATIS
  // =========================================================

  Future<String?> cancelOrder(Order order) async {
    final user = AuthController.firebaseUser;

    if (user == null) {
      return 'Sesi login tidak ditemukan. Silakan login kembali.';
    }

    if (order.status != 'Diproses') {
      return 'Hanya pesanan berstatus Diproses yang dapat dibatalkan.';
    }

    final orderRef = _db
        .collection('users')
        .doc(user.uid)
        .collection('orders')
        .doc(order.id);

    final restoreQtyByDocId = <String, int>{};

    final docRefById =
        <String, DocumentReference<Map<String, dynamic>>>{};

    final productNameByDocId = <String, String>{};

    try {
      for (final item in order.items) {
        final ref = await _resolveProductRef(item.product);

        if (ref == null) continue;

        docRefById[ref.id] = ref;
        productNameByDocId[ref.id] = item.product.name;

        restoreQtyByDocId[ref.id] =
            (restoreQtyByDocId[ref.id] ?? 0) + item.quantity;
      }

      await _db.runTransaction((transaction) async {
        final orderSnap = await transaction.get(orderRef);

        if (!orderSnap.exists) {
          throw const _OrderValidationException('Pesanan tidak ditemukan.');
        }

        final currentStatus =
            orderSnap.data()?['status']?.toString() ?? 'Diproses';

        if (currentStatus == 'Dibatalkan') {
          throw const _OrderValidationException(
            'Pesanan ini sudah dibatalkan sebelumnya.',
          );
        }

        if (currentStatus != 'Diproses') {
          throw const _OrderValidationException(
            'Pesanan sudah diproses lebih lanjut dan tidak dapat dibatalkan.',
          );
        }

        final restoredStocks = <String, int>{};

        for (final entry in docRefById.entries) {
          final prodSnap = await transaction.get(entry.value);

          if (!prodSnap.exists) continue;

          final data = prodSnap.data() ?? <String, dynamic>{};

          final hasStock =
              data.containsKey('stock') && data['stock'] != null;

          final currentStock = hasStock ? _toInt(data['stock']) : 20;

          restoredStocks[entry.key] =
              currentStock + (restoreQtyByDocId[entry.key] ?? 0);
        }

        transaction.update(orderRef, {
          'status': 'Dibatalkan',
          'cancelledAt': FieldValue.serverTimestamp(),
          'cancelledBy': 'customer',
          'stockRestored': true,
        });

        for (final entry in restoredStocks.entries) {
          transaction.update(docRefById[entry.key]!, {
            'stock': entry.value,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      });

      for (final entry in restoreQtyByDocId.entries) {
        ProductController.adjustLocalStock(
          id: entry.key,
          name: productNameByDocId[entry.key] ?? '',
          delta: entry.value,
        );
      }

      await Future.wait([
        loadOrders(forceRefresh: true),
        ProductController.load(),
      ]);

      return null;
    } on _OrderValidationException catch (e) {
      return e.message;
    } on FirebaseException catch (e) {
      return 'Gagal membatalkan pesanan (${e.code}).';
    } catch (_) {
      return 'Terjadi kesalahan saat membatalkan pesanan.';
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
          id: productData['id']?.toString() ?? '',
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