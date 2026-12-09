import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/voucher.dart';
import '../../services/voucher_service.dart';
import 'package:flutter/material.dart';
import 'package:phone_form_field/phone_form_field.dart';

import '../../controllers/auth_controller.dart';
import '../../controllers/cart_controller.dart';
import '../../controllers/order_controller.dart';
import '../../core/app_helpers.dart';
import '../../core/app_routes.dart';
import '../../core/app_theme.dart';
import '../../core/home_button.dart';
import '../../core/osm_address_map.dart';
import '../order/order_page.dart';
import '../../core/breakpoints.dart';

const int _shippingCost = 15000;

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final PhoneController _phone;
  final _address = TextEditingController();

  String _payment = 'Transfer Bank';

  bool _isPlacingOrder = false;
  bool _isLoadingAddress = true;
  bool _userEditedForm = false;

  List<UserAddress> _savedAddresses = const [];
  String? _selectedAddressId;
  double? _selectedLat;
  double? _selectedLng;

  String? _addressLoadWarning;
  // Voucher dan diskon
final TextEditingController _voucherController =
    TextEditingController();
  late final Stream<List<Voucher>> _availableVouchersStream =
      VoucherService().watchAvailableVouchers();

  String? _appliedVoucherCode;
  int _discountAmount = 0;
  bool _isApplyingVoucher = false;
  String? _voucherMessage;

  @override
  void initState() {
    super.initState();

    _name = TextEditingController(
      text: AuthController.currentName ?? '',
    );

    _phone = PhoneController(
    initialValue: PhoneNumber(
      isoCode: IsoCode.ID,
      nsn: '',
    ),
    );

    _loadSavedAddress();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _voucherController.dispose();
    super.dispose();
  }

  // =========================================================
  // MEMUAT ALAMAT UTAMA
  // =========================================================

  PhoneNumber _parsePhoneSafely(String rawPhone) {
    final cleaned = rawPhone.trim();
    if (cleaned.isEmpty) {
      return const PhoneNumber(isoCode: IsoCode.ID, nsn: '');
    }

    try {
      return PhoneNumber.parse(
        cleaned,
        destinationCountry: IsoCode.ID,
      );
    } catch (_) {
      final digits = cleaned.replaceAll(RegExp(r'\D'), '');
      final nsn = digits.startsWith('62')
          ? digits.substring(2)
          : digits.startsWith('0')
              ? digits.substring(1)
              : digits;
      return PhoneNumber(isoCode: IsoCode.ID, nsn: nsn);
    }
  }

  void _applySavedAddress(UserAddress item) {
    _name.text = item.name.isNotEmpty ? item.name : _name.text;
    _phone.value = _parsePhoneSafely(item.phone);
    _address.text = item.address;
    _selectedAddressId = item.id;
    _selectedLat = item.latitude;
    _selectedLng = item.longitude;
  }

  Future<void> _loadSavedAddress({bool forceApply = false}) async {
    try {
      final addresses = await AuthController.loadFirebaseAddresses();

      if (!mounted) return;

      if (addresses.isNotEmpty && (!_userEditedForm || forceApply)) {
        _applySavedAddress(addresses.first);
      } else if (addresses.isEmpty) {
        _selectedAddressId = null;
      }

      setState(() {
        _savedAddresses = addresses;
        _isLoadingAddress = false;
        _addressLoadWarning = null;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isLoadingAddress = false;
        _addressLoadWarning =
            'Alamat tersimpan tidak dapat dimuat. '
            'Silakan isi data pengiriman secara manual.';
      });
    }
  }

  Future<void> _openAddressPage() async {
    await Navigator.of(context).pushNamed(AppRoutes.address);
    if (!mounted) return;
    setState(() {
      _isLoadingAddress = true;
    });
    await _loadSavedAddress(forceApply: true);
  }

  void _markFormEdited(String _) {
    _userEditedForm = true;
  }


