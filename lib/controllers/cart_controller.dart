import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'auth_controller.dart';
import 'product_controller.dart';
import '../models/cart_item.dart';
import '../models/product.dart';

class CartController extends ChangeNotifier {
  CartController._();

  static final CartController instance = CartController._();

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final List<CartItem> _items = [];
  final Set<String> _selectedKeys = <String>{};

  String _itemKey(CartItem item) {
    final productKey =
        item.product.id.isNotEmpty ? item.product.id : item.product.name;
    return '$productKey::${item.size}';
  }

  String? _loadedUid;
  String? _lastError;

  bool _isLoading = false;
  bool _hasLoaded = false;
  int _generation = 0;

  Future<void> _pendingWrite = Future<void>.value();

  List<CartItem> get items => List<CartItem>.unmodifiable(_items);

  int get totalItems =>
      _items.fold<int>(0, (runningTotal, item) {
        return runningTotal + item.quantity;
      });

  int get subtotal =>
      _items.fold<int>(0, (runningTotal, item) {
        return runningTotal + item.subtotal;
      });

  bool _isSameProduct(Product a, Product b) {
    if (a.id.isNotEmpty && b.id.isNotEmpty) {
      return a.id == b.id;
    }
    return a.name == b.name;
  }

  /// Total kuantitas untuk produk yang sama di seluruh ukuran dalam keranjang.
  int totalQuantityForProduct(Product product) {
    return _items
        .where((item) => _isSameProduct(item.product, product))
        .fold<int>(0, (total, item) => total + item.quantity);
  }

  /// Stok terkini dari katalog aktif (fallback ke stok pada object Product).
  int availableStockFor(Product product) {
    return ProductController.availableStockFor(product);
  }

  bool isItemPurchasable(CartItem item) {
    final stock = availableStockFor(item.product);
    return stock > 0 &&
        item.quantity >= 1 &&
        totalQuantityForProduct(item.product) <= stock;
  }

  bool isSelected(CartItem item) =>
      _selectedKeys.contains(_itemKey(item)) && isItemPurchasable(item);

  List<CartItem> get selectedItems =>
      List<CartItem>.unmodifiable(_items.where(isSelected));

  int get selectedTotalItems =>
      selectedItems.fold<int>(0, (runningTotal, item) {
        return runningTotal + item.quantity;
      });

  int get selectedSubtotal =>
      selectedItems.fold<int>(0, (runningTotal, item) {
        return runningTotal + item.subtotal;
      });

  bool get isAllSelected {
    final purchasable = _items.where(isItemPurchasable).toList();
    return purchasable.isNotEmpty && purchasable.every(isSelected);
  }

  void toggleSelected(CartItem item) {
    if (!isItemPurchasable(item)) return;
    final key = _itemKey(item);
    if (_selectedKeys.contains(key)) {
      _selectedKeys.remove(key);
    } else {
      _selectedKeys.add(key);
    }
    notifyListeners();
  }

  void toggleSelectAll(bool selectAll) {
    if (selectAll) {
      _selectedKeys
        ..clear()
        ..addAll(_items.where(isItemPurchasable).map(_itemKey));
    } else {
      _selectedKeys.clear();
    }
    notifyListeners();
  }

  bool get isLoading => _isLoading;

  String? get lastError => _lastError;

  bool contains(Product product, int size) {
    return _items.any(
      (item) =>
          _isSameProduct(item.product, product) &&
          item.size == size,
    );
  }

  // =========================================================
  // LOAD CART DARI FIRESTORE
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
      _items.clear();
      _selectedKeys.clear();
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
          .collection('cart')
          .doc('state')
          .get();

      if (_generation != loadGeneration ||
          AuthController.currentUid != user.uid) {
        return;
      }

      final restoredItems = <CartItem>[];
      final data = snapshot.data();
      final rawItems = data?['items'];
      var needsIdMigration = false;

      if (rawItems is List) {
        for (final rawItem in rawItems) {
          if (rawItem is! Map) continue;

          final itemData =
              Map<String, dynamic>.from(rawItem);

          final productId = itemData['productId']?.toString() ?? '';
          final productName = itemData['productName']?.toString() ?? '';

          if (productId.isEmpty && productName.isEmpty) continue;

          final matchedProduct = ProductController.findProduct(
            id: productId,
            name: productName,
          );

          if (matchedProduct == null) continue;

          if (productId.isEmpty && matchedProduct.id.isNotEmpty) {
            needsIdMigration = true;
          }

          final size = _toInt(itemData['size']);
          final quantity = _toInt(itemData['quantity']);

          if (!matchedProduct.sizes.contains(size) ||
              quantity < 1) {
            continue;
          }

          final existingIndex = restoredItems.indexWhere(
            (item) =>
                _isSameProduct(item.product, matchedProduct) &&
                item.size == size,
          );

          if (existingIndex == -1) {
            restoredItems.add(
              CartItem(
                product: matchedProduct,
                size: size,
                quantity: quantity,
              ),
            );
          } else {
            restoredItems[existingIndex].quantity += quantity;
          }
        }
      }

      if (_generation != loadGeneration ||
          AuthController.currentUid != user.uid) {
        return;
      }

      _items
        ..clear()
        ..addAll(restoredItems);
      _selectedKeys
        ..clear()
        ..addAll(_items.where(isItemPurchasable).map(_itemKey));

