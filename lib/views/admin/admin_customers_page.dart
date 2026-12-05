import 'package:flutter/material.dart';

import '../../models/admin_models.dart';
import 'admin_customer_data.dart';
import 'admin_customer_detail.dart';
import 'admin_theme.dart';
import 'admin_widgets.dart';

enum _Sort { newest, spent, name }

const _sortLabels = {
  _Sort.newest: 'Terbaru bergabung',
  _Sort.spent: 'Belanja terbanyak',
  _Sort.name: 'Nama A–Z',
};

class AdminCustomersPage extends StatefulWidget {
  /// null = belum selesai dimuat (atau gagal, lihat [customersError]).
  final List<AdminCustomer>? customers;
  final String? customersError;
  final List<AdminOrder>? orders;
  final String? ordersError;
  final String query;

  const AdminCustomersPage({
    super.key,
    required this.customers,
    required this.customersError,
    required this.orders,
    required this.ordersError,
    this.query = '',
  });

  @override
  State<AdminCustomersPage> createState() => _AdminCustomersPageState();
}

class _AdminCustomersPageState extends State<AdminCustomersPage> {
  static const _filters = ['Semua', 'Sudah order', 'Belum order'];

  String _filter = 'Semua';
  _Sort _sort = _Sort.newest;

  bool _matches(CustomerRow r) {
    final q = widget.query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final c = r.customer;
    return c.displayName.toLowerCase().contains(q) ||
        c.username.toLowerCase().contains(q) ||
        c.email.toLowerCase().contains(q) ||
        c.phone.contains(q);
  }

  int _compare(CustomerRow a, CustomerRow b) {
    switch (_sort) {
      case _Sort.spent:
        return b.spent.compareTo(a.spent);
      case _Sort.name:
        return a.customer.displayName
            .toLowerCase()
            .compareTo(b.customer.displayName.toLowerCase());
      case _Sort.newest:
        final da = a.customer.createdAt;
        final db = b.customer.createdAt;
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return db.compareTo(da);
    }
  }

  Widget _center(Widget child) => Center(
        child: Padding(padding: const EdgeInsets.all(24), child: child),
      );

