import 'dart:async';
import 'package:flutter/material.dart';

import '../../controllers/auth_controller.dart';
import '../../core/app_theme.dart';
import '../../core/theme_toggle_button.dart';
import '../../models/admin_models.dart';
import '../../services/admin_chat_service.dart';
import '../../services/admin_service.dart';
import 'admin_chat_moderation_page.dart';
import 'admin_customers_page.dart';
import 'admin_dashboard_page.dart';
import 'admin_discounts_page.dart';
import 'admin_orders_page.dart';
import 'admin_products_page.dart';
import 'admin_theme.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  static const _titles = [
    'Dashboard',
    'Pesanan',
    'Produk',
    'Diskon',
    'Pelanggan',
    'Chat & Moderasi',
  ];

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _search = TextEditingController();

  late final Future<bool> _adminCheck;
  StreamSubscription<List<AdminOrder>>? _sub;
  List<AdminOrder>? _orders;
  String? _ordersError;

  StreamSubscription<List<AdminCustomer>>? _custSub;
  List<AdminCustomer>? _customers;
  String? _customersError;

  StreamSubscription<List<AdminSupportThread>>? _supportThreadsSub;
  List<AdminSupportThread>? _supportThreads;
  int _supportLimit = AdminChatService.supportPageSize;

  StreamSubscription<List<AdminCommunityReport>>? _reportsSub;
  List<AdminCommunityReport>? _reports;

  int _index = 0;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _adminCheck = AdminService.isAdmin();
    _adminCheck.then((ok) {
      if (ok && mounted) {
        _listenOrders();
        _listenCustomers();
        _listenSupportThreads();
        _listenReports();
      }
    });
  }

  void _listenOrders() {
    _sub = AdminService.ordersStream().listen(
      (list) {
        if (!mounted) return;
        setState(() {
          _orders = list;
          _ordersError = null;
        });
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() => _ordersError = '$e');
      },
    );
  }

  void _listenCustomers() {
    _custSub = AdminService.customersStream().listen(
      (list) {
        if (!mounted) return;
        setState(() {
          _customers = list;
          _customersError = null;
        });
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() => _customersError = '$e');
      },
    );
  }

  /// Memuat [AdminChatService.supportPageSize] pesan lebih banyak.
  void _loadMoreSupportThreads() {
    _supportLimit += AdminChatService.supportPageSize;
    _listenSupportThreads();
  }

  bool get _hasMoreSupportThreads {
    final threads = _supportThreads;
    if (threads == null) return false;
    final total = threads.fold<int>(0, (sum, t) => sum + t.messages.length);
    return total >= _supportLimit;
  }

  void _listenSupportThreads() {
    _supportThreadsSub?.cancel();
    _supportThreadsSub =
        AdminChatService.supportThreadsStream(limit: _supportLimit).listen(
      (list) {
        if (!mounted) return;
        setState(() => _supportThreads = list);
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() => _supportThreads ??= const []);
        final detail = '$e';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 10),
            content: Text(
              detail.contains('index')
                  ? 'Index Firestore untuk chat dukungan belum siap. '
                      'Deploy firestore.indexes.json lalu tunggu status Enabled.'
                  : 'Gagal memuat chat dukungan: $detail',
            ),
          ),
        );
      },
    );
  }

  void _listenReports() {
    _reportsSub = AdminChatService.reportsStream().listen(
      (list) {
        if (!mounted) return;
        setState(() => _reports = list);
      },
      onError: (_) {
        if (!mounted) return;
        setState(() => _reports ??= const []);
      },
    );
  }

  @override
  void dispose() {
    _reportsSub?.cancel();
    _supportThreadsSub?.cancel();
    _custSub?.cancel();
    _sub?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _select(int i) {
    setState(() => _index = i);
    _scaffoldKey.currentState?.closeDrawer();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _adminCheck,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return AdminTheme.wrap(
            context,
            Builder(
              builder: (context) {
                final p = AdminTheme.of(context);
                return Scaffold(
                  backgroundColor: p.bg,
                  body: Center(
                    child: CircularProgressIndicator(color: p.accent),
                  ),
                );
              },
            ),
          );
        }
        if (snap.data != true) {
          return AdminTheme.wrap(context, const _AccessDenied());
        }
        return AdminTheme.wrap(
          context,
          Builder(builder: (context) => _layout(context)),
        );
      },
    );
  }

  Widget _layout(BuildContext context) {
    final p = AdminTheme.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 900;
        final pending =
            _orders?.where((o) => o.status == 'Diproses').length ?? 0;
        final chatBadge =
            (_supportThreads?.where((t) => t.needsReply).length ?? 0) +
                (_reports?.where((r) => r.status == 'open').length ?? 0);

        final nav = _Sidebar(
          index: _index,
          pending: pending,
          chatBadge: chatBadge,
          onSelect: _select,
        );

        final content = Column(
          children: [
            if (!(wide && _index == 5))
              _TopBar(
                title: _titles[_index],
                wide: wide,
                search: _search,
                showSearch: _index != 5,
                onQuery: (v) => setState(() => _query = v),
                onSubmit: () {
                  if (_index == 0) setState(() => _index = 1);
                },
                pending: pending,
                onBell: () => setState(() => _index = 1),
                onMenu:
                    wide ? null : () => _scaffoldKey.currentState?.openDrawer(),
              ),
            Expanded(child: _page(context)),
          ],
        );

        return Scaffold(
          key: _scaffoldKey,
          backgroundColor: wide ? p.outerBg : p.bg,
          drawer:
              wide ? null : Drawer(backgroundColor: p.sidebar, child: nav),
          body: wide
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: ColoredBox(
                      color: p.bg,
                      child: Row(
                        children: [
                          SizedBox(width: 240, child: nav),
                          Expanded(child: content),
                        ],
                      ),
                    ),
                  ),
                )
              : SafeArea(
                  child: ColoredBox(color: p.bg, child: content),
                ),
        );
      },
    );
  }

  Widget _page(BuildContext context) {
    final p = AdminTheme.of(context);
    if (_index == 2) return AdminProductsPage(query: _query);
    if (_index == 3) {
      return AdminDiscountsPage(query: _query);
    }
    if (_index == 4) {
      return AdminCustomersPage(
        customers: _customers,
        customersError: _customersError,
        orders: _orders,
        ordersError: _ordersError,
        query: _query,
      );
    }
    if (_index == 5) {
      return AdminChatModerationPage(
        customers: _customers,
        orders: _orders,
        threads: _supportThreads,
        reports: _reports,
        onLoadMoreThreads:
            _hasMoreSupportThreads ? _loadMoreSupportThreads : null,
      );
    }

    if (_ordersError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Gagal memuat pesanan.\n'
            'Pastikan Firestore Rules untuk admin sudah dipasang.\n'
            '$_ordersError',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.muted, fontSize: 13),
          ),
        ),
      );
    }

    final orders = _orders;
    if (orders == null) {
      return Center(
        child: CircularProgressIndicator(color: p.accent),
      );
    }

    return _index == 0
        ? AdminDashboardPage(orders: orders)
        : AdminOrdersPage(orders: orders, query: _query);
  }
}

