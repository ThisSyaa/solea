import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../controllers/cart_controller.dart';
import '../../core/app_helpers.dart';
import '../../core/app_theme.dart';
import '../../models/cart_item.dart';
import 'checkout_page.dart';
import '../../core/home_button.dart';
import '../../core/breakpoints.dart';

class CartPage extends StatelessWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.sand,
      appBar: AppBar(
        backgroundColor: context.sand,
        elevation: 0,
        title: const Text(
          'Keranjang',
          style: TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: HomeButton(),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: CartController.instance,
        builder: (context, _) {
          final cart = CartController.instance;
          if (cart.items.isEmpty) return const _CartEmpty();

          return LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= Bp.medium;
              final selectAllBar = _SelectAllBar(
                isAllSelected: cart.isAllSelected,
                selectedCount: cart.selectedItems.length,
                totalCount: cart.items.length,
                onChanged: cart.toggleSelectAll,
              );
              final list = ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                itemCount: cart.items.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, index) => index == 0
                    ? selectAllBar
                    : _CartItemTile(item: cart.items[index - 1]),
              );

              final hasSelection = cart.selectedItems.isNotEmpty;
              final summary = _CartSummary(
                subtotal: cart.selectedSubtotal,
                hasSelection: hasSelection,
                onCheckout: hasSelection
                    ? () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CheckoutPage(),
                          ),
                        )
                    : null,
              );

              if (wide) {
                return Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: list),
                        SizedBox(
                          width: 360,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(0, 10, 20, 24),
                            child: summary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              if (constraints.maxHeight < 560) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  child: Column(
                    children: [
                      selectAllBar,
                      const SizedBox(height: 12),
                      for (final item in cart.items) ...[
                        _CartItemTile(item: item),
                        const SizedBox(height: 12),
                      ],
                      summary,
                    ],
                  ),
                );
              }

              return Column(
                children: [
                  Expanded(child: list),
                  summary,
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _SelectAllBar extends StatelessWidget {
  final bool isAllSelected;
  final int selectedCount;
  final int totalCount;
  final ValueChanged<bool> onChanged;

  const _SelectAllBar({
    required this.isAllSelected,
    required this.selectedCount,
    required this.totalCount,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Checkbox(
            value: isAllSelected,
            activeColor: context.forest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(5),
            ),
            onChanged: (value) => onChanged(value ?? false),
          ),
          Text(
            'Pilih semua ($selectedCount/$totalCount)',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _CartItemTile extends StatelessWidget {
  final CartItem item;
  const _CartItemTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final cart = CartController.instance;
    final stock = cart.availableStockFor(item.product);
    final totalProductQty = cart.totalQuantityForProduct(item.product);
    final outOfStock = stock <= 0;
    final exceedsStock = !outOfStock && totalProductQty > stock;
    final canIncrement = !outOfStock && totalProductQty < stock;
    final purchasable = !outOfStock && !exceedsStock;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(18),
        border: !purchasable
            ? Border.all(color: context.danger.withValues(alpha: 0.45))
            : null,
      ),
      child: Row(
        children: [
          Checkbox(
            value: cart.isSelected(item),
            activeColor: context.forest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(5),
            ),
            onChanged: purchasable ? (_) => cart.toggleSelected(item) : null,
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: 92,
              height: 92,
              child: Image.network(item.product.imageUrl, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ukuran ${item.size} • ${formatRupiah(item.product.price)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (outOfStock) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Stok habis — hapus item untuk melanjutkan',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: context.danger,
                    ),
                  ),
                ] else if (exceedsStock) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Stok tersisa $stock (kurangi jumlah di keranjang)',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: context.danger,
                    ),
                  ),
                ] else if (stock <= 5) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Sisa stok: $stock',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.warning,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    _QtyButton(
                      icon: Icons.remove_rounded,
                      onTap: () => cart.decrement(item),
                    ),
                    SizedBox(
                      width: 32,
                      child: Center(
                        child: Text(
                          '${item.quantity}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    _QtyButton(
                      icon: Icons.add_rounded,
                      onTap: canIncrement
                          ? () {
                              final ok = cart.increment(item);
                              if (!ok) {
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Maksimal stok tersedia untuk ${item.product.name} adalah $stock.',
                                      ),
                                    ),
                                  );
                              }
                            }
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          formatRupiah(item.subtotal),
                          maxLines: 1,
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Hapus',
            onPressed: () => cart.remove(item),
            icon: Icon(Icons.delete_outline_rounded, color: context.danger),
          ),
        ],
      ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  const _QtyButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return Material(
      color: context.sand,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: SizedBox(
          width: 30,
          height: 30,
          child: Icon(
            icon,
            size: 16,
            color: disabled ? context.muted.withValues(alpha: 0.4) : context.ink,
          ),
        ),
      ),
    );
  }
}