      _hasLoaded = true;
      _lastError = null;

      if (needsIdMigration && _items.isNotEmpty) {
        _scheduleSave();
      }
    } on FirebaseException catch (e) {
      if (_generation != loadGeneration) return;

      _hasLoaded = false;

      if (e.code == 'permission-denied') {
        _lastError =
            'Akses keranjang ditolak Firestore Rules.';
      } else {
        _lastError =
            'Gagal memuat keranjang (${e.code}).';
      }
    } catch (_) {
      if (_generation != loadGeneration) return;

      _hasLoaded = false;
      _lastError = 'Terjadi kesalahan saat memuat keranjang.';
    } finally {
      if (_generation == loadGeneration) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  // =========================================================
  // ADD ITEM
  // =========================================================

  /// Mengembalikan `null` jika berhasil, atau pesan error jika stok tidak cukup.
  String? add(Product product, int size, [int quantity = 1]) {
    if (quantity < 1 || !product.sizes.contains(size)) {
      return 'Ukuran atau jumlah produk tidak valid.';
    }

    final stock = availableStockFor(product);
    if (stock <= 0) {
      return 'Stok ${product.name} sudah habis.';
    }

    final currentInCart = totalQuantityForProduct(product);
    if (currentInCart + quantity > stock) {
      final remaining = stock - currentInCart;
      if (remaining <= 0) {
        return 'Jumlah di keranjang sudah mencapai batas stok ($stock).';
      }
      return 'Stok ${product.name} tersisa $stock (maksimal tambah $remaining lagi).';
    }

    final latestProduct =
        ProductController.findProduct(id: product.id, name: product.name) ??
            product;

    final index = _items.indexWhere(
      (item) =>
          _isSameProduct(item.product, latestProduct) &&
          item.size == size,
    );

    if (index == -1) {
      final newItem = CartItem(
        product: latestProduct,
        size: size,
        quantity: quantity,
      );
      _items.add(newItem);
      _selectedKeys.add(_itemKey(newItem));
    } else {
      _items[index].quantity += quantity;
      _selectedKeys.add(_itemKey(_items[index]));
    }

    _changed();
    return null;
  }

  // =========================================================
  // INCREMENT
  // =========================================================

  /// Mengembalikan `true` jika berhasil ditambah, `false` jika sudah batas stok.
  bool increment(CartItem item) {
    if (!_items.contains(item)) return false;

    final stock = availableStockFor(item.product);
    if (totalQuantityForProduct(item.product) >= stock) {
      return false;
    }

    item.quantity++;
    if (isItemPurchasable(item)) {
      _selectedKeys.add(_itemKey(item));
    }
    _changed();
    return true;
  }

  // =========================================================
  // DECREMENT
  // =========================================================

  void decrement(CartItem item) {
    if (!_items.contains(item)) return;

    if (item.quantity <= 1) {
      _items.remove(item);
      _selectedKeys.remove(_itemKey(item));
    } else {
      item.quantity--;
      if (isItemPurchasable(item)) {
        _selectedKeys.add(_itemKey(item));
      }
    }

    _changed();
  }

  // =========================================================
  // REMOVE ITEM
  // =========================================================

  void remove(CartItem item) {
    final removed = _items.remove(item);

    if (removed) {
      _selectedKeys.remove(_itemKey(item));
      _changed();
    }
  }

  // =========================================================
  // SNAPSHOT
  // =========================================================

  List<CartItem> snapshot() {
    return _items
        .map(
          (item) => CartItem(
            product: item.product,
            size: item.size,
            quantity: item.quantity,
          ),
        )
        .toList();
  }

  List<CartItem> selectedSnapshot() {
    return _items
        .where(isSelected)
        .map(
          (item) => CartItem(
            product: item.product,
            size: item.size,
            quantity: item.quantity,
          ),
        )
        .toList();
  }

  void removeSelected() {
    final before = _items.length;
    _items.removeWhere(isSelected);
    _selectedKeys.clear();
    if (_items.length != before) {
      _changed();
    }
  }

  // =========================================================
  // CLEAR CART
  // =========================================================

  void clear() {
    if (_items.isEmpty) return;

    _items.clear();
    _selectedKeys.clear();
    _changed();
  }

  // =========================================================
  // LOCAL STATE CHANGE + AUTO SAVE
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

    final payload = _items
        .map(
          (item) => <String, dynamic>{
            if (item.product.id.isNotEmpty) 'productId': item.product.id,
            'productName': item.product.name,
            'size': item.size,
            'quantity': item.quantity,
          },
        )
        .toList();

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
            .collection('cart')
            .doc('state')
            .set({
          'uid': uid,
          'items': payload,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } on FirebaseException catch (e) {
        if (_generation == generation &&
            _loadedUid == uid) {
          _lastError = 'Gagal menyimpan keranjang (${e.code}).';
          notifyListeners();
        }
      } catch (_) {
        if (_generation == generation &&
            _loadedUid == uid) {
          _lastError = 'Gagal menyimpan keranjang.';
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

    _items.clear();
    _selectedKeys.clear();
    _loadedUid = null;
    _lastError = null;
    _isLoading = false;
    _hasLoaded = false;

    notifyListeners();
  }

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}