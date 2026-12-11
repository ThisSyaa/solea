import 'package:flutter/material.dart';

import '../../controllers/auth_controller.dart';
import '../../core/app_theme.dart';
import '../../core/home_button.dart';
import '../../core/osm_address_map.dart';

class AddressPage extends StatefulWidget {
  const AddressPage({super.key});

  @override
  State<AddressPage> createState() => _AddressPageState();
}

class _AddressPageState extends State<AddressPage> {
  static const List<String> _titleSuggestions = [
    'Rumah',
    'Kantor',
    'Kos',
    'Apartemen',
  ];

  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _infoController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();

  List<UserAddress> _addresses = [];
  String? _editingId;
  bool _setAsPrimary = false;
  double? _selectedLat;
  double? _selectedLng;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isEditing = false;
  String? _busyAddressId;

  String? _loadError;

  bool get _hasAddress => _addresses.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _infoController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  // =========================================================
  // LOAD ADDRESSES
  // =========================================================

  Future<void> _loadAddresses({bool closeForm = true}) async {
    try {
      final list = await AuthController.loadFirebaseAddresses();

      if (!mounted) return;

      setState(() {
        _addresses = list;
        if (closeForm) {
          _isEditing = list.isEmpty;
          _editingId = null;
          if (list.isEmpty) {
            _titleController.clear();
            _infoController.clear();
            _nameController.clear();
            _phoneController.clear();
            _addressController.clear();
            _setAsPrimary = true;
            _selectedLat = null;
            _selectedLng = null;
          }
        }
        _isLoading = false;
        _loadError = null;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _loadError = e.toString();
      });
    }
  }

  // =========================================================
  // ADD / EDIT ADDRESS
  // =========================================================

  void _startAdding() {
    _titleController.clear();
    _infoController.clear();
    _nameController.clear();
    _phoneController.clear();
    _addressController.clear();

    setState(() {
      _editingId = null;
      _setAsPrimary = _addresses.isEmpty;
      _selectedLat = null;
      _selectedLng = null;
      _isEditing = true;
    });
  }

  void _startEditing(UserAddress item) {
    _titleController.text = item.title;
    _infoController.text = item.info;
    _nameController.text = item.name;
    _phoneController.text = item.phone;
    _addressController.text = item.address;

    setState(() {
      _editingId = item.id;
      _setAsPrimary = item.isPrimary;
      _selectedLat = item.latitude;
      _selectedLng = item.longitude;
      _isEditing = true;
    });
  }

  void _cancelEditing() {
    if (!_hasAddress) return;

    setState(() {
      _isEditing = false;
      _editingId = null;
    });
  }

  // =========================================================
  // SAVE ADDRESS
  // =========================================================

  Future<void> _saveAddress() async {
    if (_isSaving) return;

    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    final isNew = _editingId == null;

    setState(() {
      _isSaving = true;
    });

    String? error;

    try {
      error = await AuthController.saveFirebaseAddress(
        id: _editingId,
        title: _titleController.text.trim(),
        info: _infoController.text.trim(),
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        address: _addressController.text.trim(),
        isPrimary: _setAsPrimary,
        latitude: _selectedLat,
        longitude: _selectedLng,
      );
    } catch (_) {
      error = 'Terjadi kesalahan saat menyimpan alamat.';
    }

    if (!mounted) return;

    setState(() {
      _isSaving = false;
    });

    if (error != null) {
      _showMessage(error);
      return;
    }

    await _loadAddresses(closeForm: true);

    if (!mounted) return;

    _showMessage(
      isNew ? 'Alamat baru berhasil disimpan.' : 'Alamat berhasil diperbarui.',
    );
  }

  // =========================================================
  // SET PRIMARY / DELETE ADDRESS
  // =========================================================

