import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';

/// Halaman pratinjau foto sebelum dikirim ke ruang chat,
/// lengkap dengan kolom caption (opsional) dan tombol kirim.
class PhotoCaptionPage extends StatefulWidget {
  final Uint8List imageBytes;
  final String fileName;
  final String recipientTitle;

  const PhotoCaptionPage({
    super.key,
    required this.imageBytes,
    required this.fileName,
    required this.recipientTitle,
  });

  @override
  State<PhotoCaptionPage> createState() =>
      _PhotoCaptionPageState();
}

class _PhotoCaptionPageState extends State<PhotoCaptionPage> {
  final TextEditingController _captionController =
      TextEditingController();

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop(_captionController.text.trim());
  }

  String _formatSize(int bytes) {
    final kb = bytes / 1024;
    if (kb < 1024) {
      return '${kb.toStringAsFixed(0)} KB';
    }
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final sizeLabel = _formatSize(widget.imageBytes.length);

    return Scaffold(
      backgroundColor: const Color(0xFF0E1311),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E1311),
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Batal',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Kirim Foto',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            Text(
              'Ke ${widget.recipientTitle} · $sizeLabel',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: Colors.white.withValues(alpha: 0.72),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4.0,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.memory(
                        widget.imageBytes,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(
                14,
                10,
                14,
                14,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF171D1A),
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 760,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _captionController,
                          minLines: 1,
                          maxLines: 4,
                          textCapitalization:
                              TextCapitalization.sentences,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _submit(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                          ),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: const Color(0xFF232B27),
                            hintText:
                                'Tambahkan caption (opsional)...',
                            hintStyle: TextStyle(
                              color: Colors.white.withValues(
                                alpha: 0.58,
                              ),
                              fontSize: 14,
                            ),
                            contentPadding:
                                const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(24),
                              borderSide: BorderSide(
                                color: Colors.white.withValues(
                                  alpha: 0.14,
                                ),
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(24),
                              borderSide: const BorderSide(
                                color: AppColors.forestLight,
                                width: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Tooltip(
                        message: 'Kirim foto',
                        child: Material(
                          color: AppColors.forest,
                          shape: const CircleBorder(),
                          child: InkWell(
                            onTap: _submit,
                            customBorder: const CircleBorder(),
                            child: const SizedBox(
                              width: 48,
                              height: 48,
                              child: Icon(
                                Icons.send_rounded,
                                color: Colors.white,
                                size: 21,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
