import 'package:flutter/material.dart';

import '../../models/admin_models.dart';
import 'admin_theme.dart';

/// Satu pelanggan beserta pesanan miliknya (terbaru dulu).
class CustomerRow {
  final AdminCustomer customer;
  final List<AdminOrder> orders;

  const CustomerRow(this.customer, this.orders);

  int get orderCount => orders.length;

  /// Total belanja (pesanan yang dibatalkan tidak dihitung).
  int get spent => orders
      .where((o) => o.status != 'Dibatalkan')
      .fold<int>(0, (s, o) => s + o.total);

  int get validOrderCount =>
      orders.where((o) => o.status != 'Dibatalkan').length;

  int get averageOrder => validOrderCount == 0 ? 0 : spent ~/ validOrderCount;

  DateTime? get lastOrderAt => orders.isEmpty ? null : orders.first.createdAt;

  /// Jumlah pasang sepatu yang pernah dibeli.
  int get pairs => orders.fold<int>(
        0,
        (s, o) => s + o.items.fold<int>(0, (q, i) => q + i.quantity),
      );
}

List<CustomerRow> buildCustomerRows(
  List<AdminCustomer> customers,
  List<AdminOrder> orders,
) {
  final byUid = <String, List<AdminOrder>>{};
  for (final o in orders) {
    byUid.putIfAbsent(o.uid, () => <AdminOrder>[]).add(o);
  }
  for (final list in byUid.values) {
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  final seen = <String>{};
  final rows = <CustomerRow>[];

  for (final c in customers) {
    seen.add(c.uid);
    rows.add(CustomerRow(c, byUid[c.uid] ?? const <AdminOrder>[]));
  }

  byUid.forEach((uid, list) {
    if (uid.isEmpty || seen.contains(uid)) return;
    final latest = list.first;
    rows.add(
      CustomerRow(
        AdminCustomer(
          uid: uid,
          name: latest.customerName,
          phone: latest.phone,
          address: latest.address,
          createdAt: list.last.createdAt,
          fromOrdersOnly: true,
        ),
        list,
      ),
    );
  });

  return rows;
}

class CustomerAvatar extends StatelessWidget {
  final String initial;
  final double size;

  const CustomerAvatar({super.key, required this.initial, this.size = 42});

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: p.accentMedium,
      child: Text(
        initial,
        style: TextStyle(
          color: p.accent,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.4,
        ),
      ),
    );
  }
}