import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../controllers/chat_controller.dart';
import '../../core/app_routes.dart';
import '../../models/admin_models.dart';
import '../../services/admin_chat_service.dart';
import '../../services/voucher_service.dart';
import 'admin_customer_data.dart';
import 'admin_customer_detail.dart';
import 'admin_order_detail.dart';
import 'admin_theme.dart';
import 'admin_widgets.dart';

enum _AdminChatTab { dukungan, pengumuman, laporan }

class AdminChatModerationPage extends StatefulWidget {
  final List<AdminCustomer>? customers;
  final List<AdminOrder>? orders;
  final List<AdminSupportThread>? threads;
  final List<AdminCommunityReport>? reports;

  const AdminChatModerationPage({
    super.key,
    required this.customers,
    required this.orders,
    required this.threads,
    required this.reports,
  });

  @override
  State<AdminChatModerationPage> createState() =>
      _AdminChatModerationPageState();
}

class _AdminChatModerationPageState extends State<AdminChatModerationPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _replyCtrl = TextEditingController();
  final TextEditingController _announcementCtrl = TextEditingController();
  final TextEditingController _adminNoteCtrl = TextEditingController();
  final VoucherService _voucherService = VoucherService();

  _AdminChatTab _tab = _AdminChatTab.dukungan;

  // Filter pills
  String _supportFilter = 'Semua'; // Semua | Belum dibalas | Selesai
  String _reportFilter = 'Semua'; // Semua | Menunggu | Ditindak | Diabaikan

  // Selection state
  String? _selectedCustomerUid;
  String _selectedCommunityId = ChatController.communityGroupId;
  String? _selectedReportId;

  // Status "Selesai" disimpan di Firestore (adminSupportThreads/{uid}) dan
  // disinkronkan lewat stream; Set ini hanya cache lokal untuk render UI.
  final Set<String> _resolvedThreadUids = <String>{};
  StreamSubscription<Set<String>>? _resolvedSub;
  bool _showRightPanel = true;
  bool _mobileInDetail = false;
  bool _isSendingReply = false;
  bool _isSendingAnnouncement = false;
  bool _isExecutingModeration = false;

  @override
  void initState() {
    super.initState();
    _resolvedSub = AdminChatService.resolvedThreadsStream().listen(
      (uids) {
        if (!mounted) return;
        setState(() {
          _resolvedThreadUids
            ..clear()
            ..addAll(uids);
        });
      },
      onError: (Object e) => _snack('Gagal memuat status selesai: $e'),
    );
  }

  @override
  void dispose() {
    _resolvedSub?.cancel();
    _searchCtrl.dispose();
    _replyCtrl.dispose();
    _announcementCtrl.dispose();
    _adminNoteCtrl.dispose();
    super.dispose();
  }

  List<CustomerRow> get _customerRows => buildCustomerRows(
        widget.customers ?? const <AdminCustomer>[],
        widget.orders ?? const <AdminOrder>[],
      );

  CustomerRow? _findCustomerRow(String uid) {
    for (final r in _customerRows) {
      if (r.customer.uid == uid) return r;
    }
    return null;
  }

  String _formatShortTime(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(dt.year, dt.month, dt.day);
    final diffDays = today.difference(date).inDays;
    if (diffDays == 0) {
      return DateFormat('HH:mm', 'id_ID').format(dt);
    }
    if (diffDays == 1) {
      return 'Kemarin';
    }
    if (diffDays < 7) {
      return '$diffDays hari lalu';
    }
    return DateFormat('dd MMM', 'id_ID').format(dt);
  }

  String _initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  Color _avatarBgFor(String seed) {
    const palette = [
      AdminColors.orange,
      Color(0xFF1F4E79),
      Color(0xFF1FA463),
      Color(0xFF7B61FF),
      Color(0xFFD97706),
      Color(0xFF0E7490),
    ];
    var h = 0;
    for (var i = 0; i < seed.length; i++) {
      h = (h * 31 + seed.codeUnitAt(i)) & 0x7fffffff;
    }
    return palette[h % palette.length];
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  /// Mengubah status "Selesai" sebuah thread: update UI langsung (optimistic),
  /// simpan ke Firestore, dan batalkan perubahan bila penyimpanan gagal.
  Future<void> _setResolved(String customerUid, bool resolved) async {
    setState(() {
      if (resolved) {
        _resolvedThreadUids.add(customerUid);
      } else {
        _resolvedThreadUids.remove(customerUid);
      }
    });
    try {
      await AdminChatService.setThreadResolved(
        customerUid: customerUid,
        resolved: resolved,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (resolved) {
          _resolvedThreadUids.remove(customerUid);
        } else {
          _resolvedThreadUids.add(customerUid);
        }
      });
      _snack('Gagal menyimpan status selesai: $e');
    }
  }

  Future<void> _sendReply(String customerUid, [String? overrideText]) async {
    final text = (overrideText ?? _replyCtrl.text).trim();
    if (text.isEmpty || _isSendingReply) return;

    setState(() => _isSendingReply = true);
    try {
      await AdminChatService.sendAdminReply(
        customerUid: customerUid,
        text: text,
      );
      if (overrideText == null) _replyCtrl.clear();
      if (_resolvedThreadUids.contains(customerUid)) {
        unawaited(_setResolved(customerUid, false));
      }
    } catch (e) {
      _snack('Gagal mengirim balasan: $e');
    } finally {
      if (mounted) setState(() => _isSendingReply = false);
    }
  }

  Future<void> _openVoucherPickerForChat(String customerUid) async {
    final vouchers = await _voucherService.watchAllVouchers().first;
    final active = vouchers.where((v) => v.isAvailable).toList();

    if (!mounted) return;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.local_offer_outlined,
                      color: AdminColors.orange,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Kirim Voucher ke Chat',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AdminColors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetCtx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (active.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'Belum ada voucher aktif. Buat voucher di menu Diskon terlebih dahulu.',
                        textAlign: TextAlign.center,
                        style: kMutedText,
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: active.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, color: AdminColors.line),
                      itemBuilder: (_, idx) {
                        final v = active[idx];
                        final benefit = v.discountType == 'percentage'
                            ? 'Diskon ${v.discountValue}%'
                            : 'Potongan ${rupiah(v.discountValue)}';
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            v.code,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AdminColors.ink,
                            ),
                          ),
                          subtitle: Text(
                            '$benefit · Berlaku s/d ${DateFormat('d MMM yyyy', 'id_ID').format(v.endAt)}',
                            style: kMutedText,
                          ),
                          trailing: FilledButton(
                            onPressed: () {
                              Navigator.pop(sheetCtx);
                              _sendReply(
                                customerUid,
                                'Halo Kak! Berikut kode voucher khusus dari SOLEA: ${v.code} ($benefit, berlaku s/d ${DateFormat('d MMM yyyy', 'id_ID').format(v.endAt)}). Silakan masukkan di halaman Checkout ya!',
                              );
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: AdminColors.orange,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Kirim'),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openNewCustomerChatPicker() async {
    final rows = _customerRows;
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: AdminColors.orange,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Mulai Chat Dukungan dengan Pelanggan',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: AdminColors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(sheetCtx),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text('Belum ada data pelanggan.', style: kMutedText),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: rows.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, color: AdminColors.line),
                      itemBuilder: (_, idx) {
                        final r = rows[idx];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CustomerAvatar(
                            initial: r.customer.initial,
                            size: 38,
                          ),
                          title: Text(
                            r.customer.displayName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AdminColors.ink,
                            ),
                          ),
                          subtitle: Text(
                            r.customer.email.isNotEmpty
                                ? r.customer.email
                                : r.customer.phone,
                            style: kMutedText,
                          ),
                          onTap: () {
                            Navigator.pop(sheetCtx);
                            setState(() {
                              _tab = _AdminChatTab.dukungan;
                              _selectedCustomerUid = r.customer.uid;
                              _mobileInDetail = true;
                            });
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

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

    setState(() => _isExecutingModeration = true);
    try {
      await AdminChatService.executeModerationAction(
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
      _snack('Tindakan "$actionTitle" berhasil dijalankan.');
    } catch (e) {
      _snack('Gagal mengeksekusi tindakan moderasi: $e');
    } finally {
      if (mounted) setState(() => _isExecutingModeration = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final threads = widget.threads ?? const <AdminSupportThread>[];
    final reports = widget.reports ?? const <AdminCommunityReport>[];

    final unrepliedCount = threads
        .where((t) => t.needsReply && !_resolvedThreadUids.contains(t.customerUid))
        .length;
    final openReportsCount =
        reports.where((r) => r.status == 'open').length;

    return LayoutBuilder(
      builder: (context, box) {
        final isDesktop = box.maxWidth >= 860;
        final canShowThirdCol = box.maxWidth >= 1120;

        // Pilih item default di desktop jika belum terpilih
        final effectiveCustomerUid = _selectedCustomerUid ??
            (threads.isNotEmpty ? threads.first.customerUid : null);
        final effectiveReportId = _selectedReportId ??
            (reports.isNotEmpty ? reports.first.id : null);

        final listPanel = _buildListPanel(
          threads: threads,
          reports: reports,
          unrepliedCount: unrepliedCount,
          openReportsCount: openReportsCount,
          effectiveCustomerUid: effectiveCustomerUid,
          effectiveReportId: effectiveReportId,
          isDesktop: isDesktop,
        );

        final detailPanel = _buildDetailPanel(
          threads: threads,
          reports: reports,
          effectiveCustomerUid: effectiveCustomerUid,
          effectiveReportId: effectiveReportId,
          isDesktop: isDesktop,
          canShowThirdCol: canShowThirdCol,
        );

        if (!isDesktop) {
          return _mobileInDetail ? detailPanel : listPanel;
        }

        final rightInfoPanel = canShowThirdCol && _showRightPanel
            ? _buildRightInfoPanel(
                reports: reports,
                effectiveCustomerUid: effectiveCustomerUid,
                effectiveReportId: effectiveReportId,
              )
            : null;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 310,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: AdminColors.bg,
                  border: Border(right: BorderSide(color: AdminColors.line)),
                ),
                child: listPanel,
              ),
            ),
            Expanded(child: detailPanel),
            if (rightInfoPanel != null)
              SizedBox(
                width: 300,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: AdminColors.bg,
                    border: Border(left: BorderSide(color: AdminColors.line)),
                  ),
                  child: rightInfoPanel,
                ),
              ),
          ],
        );
      },
    );
  }

  // =========================================================================
  // KOLOM 1: DAFTAR PERCAKAPAN / PENGUMUMAN / LAPORAN
  // =========================================================================

  Widget _buildListPanel({
    required List<AdminSupportThread> threads,
    required List<AdminCommunityReport> reports,
    required int unrepliedCount,
    required int openReportsCount,
    required String? effectiveCustomerUid,
    required String? effectiveReportId,
    required bool isDesktop,
  }) {
    final q = _searchCtrl.text.trim().toLowerCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // HEADER LIST PANEL
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Chat & Moderasi',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.ink,
                  ),
                ),
              ),
              if (_tab == _AdminChatTab.laporan && openReportsCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AdminColors.redBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$openReportsCount menunggu',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AdminColors.red,
                    ),
                  ),
                )
              else
                InkWell(
                  onTap: _openNewCustomerChatPicker,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: isDesktop ? AdminColors.card : AdminColors.orange,
                      borderRadius: BorderRadius.circular(10),
                      border: isDesktop
                          ? Border.all(color: AdminColors.line)
                          : null,
                    ),
                    child: Icon(
                      Icons.add_rounded,
                      size: 19,
                      color: isDesktop ? AdminColors.ink : Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),

        // SEARCH BAR
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              hintText: _tab == _AdminChatTab.laporan
                  ? 'Cari laporan atau terlapor...'
                  : (_tab == _AdminChatTab.pengumuman
                      ? 'Cari komunitas sepatu...'
                      : 'Cari pelanggan atau pesan...'),
              hintStyle: const TextStyle(
                fontSize: 12.5,
                color: AdminColors.muted,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 18,
                color: AdminColors.muted,
              ),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 16),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                      },
                    )
                  : null,
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 3 SEGMENTED TABS: DUKUNGAN | PENGUMUMAN | LAPORAN
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AdminColors.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AdminColors.line),
            ),
            child: Row(
              children: [
                _SegmentedTab(
                  label: 'Dukungan',
                  badge: unrepliedCount,
                  badgeColor: AdminColors.orange,
                  selected: _tab == _AdminChatTab.dukungan,
                  onTap: () => setState(() {
                    _tab = _AdminChatTab.dukungan;
                    _mobileInDetail = false;
                  }),
                ),
                _SegmentedTab(
                  label: 'Pengumuman',
                  badge: 0,
                  badgeColor: AdminColors.orange,
                  selected: _tab == _AdminChatTab.pengumuman,
                  onTap: () => setState(() {
                    _tab = _AdminChatTab.pengumuman;
                    _mobileInDetail = false;
                  }),
                ),
                _SegmentedTab(
                  label: 'Laporan',
                  badge: openReportsCount,
                  badgeColor: AdminColors.red,
                  selected: _tab == _AdminChatTab.laporan,
                  onTap: () => setState(() {
                    _tab = _AdminChatTab.laporan;
                    _mobileInDetail = false;
                  }),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // FILTER PILLS
        if (_tab == _AdminChatTab.dukungan)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final label in const ['Semua', 'Belum dibalas', 'Selesai']) ...[
                    _FilterChipPill(
                      label: label,
                      selected: _supportFilter == label,
                      activeBg: AdminColors.peachSoft,
                      activeFg: AdminColors.orange,
                      onTap: () => setState(() => _supportFilter = label),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          )
        else if (_tab == _AdminChatTab.laporan)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final label in const [
                    'Semua',
                    'Menunggu',
                    'Ditindak',
                    'Diabaikan',
                  ]) ...[
                    _FilterChipPill(
                      label: label,
                      selected: _reportFilter == label,
                      activeBg: label == 'Menunggu'
                          ? AdminColors.redBg
                          : AdminColors.peachSoft,
                      activeFg: label == 'Menunggu'
                          ? AdminColors.red
                          : AdminColors.orange,
                      onTap: () => setState(() => _reportFilter = label),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ),

        const Divider(height: 1, color: AdminColors.line),

        // ISI DAFTAR
        Expanded(
          child: switch (_tab) {
            _AdminChatTab.dukungan => _buildSupportList(
                threads: threads,
                query: q,
                selectedUid: effectiveCustomerUid,
              ),
            _AdminChatTab.pengumuman => _buildCommunityAnnouncementList(
                query: q,
              ),
            _AdminChatTab.laporan => _buildReportsList(
                reports: reports,
                query: q,
                selectedReportId: effectiveReportId,
              ),
          },
        ),
      ],
    );
  }

  Widget _buildSupportList({
    required List<AdminSupportThread> threads,
    required String query,
    required String? selectedUid,
  }) {
    final filtered = threads.where((t) {
      final row = _findCustomerRow(t.customerUid);
      final name = row?.customer.displayName ?? t.latest.authorName;
      final isResolved = _resolvedThreadUids.contains(t.customerUid);
      if (_supportFilter == 'Belum dibalas' && (!t.needsReply || isResolved)) {
        return false;
      }
      if (_supportFilter == 'Selesai' && !isResolved) {
        return false;
      }
      if (query.isNotEmpty) {
        final matchName = name.toLowerCase().contains(query);
        final matchMsg = t.latest.text.toLowerCase().contains(query);
        return matchName || matchMsg;
      }
      return true;
    }).toList();

    if (filtered.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Belum ada percakapan dukungan pelanggan.\nTekan tombol + untuk mulai chat.',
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
        final t = filtered[idx];
        final row = _findCustomerRow(t.customerUid);
        final displayName = row?.customer.displayName ?? t.latest.authorName;
        final latestOrder =
            (row != null && row.orders.isNotEmpty) ? row.orders.first : null;
        final isResolved = _resolvedThreadUids.contains(t.customerUid);
        final isSelected = selectedUid == t.customerUid;
        final unread = isResolved ? 0 : t.unrepliedCount;

        return InkWell(
          onTap: () => setState(() {
            _selectedCustomerUid = t.customerUid;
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
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: _avatarBgFor(t.customerUid),
                  child: Text(
                    _initials(displayName),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: AdminColors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _formatShortTime(t.latest.createdAt),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: unread > 0
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: unread > 0
                                  ? AdminColors.orange
                                  : AdminColors.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        t.latest.text,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AdminColors.muted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if (isResolved)
                            const _TinyTag(
                              label: 'Selesai',
                              bg: AdminColors.greenBg,
                              fg: AdminColors.green,
                            )
                          else if (latestOrder != null)
                            StatusChip(latestOrder.status),
                          const Spacer(),
                          if (unread > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AdminColors.orange,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '$unread',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCommunityAnnouncementList({required String query}) {
    final list = ChatController.communities.where((c) {
      if (query.isEmpty) return true;
      return c.name.toLowerCase().contains(query) ||
          c.categoryLabel.toLowerCase().contains(query);
    }).toList();

    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, color: AdminColors.line),
      itemBuilder: (context, idx) {
        final c = list[idx];
        final isSelected = _selectedCommunityId == c.id;
        return InkWell(
          onTap: () => setState(() {
            _selectedCommunityId = c.id;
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
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AdminColors.peach,
                  backgroundImage: NetworkImage(c.avatarUrl),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: AdminColors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        c.categoryLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AdminColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.campaign_outlined,
                  size: 18,
                  color: AdminColors.orange,
                ),
              ],
            ),
          ),
        );
      },
    );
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
          onTap: () => setState(() {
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

  // =========================================================================
  // KOLOM 2: DETAIL (DUKUNGAN CHAT / PENGUMUMAN ADMIN / DETAIL LAPORAN)
  // =========================================================================

  Widget _buildDetailPanel({
    required List<AdminSupportThread> threads,
    required List<AdminCommunityReport> reports,
    required String? effectiveCustomerUid,
    required String? effectiveReportId,
    required bool isDesktop,
    required bool canShowThirdCol,
  }) {
    return switch (_tab) {
      _AdminChatTab.dukungan => _buildSupportChatDetail(
          threads: threads,
          customerUid: effectiveCustomerUid,
          isDesktop: isDesktop,
          canShowThirdCol: canShowThirdCol,
        ),
      _AdminChatTab.pengumuman => _buildAnnouncementDetail(
          isDesktop: isDesktop,
        ),
      _AdminChatTab.laporan => _buildReportDetail(
          reports: reports,
          reportId: effectiveReportId,
          isDesktop: isDesktop,
          canShowThirdCol: canShowThirdCol,
        ),
    };
  }

  Widget _buildSupportChatDetail({
    required List<AdminSupportThread> threads,
    required String? customerUid,
    required bool isDesktop,
    required bool canShowThirdCol,
  }) {
    if (customerUid == null) {
      return const Center(
        child: Text(
          'Pilih percakapan pelanggan di sebelah kiri.',
          style: kMutedText,
        ),
      );
    }

    AdminSupportThread? thread;
    for (final t in threads) {
      if (t.customerUid == customerUid) {
        thread = t;
        break;
      }
    }

    final row = _findCustomerRow(customerUid);
    final displayName =
        row?.customer.displayName ?? thread?.latest.authorName ?? 'Pelanggan SOLEA';
    final username = row?.customer.username ?? '';
    final latestOrder =
        (row != null && row.orders.isNotEmpty) ? row.orders.first : null;
    final isResolved = _resolvedThreadUids.contains(customerUid);
    final messages = thread?.messages ?? const <AdminSupportMessage>[];

    return Column(
      children: [
        // HEADER RUANG CHAT DUKUNGAN (Page 1 & Page 4)
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: const BoxDecoration(
            color: AdminColors.bg,
            border: Border(bottom: BorderSide(color: AdminColors.line)),
          ),
          child: Row(
            children: [
              if (!isDesktop) ...[
                IconButton(
                  tooltip: 'Kembali',
                  onPressed: () => setState(() => _mobileInDetail = false),
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                ),
                const SizedBox(width: 2),
              ],
              CircleAvatar(
                radius: 18,
                backgroundColor: _avatarBgFor(customerUid),
                child: Text(
                  _initials(displayName),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: AdminColors.ink,
                            ),
                          ),
                        ),
                        if (isDesktop) ...[
                          const SizedBox(width: 8),
                          const _TinyTag(
                            label: 'Membalas sebagai Admin SOLEA',
                            bg: AdminColors.peachSoft,
                            fg: AdminColors.orange,
                          ),
                        ],
                      ],
                    ),
                    Text(
                      username.isNotEmpty
                          ? '@$username · Pelanggan SOLEA'
                          : (row?.customer.email ?? 'Pelanggan SOLEA'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AdminColors.green,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (isDesktop)
                OutlinedButton.icon(
                  onPressed: () => _setResolved(customerUid, !isResolved),
                  icon: Icon(
                    Icons.check_rounded,
                    size: 16,
                    color: isResolved ? AdminColors.green : AdminColors.ink,
                  ),
                  label: Text(
                    isResolved ? 'Selesai' : 'Tandai Selesai',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isResolved ? AdminColors.green : AdminColors.ink,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor:
                        isResolved ? AdminColors.greenBg : Colors.white,
                    side: BorderSide(
                      color: isResolved ? AdminColors.green : AdminColors.line,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: const Size(0, 36),
                  ),
                ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () {
                  if (canShowThirdCol) {
                    setState(() => _showRightPanel = !_showRightPanel);
                  } else {
                    _openRightInfoModal(
                      reports: widget.reports ?? const [],
                      customerUid: customerUid,
                      reportId: null,
                    );
                  }
                },
                icon: Icon(
                  canShowThirdCol
                      ? Icons.view_sidebar_outlined
                      : Icons.info_outline_rounded,
                  size: 17,
                  color: AdminColors.orange,
                ),
                label: Text(
                  canShowThirdCol ? '' : 'Info',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.ink,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.symmetric(
                    horizontal: canShowThirdCol ? 10 : 12,
                    vertical: 8,
                  ),
                  minimumSize: const Size(36, 36),
                  side: const BorderSide(color: AdminColors.line),
                ),
              ),
            ],
          ),
        ),

        // STRIP MODE ADMIN DI MOBILE (Page 4)
        if (!isDesktop)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            color: AdminColors.peachSoft,
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Membalas sebagai Admin SOLEA',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AdminColors.orange,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => _setResolved(customerUid, !isResolved),
                  child: Text(
                    isResolved ? '✓ Selesai' : '✓ Tandai Selesai',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AdminColors.green,
                    ),
                  ),
                ),
              ],
            ),
          ),

        // AREA PESAN + LAMPIRAN PESANAN TERAKHIR
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            children: [
              if (latestOrder != null) ...[
                _AttachedOrderCard(
                  order: latestOrder,
                  onTap: () => showOrderDetail(context, latestOrder),
                ),
                const SizedBox(height: 16),
              ],
              if (messages.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(
                    child: Text(
                      'Belum ada pesan dengan pelanggan ini. Mulai sapa di bawah!',
                      style: kMutedText,
                    ),
                  ),
                )
              else
                for (final msg in messages.reversed) ...[
                  _SupportBubble(msg: msg),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),

        // QUICK REPLY CHIPS
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
          decoration: const BoxDecoration(
            color: AdminColors.bg,
            border: Border(top: BorderSide(color: AdminColors.line)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _QuickReplyPill(
                  label: 'Stok ready ✓',
                  highlighted: true,
                  onTap: () => _sendReply(
                    customerUid,
                    'Halo Kak! Stok sepatu yang Kakak tanyakan saat ini Ready Stock di gudang SOLEA ya.',
                  ),
                ),
                const SizedBox(width: 8),
                _QuickReplyPill(
                  label: 'Pesanan sedang dikemas',
                  onTap: () => _sendReply(
                    customerUid,
                    'Halo Kak! Pesanan Kakak sedang kami kemas dengan rapi dan segera diserahkan ke kurir hari ini ya.',
                  ),
                ),
                const SizedBox(width: 8),
                _QuickReplyPill(
                  label: 'Cek panduan ukuran',
                  onTap: () => _sendReply(
                    customerUid,
                    'Untuk sepatu SOLEA ukurannya true-to-size (39–43). Kalau kaki agak lebar, boleh naik 1 size ya Kak!',
                  ),
                ),
                const SizedBox(width: 8),
                _QuickReplyPill(
                  label: 'Kirim kode voucher',
                  onTap: () => _openVoucherPickerForChat(customerUid),
                ),
              ],
            ),
          ),
        ),

        // INPUT BAR ADMIN
        Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          color: AdminColors.bg,
          child: Row(
            children: [
              Tooltip(
                message: 'Kirim voucher ke chat',
                child: InkWell(
                  onTap: () => _openVoucherPickerForChat(customerUid),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AdminColors.card,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AdminColors.line),
                    ),
                    child: const Icon(
                      Icons.percent_rounded,
                      size: 18,
                      color: AdminColors.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _replyCtrl,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendReply(customerUid),
                  style: const TextStyle(fontSize: 13.5),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    hintText: 'Tulis balasan sebagai Admin SOLEA...',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: AdminColors.muted,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: const BorderSide(color: AdminColors.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: const BorderSide(color: AdminColors.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: const BorderSide(
                        color: AdminColors.orange,
                        width: 1.4,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Material(
                color: AdminColors.orange,
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: _isSendingReply ? null : () => _sendReply(customerUid),
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 42,
                    height: 42,
                    child: _isSendingReply
                        ? const Padding(
                            padding: EdgeInsets.all(11),
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.send_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAnnouncementDetail({required bool isDesktop}) {
    final community = ChatController.communityForRoomId(_selectedCommunityId) ??
        ChatController.communities.first;

    return Column(
      children: [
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
                  onPressed: () => setState(() => _mobileInDetail = false),
                  icon: const Icon(Icons.arrow_back_rounded, size: 20),
                ),
                const SizedBox(width: 4),
              ],
              CircleAvatar(
                radius: 19,
                backgroundImage: NetworkImage(community.avatarUrl),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pengumuman · ${community.name}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AdminColors.ink,
                      ),
                    ),
                    Text(
                      'Hanya Admin yang dapat mengirim pengumuman ke komunitas ini.',
                      style: kMutedText,
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).pushNamed(
                  AppRoutes.chatConversation(community.announcementRoomId),
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 15),
                label: const Text('Buka Ruang'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AdminColors.ink,
                  side: const BorderSide(color: AdminColors.line),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: AdminChatService.communityAnnouncementsStream(
              community.announcementRoomId,
            ),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: AdminColors.orange),
                );
              }
              final items = snap.data!;
              if (items.isEmpty) {
                return const Center(
                  child: Text(
                    'Belum ada pengumuman di komunitas ini. Tulis pengumuman pertama di bawah!',
                    style: kMutedText,
                  ),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(18),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (_, idx) {
                  final m = items[idx];
                  final ms = m['createdAtMs'] is num
                      ? (m['createdAtMs'] as num).toInt()
                      : 0;
                  final timeStr = ms > 0
                      ? DateFormat('d MMM yyyy · HH:mm', 'id_ID')
                          .format(DateTime.fromMillisecondsSinceEpoch(ms))
                      : '';
                  return Container(
                    padding: const EdgeInsets.all(16),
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
                            const _TinyTag(
                              label: 'Pengumuman Admin',
                              bg: AdminColors.peachSoft,
                              fg: AdminColors.orange,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(timeStr, style: kMutedText),
                            ),
                            IconButton(
                              tooltip: 'Hapus pengumuman',
                              onPressed: () =>
                                  AdminChatService.deleteCommunityAnnouncement(
                                announcementRoomId:
                                    community.announcementRoomId,
                                messageId: m['id'].toString(),
                              ),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: AdminColors.red,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          m['text']?.toString() ?? '',
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 1.5,
                            color: AdminColors.ink,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: const BoxDecoration(
            color: AdminColors.bg,
            border: Border(top: BorderSide(color: AdminColors.line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _announcementCtrl,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Tulis pengumuman resmi untuk anggota komunitas...',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                onPressed: _isSendingAnnouncement
                    ? null
                    : () async {
                        final text = _announcementCtrl.text.trim();
                        if (text.isEmpty) return;
                        setState(() => _isSendingAnnouncement = true);
                        try {
                          await AdminChatService.publishCommunityAnnouncement(
                            community: community,
                            text: text,
                          );
                          _announcementCtrl.clear();
                          _snack('Pengumuman berhasil dikirim ke ${community.name}.');
                        } catch (e) {
                          _snack('Gagal mengirim pengumuman: $e');
                        } finally {
                          if (mounted) {
                            setState(() => _isSendingAnnouncement = false);
                          }
                        }
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: AdminColors.orange,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 46),
                ),
                icon: const Icon(Icons.campaign_rounded, size: 18),
                label: const Text('Kirim'),
              ),
            ],
          ),
        ),
      ],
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
                  onPressed: () => setState(() => _mobileInDetail = false),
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
                    setState(() => _showRightPanel = false);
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