class _CartSummary extends StatelessWidget {
  final int subtotal;
  final bool hasSelection;
  final VoidCallback? onCheckout;
  const _CartSummary({
    required this.subtotal,
    required this.hasSelection,
    required this.onCheckout,
  });

  @override
  Widget build(BuildContext context) {
    final shipping = hasSelection ? 15000 : 0;
    final total = subtotal + shipping;
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: context.card, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Ringkasan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 18),
          _SummaryRow(label: 'Subtotal', value: formatRupiah(subtotal)),
          const SizedBox(height: 10),
          _SummaryRow(label: 'Ongkir', value: formatRupiah(shipping)),
          const Divider(height: 28),
          _SummaryRow(label: 'Total', value: formatRupiah(total), bold: true),
          const SizedBox(height: 18),
          SizedBox(width: double.infinity, child: ElevatedButton(onPressed: onCheckout, child: const Text('Checkout'))),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  const _SummaryRow({required this.label, required this.value, this.bold = false});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w500, fontSize: bold ? 17 : 14);
    return Row(children: [Text(label, style: style), const Spacer(), Text(value, style: style)]);
  }
}

// ============================================================
// TAMPILAN KERANJANG KOSONG
// Ilustrasi keranjang beranimasi (digambar dengan kode, jadi tidak
// butuh file GIF/Lottie dan tetap tajam di semua ukuran layar).
// ============================================================

class _CartEmpty extends StatefulWidget {
  const _CartEmpty();

  @override
  State<_CartEmpty> createState() => _CartEmptyState();
}

