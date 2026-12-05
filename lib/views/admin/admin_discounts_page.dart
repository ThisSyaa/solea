import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/voucher.dart';
import '../../services/voucher_service.dart';
import 'admin_theme.dart';
import 'admin_widgets.dart';

class AdminDiscountsPage extends StatefulWidget {
  final String query;

  const AdminDiscountsPage({
    super.key,
    this.query = '',
  });

  @override
  State<AdminDiscountsPage> createState() =>
      _AdminDiscountsPageState();
}

class _AdminDiscountsPageState extends State<AdminDiscountsPage> {
  final VoucherService _service = VoucherService();

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
      );
  }

  Future<void> _openForm([Voucher? voucher]) async {
    final result = await showDialog<Voucher>(
      context: context,
      builder: (_) => _VoucherFormDialog(voucher: voucher),
    );

    if (result == null) return;

    try {
      if (voucher == null) {
        await _service.addVoucher(result);
        if (mounted) _snack('Voucher berhasil ditambahkan');
      } else {
        await _service.updateVoucher(result);
        if (mounted) _snack('Voucher berhasil diperbarui');
      }
    } catch (e) {
      if (mounted) {
        _snack('Gagal menyimpan voucher. Periksa akses Firestore.');
      }
    }
  }

  Future<void> _toggle(Voucher voucher) async {
    try {
      await _service.toggleVoucherStatus(
        voucher.code,
        !voucher.isActive,
      );

      if (mounted) {
        _snack(
          voucher.isActive
              ? 'Voucher dinonaktifkan'
              : 'Voucher diaktifkan',
        );
      }
    } catch (e) {
      if (mounted) _snack('Gagal mengubah status voucher.');
    }
  }

  Future<void> _delete(Voucher voucher) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text(
          'Hapus voucher?',
          style: TextStyle(fontSize: 17),
        ),
        content: Text(
          'Voucher ${voucher.code} akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor: AdminColors.red,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _service.deleteVoucher(voucher.code);
      if (mounted) _snack('Voucher berhasil dihapus');
    } catch (e) {
      if (mounted) _snack('Gagal menghapus voucher.');
    }
  }

  String _discountLabel(Voucher voucher) {
    if (voucher.discountType == 'percentage') {
      return '${voucher.discountValue}%';
    }

    return rupiah(voucher.discountValue);
  }

  String _dateLabel(Voucher voucher) {
    final format = DateFormat('dd MMM yyyy', 'id_ID');
    return '${format.format(voucher.startAt)} - '
        '${format.format(voucher.endAt)}';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Voucher>>(
      stream: _service.watchAllVouchers(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Gagal memuat voucher.\n${snapshot.error}',
                textAlign: TextAlign.center,
                style: kMutedText,
              ),
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(
              color: AdminColors.orange,
            ),
          );
        }

        final all = snapshot.data!;
        final query = widget.query.trim().toUpperCase();

        final shown = all.where((voucher) {
          return query.isEmpty ||
              voucher.code.contains(query);
        }).toList()
          ..sort((a, b) => a.code.compareTo(b.code));

        final activeCount =
            all.where((v) => v.isActive).length;

        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 760;
            final padding =
                constraints.maxWidth >= 700 ? 28.0 : 16.0;

            return ListView(
              padding: EdgeInsets.fromLTRB(
                padding, 4, padding, 28,
              ),
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${all.length} voucher · '
                      '$activeCount aktif',
                      style: kMutedText.copyWith(fontSize: 13.5),
                    ),
                    FilledButton.icon(
                      onPressed: () => _openForm(),
                      style: adminPrimaryStyle(),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Tambah voucher'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (all.isEmpty)
                  _emptyState()
                else if (shown.isEmpty)
                  const AdminCard(
                    padding: EdgeInsets.all(32),
                    child: Center(
                      child: Text(
                        'Voucher tidak ditemukan.',
                        style: kMutedText,
                      ),
                    ),
                  )
                else
                  AdminCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        if (wide) _header(),
                        for (var i = 0; i < shown.length; i++) ...[
                          if (i > 0 || wide)
                            const Divider(
                              height: 1,
                              color: AdminColors.line,
                            ),
                          _voucherRow(shown[i], wide),
                        ],
                      ],
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _emptyState() {
    return AdminCard(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          const Icon(
            Icons.confirmation_number_outlined,
            size: 42,
            color: AdminColors.muted,
          ),
          const SizedBox(height: 12),
          const Text(
            'Belum ada voucher',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AdminColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Buat voucher diskon pertama untuk pelanggan SOLEA.',
            textAlign: TextAlign.center,
            style: kMutedText,
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () => _openForm(),
            style: adminPrimaryStyle(),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Buat voucher'),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    Widget heading(String text, {double? width}) {
      return SizedBox(
        width: width,
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 0.7,
            fontWeight: FontWeight.w700,
            color: AdminColors.muted,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 12,
      ),
      child: Row(
        children: [
          Expanded(flex: 3, child: heading('KODE VOUCHER')),
          heading('DISKON', width: 110),
          heading('KUOTA', width: 90),
          heading('STATUS', width: 90),
          const SizedBox(width: 100),
        ],
      ),
    );
  }

  Widget _voucherRow(Voucher voucher, bool wide) {
    final available = voucher.usedCount < voucher.usageLimit;
    final active = voucher.isActive;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 13,
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  voucher.code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _dateLabel(voucher),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: kMutedText.copyWith(fontSize: 11),
                ),
                if (!wide) ...[
                  const SizedBox(height: 5),
                  Text(
                    '${_discountLabel(voucher)} · '
                    '${voucher.usedCount}/${voucher.usageLimit} digunakan',
                    style: kMutedText,
                  ),
                ],
              ],
            ),
          ),
          if (wide) ...[
            SizedBox(
              width: 110,
              child: Text(
                _discountLabel(voucher),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AdminColors.ink,
                ),
              ),
            ),
            SizedBox(
              width: 90,
              child: Text(
                '${voucher.usedCount}/${voucher.usageLimit}',
                style: kMutedText,
              ),
            ),
          ],
          SizedBox(
            width: wide ? 90 : 76,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _StatusLabel(
                text: !active
                    ? 'Nonaktif'
                    : available
                        ? 'Aktif'
                        : 'Habis',
                active: active && available,
              ),
            ),
          ),
          SizedBox(
            width: wide ? 100 : 76,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                PopupMenuButton<String>(
                  tooltip: 'Aksi voucher',
                  icon: const Icon(
                    Icons.more_vert,
                    color: AdminColors.ink,
                    size: 20,
                  ),
                  onSelected: (action) {
                    if (action == 'edit') {
                      _openForm(voucher);
                    } else if (action == 'toggle') {
                      _toggle(voucher);
                    } else if (action == 'delete') {
                      _delete(voucher);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Text('Edit voucher'),
                    ),
                    PopupMenuItem(
                      value: 'toggle',
                      child: Text(
                        active ? 'Nonaktifkan' : 'Aktifkan',
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Hapus voucher'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusLabel extends StatelessWidget {
  final String text;
  final bool active;

  const _StatusLabel({
    required this.text,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    final bg = active
        ? AdminColors.greenBg
        : AdminColors.redBg;

    final fg = active
        ? AdminColors.green
        : AdminColors.red;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

// =============================================================
// FORM TAMBAH DAN EDIT VOUCHER
// =============================================================

class _VoucherFormDialog extends StatefulWidget {
  final Voucher? voucher;

  const _VoucherFormDialog({this.voucher});

  @override
  State<_VoucherFormDialog> createState() =>
      _VoucherFormDialogState();
}

class _VoucherFormDialogState
    extends State<_VoucherFormDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _codeController;
  late final TextEditingController _valueController;
  late final TextEditingController _limitController;

  late String _discountType;
  late DateTime _startAt;
  late DateTime _endAt;
  late bool _isActive;

  bool get _isEditing => widget.voucher != null;

  @override
  void initState() {
    super.initState();

    final voucher = widget.voucher;
    final now = DateTime.now();

    _codeController = TextEditingController(
      text: voucher?.code ?? '',
    );
    _valueController = TextEditingController(
      text: voucher?.discountValue.toString() ?? '',
    );
    _limitController = TextEditingController(
      text: voucher?.usageLimit.toString() ?? '100',
    );

    _discountType = voucher?.discountType ?? 'percentage';
    _startAt = voucher?.startAt ?? DateTime(now.year, now.month, now.day);
    _endAt = voucher?.endAt ??
        DateTime(now.year, now.month, now.day + 30, 23, 59, 59);
    _isActive = voucher?.isActive ?? true;
  }

  @override
  void dispose() {
    _codeController.dispose();
    _valueController.dispose();
    _limitController.dispose();
    super.dispose();
  }

  Future<void> _pickDate(bool isStart) async {
    final initial = isStart ? _startAt : _endAt;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: isStart
          ? 'Pilih tanggal mulai'
          : 'Pilih tanggal berakhir',
    );

    if (picked == null) return;

    setState(() {
      if (isStart) {
        _startAt = DateTime(
          picked.year,
          picked.month,
          picked.day,
        );
      } else {
        _endAt = DateTime(
          picked.year,
          picked.month,
          picked.day,
          23,
          59,
          59,
        );
      }
    });
  }

  String _formatDate(DateTime date) {
    return DateFormat('dd MMMM yyyy', 'id_ID').format(date);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    if (!_endAt.isAfter(_startAt)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Tanggal berakhir harus setelah tanggal mulai.',
          ),
        ),
      );
      return;
    }

    final code = _codeController.text.trim().toUpperCase();
    final now = DateTime.now();
    final old = widget.voucher;

    final result = Voucher(
      code: code,
      discountType: _discountType,
      discountValue: int.parse(_valueController.text),
      startAt: _startAt,
      endAt: _endAt,
      usageLimit: int.parse(_limitController.text),
      usedCount: old?.usedCount ?? 0,
      isActive: _isActive,
      createdAt: old?.createdAt ?? now,
      updatedAt: now,
    );

    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy', 'id_ID');

    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      title: Text(
        _isEditing ? 'Edit voucher' : 'Tambah voucher',
        style: const TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: AdminColors.ink,
        ),
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _codeController,
                  readOnly: _isEditing,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 30,
                  decoration: const InputDecoration(
                    labelText: 'Kode voucher',
                    hintText: 'Contoh: SOLEA20',
                    counterText: '',
                  ),
                  validator: (value) {
                    final code = value?.trim().toUpperCase() ?? '';

                    if (code.isEmpty) {
                      return 'Kode voucher wajib diisi.';
                    }

                    if (!RegExp(r'^[A-Z0-9_-]{3,30}$')
                        .hasMatch(code)) {
                      return 'Gunakan 3-30 karakter A-Z, angka, _ atau -.';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 14),

                DropdownButtonFormField<String>(
                  value: _discountType,
                  decoration: const InputDecoration(
                    labelText: 'Jenis diskon',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'percentage',
                      child: Text('Persentase (%)'),
                    ),
                    DropdownMenuItem(
                      value: 'fixed',
                      child: Text('Potongan nominal (Rp)'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _discountType = value);
                    }
                  },
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _valueController,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: _discountType == 'percentage'
                        ? 'Nilai diskon (%)'
                        : 'Nilai diskon (Rp)',
                  ),
                  validator: (value) {
                    final number = int.tryParse(value ?? '');

                    if (number == null || number <= 0) {
                      return 'Masukkan angka lebih dari 0.';
                    }

                    if (_discountType == 'percentage' &&
                        number > 100) {
                      return 'Diskon maksimal 100%.';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 14),

                TextFormField(
                  controller: _limitController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Kuota penggunaan',
                    hintText: 'Contoh: 100',
                  ),
                  validator: (value) {
                    final number = int.tryParse(value ?? '');

                    if (number == null || number <= 0) {
                      return 'Kuota harus lebih dari 0.';
                    }

                    if (widget.voucher != null &&
                        number < widget.voucher!.usedCount) {
                      return 'Kuota tidak boleh kurang dari penggunaan.';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 18),

                const Text(
                  'Masa berlaku voucher',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AdminColors.ink,
                  ),
                ),
                const SizedBox(height: 10),

                _dateButton(
                  label: 'Tanggal mulai',
                  value: _formatDate(_startAt),
                  onTap: () => _pickDate(true),
                ),
                const SizedBox(height: 10),
                _dateButton(
                  label: 'Tanggal berakhir',
                  value: dateFormat.format(_endAt),
                  onTap: () => _pickDate(false),
                ),
                const SizedBox(height: 16),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AdminColors.orange,
                  title: const Text(
                    'Voucher aktif',
                    style: TextStyle(
                      fontSize: 14,
                      color: AdminColors.ink,
                    ),
                  ),
                  subtitle: const Text(
                    'Voucher dapat digunakan pelanggan.',
                    style: kMutedText,
                  ),
                  value: _isActive,
                  onChanged: (value) {
                    setState(() => _isActive = value);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _save,
          style: adminPrimaryStyle(),
          child: Text(_isEditing ? 'Simpan perubahan' : 'Buat voucher'),
        ),
      ],
    );
  }

  Widget _dateButton({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(
            Icons.calendar_month_outlined,
            color: AdminColors.orange,
          ),
        ),
        child: Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            color: AdminColors.ink,
          ),
        ),
      ),
    );
  }
}
