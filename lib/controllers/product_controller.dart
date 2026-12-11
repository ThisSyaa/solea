import 'dart:convert';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../models/product.dart';
import '../services/product_service.dart';

class ProductController {
  static const categories = [
    'Semua',
    'Running',
    'Lifestyle',
    'Basketball',
    'Casual',
    'Outdoor',
    'Training',
  ];

  static List<Product> products = _fallbackProducts;

  static bool loadedFromApi = false;

  static Future<void> load() async {
    final fromDb = await _loadFromFirestore();
    if (fromDb.isNotEmpty) {
      products = fromDb;
      loadedFromApi = true;
      return;
    }

    try {
      final raw = await rootBundle.loadString('assets/data/products.json');
      final list = (jsonDecode(raw) as List)
          .map((e) => Product.fromJson(e as Map<String, dynamic>))
          .toList();
      if (list.isNotEmpty) {
        products = list;
        loadedFromApi = true;
        return;
      }
    } catch (_) {
      // File katalog belum ada / rusak -> lanjut ke DummyJSON.
    }

    try {
      final result = await ProductService().fetchProducts();
      if (result.isNotEmpty) {
        products = result;
        loadedFromApi = true;
      }
    } catch (_) {
      products = _fallbackProducts;
      loadedFromApi = false;
    }
  }

  static Future<List<Product>> _loadFromFirestore() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('products')
          .get()
          .timeout(const Duration(seconds: 6));

      int order(Map<String, dynamic> d) =>
          (d['sortIndex'] as num?)?.toInt() ?? 1 << 30;

      final entries = snap.docs
          .map((d) => MapEntry(d.id, d.data()))
          .where((e) => (e.value['name']?.toString() ?? '').trim().isNotEmpty)
          .toList()
        ..sort((a, b) {
          final byOrder = order(a.value).compareTo(order(b.value));
          if (byOrder != 0) return byOrder;
          return a.value['name']
              .toString()
              .toLowerCase()
              .compareTo(b.value['name'].toString().toLowerCase());
        });

      return entries
          .map((e) => Product.fromFirestore(e.value, id: e.key))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static List<Product> byCategory(String category) {
    if (category == 'Semua') return products;
    return products.where((p) => p.category == category).toList();
  }

  static Product? findProduct({String id = '', String name = ''}) {
    if (id.isNotEmpty) {
      for (final p in products) {
        if (p.id == id) return p;
      }
    }
    if (name.isNotEmpty) {
      for (final p in products) {
        if (p.name == name) return p;
      }
    }
    return null;
  }

  static int availableStockFor(Product product) {
    final latest = findProduct(id: product.id, name: product.name);
    return latest?.stock ?? product.stock;
  }

  /// Menyesuaikan stok di memori lokal agar tampilan langsung sinkron
  /// setelah transaksi checkout atau pembatalan berhasil.
  static void adjustLocalStock({
    String id = '',
    String name = '',
    required int delta,
  }) {
    final updated = <Product>[];
    var changed = false;

    for (final p in products) {
      final matchesById = id.isNotEmpty && p.id == id;
      final matchesByName = name.isNotEmpty && p.name == name;
      if (matchesById || matchesByName) {
        changed = true;
        updated.add(p.copyWith(stock: math.max(0, p.stock + delta)));
      } else {
        updated.add(p);
      }
    }

    if (changed) {
      products = updated;
    }
  }

  static const _fallbackProducts = <Product>[
    Product(
      name: 'Air Runner Pro',
      category: 'Running',
      price: 1299000,
      stock: 20,
      rating: 4.9,
      imageUrl:
          'https://images.unsplash.com/photo-1542291026-7eec264c27ff?auto=format&fit=crop&w=900&q=85',
      description:
          'Sneakers ringan untuk aktivitas harian dan lari ringan dengan bantalan nyaman.',
    ),
    Product(
      name: 'Street Classic',
      category: 'Lifestyle',
      price: 899000,
      stock: 20,
      rating: 4.8,
      imageUrl:
          'https://images.unsplash.com/photo-1549298916-b41d501d3772?auto=format&fit=crop&w=900&q=85',
      description:
          'Gaya klasik yang gampang dipadukan dengan outfit casual maupun streetwear.',
    ),
    Product(
      name: 'Court Vision',
      category: 'Basketball',
      price: 1049000,
      stock: 20,
      rating: 4.7,
      imageUrl:
          'https://images.unsplash.com/photo-1552346154-21d32810aba3?auto=format&fit=crop&w=900&q=85',
      description:
          'Midsole responsif dan upper yang stabil untuk permainan dan aktivitas indoor.',
    ),
    Product(
      name: 'Urban White',
      category: 'Casual',
      price: 749000,
      stock: 20,
      rating: 4.8,
      imageUrl:
          'https://images.unsplash.com/photo-1525966222134-fcfa99b8ae77?auto=format&fit=crop&w=900&q=85',
      description:
          'Sneaker putih clean untuk gaya minimalis sehari-hari.',
    ),
    Product(
      name: 'Trail Max',
      category: 'Outdoor',
      price: 1499000,
      stock: 20,
      rating: 4.9,
      imageUrl:
          'https://images.unsplash.com/photo-1518002171953-a080ee817e1f?auto=format&fit=crop&w=900&q=85',
      description:
          'Outsole bergrip untuk jalan outdoor dan medan yang lebih menantang.',
    ),
    Product(
      name: 'Daily Flex',
      category: 'Training',
      price: 999000,
      stock: 20,
      rating: 4.6,
      imageUrl:
          'https://images.unsplash.com/photo-1520256862855-398228c41684?auto=format&fit=crop&w=900&q=85',
      description:
          'Sepatu training fleksibel untuk gym, workout, dan aktivitas ringan.',
    ),
    Product(
      name: 'Daily Flex 2',
      category: 'Training',
      price: 1059000,
      stock: 20,
      rating: 4.7,
      imageUrl:
          'https://images.unsplash.com/photo-1554138390-1f2c0d18b3b1?auto=format&fit=crop&w=900&q=85',
      description:
          'Versi terbaru Daily Flex dengan feel lebih empuk dan stabil.',
    ),
    Product(
      name: 'Daily Flex 3',
      category: 'Training',
      price: 1129000,
      stock: 20,
      rating: 4.8,
      imageUrl:
          'https://images.unsplash.com/photo-1543163521-1bf539c55dd2?auto=format&fit=crop&w=900&q=85',
      description:
          'Model training modern dengan upper breathable dan fit nyaman.',
    ),
  ];
}