import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../services/app_strings.dart';
import '../widgets/khqr_card.dart';
import 'split_bill_screen.dart';

class QrScreen extends StatefulWidget {
  final String fullName;
  final String accountNumber;
  final String accountNumberKhr;
  final String phone;

  const QrScreen({
    super.key,
    required this.fullName,
    required this.accountNumber,
    this.accountNumberKhr = '',
    required this.phone,
  });

  @override
  State<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends State<QrScreen> {
  final GlobalKey _qrCardKey = GlobalKey();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();

  String _currency = 'USD';
  double? _requestAmount;
  String _requestNote = '';
  bool _isSharing = false;
  bool _isSaving = false;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  String get _activeAccountNumber {
    if (_currency == 'KHR' && widget.accountNumberKhr.isNotEmpty) {
      return widget.accountNumberKhr;
    }
    return widget.accountNumber;
  }

  String _formatKhr(double amount) {
    final intStr = amount.round().toString();
    final formatted = intStr.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '$formatted ៛';
  }

  String _buildQrPayload() {
    final Map<String, dynamic> payload = {
      'app': 'MYBANK',
      'account': _activeAccountNumber,
      'name': widget.fullName,
      'currency': _currency,
    };
    if (_requestAmount != null && _requestAmount! > 0) {
      payload['amount'] = _requestAmount;
    }
    if (_requestNote.isNotEmpty) {
      payload['note'] = _requestNote;
    }
    return jsonEncode(payload);
  }

  Future<File?> _captureQrFile() async {
    final boundary =
        _qrCardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;

    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;

    final tempDir = await getTemporaryDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = File(
      '${tempDir.path}/MyBank_KHQR_${_activeAccountNumber}_$ts.png',
    );
    await file.writeAsBytes(byteData.buffer.asUint8List());
    return file;
  }

  Future<void> _saveQrToGallery(bool isEn) async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final file = await _captureQrFile();
      if (file == null) return;

      await Gal.putImage(file.path, album: 'My Bank');
      HapticFeedback.mediumImpact();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _txt(
              isEn,
              'បានរក្សាទុករូបភាព KHQR ចូលក្នុង Gallery រួចរាល់!',
              'KHQR saved to your Gallery!',
            ),
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _shareQrImage(bool isEn) async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    try {
      final file = await _captureQrFile();
      if (file == null) return;

      final amountText = _requestAmount != null
          ? (_currency == 'KHR'
                ? _formatKhr(_requestAmount!)
                : '\$${_requestAmount!.toStringAsFixed(2)}')
          : '';
      final shareCaption = amountText.isNotEmpty
          ? 'My Bank KHQR - ${widget.fullName} ($amountText)'
          : 'My Bank KHQR - ${widget.fullName} ($_activeAccountNumber)';

      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], text: shareCaption),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${_txt(isEn, 'មានបញ្ហា៖', 'Error:')} $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  Future<void> _openSetAmountSheet(bool isEn) async {
    _amountController.text = _requestAmount != null
        ? (_currency == 'KHR'
              ? _requestAmount!.round().toString()
              : _requestAmount!.toStringAsFixed(2))
        : '';
    _noteController.text = _requestNote;
    String tempCurrency = _currency;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                MediaQuery.of(sheetContext).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _txt(
                      isEn,
                      'កំណត់ចំនួនទឹកប្រាក់ទារប្រាក់ (KHQR)',
                      'Set Request Money Amount',
                    ),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ChoiceChip(
                        label: const Text('USD (\$)'),
                        selected: tempCurrency == 'USD',
                        onSelected: (_) {
                          setSheetState(() => tempCurrency = 'USD');
                        },
                      ),
                      const SizedBox(width: 12),
                      ChoiceChip(
                        label: const Text('KHR (៛)'),
                        selected: tempCurrency == 'KHR',
                        onSelected: (_) {
                          setSheetState(() => tempCurrency = 'KHR');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _amountController,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: tempCurrency == 'USD'
                          ? _txt(isEn, 'ចំនួនទឹកប្រាក់ (\$)', 'Amount (\$)')
                          : _txt(isEn, 'ចំនួនទឹកប្រាក់ (៛)', 'Amount (៛)'),
                      hintText: tempCurrency == 'USD' ? '10.00' : '40000',
                      prefixIcon: const Icon(Icons.payments_outlined),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _noteController,
                    decoration: InputDecoration(
                      labelText: _txt(
                        isEn,
                        'ចំណាំ (មិនចាំបាច់)',
                        'Note (Optional)',
                      ),
                      hintText: _txt(isEn, 'ឧ. ថ្លៃកាហ្វេ', 'e.g. Coffee'),
                      prefixIcon: const Icon(Icons.note_alt_outlined),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _requestAmount = null;
                              _requestNote = '';
                            });
                            Navigator.pop(sheetContext);
                          },
                          child: Text(_txt(isEn, 'លុបចំនួនប្រាក់', 'Clear')),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            final parsed = double.tryParse(
                              _amountController.text.trim(),
                            );
                            if (parsed == null || parsed <= 0) {
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    _txt(
                                      isEn,
                                      'សូមបញ្ចូលចំនួនទឹកប្រាក់ធំជាង 0',
                                      'Please enter an amount greater than 0',
                                    ),
                                  ),
                                ),
                              );
                              return;
                            }
                            setState(() {
                              _currency = tempCurrency;
                              _requestAmount = parsed;
                              _requestNote = _noteController.text.trim();
                            });
                            Navigator.pop(sheetContext);
                          },
                          child: Text(_txt(isEn, 'បង្កើត QR', 'Apply QR')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEn = AppLanguageScope.of(context) == 'en';
    final hasAmount = _requestAmount != null && _requestAmount! > 0;
    final amountDisplay = hasAmount
        ? (_currency == 'KHR'
              ? _formatKhr(_requestAmount!)
              : '\$${_requestAmount!.toStringAsFixed(2)}')
        : null;
    final surfaceBg = Theme.of(
      context,
    ).colorScheme.surface.withValues(alpha: 0.92);

    return Scaffold(
      appBar: AppBar(
        title: Text(_txt(isEn, 'My KHQR ទទួលប្រាក់', 'My KHQR Receive')),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ChoiceChip(
                      label: const Text('USD (\$)'),
                      selected: _currency == 'USD',
                      onSelected: (_) {
                        setState(() {
                          _currency = 'USD';
                          _requestAmount = null;
                        });
                      },
                    ),
                    const SizedBox(width: 12),
                    ChoiceChip(
                      label: const Text('KHR (៛)'),
                      selected: _currency == 'KHR',
                      onSelected: (_) {
                        setState(() {
                          _currency = 'KHR';
                          _requestAmount = null;
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                RepaintBoundary(
                  key: _qrCardKey,
                  child: KhqrCard(
                    qrData: _buildQrPayload(),
                    fullName: widget.fullName,
                    accountNumber: _activeAccountNumber,
                    currency: _currency,
                    amountDisplay: amountDisplay,
                    note: _requestNote,
                  ),
                ),

                const SizedBox(height: 16),

                FilledButton.icon(
                  onPressed: () => _openSetAmountSheet(isEn),
                  icon: const Icon(Icons.request_quote_rounded),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  label: Text(
                    hasAmount
                        ? _txt(isEn, 'កែប្រែចំនួនទឹកប្រាក់', 'Edit Amount')
                        : _txt(
                            isEn,
                            'កំណត់ចំនួនទឹកប្រាក់ (Request Money)',
                            'Set Amount (Request Money)',
                          ),
                  ),
                ),
                const SizedBox(height: 10),

                FilledButton.tonalIcon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SplitBillScreen(
                          fullName: widget.fullName,
                          accountNumber: widget.accountNumber,
                          accountNumberKhr: widget.accountNumberKhr,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.groups_rounded),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  label: Text(
                    _txt(
                      isEn,
                      'ចែកវិក្កយបត្រជាមួយមិត្តភក្តិ (Split Bill)',
                      'Split Bill with Friends',
                    ),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 10),

                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isSaving
                            ? null
                            : () => _saveQrToGallery(isEn),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          backgroundColor: surfaceBg,
                        ),
                        icon: _isSaving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.download_rounded, size: 19),
                        label: Text(
                          _txt(isEn, 'រក្សាទុក', 'Save'),
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isSharing
                            ? null
                            : () => _shareQrImage(isEn),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          backgroundColor: surfaceBg,
                        ),
                        icon: _isSharing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.share_rounded, size: 19),
                        label: Text(
                          _txt(isEn, 'ចែករំលែក', 'Share'),
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(text: _activeAccountNumber),
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${AppStrings.t('copied_account')} ($_currency: $_activeAccountNumber)',
                              ),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          backgroundColor: surfaceBg,
                        ),
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: Text(
                          _txt(isEn, 'ចម្លង', 'Copy'),
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
