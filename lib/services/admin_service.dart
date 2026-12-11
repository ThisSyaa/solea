import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../controllers/product_controller.dart';
import '../models/admin_models.dart';
import '../models/product.dart';

class AdminService {
  AdminService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Admin = punya dokumen di koleksi `admins` dengan ID = UID.
  static Future<bool> isAdmin() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return false;
    try {
      final doc = await _db.collection('admins').doc(uid).get();
      return doc.exists;
    } catch (_) {
      return false;
    }
  }

  // ---------- PESANAN ----------
  static Stream<List<AdminOrder>> ordersStream() {
    return _db.collectionGroup('orders').snapshots().map((snap) {
      final list = snap.docs.map(AdminOrder.fromDoc).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  static Future<void> updateOrderStatus(AdminOrder order, String status) async {
    final willCancel = status == 'Dibatalkan';
    final wasCancelled = order.status == 'Dibatalkan';

    // Jika tidak melibatkan transisi ke/dari status Dibatalkan, cukup update status.
    if (!willCancel && !wasCancelled) {
      await order.ref.update({
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return;
    }

    // Petakan referensi dokumen produk & akumulasi kuantitas per dokumen.
    final qtyByDocId = <String, int>{};
    final docRefById = <String, DocumentReference<Map<String, dynamic>>>{};

    for (final item in order.items) {
      DocumentReference<Map<String, dynamic>>? ref;
      if (item.productId.isNotEmpty) {
        ref = _db.collection('products').doc(item.productId);
      } else if (item.name.trim().isNotEmpty && item.name != '-') {
        final q = await _db
            .collection('products')
            .where('name', isEqualTo: item.name.trim())
            .limit(1)
            .get();
        if (q.docs.isNotEmpty) {
          ref = q.docs.first.reference;
        }
      }
      if (ref == null) continue;
      docRefById[ref.id] = ref;
      qtyByDocId[ref.id] = (qtyByDocId[ref.id] ?? 0) + item.quantity;
    }

    await _db.runTransaction((transaction) async {
      final orderSnap = await transaction.get(order.ref);
      if (!orderSnap.exists) {
        throw StateError('Dokumen pesanan tidak ditemukan.');
      }

      final currentStatus =
          orderSnap.data()?['status']?.toString() ?? 'Diproses';

      if (currentStatus == status) return;

      final enteringCancelled =
          currentStatus != 'Dibatalkan' && status == 'Dibatalkan';
      final leavingCancelled =
          currentStatus == 'Dibatalkan' && status != 'Dibatalkan';

      final nextStocks = <String, int>{};

      if (enteringCancelled || leavingCancelled) {
        for (final entry in docRefById.entries) {
          final prodSnap = await transaction.get(entry.value);
          if (!prodSnap.exists) continue;
          final data = prodSnap.data() ?? <String, dynamic>{};
          final hasStock = data.containsKey('stock') && data['stock'] != null;
          final currentStock = hasStock
              ? (data['stock'] is num
                  ? (data['stock'] as num).toInt()
                  : (int.tryParse('${data['stock']}') ?? 20))
              : 20;
          final qty = qtyByDocId[entry.key] ?? 0;

          if (enteringCancelled) {
            nextStocks[entry.key] = currentStock + qty;
          } else {
            if (currentStock < qty) {
              throw StateError(
                'Stok produk "${data['name'] ?? entry.key}" tidak cukup untuk mengaktifkan ulang pesanan.',
              );
            }
            nextStocks[entry.key] = currentStock - qty;
          }
        }
      }

      transaction.update(order.ref, {
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
        if (enteringCancelled) ...{
          'cancelledAt': FieldValue.serverTimestamp(),
          'cancelledBy': 'admin',
          'stockRestored': true,
        },
        if (leavingCancelled) 'stockRestored': false,
      });

      for (final entry in nextStocks.entries) {
        transaction.update(docRefById[entry.key]!, {
          'stock': entry.value,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });

    _refreshStore();
  }

  // ---------- CUSTOMER ----------
  static Stream<List<AdminCustomer>> customersStream() {
    return _db.collection('users').snapshots().map(
          (snap) => snap.docs.map(AdminCustomer.fromDoc).toList(),
        );
  }

  static Future<List<Map<String, String>>> customerAddresses(String uid) async {
    final snap =
        await _db.collection('users').doc(uid).collection('addresses').get();
    return snap.docs.map((d) {
      final m = d.data();
      return <String, String>{
        'id': d.id,
        'name': m['name']?.toString() ?? '',
        'phone': m['phone']?.toString() ?? '',
        'address': m['address']?.toString() ?? '',
      };
    }).toList();
  }

  // ---------- PRODUK ----------

  static Stream<List<AdminProduct>> productsStream() {
    return _db.collection('products').snapshots().map((snap) {
      final list = snap.docs.map(AdminProduct.fromDoc).toList();
      list.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return list;
    });
  }

  static Future<void> saveProduct(AdminProduct p) async {
    final col = _db.collection('products');
    if (p.id.isEmpty) {
      await col.add({
        ...p.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } else {
      await col.doc(p.id).set(p.toMap(), SetOptions(merge: true));
    }
    _refreshStore();
  }

  static Future<void> deleteProduct(String id) async {
    await _db.collection('products').doc(id).delete();
    _refreshStore();
  }

  static Future<int> importFromDummyJson() async {
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://dummyjson.com',
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 8),
      ),
    );

    final responses = await Future.wait([
      dio.get('/products/category/mens-shoes'),
      dio.get('/products/category/womens-shoes'),
    ]);

    final raws = responses
        .expand(
          (r) => (r.data['products'] as List)
              .cast<Map<String, dynamic>>(),
        )
        .toList();

    final batch = _db.batch();
    for (final raw in raws) {
      final p = Product.fromDummyJson(raw);
      final stock = (raw['stock'] as num?)?.toInt() ?? 20;
      batch.set(_db.collection('products').doc(_slug(p.name)), {
        'name': p.name,
        'category': p.category,
        'price': p.price,
        'stock': stock,
        'imageUrl': p.imageUrl,
        'images': p.images,
        'description': p.description,
        'sizes': p.sizes,
        'rating': p.rating,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
    _refreshStore();
    return raws.length;
  }

  static Future<int> importStoreCatalog(List<Product> products) async {
    const chunk = 400; // batas Firestore: 500 operasi per batch
    for (var start = 0; start < products.length; start += chunk) {
      final end =
          start + chunk < products.length ? start + chunk : products.length;
      final batch = _db.batch();
      for (var i = start; i < end; i++) {
        final p = products[i];
        batch.set(_db.collection('products').doc(_slug(p.name)), {
          'name': p.name,
          'category': p.category,
          'price': p.price,
          'stock': 20,
          'imageUrl': p.imageUrl,
          'images': p.images,
          'description': p.description,
          'sizes': p.sizes,
          'rating': p.rating,
          'sortIndex': i,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      await batch.commit();
    }
    _refreshStore();
    return products.length;
  }

  static void _refreshStore() {
    unawaited(ProductController.load());
  }

  static String _slug(String s) {
    final slug = s
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return slug.isEmpty
        ? 'produk-${DateTime.now().microsecondsSinceEpoch}'
        : slug;
  }
}