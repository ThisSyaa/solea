import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../../core/app_network_image.dart';
import '../../controllers/order_controller.dart';
import '../../core/app_helpers.dart';
import '../../core/app_theme.dart';
import '../../models/order.dart';
import '../../core/breakpoints.dart';

class OrderPage extends StatefulWidget {
  final bool showSuccess;

  const OrderPage({super.key, this.showSuccess = false});

  @override
  State<OrderPage> createState() => _OrderPageState();
}

class _OrderPageState extends State<OrderPage> {
  @override
  void initState() {
    super.initState();

    // Muat riwayat terbaru dari Firestore.
    OrderController.instance.loadOrders(forceRefresh: true);

    if (widget.showSuccess) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;

        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) {
            return AlertDialog(
              backgroundColor: context.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Lottie.asset(
                    'assets/animations/celebration checkmark.json',
                    width: 160,
                    height: 160,
                    repeat: false,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Pesanan Berhasil!',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Pesanan kamu berhasil dibuat. Terima kasih sudah berbelanja di SOLEA!',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.of(context).pop();
                      },
                      child: const Text('Mengerti'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = OrderController.instance;

    return Scaffold(
      backgroundColor: context.sand,
      appBar: AppBar(
        backgroundColor: context.sand,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Pesanan Saya',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Muat ulang pesanan',
            onPressed: controller.isLoading
                ? null
                : () {
                    controller.loadOrders(forceRefresh: true);
                  },
            icon: const Icon(Icons.refresh_rounded),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 12),
            child: SoleaLogo(height: 30),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final orders = controller.orders;

          if (controller.isLoading && orders.isEmpty) {
            return Center(
              child: CircularProgressIndicator(color: context.forest),
            );
          }

          if (controller.lastError != null && orders.isEmpty) {
            return _OrderLoadError(
              message: controller.lastError!,
              onRetry: () {
                controller.loadOrders(forceRefresh: true);
              },
            );
          }

          if (orders.isEmpty) {
            return const _NoOrders();
          }

          return RefreshIndicator(
            color: context.forest,
            onRefresh: () {
              return controller.loadOrders(forceRefresh: true);
            },
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: Bp.pagePadding(context, top: 8),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) {
                return _OrderCard(order: orders[index]);
              },
            ),
          );
        },
      ),
    );
  }
}

// ============================================================
// ORDER CARD
// ============================================================

class _OrderCard extends StatefulWidget {
  final Order order;

  const _OrderCard({required this.order});

  @override
  State<_OrderCard> createState() => _OrderCardState();
}

class _OrderCardState extends State<_OrderCard> {
  bool _cancelling = false;

  Future<void> _confirmCancel() async {
    final order = widget.order;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: context.card,
        title: const Text('Batalkan pesanan?'),
        content: Text(
          'Pesanan ${order.id} akan dibatalkan dan stok produk akan dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _cancelling = true);
    final error = await OrderController.instance.cancelOrder(order);
    if (!mounted) return;
    setState(() => _cancelling = false);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            error ?? 'Pesanan ${order.id} berhasil dibatalkan dan stok dikembalikan.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final isCancelled = order.status == 'Dibatalkan';
    final badgeBg = isCancelled
        ? context.danger.withValues(alpha: 0.12)
        : context.pick(const Color(0xFFE5EFE9), const Color(0xFF202B26));
    final badgeFg = isCancelled ? context.danger : context.forestDeep;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.id,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: context.ink,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      formatDate(order.createdAt),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  order.status,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),

          const Divider(height: 24),

          ...order.items.take(3).map((item) {
            final imageUrl = item.product.imageUrl;

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: SizedBox(
                      width: 56,
                      height: 56,
                      child: imageUrl.isEmpty
                          ? _imagePlaceholder(context)
                          : AppNetworkImage(
                              imageUrl: imageUrl,
                              errorBuilder: (_) => _imagePlaceholder(context),
                            ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.product.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: context.ink,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Size ${item.size} • ${item.quantity}x',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatRupiah(item.subtotal),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                      color: context.ink,
                    ),
                  ),
                ],
              ),
            );
          }),

          if (order.items.length > 3)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '+ ${order.items.length - 3} item lainnya',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),

          const Divider(height: 20),

          Text(
            'Dikirim kepada',
            style: TextStyle(fontSize: 12, color: context.muted),
          ),
          const SizedBox(height: 5),
          Text(
            order.customerName,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            order.phone,
            style: TextStyle(fontSize: 12, color: context.muted),
          ),
          const SizedBox(height: 5),
          Text(
            order.address,
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: context.ink,
            ),
          ),

          const Divider(height: 24),

          Row(
            children: [
              Text(
                'Pembayaran',
                style: TextStyle(color: context.muted, fontSize: 12),
              ),
              const Spacer(),
              Text(
                order.paymentMethod,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              const Text(
                'Total',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
              const Spacer(),
              Text(
                formatRupiah(order.total),
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: context.ink,
                ),
              ),
            ],
          ),

          if (order.status == 'Diproses') ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _cancelling ? null : _confirmCancel,
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.danger,
                  side: BorderSide(color: context.danger),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: _cancelling
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.danger,
                        ),
                      )
                    : const Icon(Icons.cancel_outlined, size: 18),
                label: Text(_cancelling ? 'Membatalkan...' : 'Batalkan Pesanan'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _imagePlaceholder(BuildContext context) {
    return Container(
      color: context.sand,
      alignment: Alignment.center,
      child: Icon(Icons.directions_run_rounded, color: context.muted),
    );
  }
}

// ============================================================
// LOADING ERROR
// ============================================================

class _OrderLoadError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _OrderLoadError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              color: context.muted,
              size: 42,
            ),
            const SizedBox(height: 16),
            const Text(
              'Pesanan belum bisa dimuat',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.muted, height: 1.5),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 220,
              child: ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba lagi'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// EMPTY ORDERS
// ============================================================

class _NoOrders extends StatelessWidget {
  const _NoOrders();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: context.card,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(
                Icons.receipt_long_outlined,
                size: 34,
                color: context.forest,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Belum ada pesanan',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: context.ink,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'Pesanan yang berhasil dibuat akan muncul di sini.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.muted, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}