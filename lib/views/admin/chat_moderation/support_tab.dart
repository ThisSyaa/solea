part of '../admin_chat_moderation_page.dart';

/// Tab "Dukungan": daftar thread, detail chat, balasan, kirim voucher.
extension _SupportTab on _AdminChatModerationPageState {
  Future<void> _setResolved(String customerUid, bool resolved) async {
    _update(() {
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
      _update(() {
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

    _update(() => _isSendingReply = true);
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
      if (mounted) _update(() => _isSendingReply = false);
    }
  }

  /// Memilih foto dari galeri, pratinjau + caption, lalu kirim sebagai Admin.
  Future<void> _pickAndSendImage(String customerUid) async {
    if (_isSendingReply) return;
    final navigator = Navigator.of(context);

    XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 960,
        maxHeight: 960,
        imageQuality: 72,
      );
    } catch (_) {
      _snack('Gagal membuka galeri foto.');
      return;
    }
    if (picked == null || !mounted) return;

    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    if (bytes.length > ChatController.maxChatPhotoBytes) {
      _snack('Ukuran foto terlalu besar (maksimal 500 KB). Pilih foto lain.');
      return;
    }

    final row = _findCustomerRow(customerUid);
    final caption = await navigator.push<String>(
      MaterialPageRoute<String>(
        builder: (_) => PhotoCaptionPage(
          imageBytes: bytes,
          fileName: picked!.name,
          recipientTitle: row?.customer.displayName ?? 'Pelanggan',
        ),
      ),
    );
    if (caption == null || !mounted) return; // dibatalkan

    _update(() => _isSendingReply = true);
    try {
      final error = await AdminChatService.sendAdminImageReply(
        customerUid: customerUid,
        bytes: bytes,
        fileName: picked.name,
        caption: caption,
      );
      if (error != null) {
        _snack(error);
      } else if (_resolvedThreadUids.contains(customerUid)) {
        unawaited(_setResolved(customerUid, false));
      }
    } catch (e) {
      _snack('Gagal mengirim foto: $e');
    } finally {
      if (mounted) _update(() => _isSendingReply = false);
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
                            _update(() {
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

    final onLoadMore = widget.onLoadMoreThreads;
    final hasFooter = onLoadMore != null;

    return ListView.separated(
      itemCount: filtered.length + (hasFooter ? 1 : 0),
      separatorBuilder: (_, _) =>
          const Divider(height: 1, color: AdminColors.line),
      itemBuilder: (context, idx) {
        if (hasFooter && idx == filtered.length) {
          return Padding(
            padding: const EdgeInsets.all(12),
            child: OutlinedButton.icon(
              onPressed: onLoadMore,
              icon: const Icon(Icons.history_rounded, size: 18),
              label: const Text('Muat pesan lebih lama'),
            ),
          );
        }
        final t = filtered[idx];
        final row = _findCustomerRow(t.customerUid);
        final displayName = row?.customer.displayName ?? t.latest.authorName;
        final latestOrder =
            (row != null && row.orders.isNotEmpty) ? row.orders.first : null;
        final isResolved = _resolvedThreadUids.contains(t.customerUid);
        final isSelected = selectedUid == t.customerUid;
        final unread = isResolved ? 0 : t.unrepliedCount;

        return InkWell(
          onTap: () => _update(() {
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
                  onPressed: () => _update(() => _mobileInDetail = false),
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
                    _update(() => _showRightPanel = !_showRightPanel);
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
              const SizedBox(width: 8),
              Tooltip(
                message: 'Kirim foto',
                child: InkWell(
                  onTap: _isSendingReply
                      ? null
                      : () => _pickAndSendImage(customerUid),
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
                      Icons.add_photo_alternate_outlined,
                      size: 19,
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
}
