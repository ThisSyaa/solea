part of '../admin_chat_moderation_page.dart';

/// Kolom 3: info pelanggan (Dukungan) / profil terlapor (Laporan).
extension _ContextPanel on _AdminChatModerationPageState {
  // =========================================================================
  // KOLOM 3: INFO PELANGGAN (DUKUNGAN) / PROFIL TERLAPOR (LAPORAN)
  // =========================================================================

  Widget? _buildRightInfoPanel({
    required List<AdminCommunityReport> reports,
    required String? effectiveCustomerUid,
    required String? effectiveReportId,
  }) {
    if (_tab == _AdminChatTab.dukungan && effectiveCustomerUid != null) {
      return _buildCustomerInfoPanel(effectiveCustomerUid);
    }
    if (_tab == _AdminChatTab.laporan && effectiveReportId != null) {
      AdminCommunityReport? report;
      for (final r in reports) {
        if (r.id == effectiveReportId) {
          report = r;
          break;
        }
      }
      if (report != null) {
        return _buildReportedProfilePanel(report, reports);
      }
    }
    return null;
  }

  void _openRightInfoModal({
    required List<AdminCommunityReport> reports,
    required String? customerUid,
    required String? reportId,
  }) {
    final panel = customerUid != null
        ? _buildCustomerInfoPanel(customerUid)
        : (reportId != null
            ? _buildRightInfoPanel(
                reports: reports,
                effectiveCustomerUid: null,
                effectiveReportId: reportId,
              )
            : null);
    if (panel == null) return;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AdminColors.bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.82,
          child: panel,
        ),
      ),
    );
  }

  Widget _buildCustomerInfoPanel(String customerUid) {
    final row = _findCustomerRow(customerUid);
    final name = row?.customer.displayName ?? 'Pelanggan SOLEA';
    final email = row?.customer.email ?? '-';
    final phone = row?.customer.phone ?? '-';
    final joined = row?.customer.createdAt != null
        ? DateFormat('d MMM yyyy', 'id_ID').format(row!.customer.createdAt!)
        : '-';
    final orderCount = row?.orderCount ?? 0;
    final spent = row?.spent ?? 0;
    final recentOrders = row?.orders.take(3).toList() ?? const <AdminOrder>[];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Info Pelanggan',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.ink,
                  ),
                ),
              ),
              IconButton(
                onPressed: () {
                  if (Navigator.canPop(context) &&
                      MediaQuery.of(context).size.width < 1120) {
                    Navigator.pop(context);
                  } else {
                    _update(() => _showRightPanel = false);
                  }
                },
                icon: const Icon(Icons.close_rounded, size: 19),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // PROFIL CARD
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AdminColors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AdminColors.line),
                  ),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: _avatarBgFor(customerUid),
                        child: Text(
                          _initials(name),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AdminColors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        email,
                        textAlign: TextAlign.center,
                        style: kMutedText,
                      ),
                      if (phone.isNotEmpty && phone != '-') ...[
                        const SizedBox(height: 4),
                        InkWell(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: phone));
                            _snack('Nomor HP disalin.');
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                phone,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AdminColors.ink,
                                ),
                              ),
                              const SizedBox(width: 5),
                              const Icon(
                                Icons.copy_rounded,
                                size: 13,
                                color: AdminColors.orange,
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AdminColors.line),
                        ),
                        child: Text(
                          'Bergabung $joined',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AdminColors.muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // TOTAL PESANAN & TOTAL BELANJA
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AdminColors.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AdminColors.line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total Pesanan',
                              style: TextStyle(
                                fontSize: 11,
                                color: AdminColors.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$orderCount',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AdminColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AdminColors.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AdminColors.line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total Belanja',
                              style: TextStyle(
                                fontSize: 11,
                                color: AdminColors.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                rupiah(spent),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AdminColors.orange,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // PESANAN TERAKHIR
                const Text(
                  'Pesanan Terakhir',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                if (recentOrders.isEmpty)
                  const Text('Belum ada pesanan.', style: kMutedText)
                else
                  for (final o in recentOrders) ...[
                    InkWell(
                      onTap: () => showOrderDetail(context, o),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AdminColors.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AdminColors.line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '#${o.id.length > 10 ? o.id.substring(0, 10).toUpperCase() : o.id.toUpperCase()}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AdminColors.muted,
                                    ),
                                  ),
                                ),
                                StatusChip(o.status),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              o.items.isNotEmpty
                                  ? '${o.items.first.name} · Uk ${o.items.first.size}'
                                  : 'Pesanan SOLEA',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AdminColors.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Text(
                                  rupiah(o.total),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AdminColors.ink,
                                  ),
                                ),
                                const Spacer(),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: AdminColors.muted,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

                const SizedBox(height: 8),
                const Text(
                  'Aksi Cepat Admin',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.ink,
                  ),
                ),
                const SizedBox(height: 10),
                if (row != null) ...[
                  SizedBox(
                    height: 42,
                    child: OutlinedButton(
                      onPressed: () => openCustomerDetail(context, row),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AdminColors.ink,
                        side: const BorderSide(color: AdminColors.line),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Lihat Detail Pelanggan',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                SizedBox(
                  height: 44,
                  child: FilledButton.icon(
                    onPressed: () => _openVoucherPickerForChat(customerUid),
                    style: FilledButton.styleFrom(
                      backgroundColor: AdminColors.orange,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.percent_rounded, size: 17),
                    label: const Text(
                      'Kirim Voucher ke Chat',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReportedProfilePanel(
    AdminCommunityReport report,
    List<AdminCommunityReport> allReports,
  ) {
    final targetRow = _findCustomerRow(report.targetUserId);
    final reporterRow = _findCustomerRow(report.reporterUid);

    final relatedReports = allReports
        .where((r) => r.targetUserId == report.targetUserId)
        .toList();
    final actionedHistory = relatedReports
        .where((r) => r.status == 'actioned')
        .take(3)
        .toList();
    final joined = targetRow?.customer.createdAt != null
        ? DateFormat('d MMM yyyy', 'id_ID')
            .format(targetRow!.customer.createdAt!)
        : '-';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Profil Terlapor',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.ink,
                  ),
                ),
              ),
              if (MediaQuery.of(context).size.width < 1120)
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, size: 19),
                ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // KARTU PROFIL TERLAPOR
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AdminColors.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AdminColors.line),
                  ),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: AdminColors.red,
                        child: Text(
                          _initials(report.targetUserName),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        report.targetUserName,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AdminColors.ink,
                        ),
                      ),
                      if (targetRow != null &&
                          targetRow.customer.username.isNotEmpty)
                        Text(
                          '@${targetRow.customer.username}',
                          style: kMutedText,
                        ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        alignment: WrapAlignment.center,
                        children: [
                          const _TinyTag(
                            label: '● Akun Aktif',
                            bg: AdminColors.greenBg,
                            fg: AdminColors.green,
                          ),
                          _TinyTag(
                            label: 'Gabung $joined',
                            bg: Colors.white,
                            fg: AdminColors.muted,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // REKAM JEJAK MODERASI
                const Text(
                  'Rekam Jejak Moderasi',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AdminColors.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AdminColors.line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Laporan Masuk',
                              style: TextStyle(
                                fontSize: 11,
                                color: AdminColors.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${relatedReports.length}x',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AdminColors.red,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AdminColors.card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AdminColors.line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Ditindak',
                              style: TextStyle(
                                fontSize: 11,
                                color: AdminColors.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${actionedHistory.length}x',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AdminColors.orange,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // RIWAYAT TINDAKAN ADMIN TERAKHIR
                const Text(
                  'Riwayat Tindakan Admin Terakhir',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                if (actionedHistory.isEmpty)
                  const Text(
                    'Belum ada riwayat tindakan untuk pengguna ini.',
                    style: kMutedText,
                  )
                else
                  for (final h in actionedHistory) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AdminColors.card,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AdminColors.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  h.actionTaken.isNotEmpty
                                      ? h.actionTaken
                                      : 'Ditindak',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AdminColors.orange,
                                  ),
                                ),
                              ),
                              Text(
                                DateFormat('d MMM yyyy', 'id_ID')
                                    .format(h.resolvedAt ?? h.createdAt),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: AdminColors.muted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            h.adminNote.isNotEmpty ? h.adminNote : h.reason,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AdminColors.ink,
                            ),
                          ),
                          if (h.resolvedBy.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Oleh ${h.resolvedBy}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AdminColors.muted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],

                const SizedBox(height: 10),

                // KARTU PELAPOR
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AdminColors.greenBg.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AdminColors.green.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PELAPOR',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.7,
                          color: AdminColors.muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        reporterRow != null
                            ? (reporterRow.customer.username.isNotEmpty
                                ? '${reporterRow.customer.displayName} (@${reporterRow.customer.username})'
                                : reporterRow.customer.displayName)
                            : report.reporterUid,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AdminColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Pelanggan Terverifikasi · ${reporterRow?.orderCount ?? 0} Pesanan',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AdminColors.green,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
