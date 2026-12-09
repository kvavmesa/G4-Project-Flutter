import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';
import '../services/interbank_service.dart';
import '../services/khqr_codec.dart';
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
  bool _isResolvingPartner = false;
  bool _torchOn = false;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: Colors.redAccent),
    );
  }

  Future<void> _handleQrRawValue(String rawValue) async {
    if (_isHandlingResult) return;
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty) return;

    final isEn = AppSettings.isEnglish;
    String bankCode = InterBankService.myBankCode;
    String account = '';
    double? amount;
    String? currency;
    String? note;
    String? receiverName;
    bool isQrPayment = true;

    // ១. អាន និងផ្ទៀងផ្ទាត់ EMVCo KHQR (TLV + CRC-16/CCITT-FALSE)
    if (KhqrCodec.looksLikeEmvKhqr(trimmed)) {
      try {
        final khqr = KhqrCodec.decodeAndVerify(trimmed);
        account = khqr.accountNo;
        amount = khqr.amount;
        currency = khqr.currency;
        note = khqr.note;
        receiverName = khqr.ownerName.isNotEmpty ? khqr.ownerName : null;

        if (khqr.normalizedGui == KhqrCodec.myBankGui) {
          bankCode = InterBankService.myBankCode;
        } else if (khqr.normalizedGui == KhqrCodec.demoBankGui) {
          bankCode = 'DEMOBANK';
        } else {
          final banks = await InterBankService.fetchPartnerBanks();
          final matched = banks.where(
            (b) => b.khqrGui == khqr.normalizedGui,
          );
          if (matched.isNotEmpty) {
            bankCode = matched.first.code;
          } else {
            _showError(
              _txt(
                isEn,
                'មិនស្គាល់ធនាគារក្នុង KHQR (${khqr.gui}) ទេ',
                'Unsupported KHQR bank (${khqr.gui})',
              ),
            );
            return;
          }
        }
      } on KhqrFormatException catch (e) {
        _showError(
          _txt(
            isEn,
            'កូដ KHQR មិនត្រឹមត្រូវទេ (${e.code})',
            'Invalid KHQR code (${e.message})',
          ),
        );
        return;
      }
    }

    // ២. អានទម្រង់ JSON ចាស់ (Fallback compatibility)
    if (account.isEmpty && trimmed.startsWith('{') && trimmed.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmed);
        if (decoded is Map) {
          final rawBank = (decoded['bankCode'] ?? decoded['app'] ?? '')
              .toString()
              .trim()
              .toUpperCase();
          if (rawBank == 'DEMOBANK' ||
              rawBank == 'FRIENDBANK' ||
              rawBank == 'MYBANK') {
            bankCode = rawBank == 'FRIENDBANK' ? 'DEMOBANK' : rawBank;
          }

          account = (decoded['account'] ?? decoded['accountNumber'] ?? '')
              .toString()
              .trim();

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

    // ៣. បើជាលេខគណនីធម្មតា (ឧ. 001xxxxxx ឬ 002xxxxxx)
    if (account.isEmpty && RegExp(r'^\d{6,16}$').hasMatch(trimmed)) {
      account = trimmed;
      isQrPayment = false;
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
          'កូដ QR នេះមិនមែនជាគណនី KHQR ត្រឹមត្រូវទេ',
          'This QR code is not a valid KHQR',
        ),
      );
      return;
    }

    _isHandlingResult = true;
    HapticFeedback.mediumImpact();

    // ៤. បើជា KHQR របស់ធនាគារដៃគូ (DEMOBANK) ត្រូវហៅ Lookup តាម Backend Gateway ជាមុន
    if (bankCode != InterBankService.myBankCode) {
      if (mounted) setState(() => _isResolvingPartner = true);
      try {
        final lookup = await InterBankService.lookupPartnerAccount(
          bankCode: bankCode,
          accountNo: account,
          currency: currency,
        );
        if (!mounted) return;
        if (lookup == null) {
          _isHandlingResult = false;
          setState(() => _isResolvingPartner = false);
          _showError(
            _txt(
              isEn,
              'រកមិនឃើញគណនី $account នៅ $bankCode ទេ',
              'Account $account not found at $bankCode',
            ),
          );
          return;
        }
        receiverName = lookup.ownerName;
        currency = lookup.currency;
      } catch (e) {
        if (!mounted) return;
        _isHandlingResult = false;
        setState(() => _isResolvingPartner = false);
        _showError(e.toString().replaceFirst('Exception: ', ''));
        return;
      } finally {
        if (mounted) setState(() => _isResolvingPartner = false);
      }
    }

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => TransferScreen(
          initialAccount: account,
          initialAmount: amount,
          initialCurrency: currency,
          initialNote: note,
          initialBankCode: bankCode,
          initialReceiverName: receiverName,
          isQrPayment: isQrPayment,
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

          if (_isResolvingPartner)
            Container(
              color: Colors.black.withValues(alpha: 0.65),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: Colors.white),
                    const SizedBox(height: 14),
                    Text(
                      _txt(
                        isEn,
                        'កំពុងផ្ទៀងផ្ទាត់គណនី KHQR...',
                        'Verifying partner KHQR account...',
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
