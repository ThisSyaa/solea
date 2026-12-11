import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'admin_theme.dart';

const List<String> kOrderStatuses = [
  'Diproses',
  'Dikirim',
  'Selesai',
  'Dibatalkan',
];

const TextStyle kCardTitle = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w700,
);

const TextStyle kMutedText = TextStyle(
  fontSize: 12.5,
  color: Color(0xFF7A8682),
);

String rupiah(num amount) {
  final value = amount.round();
  final negative = value < 0;
  final digits = value.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buf.write('.');
    }
    buf.write(digits[i]);
  }
  return '${negative ? '-' : ''}Rp ${buf.toString()}';
}

String compactRp(num amount) {
  final v = amount.toDouble();
  if (v >= 1000000000) {
    return 'Rp ${(v / 1000000000).toStringAsFixed(1)} M';
  }
  if (v >= 1000000) {
    final jt = v / 1000000;
    return 'Rp ${jt % 1 == 0 ? jt.toStringAsFixed(0) : jt.toStringAsFixed(1)} jt';
  }
  if (v >= 1000) {
    return 'Rp ${(v / 1000).round()} rb';
  }
  return 'Rp ${v.round()}';
}

String formatDate(DateTime dt) {
  return DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(dt);
}

ButtonStyle adminPrimaryStyle({double? height}) {
  return FilledButton.styleFrom(
    backgroundColor: AdminTheme.forestGreen,
    foregroundColor: Colors.white,
    minimumSize: height != null ? Size(0, height) : null,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    ),
  );
}

class AdminCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  const AdminCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? p.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line),
      ),
      child: child,
    );
  }
}

class AdminThumb extends StatelessWidget {
  final String url;
  final double size;

  const AdminThumb({
    super.key,
    required this.url,
    this.size = 46,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: size,
        height: size,
        color: p.accentSoft,
        child: url.trim().isEmpty
            ? Icon(Icons.image_outlined, size: size * 0.45, color: p.muted)
            : Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Icon(
                  Icons.broken_image_outlined,
                  size: size * 0.45,
                  color: p.muted,
                ),
              ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  final String status;
  final bool dropdown;

  const StatusChip(
    this.status, {
    super.key,
    this.dropdown = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    final s = status.trim().toLowerCase();

    final (Color bg, Color fg) = switch (s) {
      'selesai' || 'completed' || 'aktif' || 'active' => (p.greenBg, p.green),
      'dibatalkan' || 'cancelled' || 'ditolak' => (p.redBg, p.red),
      'dikirim' || 'diproses' => (p.accentMedium, p.accent),
      _ => (p.accentSoft, p.accent),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            status,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
          if (dropdown) ...[
            const SizedBox(width: 2),
            Icon(Icons.expand_more_rounded, size: 15, color: fg),
          ],
        ],
      ),
    );
  }
}

class Pill extends StatelessWidget {
  final String text;
  final bool good;

  const Pill(
    this.text, {
    super.key,
    this.good = true,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: good ? p.greenBg : p.redBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: good ? p.green : p.red,
        ),
      ),
    );
  }
}

class DeltaText extends StatelessWidget {
  final double? delta;

  const DeltaText(this.delta, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    final d = delta;
    if (d == null) {
      return Text(
        '-',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: p.muted,
        ),
      );
    }
    final up = d >= 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          up ? Icons.trending_up_rounded : Icons.trending_down_rounded,
          size: 14,
          color: up ? p.green : p.red,
        ),
        const SizedBox(width: 2),
        Text(
          '${up ? '+' : ''}${d.toStringAsFixed(1)}%',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: up ? p.green : p.red,
          ),
        ),
      ],
    );
  }
}