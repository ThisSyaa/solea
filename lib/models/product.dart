// ============================================================
// PRODUCT DATA
// ============================================================

class Product {
  final String id;
  final String name;
  final String category;
  final int price;
  final int stock;
  final String imageUrl;
  final double rating;
  final String description;
  final List<int> sizes;
  final List<String> images; // gambar tambahan untuk halaman detail

  const Product({
    this.id = '',
    required this.name,
    required this.category,
    required this.price,
    this.stock = 20,
    required this.imageUrl,
    required this.rating,
    this.description =
        'Sepatu nyaman dengan desain modern untuk menemani aktivitas sehari-hari.',
    this.sizes = const [39, 40, 41, 42, 43],
    this.images = const [],
  });

  bool get isOutOfStock => stock <= 0;
  bool get isLowStock => stock > 0 && stock <= 5;

  Product copyWith({
    String? id,
    String? name,
    String? category,
    int? price,
    int? stock,
    String? imageUrl,
    double? rating,
    String? description,
    List<int>? sizes,
    List<String>? images,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      imageUrl: imageUrl ?? this.imageUrl,
      rating: rating ?? this.rating,
      description: description ?? this.description,
      sizes: sizes ?? this.sizes,
      images: images ?? this.images,
    );
  }

  /// Mengubah satu item dari assets/data/products.json menjadi Product.
  factory Product.fromJson(Map<String, dynamic> json) {
    final sizes = ((json['sizes'] as List?) ?? const [])
        .map((e) => (e as num).toInt())
        .toList();

    return Product(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String,
      category: json['category'] as String,
      price: (json['price'] as num).toInt(),
      stock: json['stock'] is num ? (json['stock'] as num).toInt() : 20,
      imageUrl: json['imageUrl'] as String,
      rating: (json['rating'] as num).toDouble(),
      description: (json['description'] as String?) ??
          'Sepatu nyaman dengan desain modern untuk menemani aktivitas sehari-hari.',
      sizes: sizes.isEmpty ? const [39, 40, 41, 42, 43] : sizes,
      images: ((json['images'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }

  /// Mengubah dokumen koleksi `products` di Firestore menjadi Product.
  factory Product.fromFirestore(Map<String, dynamic> d, {String id = ''}) {
    int toInt(Object? v) =>
        v is num ? v.toInt() : (int.tryParse('${v ?? ''}') ?? 0);

    final sizes = ((d['sizes'] as List?) ?? const [])
        .whereType<num>()
        .map((e) => e.toInt())
        .toList();
    final desc = d['description']?.toString().trim() ?? '';
    final hasStock = d.containsKey('stock') && d['stock'] != null;

    return Product(
      id: id.isNotEmpty ? id : (d['id']?.toString() ?? ''),
      name: d['name']?.toString() ?? '',
      category: d['category']?.toString() ?? '',
      price: toInt(d['price']),
      stock: hasStock ? toInt(d['stock']) : 20,
      imageUrl: d['imageUrl']?.toString() ?? '',
      rating: d['rating'] is num ? (d['rating'] as num).toDouble() : 0,
      description: desc.isEmpty
          ? 'Sepatu nyaman dengan desain modern untuk menemani aktivitas sehari-hari.'
          : desc,
      sizes: sizes.isEmpty ? const [39, 40, 41, 42, 43] : sizes,
      images: ((d['images'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }

  /// Mengubah JSON dari DummyJSON (https://dummyjson.com) menjadi Product.
  factory Product.fromDummyJson(Map<String, dynamic> json) {
    final title = (json['title'] ?? 'Sepatu') as String;
    final thumbnail = (json['thumbnail'] ?? '') as String;
    final imageList = ((json['images'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();

    return Product(
      id: json['id']?.toString() ?? '',
      name: title,
      category: _guessCategory(title),
      price: (((json['price'] as num?) ?? 0) * _usdToIdr).round(),
      stock: (json['stock'] as num?)?.toInt() ?? 20,
      imageUrl: thumbnail.isNotEmpty
          ? thumbnail
          : (imageList.isNotEmpty ? imageList.first : ''),
      rating: ((json['rating'] as num?) ?? 0).toDouble(),
      description: (json['description'] ??
              'Sepatu nyaman dengan desain modern untuk menemani aktivitas sehari-hari.')
          as String,
      images: imageList,
    );
  }

  static const int _usdToIdr = 16000;

  static String _guessCategory(String title) {
    final t = title.toLowerCase();
    if (t.contains('run') || t.contains('sport')) return 'Running';
    if (t.contains('basket') || t.contains('jordan')) return 'Basketball';
    if (t.contains('trail') || t.contains('boot') || t.contains('cleat')) {
      return 'Outdoor';
    }
    if (t.contains('train') || t.contains('gym')) return 'Training';
    if (t.contains('slipper') || t.contains('sandal') || t.contains('white')) {
      return 'Casual';
    }
    return 'Lifestyle';
  }
}