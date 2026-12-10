part of '../admin_chat_moderation_page.dart';

// ===========================================================================
// SUB-WIDGETS
// ===========================================================================

class _SegmentedTab extends StatelessWidget {
  final String label;
  final int badge;
  final Color badgeColor;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentedTab({
    required this.label,
    required this.badge,
    required this.badgeColor,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x10000000),
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? AdminColors.ink : AdminColors.muted,
                  ),
                ),
              ),
              if (badge > 0) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badge',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  final String label;
  final bool selected;
  final Color activeBg;
  final Color activeFg;
  final VoidCallback onTap;

  const _FilterChipPill({
    required this.label,
    required this.selected,
    required this.activeBg,
    required this.activeFg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? activeBg : Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? activeFg.withValues(alpha: 0.35) : AdminColors.line,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? activeFg : AdminColors.muted,
          ),
        ),
      ),
    );
  }
}

class _TinyTag extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;

  const _TinyTag({
    required this.label,
    required this.bg,
    required this.fg,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _AttachedOrderCard extends StatelessWidget {
  final AdminOrder order;
  final VoidCallback onTap;

  const _AttachedOrderCard({
    required this.order,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final firstItem = order.items.isNotEmpty ? order.items.first : null;
    final shortId = order.id.length > 10
        ? order.id.substring(0, 10).toUpperCase()
        : order.id.toUpperCase();

    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AdminColors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AdminColors.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'LAMPIRAN PESANAN · #$shortId',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: AdminColors.muted,
                        ),
                      ),
                    ),
                    StatusChip(order.status),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AdminColors.peach,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.directions_run_rounded,
                        color: AdminColors.orange,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            firstItem != null
                                ? '${firstItem.name} · Ukuran ${firstItem.size}'
                                : 'Pesanan SOLEA',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: AdminColors.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${order.items.length} item · ${rupiah(order.total)}',
                            style: kMutedText,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SupportBubble extends StatelessWidget {
  final AdminSupportMessage msg;

  const _SupportBubble({required this.msg});

  @override
  Widget build(BuildContext context) {
    final isAdmin = msg.isAdminSender;
    final timeStr = DateFormat('HH:mm', 'id_ID').format(msg.createdAt);

    Widget? imageWidget;
    if (msg.type == 'image' && (msg.imageUri ?? '').isNotEmpty) {
      final uri = msg.imageUri!;
      if (uri.startsWith('data:image')) {
        final idx = uri.indexOf(',');
        if (idx != -1) {
          try {
            imageWidget = ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                base64Decode(uri.substring(idx + 1)),
                width: 220,
                fit: BoxFit.cover,
              ),
            );
          } catch (_) {}
        }
      } else {
        imageWidget = ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(uri, width: 220, fit: BoxFit.cover),
        );
      }
    }

    return Column(
      crossAxisAlignment:
          isAdmin ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: isAdmin ? AdminColors.orange : AdminColors.card,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(16),
                topRight: const Radius.circular(16),
                bottomLeft: Radius.circular(isAdmin ? 16 : 4),
                bottomRight: Radius.circular(isAdmin ? 4 : 16),
              ),
              border: isAdmin ? null : Border.all(color: AdminColors.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (imageWidget != null) ...[
                  imageWidget,
                  if (msg.text.isNotEmpty) const SizedBox(height: 6),
                ],
                if (msg.text.isNotEmpty)
                  Text(
                    msg.text,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: isAdmin ? Colors.white : AdminColors.ink,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          isAdmin ? 'Admin SOLEA · $timeStr ✓✓' : timeStr,
          style: const TextStyle(fontSize: 10.5, color: AdminColors.muted),
        ),
      ],
    );
  }
}

class _QuickReplyPill extends StatelessWidget {
  final String label;
  final bool highlighted;
  final VoidCallback onTap;

  const _QuickReplyPill({
    required this.label,
    this.highlighted = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: highlighted ? AdminColors.peachSoft : AdminColors.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: highlighted ? AdminColors.orangeLight : AdminColors.line,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: highlighted ? AdminColors.orange : AdminColors.ink,
          ),
        ),
      ),
    );
  }
}

class _DurationPill extends StatelessWidget {
  final String label;
  final bool highlighted;
  final VoidCallback onTap;

  const _DurationPill({
    required this.label,
    this.highlighted = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: highlighted ? AdminColors.red : AdminColors.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: highlighted ? AdminColors.red : AdminColors.line,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: highlighted ? Colors.white : AdminColors.ink,
          ),
        ),
      ),
    );
  }
}

class _SummaryKeyValue extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryKeyValue({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12.5, color: AdminColors.muted),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AdminColors.ink,
            ),
          ),
        ),
      ],
    );
  }
}
