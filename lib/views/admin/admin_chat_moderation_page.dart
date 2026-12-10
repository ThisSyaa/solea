import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../controllers/chat_controller.dart';
import '../../core/app_routes.dart';
import '../../models/admin_models.dart';
import '../../services/admin_chat_service.dart';
import '../../services/voucher_service.dart';
import '../chat/widgets/photo_caption_page.dart';
import 'admin_customer_data.dart';
import 'admin_customer_detail.dart';
import 'admin_order_detail.dart';
import 'admin_theme.dart';
import 'admin_widgets.dart';

part 'chat_moderation/announcement_tab.dart';
part 'chat_moderation/context_panel.dart';
part 'chat_moderation/report_tab.dart';
part 'chat_moderation/shared_widgets.dart';
part 'chat_moderation/support_tab.dart';

enum _AdminChatTab { dukungan, pengumuman, laporan }

class AdminChatModerationPage extends StatefulWidget {
  final List<AdminCustomer>? customers;
  final List<AdminOrder>? orders;
  final List<AdminSupportThread>? threads;
  final List<AdminCommunityReport>? reports;
  final VoidCallback? onLoadMoreThreads;

  const AdminChatModerationPage({
    super.key,
    required this.customers,
    required this.orders,
    required this.threads,
    required this.reports,
    this.onLoadMoreThreads,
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
  String _supportFilter = 'Semua';
  String _reportFilter = 'Semua'; 

  // Selection state
  String? _selectedCustomerUid;
  String _selectedCommunityId = ChatController.communityGroupId;
  String? _selectedReportId;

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

  void _update(VoidCallback fn) => setState(fn);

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
}
