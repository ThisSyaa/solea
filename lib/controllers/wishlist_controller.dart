import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'auth_controller.dart';
import 'product_controller.dart';
import '../models/product.dart';

class WishlistController extends ChangeNotifier {
  WishlistController._();

  static final WishlistController instance =
      WishlistController._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final Set<String> _productKeys = <String>{};

  String _keyFor(Product product) =>
      product.id.isNotEmpty ? product.id : product.name;

  String? _loadedUid;
  String? _lastError;

  bool _isLoading = false;
  bool _hasLoaded = false;
  int _generation = 0;

  Future<void> _pendingWrite = Future<void>.value();

  bool contains(Product product) {
    if (product.id.isNotEmpty && _productKeys.contains(product.id)) {
      return true;
    }
    return _productKeys.contains(product.name);
  }

  int get count => products.length;

  bool get isLoading => _isLoading;

  String? get lastError => _lastError;

  List<Product> get products => ProductController.products
      .where(contains)
      .toList(growable: false);

  // =========================================================
  // LOAD WISHLIST DARI FIRESTORE
  // =========================================================

  Future<void> loadFromFirebase({
    bool forceRefresh = false,
  }) async {
    final user = AuthController.firebaseUser;

    if (user == null || !AuthController.isVerified(user)) {
      resetForSignedOut();

      if (user != null && !AuthController.isVerified(user)) {
        _lastError = 'Verifikasi email terlebih dahulu.';
        notifyListeners();
      }

      return;
    }

    if (_isLoading) return;

    if (!forceRefresh &&
        _hasLoaded &&
        _loadedUid == user.uid) {
      return;
    }

    if (_loadedUid != user.uid) {
      _generation++;
      _productKeys.clear();
      _hasLoaded = false;
    }

    _loadedUid = user.uid;
    final loadGeneration = _generation;

    _isLoading = true;
    _lastError = null;
    notifyListeners();

    try {
      final snapshot = await _db
          .collection('users')
          .doc(user.uid)
          .collection('wishlist')
          .doc('state')
          .get();

      if (_generation != loadGeneration ||
          AuthController.currentUid != user.uid) {
        return;
      }

      final data = snapshot.data();
      final rawIds = data?['productIds'];
      final rawNames = data?['productNames'];

      final restoredKeys = <String>{};
      var needsIdMigration = false;

      if (rawIds is List) {
        for (final rawId in rawIds) {
          if (rawId is! String || rawId.isEmpty) continue;
          final matched = ProductController.findProduct(id: rawId);
          if (matched != null) {
            restoredKeys.add(_keyFor(matched));
          }
        }
      }

      if (rawNames is List) {
        for (final rawName in rawNames) {
          if (rawName is! String || rawName.isEmpty) continue;
          final matched = ProductController.findProduct(name: rawName);
          if (matched != null) {
            restoredKeys.add(_keyFor(matched));
            if (matched.id.isNotEmpty) {
              needsIdMigration = true;
            }
          }
        }
      }

      if (_generation != loadGeneration ||
          AuthController.currentUid != user.uid) {
        return;
      }

      _productKeys
        ..clear()
        ..addAll(restoredKeys);

      _hasLoaded = true;
      _lastError = null;

      if (needsIdMigration && _productKeys.isNotEmpty) {
        _scheduleSave();
      }
    } on FirebaseException catch (e) {
      if (_generation != loadGeneration) return;

      _hasLoaded = false;

      if (e.code == 'permission-denied') {
        _lastError =
            'Akses wishlist ditolak Firestore Rules.';
      } else {
        _lastError = 'Gagal memuat wishlist (${e.code}).';
      }
    } catch (_) {
      if (_generation != loadGeneration) return;

      _hasLoaded = false;
      _lastError = 'Terjadi kesalahan saat memuat wishlist.';
    } finally {
      if (_generation == loadGeneration) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  // =========================================================
  // TOGGLE PRODUCT
  // =========================================================

  void toggle(Product product) {
    final key = _keyFor(product);
    if (contains(product)) {
      _productKeys.remove(product.id);
      _productKeys.remove(product.name);
    } else {
      _productKeys.add(key);
    }

    _changed();
  }

  // =========================================================
  // STATE CHANGE + AUTO SAVE
  // =========================================================

  void _changed() {
    notifyListeners();
    _scheduleSave();
  }

  void _scheduleSave() {
    final user = AuthController.firebaseUser;
    final uid = _loadedUid;

    if (user == null ||
        !AuthController.isVerified(user) ||
        uid == null ||
        uid != user.uid ||
        !_hasLoaded) {
      return;
    }

    final generation = _generation;
    final currentProducts = products;
    final productIds = currentProducts
        .map((p) => _keyFor(p))
        .where((k) => k.isNotEmpty)
        .toList()
      ..sort();
    final productNames = currentProducts
        .map((p) => p.name)
        .where((n) => n.isNotEmpty)
        .toList()
      ..sort();

    _pendingWrite = _pendingWrite.then((_) async {
      if (_generation != generation ||
          _loadedUid != uid ||
          AuthController.currentUid != uid) {
        return;
      }

      try {
        await _db
            .collection('users')
            .doc(uid)
            .collection('wishlist')
            .doc('state')
            .set({
          'uid': uid,
          'productIds': productIds,
          'productNames': productNames,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } on FirebaseException catch (e) {
        if (_generation == generation &&
            _loadedUid == uid) {
          _lastError = 'Gagal menyimpan wishlist (${e.code}).';
          notifyListeners();
        }
      } catch (_) {
        if (_generation == generation &&
            _loadedUid == uid) {
          _lastError = 'Gagal menyimpan wishlist.';
          notifyListeners();
        }
      }
    });
  }

  // =========================================================
  // RESET STATE SAAT LOGOUT / GANTI AKUN
  // =========================================================

  void resetForSignedOut() {
    _generation++;

    _productKeys.clear();
    _loadedUid = null;
    _lastError = null;
    _isLoading = false;
    _hasLoaded = false;

    notifyListeners();
  }
}