  Future<void> _setPrimary(UserAddress item) async {
    if (_busyAddressId != null) return;

    setState(() {
      _busyAddressId = item.id;
    });

    final error = await AuthController.setPrimaryFirebaseAddress(item.id);

    if (!mounted) return;

    setState(() {
      _busyAddressId = null;
    });

    if (error != null) {
      _showMessage(error);
      return;
    }

    await _loadAddresses(closeForm: true);

    if (!mounted) return;

    _showMessage('${item.title} dijadikan alamat utama.');
  }

  Future<void> _confirmDelete(UserAddress item) async {
    if (_busyAddressId != null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: context.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Hapus alamat',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text(
            'Yakin ingin menghapus alamat "${item.title}"?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                'Batal',
                style: TextStyle(color: context.ink),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.danger,
                foregroundColor: context.onDanger,
                elevation: 0,
              ),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _busyAddressId = item.id;
    });

    final error = await AuthController.deleteFirebaseAddress(item.id);

    if (!mounted) return;

    setState(() {
      _busyAddressId = null;
    });

    if (error != null) {
      _showMessage(error);
      return;
    }

    await _loadAddresses(closeForm: true);

    if (!mounted) return;

    _showMessage('Alamat berhasil dihapus.');
  }

  // =========================================================
  // SNACKBAR
  // =========================================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // =========================================================
  // UI
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.sand,
      appBar: AppBar(
        backgroundColor: context.sand,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        title: Text(
          'Alamat Saya',
          style: TextStyle(
            color: context.ink,
            fontSize: 18,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        actions: const [
          HomeButton(),
          SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(
          color: context.forest,
        ),
      );
    }

    if (_loadError != null) {
      return _buildErrorState();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            20,
            12,
            20,
            32,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 650,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPageHeader(),
                  const SizedBox(height: 26),
                  if (_isEditing)
                    _buildAddressForm()
                  else ...[
                    _buildSavedAddresses(),
                    const SizedBox(height: 18),
                    _buildAddressNote(),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // PAGE HEADER
  // =========================================================

  Widget _buildPageHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 7,
          ),
          decoration: BoxDecoration(
            color: context.pick(
              const Color(0xFFE8E4DA),
              const Color(0xFF2B312E),
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.local_shipping_outlined,
                size: 14,
                color: context.forestDeep,
              ),
              const SizedBox(width: 6),
              Text(
                'PENGIRIMAN',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: context.forestDeep,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          _isEditing
              ? (_editingId != null ? 'Edit alamat' : 'Tambah alamat baru')
              : 'Alamat Saya',
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w800,
            color: context.ink,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          _isEditing
              ? 'Pastikan judul, keterangan, detail alamat, dan kontak kamu benar.'
              : 'Alamat yang kamu gunakan untuk menerima pesanan SOLEA.',
          style: TextStyle(
            fontSize: 13,
            height: 1.6,
            color: context.muted,
          ),
        ),
      ],
    );
  }

  // =========================================================
  // EMPTY / SAVED ADDRESS CARDS
  // =========================================================

  Widget _buildSavedAddresses() {
    if (!_hasAddress) {
      return _buildEmptyAddress();
    }

    return Column(
      children: [
        for (int i = 0; i < _addresses.length; i++) ...[
          _buildAddressCard(_addresses[i]),
          const SizedBox(height: 16),
        ],
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton.icon(
            onPressed: _busyAddressId != null ? null : _startAdding,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Tambah alamat baru'),
          ),
        ),
      ],
    );
  }

  Widget _buildAddressCard(UserAddress item) {
    final isBusy = _busyAddressId == item.id;
    final subtitleText = item.info.isNotEmpty
        ? item.info
        : (item.isPrimary
            ? 'Alamat utama akun kamu'
            : 'Alamat pengiriman tersimpan');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: context.line,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: context.pick(
                    const Color(0xFFF0EEE8),
                    const Color(0xFF2B312E),
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.location_on_outlined,
                  color: context.forest,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: context.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitleText,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (item.isPrimary)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: context.pick(
                      const Color(0xFFE5EFE9),
                      const Color(0xFF202B26),
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'UTAMA',
                    style: TextStyle(
                      color: context.forestDeep,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Divider(
              color: context.line,
              height: 1,
            ),
          ),
          Text(
            item.name,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: context.ink,
            ),
          ),
          const SizedBox(height: 7),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.phone_outlined,
                size: 17,
                color: context.muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.phone,
                  style: TextStyle(
                    fontSize: 13,
                    color: context.muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.home_outlined,
                size: 18,
                color: context.muted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.address,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.7,
                    color: context.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: isBusy ? null : () => _startEditing(item),
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 17,
                    ),
                    label: const Text('Edit alamat'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.forestDeep,
                      side: BorderSide(
                        color: context.line,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ),
              if (!item.isPrimary) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: isBusy ? null : () => _setPrimary(item),
                      icon: isBusy
                          ? SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: context.forest,
                              ),
                            )
                          : const Icon(
                              Icons.check_circle_outline_rounded,
                              size: 17,
                            ),
                      label: const Text('Jadikan utama'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: context.forestDeep,
                        side: BorderSide(
                          color: context.line,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              SizedBox(
                height: 46,
                width: 46,
                child: OutlinedButton(
                  onPressed: isBusy ? null : () => _confirmDelete(item),
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.zero,
                    foregroundColor: context.danger,
                    side: BorderSide(
                      color: context.line,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Tooltip(
                    message: 'Hapus alamat',
                    child: Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyAddress() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 38,
      ),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: context.line,
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: context.pick(
                const Color(0xFFF0EEE8),
                const Color(0xFF2B312E),
              ),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.location_on_outlined,
              size: 35,
              color: context.forest,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Belum ada alamat tersimpan',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: context.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tambahkan alamat pengiriman agar pesanan sepatu kamu bisa sampai ke tujuan.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.6,
              color: context.muted,
            ),
          ),
          const SizedBox(height: 23),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _startAdding,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah alamat'),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // ADDRESS FORM
  // =========================================================

  Widget _buildAddressForm() {
    final showPrimarySwitch = _hasAddress &&
        (_editingId == null ||
            !_addresses.any(
              (item) => item.id == _editingId && item.isPrimary,
            ));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: context.line,
        ),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.bookmark_border_rounded,
                  size: 21,
                  color: context.forest,
                ),
                const SizedBox(width: 9),
                Text(
                  'Judul & keterangan alamat',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: context.ink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            const FieldLabel('Judul alamat'),
            TextFormField(
              controller: _titleController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'Contoh: Rumah, Kantor, Kos',
                prefixIcon: Icon(
                  Icons.label_outline_rounded,
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Judul alamat wajib diisi.';
                }

                if (value.trim().length < 2) {
                  return 'Judul alamat minimal 2 karakter.';
                }

                return null;
              },
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final label in _titleSuggestions)
                  ActionChip(
                    label: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: context.forestDeep,
                      ),
                    ),
                    backgroundColor: context.pick(
                      const Color(0xFFF0EEE8),
                      const Color(0xFF2B312E),
                    ),
                    side: BorderSide(color: context.line),
                    onPressed: () {
                      setState(() {
                        _titleController.text = label;
                      });
                    },
                  ),
              ],
            ),

            const SizedBox(height: 19),

            const FieldLabel('Keterangan / informasi alamat'),
            TextFormField(
              controller: _infoController,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'Contoh: Alamat utama, dekat gerbang hijau, titip satpam',
                prefixIcon: Icon(
                  Icons.notes_rounded,
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Divider(
                color: context.line,
                height: 1,
              ),
            ),

            Row(
              children: [
                Icon(
                  Icons.contact_page_outlined,
                  size: 21,
                  color: context.forest,
                ),
                const SizedBox(width: 9),
                Text(
                  'Informasi penerima',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: context.ink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            const FieldLabel('Nama penerima'),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'Masukkan nama lengkap',
                prefixIcon: Icon(
                  Icons.person_outline_rounded,
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Nama penerima wajib diisi.';
                }

                if (value.trim().length < 3) {
                  return 'Nama minimal 3 karakter.';
                }

                return null;
              },
            ),

            const SizedBox(height: 19),

            const FieldLabel('Nomor HP'),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'Contoh: 081234567890',
                prefixIcon: Icon(
                  Icons.phone_outlined,
                ),
              ),
              validator: (value) {
                final phone = value?.trim() ?? '';
                final digits = phone.replaceAll(RegExp(r'\D'), '');

                if (phone.isEmpty) {
                  return 'Nomor HP wajib diisi.';
                }

                if (digits.length < 8) {
                  return 'Masukkan nomor HP yang valid.';
                }

                return null;
              },
            ),

            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Divider(
                color: context.line,
                height: 1,
              ),
            ),

            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  size: 21,
                  color: context.forest,
                ),
                const SizedBox(width: 9),
                Text(
                  'Detail alamat',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: context.ink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              'Cantumkan jalan, nomor rumah, RT/RW, kelurahan, kecamatan, kota, provinsi, dan kode pos jika tersedia.',
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: context.muted,
              ),
            ),
            const SizedBox(height: 18),

            OsmAddressMap(
              latitude: _selectedLat,
              longitude: _selectedLng,
              initialSearchText: _addressController.text,
              onLocationPicked: (pickedAddress, lat, lng) {
                setState(() {
                  _selectedLat = lat;
                  _selectedLng = lng;
                  if (pickedAddress.isNotEmpty) {
                    _addressController.text = pickedAddress;
                  }
                });
              },
            ),

            const SizedBox(height: 18),

            const FieldLabel('Alamat lengkap'),
            TextFormField(
              controller: _addressController,
              minLines: 4,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText:
                    'Jalan, nomor rumah, kelurahan, kecamatan, kota, provinsi...',
                alignLabelWithHint: true,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Alamat lengkap wajib diisi.';
                }

                if (value.trim().length < 10) {
                  return 'Alamat minimal 10 karakter.';
                }

                return null;
              },
            ),

            if (showPrimarySwitch) ...[
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  color: context.pick(
                    const Color(0xFFF5F3EE),
                    const Color(0xFF242A27),
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.line),
                ),
                child: SwitchListTile(
                  value: _setAsPrimary,
                  onChanged: _isSaving
                      ? null
                      : (value) {
                          setState(() {
                            _setAsPrimary = value;
                          });
                        },
                  activeThumbColor: context.forest,
                  title: Text(
                    'Jadikan alamat utama',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: context.ink,
                    ),
                  ),
                  subtitle: Text(
                    'Digunakan otomatis saat checkout pesanan.',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.muted,
                    ),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveAddress,
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        _editingId == null
                            ? 'Simpan alamat baru'
                            : 'Simpan alamat',
                      ),
              ),
            ),

            if (_hasAddress) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: TextButton(
                  onPressed: _isSaving ? null : _cancelEditing,
                  child: const Text('Batal'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // =========================================================
  // NOTE
  // =========================================================

  Widget _buildAddressNote() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: context.pick(const Color(0xFFEDEAE2), const Color(0xFF2B312E)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: context.forestDeep,
            size: 19,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              'Pastikan alamat dan nomor HP sudah benar agar kurir dapat menghubungi kamu saat pengiriman.',
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: context.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // ERROR STATE
  // =========================================================

  Widget _buildErrorState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 420,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: context.pick(
                    const Color(0xFFEDEAE2),
                    const Color(0xFF2B312E),
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.cloud_off_outlined,
                  size: 32,
                  color: context.forest,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Alamat belum bisa dimuat',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: context.ink,
                ),
              ),
              const SizedBox(height: 9),
              Text(
                'Periksa koneksi internet dan sesi akun kamu, lalu coba lagi.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.6,
                  color: context.muted,
                ),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      _isLoading = true;
                      _loadError = null;
                    });

                    _loadAddresses();
                  },
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Coba lagi'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