// =============================================================
// SIDEBAR
// =============================================================

class _Sidebar extends StatelessWidget {
  final int index;
  final int pending;
  final int chatBadge;
  final ValueChanged<int> onSelect;

  const _Sidebar({
    required this.index,
    required this.pending,
    required this.chatBadge,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    return Container(
      color: p.sidebar,
      width: double.infinity,
      height: double.infinity,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(8, 0, 8, 28),
                  child: SoleaLogo(height: 32),
                ),
                _NavItem(
                  icon: Icons.grid_view_rounded,
                  label: 'Dashboard',
                  selected: index == 0,
                  onTap: () => onSelect(0),
                ),
                const SizedBox(height: 6),
                _NavItem(
                  icon: Icons.shopping_cart_outlined,
                  label: 'Pesanan',
                  selected: index == 1,
                  badge: pending,
                  onTap: () => onSelect(1),
                ),
                const SizedBox(height: 6),
                _NavItem(
                  icon: Icons.inventory_2_outlined,
                  label: 'Produk',
                  selected: index == 2,
                  onTap: () => onSelect(2),
                ),
                const SizedBox(height: 6),
                _NavItem(
                  icon: Icons.local_offer_outlined,
                  label: 'Diskon',
                  selected: index == 3,
                  onTap: () => onSelect(3),
                ),
                const SizedBox(height: 6),
                _NavItem(
                  icon: Icons.people_outline_rounded,
                  label: 'Pelanggan',
                  selected: index == 4,
                  onTap: () => onSelect(4),
                ),
                const SizedBox(height: 6),
                _NavItem(
                  icon: Icons.forum_outlined,
                  label: 'Chat & Moderasi',
                  selected: index == 5,
                  badge: chatBadge,
                  onTap: () => onSelect(5),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Divider(height: 1, color: p.line),
                ),
                _NavItem(
                  icon: Icons.storefront_outlined,
                  label: 'Kembali ke toko',
                  selected: false,
                  onTap: () => Navigator.of(context).popUntil((r) => r.isFirst),
                ),
                const SizedBox(height: 6),
                _NavItem(
                  icon: Icons.logout,
                  label: 'Keluar',
                  selected: false,
                  onTap: () async {
                    Navigator.of(context).popUntil((r) => r.isFirst);
                    await AuthController.logoutFromFirebase();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge = 0,
  });

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    final fg = selected ? p.onAccent : p.ink;
    return Material(
      color: selected ? p.accent : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: fg),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
              if (badge > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: selected ? p.onAccent : p.accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$badge',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selected ? p.accent : p.onAccent,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================
// TOP BAR
// =============================================================

class _TopBar extends StatelessWidget {
  final String title;
  final bool wide;
  final TextEditingController search;
  final bool showSearch;
  final ValueChanged<String> onQuery;
  final VoidCallback onSubmit;
  final int pending;
  final VoidCallback onBell;
  final VoidCallback? onMenu;

  const _TopBar({
    required this.title,
    required this.wide,
    required this.search,
    this.showSearch = true,
    required this.onQuery,
    required this.onSubmit,
    required this.pending,
    required this.onBell,
    required this.onMenu,
  });

  Widget _searchField(AdminPalette p) {
    OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: c == Colors.transparent
              ? BorderSide.none
              : BorderSide(color: c, width: w),
        );

    return TextField(
      controller: search,
      onChanged: onQuery,
      onSubmitted: (_) => onSubmit(),
      style: TextStyle(fontSize: 13.5, color: p.ink),
      decoration: InputDecoration(
        hintText: 'Cari pesanan, pelanggan, produk',
        hintStyle: TextStyle(fontSize: 13.5, color: p.muted),
        suffixIcon: Icon(
          Icons.search,
          size: 20,
          color: p.muted,
        ),
        isDense: true,
        filled: true,
        fillColor: p.card,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        border: b(p.line),
        enabledBorder: b(p.line),
        focusedBorder: b(p.accent, 1.4),
      ),
    );
  }

  Widget _bell(AdminPalette p) {
    return Tooltip(
      message: pending > 0
          ? '$pending pesanan perlu diproses'
          : 'Tidak ada pesanan baru',
      child: Material(
        color: p.card,
        shape: CircleBorder(
          side: BorderSide(color: p.line),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onBell,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  Icons.notifications_none_rounded,
                  size: 21,
                  color: p.ink,
                ),
                if (pending > 0)
                  Positioned(
                    top: 9,
                    right: 11,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: p.red,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.card, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _profile(BuildContext context, AdminPalette p,
      {bool showName = true}) {
    final name = AuthController.currentName ??
        AuthController.firebaseUser?.displayName ??
        'Admin';
    final initial = name.trim().isEmpty ? 'A' : name.trim()[0].toUpperCase();

    return PopupMenuButton<String>(
      tooltip: 'Akun',
      offset: const Offset(0, 48),
      onSelected: (v) async {
        Navigator.of(context).popUntil((r) => r.isFirst);
        if (v == 'logout') await AuthController.logoutFromFirebase();
      },
      itemBuilder: (_) => const [
        PopupMenuItem(value: 'shop', child: Text('Kembali ke toko')),
        PopupMenuItem(value: 'logout', child: Text('Keluar')),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: p.accentMedium,
            child: Text(
              initial,
              style: TextStyle(
                color: p.accent,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
          ),
          if (wide && showName) ...[
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: p.ink,
                    ),
                  ),
                ),
                Text(
                  'Admin',
                  style: TextStyle(fontSize: 11.5, color: p.muted),
                ),
              ],
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.keyboard_arrow_down,
              size: 20,
              color: p.ink,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    if (wide) {
      return LayoutBuilder(builder: (context, box) {
        final showName = box.maxWidth >= 820;
        final searchW = (box.maxWidth * 0.30).clamp(180.0, 320.0).toDouble();
        return Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              SizedBox(width: searchW, child: _searchField(p)),
              const SizedBox(width: 12),
              const ThemeToggleButton(),
              const SizedBox(width: 10),
              _bell(p),
              const SizedBox(width: 14),
              _profile(context, p, showName: showName),
            ],
          ),
        );
      });
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: onMenu,
                icon: Icon(Icons.menu_rounded, color: p.ink),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                  ),
                ),
              ),
              const ThemeToggleButton(),
              const SizedBox(width: 6),
              _bell(p),
              const SizedBox(width: 10),
              _profile(context, p),
            ],
          ),
          if (showSearch) ...[
            const SizedBox(height: 10),
            _searchField(p),
          ],
        ],
      ),
    );
  }
}

// =============================================================
// AKSES DITOLAK
// =============================================================

class _AccessDenied extends StatelessWidget {
  const _AccessDenied();

  @override
  Widget build(BuildContext context) {
    final p = AdminTheme.of(context);
    final uid = AuthController.currentUid ?? '(belum login)';
    return Scaffold(
      backgroundColor: p.outerBg,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              padding: const EdgeInsets.all(26),
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: p.line),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 40,
                    color: p.muted,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Akses admin ditolak',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Akun ini belum terdaftar sebagai admin. Tambahkan '
                    'dokumen di koleksi "admins" dengan ID berikut:',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: p.muted,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SelectableText(
                    uid,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.ink,
                    ),
                  ),
                  const SizedBox(height: 18),
                  OutlinedButton(
                    onPressed: () =>
                        Navigator.of(context).popUntil((r) => r.isFirst),
                    child: const Text('Kembali ke toko'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}