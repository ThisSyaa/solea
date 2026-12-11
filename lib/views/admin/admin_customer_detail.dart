import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../models/admin_models.dart';
import '../../services/admin_service.dart';
import 'admin_customer_data.dart';
import 'admin_order_detail.dart';
import 'admin_theme.dart';
import 'admin_widgets.dart';

void openCustomerDetail(BuildContext context, CustomerRow row) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => AdminCustomerDetailPage(row: row),
    ),
  );
}

String _day(DateTime? d) =>
    d == null ? '-' : DateFormat('d MMM yyyy', 'id_ID').format(d);

bool _blank(String? s) => s == null || s.trim().isEmpty || s.trim() == '-';

String _firstFilled(List<String?> values) {
  for (final v in values) {
    if (!_blank(v)) return v!.trim();
  }
  return '-';
}

class AdminCustomerDetailPage extends StatelessWidget {
  final CustomerRow row;

  const AdminCustomerDetailPage({super.key, required this.row});

  @override
  Widget build(BuildContext context) {
    return AdminTheme.wrap(
      context,
      Builder(
        builder: (context) {
          final p = AdminTheme.of(context);
          return Scaffold(
            backgroundColor: p.bg,
            appBar: AppBar(
              backgroundColor: p.bg,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              foregroundColor: p.ink,
              title: const Text(
                'Detail pelanggan',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            body: LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= 900;
                final pad = box.maxWidth >= 700 ? 28.0 : 16.0;

                final left = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ProfileCard(row: row),
                    const SizedBox(height: 16),
                    _ContactCard(row: row),
                  ],
                );

                final right = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _StatsGrid(row: row),
                    const SizedBox(height: 16),
                    _OrdersCard(row: row),
                  ],
                );

                return SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(pad, 8, pad, 32),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1200),
                      child: wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(flex: 4, child: left),
                                const SizedBox(width: 20),
                                Expanded(flex: 7, child: right),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                left,
                                const SizedBox(height: 16),
                                right,
                              ],
                            ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

// =============================================================
// PROFIL
// =============================================================

class _ProfileCard extends StatelessWidget {
  final CustomerRow row;
  const _ProfileCard({required this.row});

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    final c = row.customer;

    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CustomerAvatar(initial: c.initial, size: 64),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: p.ink,
                      ),
                    ),
                    if (c.username.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          '@${c.username}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: kMutedText,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Tag(
                icon: Icons.event_outlined,
                text: 'Bergabung ${_day(c.createdAt)}',
              ),
              _Tag(
                icon: row.orderCount > 0
                    ? Icons.shopping_bag_outlined
                    : Icons.hourglass_empty_rounded,
                text: row.orderCount > 0
                    ? 'Sudah pernah order'
                    : 'Belum pernah order',
              ),
            ],
          ),
          if (c.fromOrdersOnly) ...[
            const SizedBox(height: 12),
            const Text(
              'Profil akun tidak terbaca, data diambil dari pesanan.',
              style: kMutedText,
            ),
          ],
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Tag({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: p.muted),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================
// KONTAK & ALAMAT
// =============================================================

class _ContactCard extends StatefulWidget {
  final CustomerRow row;
  const _ContactCard({required this.row});

  @override
  State<_ContactCard> createState() => _ContactCardState();
}

class _ContactCardState extends State<_ContactCard> {
  late final Future<List<dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<dynamic>> _load() async {
    try {
      return await AdminService.customerAddresses(widget.row.customer.uid);
    } catch (_) {
      return const <dynamic>[];
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    final row = widget.row;
    final c = row.customer;
    final latest = row.orders.isNotEmpty ? row.orders.first : null;

    return AdminCard(
      child: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (context, snap) {
          final loading = snap.connectionState != ConnectionState.done;
          final addrs = snap.data ?? const <dynamic>[];

          final phone = _firstFilled([
            for (final a in addrs) a['phone'],
            c.phone,
            latest?.phone,
          ]);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Kontak & alamat', style: kCardTitle),
              const SizedBox(height: 14),
              _InfoLine(
                icon: Icons.mail_outline_rounded,
                label: 'Email',
                value: _blank(c.email) ? '-' : c.email,
                copyable: !_blank(c.email),
              ),
              _InfoLine(
                icon: Icons.phone_outlined,
                label: 'No. HP',
                value: phone,
                copyable: phone != '-',
              ),
              _InfoLine(
                icon: Icons.fingerprint_rounded,
                label: 'UID',
                value: c.uid,
                copyable: true,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Divider(height: 1, color: p.line),
              ),
              if (loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: p.accent,
                      ),
                    ),
                  ),
                )
              else if (addrs.isNotEmpty)
                for (final a in addrs)
                  _AddressBlock(
                    title: _blank(a['name']) ? 'Alamat pengiriman' : a['name']!,
                    phone: a['phone'] ?? '',
                    address: a['address'] ?? '',
                  )
              else if (latest != null && !_blank(latest.address))
                _AddressBlock(
                  title: 'Dari pesanan terakhir',
                  phone: latest.phone,
                  address: latest.address,
                )
              else
                const Text('Belum ada alamat tersimpan.', style: kMutedText),
            ],
          );
        },
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool copyable;

  const _InfoLine({
    required this.icon,
    required this.label,
    required this.value,
    this.copyable = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: p.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: kMutedText),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: p.ink,
                  ),
                ),
              ],
            ),
          ),
          if (copyable)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text('$label disalin')),
                  );
              },
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  Icons.copy_rounded,
                  size: 16,
                  color: p.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AddressBlock extends StatelessWidget {
  final String title;
  final String phone;
  final String address;

  const _AddressBlock({
    required this.title,
    required this.phone,
    required this.address,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: p.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  size: 16,
                  color: p.accent,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                ),
              ],
            ),
            if (!_blank(phone)) ...[
              const SizedBox(height: 4),
              Text(phone, style: kMutedText),
            ],
            const SizedBox(height: 6),
            Text(
              _blank(address) ? '-' : address,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: p.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================
// STATISTIK
// =============================================================

class _StatsGrid extends StatelessWidget {
  final CustomerRow row;
  const _StatsGrid({required this.row});

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    final items = <(String, String, IconData)>[
      ('Total pesanan', '${row.orderCount}', Icons.receipt_long_outlined),
      ('Total belanja', rupiah(row.spent), Icons.payments_outlined),
      (
        'Rata-rata / pesanan',
        rupiah(row.averageOrder),
        Icons.stacked_line_chart_rounded,
      ),
      (
        'Order terakhir',
        row.lastOrderAt == null ? 'Belum pernah' : _day(row.lastOrderAt),
        Icons.schedule_rounded,
      ),
    ];

    return LayoutBuilder(
      builder: (context, box) {
        const gap = 12.0;
        final cols = box.maxWidth >= 560 ? 4 : 2;
        final w = (box.maxWidth - gap * (cols - 1)) / cols;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final it in items)
              SizedBox(
                width: w,
                child: AdminCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(it.$3, size: 20, color: p.accent),
                      const SizedBox(height: 8),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          it.$2,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: p.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        it.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: kMutedText,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// =============================================================
// RIWAYAT PESANAN
// =============================================================

class _OrdersCard extends StatelessWidget {
  final CustomerRow row;
  const _OrdersCard({required this.row});

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    final orders = row.orders;

    return AdminCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
            child: Row(
              children: [
                const Expanded(
                  child: Text('Riwayat pesanan', style: kCardTitle),
                ),
                Text('${orders.length} pesanan', style: kMutedText),
              ],
            ),
          ),
          if (orders.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 8, 18, 28),
              child: Text(
                'Pelanggan ini belum pernah memesan.',
                style: kMutedText,
              ),
            )
          else
            for (var i = 0; i < orders.length; i++) ...[
              Divider(height: 1, color: p.line),
              _OrderTile(order: orders[i]),
            ],
        ],
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  final AdminOrder order;
  const _OrderTile({required this.order});

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    final o = order;
    final first = o.items.isNotEmpty ? o.items.first : null;
    final more = o.items.length - 1;

    return InkWell(
      onTap: () => showOrderDetail(context, o),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(
          children: [
            AdminThumb(url: first?.imageUrl ?? '', size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    o.id,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    first == null
                        ? '-'
                        : '${first.name}${more > 0 ? ' +$more lainnya' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: kMutedText,
                  ),
                  const SizedBox(height: 2),
                  Text(formatDate(o.createdAt), style: kMutedText),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  rupiah(o.total),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
                const SizedBox(height: 6),
                StatusChip(o.status),
              ],
            ),
          ],
        ),
      ),
    );
  }
}