Future<void> _applyVoucher() async {
  final code = _voucherController.text.trim().toUpperCase();

  if (code.isEmpty) {
    setState(() {
      _voucherMessage = 'Masukkan kode voucher terlebih dahulu.';
      _appliedVoucherCode = null;
      _discountAmount = 0;
    });
    return;
  }

  if (!RegExp(r'^[A-Z0-9_-]{3,30}$').hasMatch(code)) {
    setState(() {
      _voucherMessage = 'Format kode voucher tidak valid.';
      _appliedVoucherCode = null;
      _discountAmount = 0;
    });
    return;
  }

  final user = AuthController.firebaseUser;

  if (user == null || !AuthController.isVerified(user)) {
    setState(() {
      _voucherMessage = 'Login dan verifikasi email terlebih dahulu.';
      _appliedVoucherCode = null;
      _discountAmount = 0;
    });
    return;
  }

  setState(() {
    _isApplyingVoucher = true;
    _voucherMessage = null;
    _appliedVoucherCode = null;
    _discountAmount = 0;
  });

  try {
    final snapshot = await FirebaseFirestore.instance
        .collection('vouchers')
        .doc(code)
        .get();

    if (!mounted) return;

    if (!snapshot.exists) {
      throw Exception('Kode voucher tidak ditemukan.');
    }

    final voucher = Voucher.fromDoc(snapshot);

    if (!voucher.isAvailable) {
      throw Exception(
        'Voucher tidak aktif, belum berlaku, '
        'kedaluwarsa, atau kuotanya habis.',
      );
    }

    final discount = voucher.calculateDiscount(
      CartController.instance.selectedSubtotal,
    );

    if (discount <= 0) {
      throw Exception(
        'Voucher tidak dapat digunakan untuk keranjang ini.',
      );
    }

    setState(() {
      _appliedVoucherCode = voucher.code;
      _discountAmount = discount;
      _voucherMessage = 'Voucher berhasil digunakan!';
    });
  } catch (e) {
    if (!mounted) return;

    setState(() {
      _appliedVoucherCode = null;
      _discountAmount = 0;
      _voucherMessage = e.toString().replaceFirst('Exception: ', '');
    });
  } finally {
    if (mounted) {
      setState(() {
        _isApplyingVoucher = false;
      });
    }
  }
}


  // =========================================================
  // MEMBUAT PESANAN
  // =========================================================

  Future<void> _placeOrder() async {
    if (_isPlacingOrder) return;

    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    final cart = CartController.instance;

    if (cart.selectedItems.isEmpty) {
      _showMessage('Pilih minimal satu produk untuk dibeli.');
      return;
    }

    final items = cart.selectedSnapshot();

    setState(() {
      _isPlacingOrder = true;
    });

    final error = await OrderController.instance.createOrder(
      items: items,
      shippingCost: _shippingCost,
      customerName: _name.text.trim(),
      phone: _phone.value.international,
      address: _address.text.trim(),
      paymentMethod: _payment,
      voucherCode: _appliedVoucherCode,
      discountAmount: _discountAmount,
    );

    if (!mounted) return;

    setState(() {
      _isPlacingOrder = false;
    });

    if (error != null) {
      _showMessage(error);
      return;
    }

    // Hapus item terpilih dari keranjang hanya setelah Firestore mengonfirmasi
    // bahwa dokumen pesanan berhasil disimpan.
    cart.removeSelected();

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: AppRoutes.orders),
        builder: (_) => const OrderPage(showSuccess: true),
      ),
    );
  }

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
  // UI CHECKOUT
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final cart = CartController.instance;

    return Scaffold(
      backgroundColor: context.sand,
      appBar: AppBar(
        backgroundColor: context.sand,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Checkout',
          style: TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: HomeButton(),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: cart,
        builder: (context, _) {
          if (cart.selectedItems.isEmpty) {
            return _EmptyCheckout(
              onBack: () => Navigator.of(context).maybePop(),
            );
          }

          final subtotal = cart.selectedSubtotal;
          final total = subtotal - _discountAmount + _shippingCost;

          final form = _AddressForm(
            name: _name,
            phone: _phone,
            address: _address,
            payment: _payment,
            isLoadingAddress: _isLoadingAddress,
            addressLoadWarning: _addressLoadWarning,
            savedAddresses: _savedAddresses,
            selectedAddressId: _selectedAddressId,
            latitude: _selectedLat,
            longitude: _selectedLng,
            onSelectSavedAddress: (item) {
              setState(() {
                _userEditedForm = false;
                _applySavedAddress(item);
              });
            },
            onManageAddresses: _openAddressPage,
            onLocationPicked: (pickedAddress, lat, lng) {
              setState(() {
                _userEditedForm = true;
                _selectedLat = lat;
                _selectedLng = lng;
                if (pickedAddress.isNotEmpty) {
                  _address.text = pickedAddress;
                }
              });
            },
            onEdited: _markFormEdited,
            onPaymentChanged: (value) {
              setState(() {
                _payment = value;
              });
            },
          );
          final voucherSection = _VoucherSection(
            controller: _voucherController,
            message: _voucherMessage,
            isApplying: _isApplyingVoucher,
            appliedCode: _appliedVoucherCode,
            discountAmount: _discountAmount,
            availableVouchersStream: _availableVouchersStream,
            onSelectVoucher: (code) {
              _voucherController.text = code;
              _applyVoucher();
            },
            onApply: _applyVoucher,
            onRemove: () {
              setState(() {
                _voucherController.clear();
                _appliedVoucherCode = null;
                _discountAmount = 0;
                _voucherMessage = null;
              });
            },
          );

          final summary = _CheckoutSummary(
            subtotal: subtotal,
            shippingCost: _shippingCost,
            discountAmount: _discountAmount,
            total: total,
            itemCount: cart.selectedTotalItems,
            isSaving: _isPlacingOrder,
            onOrder: _placeOrder,
          );

          return Form(
            key: _formKey,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= Bp.medium;

                if (wide) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      24,
                      10,
                      24,
                      30,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: 1050,
                        ),
                        child: Row(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  form,
                                  const SizedBox(height: 18),
                                  voucherSection,
                                ],
                              ),
                            ),
                            const SizedBox(width: 28),
                            SizedBox(
                              width: 350,
                              child: summary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    30,
                  ),
                  child: Column(
                    children: [
                      form,
                      const SizedBox(height: 18),
                      voucherSection,
                      const SizedBox(height: 18),
                      summary,
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

// ============================================================
// FORM PENGIRIMAN DAN PEMBAYARAN
// ============================================================

class _AddressForm extends StatelessWidget {
  final TextEditingController name;
  final PhoneController phone;
  final TextEditingController address;

  final String payment;
  final bool isLoadingAddress;
  final String? addressLoadWarning;
  final List<UserAddress> savedAddresses;
  final String? selectedAddressId;
  final double? latitude;
  final double? longitude;

  final ValueChanged<UserAddress> onSelectSavedAddress;
  final VoidCallback onManageAddresses;
  final void Function(String address, double lat, double lng) onLocationPicked;
  final ValueChanged<String> onEdited;
  final ValueChanged<String> onPaymentChanged;

  const _AddressForm({
    required this.name,
    required this.phone,
    required this.address,
    required this.payment,
    required this.isLoadingAddress,
    required this.addressLoadWarning,
    required this.savedAddresses,
    required this.selectedAddressId,
    required this.latitude,
    required this.longitude,
    required this.onSelectSavedAddress,
    required this.onManageAddresses,
    required this.onLocationPicked,
    required this.onEdited,
    required this.onPaymentChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Data Pengiriman',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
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
              if (isLoadingAddress) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 12),
              ],

              if (addressLoadWarning != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.pick(const Color(0xFFF5F0E4), const Color(0xFF2B2A22)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    addressLoadWarning!,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: context.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              if (savedAddresses.isNotEmpty) ...[
                Row(
                  children: [
                    Icon(
                      Icons.bookmark_added_outlined,
                      size: 16,
                      color: context.forest,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Alamat tersimpan',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: context.ink,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: onManageAddresses,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Kelola alamat',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: context.forest,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final item in savedAddresses)
                      ChoiceChip(
                        label: Text(
                          item.isPrimary
                              ? '${item.title} (Utama)'
                              : item.title,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: selectedAddressId == item.id
                                ? Colors.white
                                : context.ink,
                          ),
                        ),
                        selected: selectedAddressId == item.id,
                        selectedColor: context.forest,
                        backgroundColor: context.pick(
                          const Color(0xFFF5F3EE),
                          const Color(0xFF242A27),
                        ),
                        side: BorderSide(color: context.line),
                        onSelected: (_) => onSelectSavedAddress(item),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
              ],

              const FieldLabel('Nama penerima'),
              TextFormField(
                controller: name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                onChanged: onEdited,
                decoration: const InputDecoration(
                  hintText: 'Nama lengkap',
                  prefixIcon: Icon(
                    Icons.person_outline_rounded,
                  ),
                ),
                validator: (value) {
                  if (value == null ||
                      value.trim().isEmpty) {
                    return 'Nama wajib diisi.';
                  }

                  if (value.trim().length < 3) {
                    return 'Nama minimal 3 karakter.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 15),

              const FieldLabel('Nomor HP'),
              PhoneFormField(
                controller: phone,
                  countrySelectorNavigator:
                        const CountrySelectorNavigator.dialog(),
                  decoration: const InputDecoration(
                  hintText: 'Nomor HP',
                  prefixIcon: Icon(
                    Icons.phone_outlined,
                  ),
                ),
                onChanged: (_) => onEdited('phone'),
                validator: (phoneNumber) {
                if (phoneNumber == null || !phoneNumber.isValid()) {
                  return 'Nomor HP belum valid.';
                }
                  return null;
                },
              ),

              const SizedBox(height: 15),

              OsmAddressMap(
                latitude: latitude,
                longitude: longitude,
                initialSearchText: address.text,
                onLocationPicked: onLocationPicked,
              ),

              const SizedBox(height: 15),

              const FieldLabel('Alamat lengkap'),
              TextFormField(
                controller: address,
                minLines: 3,
                maxLines: 5,
                textCapitalization:
                    TextCapitalization.sentences,
                onChanged: onEdited,
                decoration: const InputDecoration(
                  hintText:
                      'Jalan, kecamatan, kota, provinsi, kode pos',
                  alignLabelWithHint: true,
                ),
                validator: (value) {
                  if (value == null ||
                      value.trim().length < 10) {
                    return 'Alamat minimal 10 karakter.';
                  }

                  return null;
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        Text(
          'Metode Pembayaran',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 14),

        Material(
          color: context.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: context.line,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: RadioGroup<String>(
            groupValue: payment,
            onChanged: (value) {
              if (value != null) {
                onPaymentChanged(value);
              }
            },
            child: Column(
            children: [
              RadioListTile<String>(
                value: 'Transfer Bank',
                activeColor: context.forest,
                title: const Text(
                  'Transfer Bank',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: const Text('BCA / BRI / Mandiri'),
              ),
              Divider(
                height: 1,
                color: context.line,
              ),
              RadioListTile<String>(
                value: 'E-Wallet',
                activeColor: context.forest,
                title: const Text(
                  'E-Wallet',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: const Text('OVO / DANA / GoPay'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}


class _VoucherSection extends StatelessWidget {
  final TextEditingController controller;
  final String? message;
  final bool isApplying;
  final String? appliedCode;
  final int discountAmount;
  final Stream<List<Voucher>> availableVouchersStream;
  final ValueChanged<String> onSelectVoucher;
  final VoidCallback onApply;
  final VoidCallback onRemove;

  const _VoucherSection({
    required this.controller,
    required this.message,
    required this.isApplying,
    required this.appliedCode,
    required this.discountAmount,
    required this.availableVouchersStream,
    required this.onSelectVoucher,
    required this.onApply,
    required this.onRemove,
  });

  String _shortBenefit(Voucher voucher) {
    if (voucher.discountType == 'percentage') {
      return 'Diskon ${voucher.discountValue}%';
    }
    return 'Potongan ${formatRupiah(voucher.discountValue)}';
  }

  @override
  Widget build(BuildContext context) {
    final applied = appliedCode != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.confirmation_number_outlined,
                color: context.forest,
              ),
              const SizedBox(width: 9),
              Text(
                'Punya kode voucher?',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: context.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  enabled: !isApplying && !applied,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    hintText: 'Masukkan kode voucher',
                    prefixIcon: Icon(Icons.local_offer_outlined),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              if (applied)
                OutlinedButton(
                  onPressed: onRemove,
                  child: const Text('Hapus'),
                )
              else
                
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              onPressed: isApplying ? null : onApply,
              child: isApplying
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Gunakan'),
            ),

            ],
          ),
          if (message != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  applied
                      ? Icons.check_circle_outline
                      : Icons.info_outline,
                  size: 17,
                  color: applied ? Colors.green : Colors.redAccent,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    message!,
                    style: TextStyle(
                      fontSize: 12,
                      color: applied ? Colors.green : Colors.redAccent,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (applied) ...[
            const SizedBox(height: 8),
            Text(
              'Diskon: ${formatRupiah(discountAmount)}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: context.forest,
              ),
            ),
          ],
          StreamBuilder<List<Voucher>>(
            stream: availableVouchersStream,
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
                padding: const EdgeInsets.only(top: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Voucher tersedia (ketuk untuk pakai):',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: context.muted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final voucher in vouchers)
                          ActionChip(
                            avatar: Icon(
                              appliedCode == voucher.code
                                  ? Icons.check_circle_rounded
                                  : Icons.confirmation_number_outlined,
                              size: 16,
                              color: appliedCode == voucher.code
                                  ? context.onForest
                                  : softBadgeText,
                            ),
                            label: Text(
                              '${voucher.code} · ${_shortBenefit(voucher)}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: appliedCode == voucher.code
                                    ? context.onForest
                                    : softBadgeText,
                              ),
                            ),
                            backgroundColor: appliedCode == voucher.code
                                ? context.forest
                                : softBadgeBg,
                            side: BorderSide(
                              color: appliedCode == voucher.code
                                  ? context.forest
                                  : context.line,
                            ),
                            onPressed: isApplying
                                ? null
                                : () => onSelectVoucher(voucher.code),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ============================================================
// RINGKASAN PESANAN
// ============================================================

class _CheckoutSummary extends StatelessWidget {
  final int subtotal;
  final int shippingCost;
  final int total;
  final int itemCount;
  final bool isSaving;
  final VoidCallback onOrder;
  final int discountAmount;

  const _CheckoutSummary({
    required this.subtotal,
    required this.shippingCost,
    required this.total,
    required this.itemCount,
    required this.isSaving,
    required this.onOrder,
    required this.discountAmount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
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
          const Text(
            'Ringkasan pesanan',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '$itemCount item dalam keranjang',
            style: TextStyle(
              fontSize: 12,
              color: context.muted,
            ),
          ),
          const SizedBox(height: 18),

          _Line(
            label: 'Subtotal',
            value: formatRupiah(subtotal),
          ),
          const SizedBox(height: 10),
          _Line(
            label: 'Ongkir',
            value: formatRupiah(shippingCost),
          ),
          if (discountAmount > 0) ...[
            const SizedBox(height: 10),
            _Line(
              label: 'Diskon voucher',
              value: '-${formatRupiah(discountAmount)}',
            ),
          ],

          const Divider(height: 28),

          _Line(
            label: 'Total',
            value: formatRupiah(total),
            bold: true,
          ),

          const SizedBox(height: 18),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: isSaving ? null : onOrder,
              child: isSaving
                  ? const SizedBox(
                      width: 21,
                      height: 21,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Buat Pesanan'),
            ),
          ),

          const SizedBox(height: 12),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 15,
                color: context.muted,
              ),
              SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Pembayaran masih berupa simulasi. '
                  'Belum ada transaksi uang sungguhan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: context.muted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;

  const _Line({
    required this.label,
    required this.value,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontWeight:
          bold ? FontWeight.w900 : FontWeight.w500,
      fontSize: bold ? 17 : 14,
      color: context.ink,
    );

    return Row(
      children: [
        Text(label, style: style),
        const Spacer(),
        Text(value, style: style),
      ],
    );
  }
}

// ============================================================
// KERANJANG KOSONG
// ============================================================

class _EmptyCheckout extends StatelessWidget {
  final VoidCallback onBack;

  const _EmptyCheckout({
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                color: context.card,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(
                Icons.shopping_bag_outlined,
                size: 35,
                color: context.forest,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Keranjang masih kosong',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: context.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tambahkan sepatu ke keranjang sebelum checkout.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.muted,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: 220,
              child: ElevatedButton(
                onPressed: onBack,
                child: const Text('Kembali'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}