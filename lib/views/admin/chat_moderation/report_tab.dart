part of '../admin_chat_moderation_page.dart';

/// Tab "Laporan": daftar laporan, detail, dan eksekusi tindakan moderasi.
extension _ReportTab on _AdminChatModerationPageState {
  Future<void> _confirmModerationAction({
    required AdminCommunityReport report,
    required String actionTitle,
    required bool deleteMessage,
    required bool issueWarning,
    int? muteHours,
    bool permanentBan = false,
    bool dismissOnly = false,
  }) async {
    if (_isExecutingModeration) return;
    final note = _adminNoteCtrl.text.trim();
    var notifyReporter = !dismissOnly;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.4),
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final targetRow = _findCustomerRow(report.targetUserId);
            final targetHandle = targetRow != null &&
                    targetRow.customer.username.isNotEmpty
                ? '@${targetRow.customer.username}'
                : report.targetUserName;

            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 490),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // HEADER MODAL (Page 5)
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AdminColors.redBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.priority_high_rounded,
                              color: AdminColors.red,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Konfirmasi Tindakan Moderasi',
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                    color: AdminColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Laporan ${report.shortCode} · Terlapor $targetHandle',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: kMutedText,
                                ),
                              ],
                            ),
                          ),
                          InkWell(
                            onTap: () => Navigator.pop(dialogCtx, false),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: AdminColors.card,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AdminColors.line),
                              ),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: AdminColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // RINGKASAN SANKSI CARD
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AdminColors.card,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AdminColors.line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'RINGKASAN SANKSI',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: AdminColors.muted,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _SummaryKeyValue(
                              label: 'Pengguna Terlapor',
                              value: targetRow != null &&
                                      targetRow.customer.username.isNotEmpty
                                  ? '${report.targetUserName} (@${targetRow.customer.username})'
                                  : report.targetUserName,
                            ),
                            const SizedBox(height: 8),
                            _SummaryKeyValue(
                              label: 'Ruang Komunitas',
                              value: report.roomName,
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Text(
                                  'Tindakan Dipilih',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AdminColors.muted,
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: dismissOnly
                                        ? AdminColors.line
                                        : AdminColors.redBg,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    actionTitle,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: dismissOnly
                                          ? AdminColors.muted
                                          : AdminColors.red,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (note.isNotEmpty) ...[
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 12),
                                child: Divider(
                                  height: 1,
                                  color: AdminColors.line,
                                ),
                              ),
                              const Text(
                                'Catatan Internal Admin:',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AdminColors.muted,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                note,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  height: 1.45,
                                  color: AdminColors.ink,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // CHECKBOX NOTIFIKASI PELAPOR
                      InkWell(
                        onTap: () => setDialogState(
                          () => notifyReporter = !notifyReporter,
                        ),
                        borderRadius: BorderRadius.circular(8),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 24,
                              height: 24,
                              child: Checkbox(
                                value: notifyReporter,
                                activeColor: AdminColors.orange,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                onChanged: (v) => setDialogState(
                                  () => notifyReporter = v ?? false,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Kirim pemberitahuan ke pelapor bahwa laporan telah ditindak',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: AdminColors.ink,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // TOMBOL BATAL & KONFIRMASI
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 46,
                              child: OutlinedButton(
                                onPressed: () =>
                                    Navigator.pop(dialogCtx, false),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AdminColors.ink,
                                  side: const BorderSide(
                                    color: AdminColors.line,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text(
                                  'Batal',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: SizedBox(
                              height: 46,
                              child: FilledButton(
                                onPressed: () => Navigator.pop(dialogCtx, true),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AdminColors.red,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text(
                                  'Konfirmasi Tindakan',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (confirmed != true || !mounted) return;

    _update(() => _isExecutingModeration = true);
    try {
      final result = await AdminChatService.executeModerationAction(
        report: report,
        actionTitle: actionTitle,
        deleteMessage: deleteMessage,
        issueWarning: issueWarning,
        muteHours: muteHours,
        permanentBan: permanentBan,
        dismissOnly: dismissOnly,
        adminNote: note,
        notifyReporter: notifyReporter,
      );
      _adminNoteCtrl.clear();
      if (result.hasWarnings) {
        _snack(
          'Tindakan "$actionTitle" tersimpan, tetapi: '
          '${result.warnings.join(' ')}',
        );
      } else {
        _snack('Tindakan "$actionTitle" berhasil dijalankan.');
      }
    } catch (e) {
      _snack('Gagal menjalankan tindakan moderasi. $e');
    } finally {
      if (mounted) _update(() => _isExecutingModeration = false);
    }
  }

  Widget _buildReportsList({
    required List<AdminCommunityReport> reports,
    required String query,
    required String? selectedReportId,
  }) {
    final filtered = reports.where((r) {
      if (_reportFilter != 'Semua' && r.statusLabel != _reportFilter) {
        return false;
      }
      if (query.isNotEmpty) {
        final mTarget = r.targetUserName.toLowerCase().contains(query);
        final mReason = r.reason.toLowerCase().contains(query);
        final mRoom = r.roomName.toLowerCase().contains(query);
        final mCode = r.shortCode.toLowerCase().contains(query);
        return mTarget || mReason || mRoom || mCode;
      }
      return true;
    }).toList();

    if (filtered.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Belum ada laporan masuk pada filter ini.',
            textAlign: TextAlign.center,
            style: kMutedText,
          ),
        ),
      );
    }

    return ListView.separated(
      itemCount: filtered.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, color: AdminColors.line),
      itemBuilder: (context, idx) {
        final r = filtered[idx];
        final isSelected = selectedReportId == r.id;
        final targetRow = _findCustomerRow(r.targetUserId);
        final handle = targetRow != null && targetRow.customer.username.isNotEmpty
            ? ' (@${targetRow.customer.username})'
            : '';

        final statusColors = switch (r.status) {
          'actioned' => (AdminColors.greenBg, AdminColors.green),
          'dismissed' => (AdminColors.card, AdminColors.muted),
          _ => (AdminColors.redBg, AdminColors.red),
        };

        return InkWell(
          onTap: () => _update(() {
            _selectedReportId = r.id;
            _adminNoteCtrl.text = r.adminNote;
            _mobileInDetail = true;
          }),
          child: Container(
            decoration: BoxDecoration(
              color: isSelected ? AdminColors.peachSoft : Colors.transparent,
              border: Border(
                left: BorderSide(
                  color: isSelected ? AdminColors.orange : Colors.transparent,
                  width: 3,
                ),
              ),
            ),
            padding: const EdgeInsets.fromLTRB(13, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _TinyTag(
                      label: r.categoryLabel,
                      bg: r.categoryLabel == 'Gambar' ||
                              r.categoryLabel == 'Kata Kasar'
                          ? AdminColors.redBg
                          : AdminColors.peach,
                      fg: r.categoryLabel == 'Gambar' ||
                              r.categoryLabel == 'Kata Kasar'
                          ? AdminColors.red
                          : AdminColors.orange,
                    ),
                    const Spacer(),
                    Text(
                      _formatShortTime(r.createdAt),
                      style: const TextStyle(
                        fontSize: 11,
                        color: AdminColors.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${r.targetUserName}$handle',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: AdminColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        r.roomName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AdminColors.muted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _TinyTag(
                      label: r.statusLabel,
                      bg: statusColors.$1,
                      fg: statusColors.$2,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildReportDetail({
    required List<AdminCommunityReport> reports,
    required String? reportId,
    required bool isDesktop,
    required bool canShowThirdCol,
  }) {
    AdminCommunityReport? report;
    for (final r in reports) {
      if (r.id == reportId) {
        report = r;
        break;
      }
    }

    if (report == null) {
      return const Center(
        child: Text(
          'Pilih laporan di sebelah kiri untuk meninjau & menindak.',
          style: kMutedText,
        ),
      );
    }

    final reporterRow = _findCustomerRow(report.reporterUid);
    final targetRow = _findCustomerRow(report.targetUserId);
    final reporterHandle =
        reporterRow != null && reporterRow.customer.username.isNotEmpty
            ? '@${reporterRow.customer.username}'
            : (reporterRow?.customer.displayName ?? report.reporterUid);
    final targetHandle =
        targetRow != null && targetRow.customer.username.isNotEmpty
            ? '@${targetRow.customer.username}'
            : report.targetUserName;

    final statusColors = switch (report.status) {
      'actioned' => (AdminColors.greenBg, AdminColors.green),
      'dismissed' => (AdminColors.card, AdminColors.muted),
      _ => (AdminColors.redBg, AdminColors.red),
    };

    return Column(
      children: [
        // HEADER DETAIL LAPORAN (Page 2)
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          decoration: const BoxDecoration(
            color: AdminColors.bg,
            border: Border(bottom: BorderSide(color: AdminColors.line)),
          ),
          child: Row(
            children: [
              if (!isDesktop) ...[
                IconButton(
                  onPressed: () => _update(() => _mobileInDetail = false),
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                ),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Laporan ${report.shortCode}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AdminColors.ink,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _TinyTag(
                          label: report.statusLabel,
                          bg: statusColors.$1,
                          fg: statusColors.$2,
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${report.roomName} · Dilaporkan ${DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(report.createdAt)} WIB',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: kMutedText,
                    ),
                  ],
                ),
              ),
              if (report.roomId.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).pushNamed(
                    AppRoutes.chatConversation(report!.roomId),
                  ),
                  icon: const Icon(Icons.north_east_rounded, size: 15),
                  label: const Text('Buka Ruang'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AdminColors.ink,
                    side: const BorderSide(color: AdminColors.line),
                    minimumSize: const Size(0, 36),
                  ),
                ),
              if (!canShowThirdCol) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => _openRightInfoModal(
                    reports: reports,
                    customerUid: null,
                    reportId: report!.id,
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AdminColors.orange,
                    side: const BorderSide(color: AdminColors.line),
                    minimumSize: const Size(0, 36),
                  ),
                  child: const Text('Profil'),
                ),
              ],
            ],
          ),
        ),

        // KONTEN BUKTI + TINDAKAN ADMIN
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // KARTU 1: BUKTI PESAN YANG DILAPORKAN
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AdminColors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Bukti Pesan yang Dilaporkan',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AdminColors.ink,
                              ),
                            ),
                          ),
                          _TinyTag(
                            label: '#${report.roomName}',
                            bg: AdminColors.card,
                            fg: AdminColors.muted,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AdminColors.card,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AdminColors.line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 14,
                              runSpacing: 4,
                              children: [
                                Text(
                                  'Pelapor: $reporterHandle',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AdminColors.blue,
                                  ),
                                ),
                                Text(
                                  'Terlapor: $targetHandle',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AdminColors.red,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _TinyTag(
                                  label: report.categoryLabel,
                                  bg: AdminColors.peach,
                                  fg: AdminColors.orange,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '"${report.reason}"',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AdminColors.ink,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // KOTAK MERAH PESAN DILAPORKAN
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AdminColors.redBg.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AdminColors.red.withValues(alpha: 0.55),
                            width: 1.4,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${report.targetUserName} · ${DateFormat('HH:mm', 'id_ID').format(report.createdAt)} WIB',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AdminColors.ink,
                                    ),
                                  ),
                                ),
                                const _TinyTag(
                                  label: 'PESAN DILAPORKAN',
                                  bg: AdminColors.red,
                                  fg: Colors.white,
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              report.messageText.isNotEmpty
                                  ? report.messageText
                                  : '(Laporan ditujukan pada profil/aktivitas di ${report.roomName})',
                              style: const TextStyle(
                                fontSize: 13.5,
                                height: 1.45,
                                color: AdminColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // KARTU 2: TINDAKAN ADMIN (Page 2)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AdminColors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Tindakan Admin',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AdminColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Tambahkan catatan internal sebelum mengeksekusi tindakan moderasi.',
                        style: kMutedText,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _adminNoteCtrl,
                        minLines: 2,
                        maxLines: 4,
                        style: const TextStyle(fontSize: 13),
                        decoration: const InputDecoration(
                          hintText:
                              'Catatan Internal Admin: tulis ringkasan pelanggaran & alasan tindakan...',
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 44,
                              child: FilledButton(
                                onPressed: _isExecutingModeration
                                    ? null
                                    : () => _confirmModerationAction(
                                          report: report!,
                                          actionTitle: 'Hapus Pesan',
                                          deleteMessage: true,
                                          issueWarning: false,
                                        ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AdminColors.red,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text(
                                  'Hapus Pesan',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SizedBox(
                              height: 44,
                              child: FilledButton(
                                onPressed: _isExecutingModeration
                                    ? null
                                    : () => _confirmModerationAction(
                                          report: report!,
                                          actionTitle: 'Beri Peringatan',
                                          deleteMessage: false,
                                          issueWarning: true,
                                        ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AdminColors.orange,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text(
                                  'Beri Peringatan',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // BISUKAN / BLOKIR DARI KOMUNITAS (24 jam | 7 hari | Permanen)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AdminColors.red.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            const Text(
                              'Bisukan / Blokir dari Komunitas',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AdminColors.red,
                              ),
                            ),
                            Wrap(
                              spacing: 6,
                              children: [
                                _DurationPill(
                                  label: '24 jam',
                                  onTap: () => _confirmModerationAction(
                                    report: report!,
                                    actionTitle: 'Hapus Pesan & Bisukan 24 Jam',
                                    deleteMessage: true,
                                    issueWarning: true,
                                    muteHours: 24,
                                  ),
                                ),
                                _DurationPill(
                                  label: '7 hari',
                                  highlighted: true,
                                  onTap: () => _confirmModerationAction(
                                    report: report!,
                                    actionTitle: 'Hapus Pesan & Bisukan 7 Hari',
                                    deleteMessage: true,
                                    issueWarning: true,
                                    muteHours: 24 * 7,
                                  ),
                                ),
                                _DurationPill(
                                  label: 'Permanen',
                                  onTap: () => _confirmModerationAction(
                                    report: report!,
                                    actionTitle: 'Blokir Permanen dari Komunitas',
                                    deleteMessage: true,
                                    issueWarning: true,
                                    permanentBan: true,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // ABAIKAN & TUTUP LAPORAN
                      SizedBox(
                        width: double.infinity,
                        height: 44,
                        child: OutlinedButton(
                          onPressed: _isExecutingModeration
                              ? null
                              : () => _confirmModerationAction(
                                    report: report!,
                                    actionTitle: 'Diabaikan & Ditutup',
                                    deleteMessage: false,
                                    issueWarning: false,
                                    dismissOnly: true,
                                  ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AdminColors.ink,
                            side: const BorderSide(color: AdminColors.line),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Abaikan & Tutup Laporan',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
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
