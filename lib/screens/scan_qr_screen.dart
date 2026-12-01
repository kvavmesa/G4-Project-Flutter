import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';
import 'transfer_screen.dart';

class ScanQrScreen extends StatefulWidget {
  const ScanQrScreen({super.key});

  @override
  State<ScanQrScreen> createState() => _ScanQrScreenState();
}

class _ScanQrScreenState extends State<ScanQrScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  bool _isHandlingResult = false;
  bool _isScanningGallery = false;
  bool _torchOn = false;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.redAccent),
    );
  }

  void _handleQrRawValue(String rawValue) {
    if (_isHandlingResult) return;
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty) return;

    final isEn = AppSettings.isEnglish;
    String account = '';
    double? amount;
    String? currency;
    String? note;

    // ១. សាកល្បងអានទម្រង់ JSON របស់ My Bank KHQR / Split Bill
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          account = (decoded['account'] ?? '').toString().trim();
          final rawCur = (decoded['currency'] ?? '').toString().toUpperCase();
          if (rawCur == 'USD' || rawCur == 'KHR') {
            currency = rawCur;
          }
          final rawAmt = decoded['amount'];
          if (rawAmt is num) {
            amount = rawAmt.toDouble();
          } else if (rawAmt != null) {
            amount = double.tryParse(rawAmt.toString());
          }
          final rawNote = (decoded['note'] ?? '').toString().trim();
          if (rawNote.isNotEmpty) {
            note = rawNote;
          }
        }
      } catch (_) {}
    }

    // ២. បើជាលេខគណនីធម្មតា (ឧ. 001xxxxxx ឬ 002xxxxxx)
    if (account.isEmpty && RegExp(r'^\d{6,16}$').hasMatch(trimmed)) {
      account = trimmed;
      if (trimmed.startsWith('002')) {
        currency = 'KHR';
      } else if (trimmed.startsWith('001')) {
        currency = 'USD';
      }
    }

    if (account.isEmpty) {
      _showError(
        _txt(
          isEn,
          'កូដ QR នេះមិនមែនជាគណនី My Bank KHQR ទេ',
          'This QR code is not a valid My Bank KHQR',
        ),
      );
      return;
    }

    _isHandlingResult = true;
    HapticFeedback.mediumImpact();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => TransferScreen(
          initialAccount: account,
          initialAmount: amount,
          initialCurrency: currency,
          initialNote: note,
        ),
      ),
    );
  }

  void _onDetect(BarcodeCapture capture) {
    if (_isHandlingResult) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && raw.trim().isNotEmpty) {
        _handleQrRawValue(raw);
        return;
      }
    }
  }

  Future<void> _scanFromGallery() async {
    if (_isScanningGallery || _isHandlingResult) return;
    final isEn = AppSettings.isEnglish;

    try {
      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(source: ImageSource.gallery);
      if (image == null) return;

      setState(() => _isScanningGallery = true);

      final BarcodeCapture? capture = await _controller.analyzeImage(
        image.path,
      );

      if (!mounted) return;
      if (capture == null || capture.barcodes.isEmpty) {
        _showError(
          _txt(
            isEn,
            'រកមិនឃើញកូដ QR ក្នុងរូបភាពនេះទេ សូមជ្រើសរូបភាពច្បាស់ជាងនេះ',
            'No QR code found in this image. Please choose a clearer photo.',
          ),
        );
        return;
      }

      for (final barcode in capture.barcodes) {
        final raw = barcode.rawValue;
        if (raw != null && raw.trim().isNotEmpty) {
          _handleQrRawValue(raw);
          return;
        }
      }

      _showError(
        _txt(
          isEn,
          'មិនអាចអានទិន្នន័យពីកូដ QR នេះបានទេ',
          'Could not read data from this QR code',
        ),
      );
    } catch (e) {
      _showError('${_txt(isEn, 'មានបញ្ហា៖', 'Error:')} $e');
    } finally {
      if (mounted) setState(() => _isScanningGallery = false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEn = AppLanguageScope.of(context) == 'en';

    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.45),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(_txt(isEn, 'ស្កេន KHQR ទូទាត់ប្រាក់', 'Scan KHQR')),
        actions: [
          IconButton(
            tooltip: _txt(isEn, 'ពិល', 'Flash'),
            icon: Icon(
              _torchOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              color: _torchOn ? Colors.amberAccent : Colors.white,
            ),
            onPressed: () async {
              await _controller.toggleTorch();
              if (mounted) setState(() => _torchOn = !_torchOn);
            },
          ),
          IconButton(
            tooltip: _txt(isEn, 'ប្តូរកាមេរ៉ា', 'Switch Camera'),
            icon: const Icon(Icons.cameraswitch_rounded),
            onPressed: () => _controller.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),

          // ស៊ុមស្កេន KHQR នៅចំកណ្តាលអេក្រង់
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE1232E),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'KHQR  •  MY BANK',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0088CC).withValues(alpha: 0.35),
                        blurRadius: 18,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _txt(
                      isEn,
                      'តម្រង់កាមេរ៉ាទៅកូដ KHQR ឬរើសរូបពីទូរសព្ទ',
                      'Align KHQR inside frame or upload from gallery',
                    ),
                    style: const TextStyle(color: Colors.white, fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),

          // ប៊ូតុងរើសរូបភាព KHQR ពី Gallery នៅខាងក្រោម
          Positioned(
            left: 24,
            right: 24,
            bottom: 36,
            child: SafeArea(
              child: FilledButton.icon(
                onPressed: _isScanningGallery ? null : _scanFromGallery,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF0F2942),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: _isScanningGallery
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.photo_library_rounded),
                label: Text(
                  _txt(
                    isEn,
                    'រើសរូបភាព KHQR ពីទូរសព្ទ (Upload QR)',
                    'Upload KHQR from Gallery',
                  ),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14.5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