class _CartEmptyState extends State<_CartEmpty>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  @override
  void initState() {
    super.initState();

    // Hormati pengaturan "kurangi animasi" dari sistem.
    final reduceMotion = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;

    if (!reduceMotion) _loop.repeat();
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) {
            return Opacity(
              opacity: value,
              child: Transform.translate(
                offset: Offset(0, 16 * (1 - value)),
                child: child,
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 230,
                  height: 170,
                  child: CustomPaint(painter: _EmptyCartPainter(
                    _loop,
                    inkColor: context.ink,
                    forestColor: context.forest,
                    fillColor: context.card,
                  ),
                ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Keranjangmu masih kosong',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: context.ink,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Sepatu impianmu menunggu di katalog.\n'
                  'Pilih satu, lalu masukkan ke keranjang.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.55,
                    color: context.muted,
                  ),
                ),
                const SizedBox(height: 26),
                SizedBox(
                  width: 240,
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(context),
                    style: FilledButton.styleFrom(
                      backgroundColor: context.forest,
                      foregroundColor: context.onForest,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    icon: const Icon(Icons.storefront_outlined, size: 19),
                    label: const Text('Mulai belanja'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Keranjang belanja yang melayang naik-turun pelan, dengan bayangan
/// yang mengecil saat naik, roda yang berputar, dan kilauan bintang.
class _EmptyCartPainter extends CustomPainter {
  final Animation<double> loop;

  _EmptyCartPainter(
    this.loop, {
    required this.inkColor,
    required this.forestColor,
    required this.fillColor,
  }) : super(repaint: loop);

  final Color inkColor;
  final Color forestColor;
  final Color fillColor; // warna isi putih/kartu
  static const _amber = Color(0xFFE1A12B);

  @override
  void paint(Canvas canvas, Size size) {
    final t = loop.value;
    final wave = math.sin(t * 2 * math.pi);
    final lift = (wave + 1) / 2; // 0 = turun, 1 = naik
    final cx = size.width / 2;

    _paintBackdrop(canvas, size);
    _paintShadow(canvas, size, lift);

    // Keranjang: melayang + miring sedikit.
    canvas.save();
    canvas.translate(cx, 80 - 12 * lift);
    canvas.rotate(0.035 * math.sin(t * 2 * math.pi + 0.8));
    canvas.translate(-60, -50);
    _paintCart(canvas, t);
    canvas.restore();

    // Kilauan di sekitar keranjang.
    _sparkle(canvas, Offset(cx - 84, 44), 9, _amber, t, 0.00);
    _sparkle(canvas, Offset(cx + 88, 60), 7, forestColor, t, 0.33);
    _sparkle(canvas, Offset(cx + 66, 20), 5, _amber, t, 0.62);
    _sparkle(canvas, Offset(cx - 62, 112), 5, forestColor, t, 0.80);
  }

  void _paintBackdrop(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, 82);
    canvas.drawCircle(
      center,
      74,
      Paint()..color = forestColor.withValues(alpha: 0.07),
    );
    canvas.drawCircle(
      center,
      52,
      Paint()..color = forestColor.withValues(alpha: 0.07),
    );
  }

  void _paintShadow(Canvas canvas, Size size, double lift) {
    final width = 104 - 28 * lift;
    final alpha = 0.16 - 0.07 * lift;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height - 14),
        width: width,
        height: 12,
      ),
      Paint()..color = inkColor.withValues(alpha: alpha),
    );
  }

  /// Digambar pada kotak lokal 120 x 100.
  void _paintCart(Canvas canvas, double t) {
    final stroke = Paint()
      ..color = inkColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Badan keranjang.
    final basket = Path()
      ..moveTo(24, 26)
      ..lineTo(112, 26)
      ..lineTo(100, 66)
      ..lineTo(40, 66)
      ..close();

    canvas.drawPath(basket, Paint()..color = fillColor);

    // Kisi-kisi di dalam keranjang.
    final slat = Paint()
      ..color = inkColor.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;

    for (var i = 1; i <= 3; i++) {
      final top = 24 + 88 * i / 4;
      final bottom = 40 + 60 * i / 4;
      canvas.drawLine(Offset(top, 31), Offset(bottom, 61), slat);
    }
    canvas.drawLine(const Offset(32, 46), const Offset(106, 46), slat);

    canvas.drawPath(basket, stroke);

    // Gagang.
    canvas.drawPath(
      Path()
        ..moveTo(4, 10)
        ..lineTo(18, 10)
        ..lineTo(24, 26),
      stroke,
    );

    // Penyangga roda.
    final strut = Paint()
      ..color = inkColor
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(50, 66), const Offset(50, 80), strut);
    canvas.drawLine(const Offset(92, 66), const Offset(92, 80), strut);

    // Roda berputar.
    _wheel(canvas, const Offset(50, 87), t);
    _wheel(canvas, const Offset(92, 87), t);
  }

  void _wheel(Canvas canvas, Offset c, double t) {
    canvas.drawCircle(c, 8, Paint()..color = forestColor);

    final angle = t * 2 * math.pi * 3;
    final spoke = Paint()
      ..color = fillColor
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < 2; i++) {
      final a = angle + i * math.pi;
      canvas.drawLine(
        c,
        c + Offset(math.cos(a), math.sin(a)) * 5,
        spoke,
      );
    }
    canvas.drawCircle(c, 2, Paint()..color = fillColor);
  }

  void _sparkle(
    Canvas canvas,
    Offset c,
    double r,
    Color color,
    double t,
    double phase,
  ) {
    final pulse = math.max(0.0, math.sin((t + phase) * 2 * math.pi));
    final radius = r * (0.35 + 0.65 * pulse);
    if (radius < 0.5) return;

    final path = Path()
      ..moveTo(c.dx, c.dy - radius)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + radius, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + radius)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - radius, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - radius)
      ..close();

    canvas.drawPath(
      path,
      Paint()..color = color.withValues(alpha: 0.35 + 0.65 * pulse),
    );
  }

  @override
  bool shouldRepaint(covariant _EmptyCartPainter oldDelegate) =>
      oldDelegate.loop != loop ||
      oldDelegate.inkColor != inkColor ||
      oldDelegate.forestColor != forestColor ||
      oldDelegate.fillColor != fillColor;
}