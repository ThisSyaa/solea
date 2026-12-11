
import 'package:flutter_test/flutter_test.dart';

import 'package:solea/core/app_helpers.dart';
import 'package:solea/models/cart_item.dart';
import 'package:solea/models/product.dart';

void main() {
  test('Perhitungan subtotal item keranjang valid', () {
    const product = Product(
      id: 'solea-runner-01',
      name: 'SOLEA Runner 01',
      category: 'Running',
      price: 750000,
      imageUrl: '',
      rating: 4.8,
      description: 'Sneakers ringan untuk aktivitas harian.',
      sizes: [40, 41, 42, 43],
    );

    final item = CartItem(
      product: product,
      size: 42,
      quantity: 2,
    );

    expect(item.subtotal, 1500000);
  });

  test('Format Rupiah valid', () {
    expect(
      formatRupiah(1500000),
      contains('1.500.000'),
    );
  });

  test('Format tanggal valid', () {
    final date = DateTime(2026, 12, 11);

    expect(
      formatDate(date),
      '11 Des 2026',
    );
  });
}