  @override
  Widget build(BuildContext context) {
    final customers = widget.customers;
    final orders = widget.orders;

    final waitingCustomers =
        customers == null && widget.customersError == null;
    final waitingOrders = orders == null && widget.ordersError == null;
    if (waitingCustomers || waitingOrders) {
      return const Center(
        child: CircularProgressIndicator(color: AdminColors.orange),
      );
    }

    if (customers == null && orders == null) {
      return _center(
        Text(
          'Gagal memuat data pelanggan.\n'
          'Pastikan Firestore Rules untuk admin sudah dipasang.\n'
          '${widget.customersError}',
          textAlign: TextAlign.center,
          style: kMutedText,
        ),
      );
    }

    final all = buildCustomerRows(
      customers ?? const <AdminCustomer>[],
      orders ?? const <AdminOrder>[],
    );

    final searched = all.where(_matches).toList();
    final shown = searched.where((r) {
      if (_filter == 'Sudah order') return r.orderCount > 0;
      if (_filter == 'Belum order') return r.orderCount == 0;
      return true;
    }).toList()
      ..sort(_compare);

    final now = DateTime.now();
    final newCount = all
        .where((r) =>
            r.customer.createdAt != null &&
            now.difference(r.customer.createdAt!).inDays < 30)
        .length;
    final buyers = all.where((r) => r.orderCount > 0).length;

    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 760;
        final pad = box.maxWidth >= 700 ? 28.0 : 16.0;

        int countFor(String f) {
          if (f == 'Sudah order') {
            return searched.where((r) => r.orderCount > 0).length;
          }
          if (f == 'Belum order') {
            return searched.where((r) => r.orderCount == 0).length;
          }
          return searched.length;
        }

        return ListView(
          padding: EdgeInsets.fromLTRB(pad, 4, pad, 28),
          children: [
            if (customers == null)
              _notice(
                'Daftar pengguna tidak bisa dibaca (cek Firestore Rules untuk '
                'koleksi users). Yang tampil hanya pelanggan yang pernah '
                'memesan.',
              ),
            if (orders == null)
              _notice('Data pesanan tidak bisa dibaca, statistik belanja kosong.'),
            Row(
              children: [
                Expanded(
                  child: _SummaryCard(
                    icon: Icons.people_outline_rounded,
                    label: 'Pelanggan',
                    value: '${all.length}',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SummaryCard(
                    icon: Icons.shopping_bag_outlined,
                    label: 'Sudah order',
                    value: '$buyers',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SummaryCard(
                    icon: Icons.person_add_alt_outlined,
                    label: 'Baru 30 hari',
                    value: '$newCount',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final f in _filters)
                  ChoiceChip(
                    showCheckmark: false,
                    shape: const StadiumBorder(),
                    selected: _filter == f,
                    selectedColor: AdminColors.orange,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: AdminColors.line),
                    label: Text('$f (${countFor(f)})'),
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _filter == f ? Colors.white : AdminColors.ink,
                    ),
                    onSelected: (_) => setState(() => _filter = f),
                  ),
                PopupMenuButton<_Sort>(
                  tooltip: 'Urutkan',
                  onSelected: (s) => setState(() => _sort = s),
                  itemBuilder: (_) => [
                    for (final s in _Sort.values)
                      PopupMenuItem(value: s, child: Text(_sortLabels[s]!)),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AdminColors.line),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.swap_vert_rounded,
                          size: 18,
                          color: AdminColors.ink,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          _sortLabels[_sort]!,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AdminColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (shown.isEmpty)
              AdminCard(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Text(
                    widget.query.trim().isNotEmpty
                        ? 'Tidak ada pelanggan yang cocok.'
                        : 'Belum ada pelanggan di kategori ini.',
                    style: kMutedText,
                  ),
                ),
              )
            else
              AdminCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    if (wide) _headerRow(),
                    for (var i = 0; i < shown.length; i++) ...[
                      if (i > 0 || wide)
                        const Divider(height: 1, color: AdminColors.line),
                      _row(shown[i], wide),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _notice(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: AdminCard(
          color: AdminColors.peachSoft,
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AdminColors.orange,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AdminColors.ink,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _h(String text) => Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w700,
          color: AdminColors.muted,
        ),
      );

  Widget _headerRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          const SizedBox(width: 54),
          Expanded(flex: 4, child: _h('PELANGGAN')),
          Expanded(flex: 2, child: _h('NO. HP')),
          Expanded(flex: 1, child: _h('PESANAN')),
          Expanded(flex: 2, child: _h('TOTAL BELANJA')),
          Expanded(flex: 2, child: _h('ORDER TERAKHIR')),
          const SizedBox(width: 24),
        ],
      ),
    );
  }

  String _orDash(String s) => s.trim().isEmpty ? '-' : s.trim();

  Widget _row(CustomerRow r, bool wide) {
    final c = r.customer;
    final sub = c.email.isNotEmpty
        ? c.email
        : (c.username.isNotEmpty ? '@${c.username}' : '-');
    final last = r.lastOrderAt;

    return InkWell(
      onTap: () => openCustomerDetail(context, r),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            CustomerAvatar(initial: c.initial, size: 42),
            const SizedBox(width: 12),
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AdminColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: kMutedText,
                  ),
                  if (!wide)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '${r.orderCount} pesanan · ${rupiah(r.spent)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: kMutedText,
                      ),
                    ),
                ],
              ),
            ),
            if (wide) ...[
              Expanded(
                flex: 2,
                child: Text(
                  _orDash(c.phone),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AdminColors.ink,
                  ),
                ),
              ),
              Expanded(
                flex: 1,
                child: Text(
                  '${r.orderCount}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AdminColors.ink,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  rupiah(r.spent),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.ink,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  last == null ? 'Belum pernah' : formatDate(last),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: kMutedText,
                ),
              ),
            ],
            const SizedBox(width: 8),
            const Icon(
              Icons.chevron_right_rounded,
              color: AdminColors.muted,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AdminColors.orange),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AdminColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: kMutedText,
          ),
        ],
      ),
    );
  }
}