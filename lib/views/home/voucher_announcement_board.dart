import 'dart:async';
import 'dart:ui' show PathMetric, PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/app_helpers.dart';
import '../../core/app_theme.dart';
import '../../models/voucher.dart';
import '../../services/voucher_service.dart';

class VoucherAnnouncementBoard extends StatefulWidget {
  final VoucherService? voucherService;
  final ValueChanged<String>? onCodeCopied;

  const VoucherAnnouncementBoard({
    super.key,
    this.voucherService,
    this.onCodeCopied,
  });

  @override
  State<VoucherAnnouncementBoard> createState() =>
      _VoucherAnnouncementBoardState();
}

class _VoucherAnnouncementBoardState extends State<VoucherAnnouncementBoard> {
  late final VoucherService _voucherService =
      widget.voucherService ?? VoucherService();
  late final Stream<List<Voucher>> _vouchersStream =
      _voucherService.watchAvailableVouchers();
  final ScrollController _scrollController = ScrollController();

  Timer? _copiedResetTimer;
  String? _copiedCode;

  @override
  void dispose() {
    _copiedResetTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollBy(double delta) {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final target =
        (pos.pixels + delta).clamp(pos.minScrollExtent, pos.maxScrollExtent);
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _copyCode(BuildContext context, String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!context.mounted) return;

    _copiedResetTimer?.cancel();
    setState(() {
      _copiedCode = code;
    });

    if (widget.onCodeCopied != null) {
      widget.onCodeCopied!(code);
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Kode $code disalin. Gunakan saat checkout!'),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
    }

    _copiedResetTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      if (_copiedCode == code) {
        setState(() {
          _copiedCode = null;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Voucher>>(
      stream: _vouchersStream,
      builder: (context, snapshot) {
        if (snapshot.hasError || !snapshot.hasData) {
          return const SizedBox.shrink();
        }

        final vouchers = snapshot.data!;
        if (vouchers.isEmpty) {
          return const SizedBox.shrink();
        }

        final softBadgeBg = context.pick(
          const Color(0xFFE5EFE9),
          const Color(0xFF1F3029),
        );
        final softBadgeText = context.pick(
          AppColors.forestDeep,
          AppColors.forestLight,
        );

        return Padding(
          padding: const EdgeInsets.only(top: 24),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final availableWidth = constraints.maxWidth;
              final isDesktop = availableWidth >= 900;
              final isTablet = availableWidth >= 600 && availableWidth < 900;
              const gap = 14.0;

              final double cardWidth;
              if (isDesktop) {
                cardWidth =
                    ((availableWidth - gap * 2) / 3).clamp(260.0, 384.0);
              } else if (isTablet) {
                cardWidth =
                    ((availableWidth - gap) / 2.15).clamp(250.0, 340.0);
              } else {
                cardWidth = (availableWidth * 0.84).clamp(248.0, 320.0);
              }

              final contentWidth =
                  vouchers.length * cardWidth + (vouchers.length - 1) * gap;
              final isScrollable = !(isDesktop && vouchers.length <= 3) &&
                  contentWidth > availableWidth;
              final showArrows = isScrollable && availableWidth >= 600;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // HEADER SECTION
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: softBadgeBg,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: context.forest.withValues(
                              alpha: context.isDarkMode ? 0.28 : 0.18,
                            ),
                          ),
                        ),
                        child: Icon(
                          Icons.confirmation_number_outlined,
                          size: 20,
                          color: softBadgeText,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Promo & Voucher Tersedia',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: isDesktop ? 18 : 16,
                                fontWeight: FontWeight.w800,
                                color: context.ink,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Gunakan kode voucher saat checkout',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: context.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (showArrows) ...[
                        _ScrollArrowButton(
                          icon: Icons.chevron_left_rounded,
                          tooltip: 'Voucher sebelumnya',
                          onTap: () => _scrollBy(-(cardWidth + gap)),
                        ),
                        const SizedBox(width: 6),
                        _ScrollArrowButton(
                          icon: Icons.chevron_right_rounded,
                          tooltip: 'Voucher berikutnya',
                          onTap: () => _scrollBy(cardWidth + gap),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: softBadgeBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(
                                color: context.forest,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${vouchers.length} Aktif',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: softBadgeText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // DAFTAR KARTU VOUCHER RESPONSIF
                  if (isDesktop && vouchers.length <= 3)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < vouchers.length; i++) ...[
                          if (i > 0) const SizedBox(width: gap),
                          Expanded(
                            child: _VoucherTicketCard(
                              voucher: vouchers[i],
                              isCopied: _copiedCode == vouchers[i].code,
                              onCopy: () =>
                                  _copyCode(context, vouchers[i].code),
                            ),
                          ),
                        ],
                        for (var j = vouchers.length; j < 3; j++) ...[
                          const SizedBox(width: gap),
                          const Expanded(child: SizedBox.shrink()),
                        ],
                      ],
                    )
                  else
                    ScrollConfiguration(
                      // Izinkan drag dengan mouse/trackpad (default web hanya
                      // touch) dan pakai scrollbar buatan sendiri di bawah.
                      behavior: ScrollConfiguration.of(context).copyWith(
                        scrollbars: false,
                        dragDevices: const {
                          PointerDeviceKind.touch,
                          PointerDeviceKind.mouse,
                          PointerDeviceKind.trackpad,
                          PointerDeviceKind.stylus,
                        },
                      ),
                      child: Scrollbar(
                        controller: _scrollController,
                        thumbVisibility: showArrows,
                        thickness: 5,
                        radius: const Radius.circular(999),
                        child: SingleChildScrollView(
                          controller: _scrollController,
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: EdgeInsets.only(bottom: showArrows ? 14 : 0),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (var i = 0; i < vouchers.length; i++) ...[
                                if (i > 0) const SizedBox(width: gap),
                                SizedBox(
                                  width: cardWidth,
                                  child: _VoucherTicketCard(
                                    voucher: vouchers[i],
                                    isCopied: _copiedCode == vouchers[i].code,
                                    onCopy: () =>
                                        _copyCode(context, vouchers[i].code),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _VoucherTicketCard extends StatelessWidget {
  final Voucher voucher;
  final bool isCopied;
  final VoidCallback onCopy;

  const _VoucherTicketCard({
    required this.voucher,
    required this.isCopied,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final softBadgeBg = context.pick(
      const Color(0xFFE5EFE9),
      const Color(0xFF1F3029),
    );
    final softBadgeText = context.pick(
      AppColors.forestDeep,
      AppColors.forestLight,
    );
    final codeSurface = context.pick(
      AppColors.sand,
      AppColors.darkSurfaceHigh,
    );

    final isPercentage = voucher.discountType == 'percentage';
    final headlineText = isPercentage
        ? 'DISKON ${voucher.discountValue}%'
        : 'POTONGAN ${formatRupiah(voucher.discountValue)}';
    final typePillText =
        isPercentage ? 'DISKON PERSEN' : 'POTONGAN NOMINAL';

    final limit = voucher.usageLimit > 0 ? voucher.usageLimit : 1;
    final remaining = (limit - voucher.usedCount).clamp(0, limit);
    final remainingRatio = (remaining / limit).clamp(0.0, 1.0);
    final isLowQuota = remaining <= 5 || remainingRatio <= 0.2;

    final quotaColor = isLowQuota ? AppColors.warning : context.forest;
    final quotaTrackColor = context.pick(
      const Color(0xFFECE9E1),
      AppColors.darkSurfaceHigh,
    );
    final warningTextColor = context.pick(
      const Color(0xFF9C6B0D),
      AppColors.warning,
    );
    final validUntil =
        DateFormat('dd MMM yyyy', 'id_ID').format(voucher.endAt);

    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.line, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Strip aksen kiri tiket
            Container(
              width: 5,
              color: isLowQuota ? AppColors.warning : context.forest,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Pill tipe promo & status kuota menipis
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: softBadgeBg,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            typePillText,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                              color: softBadgeText,
                            ),
                          ),
                        ),
                        if (isLowQuota)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.warning.withValues(
                                alpha: context.isDarkMode ? 0.2 : 0.16,
                              ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Hampir Habis',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: warningTextColor,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Nilai diskon
                    Text(
                      headlineText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.4,
                        color: context.ink,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Kotak kode voucher bergaya dashed border
                    InkWell(
                      onTap: onCopy,
                      borderRadius: BorderRadius.circular(10),
                      child: CustomPaint(
                        painter: _DashedRectPainter(
                          color: isCopied ? context.forest : context.line,
                          strokeWidth: 1.2,
                          radius: 10,
                        ),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: codeSurface,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.local_offer_outlined,
                                size: 15,
                                color: context.forest,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  voucher.code,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.3,
                                    fontFamily: 'monospace',
                                    color: context.ink,
                                  ),
                                ),
                              ),
                              Icon(
                                isCopied
                                    ? Icons.check_rounded
                                    : Icons.copy_rounded,
                                size: 15,
                                color: isCopied
                                    ? context.forest
                                    : context.muted,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Masa berlaku & sisa kuota
                    Row(
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 13,
                          color: context.muted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Berlaku s/d $validUntil',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: context.muted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Sisa $remaining/$limit',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isLowQuota
                                ? warningTextColor
                                : context.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // Progress bar tipis sisa kuota
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: remainingRatio,
                        minHeight: 5,
                        backgroundColor: quotaTrackColor,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(quotaColor),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Tombol aksi Salin Kode / Tersalin ✓
                    SizedBox(
                      width: double.infinity,
                      height: 38,
                      child: ElevatedButton(
                        onPressed: onCopy,
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              isCopied ? softBadgeBg : context.forest,
                          foregroundColor:
                              isCopied ? softBadgeText : context.onForest,
                          elevation: 0,
                          minimumSize: const Size.fromHeight(38),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: isCopied
                                ? BorderSide(
                                    color: context.forest.withValues(
                                      alpha: 0.45,
                                    ),
                                  )
                                : BorderSide.none,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: Text(
                          isCopied ? 'Tersalin ✓' : 'Salin Kode',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedRectPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double radius;

  const _DashedRectPainter({
    required this.color,
    required this.strokeWidth,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);

    const dashWidth = 5.0;
    const dashSpace = 4.0;
    for (final PathMetric metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = (distance + dashWidth).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRectPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.radius != radius;
}

class _ScrollArrowButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _ScrollArrowButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: context.card,
        shape: CircleBorder(side: BorderSide(color: context.line)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 20, color: context.ink),
          ),
        ),
      ),
    );
  }
}