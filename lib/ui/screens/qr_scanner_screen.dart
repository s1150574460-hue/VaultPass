import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/diagnostics/app_diagnostics.dart';
import '../../core/totp/qr_image_decoder.dart';
import '../../l10n/l10n.dart';

/// Live camera QR scanner screen for Android/iOS/macOS with gallery image fallback.
class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _complete(String raw) {
    if (_handled || !mounted) return;
    _handled = true;
    Navigator.pop(context, raw);
  }

  Future<void> _pickFromGallery() async {
    final l10n = context.l10n;
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.image,
        dialogTitle: l10n.totpPickImageTitle,
      );
      if (picked == null || picked.files.single.path == null) return;
      final decoded = await QrImageDecoder.decodeFromFile(
        picked.files.single.path!,
      );
      if (!mounted) return;
      if (decoded != null && decoded.trim().isNotEmpty) {
        _complete(decoded.trim());
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.totpFileNoQr)),
        );
      }
    } on PlatformException catch (e) {
      AppDiagnostics.record(
        'ui.qr_scanner',
        'Gallery QR pick permission/platform error',
        error: e,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.importFailedToast(e.message ?? e.code)),
        ),
      );
    } on FileSystemException catch (e) {
      AppDiagnostics.record(
        'ui.qr_scanner',
        'Gallery QR image file read error',
        error: e,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.importFailedToast(e.message))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(l10n.qrScannerTitle),
        actions: [
          ValueListenableBuilder<MobileScannerState>(
            valueListenable: _controller,
            builder: (ctx, state, _) {
              if (state.torchState == TorchState.unavailable) {
                return const SizedBox.shrink();
              }
              final isOn = state.torchState == TorchState.on;
              return IconButton(
                tooltip: isOn ? l10n.qrFlashOffTooltip : l10n.qrFlashOnTooltip,
                icon: Icon(
                  isOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                ),
                onPressed: _controller.toggleTorch,
              );
            },
          ),
          TextButton.icon(
            onPressed: _pickFromGallery,
            icon: const Icon(Icons.photo_library_outlined, color: Colors.white),
            label: Text(l10n.qrGalleryBtn, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: (capture) {
              for (final barcode in capture.barcodes) {
                final raw = barcode.rawValue;
                if (raw != null && raw.trim().isNotEmpty) {
                  _complete(raw.trim());
                  return;
                }
              }
            },
          ),
          IgnorePointer(
            child: Center(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.lightBlueAccent,
                    width: 2.5,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 42,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  l10n.qrScannerHint,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 12.5),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
