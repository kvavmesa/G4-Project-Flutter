import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../services/app_strings.dart';
import '../services/khqr_codec.dart';
import '../widgets/khqr_card.dart';

class SplitBillScreen extends StatefulWidget {
  final String fullName;
  final String accountNumber;
  final String accountNumberKhr;

  const SplitBillScreen({
    super.key,
    required this.fullName,
    required this.accountNumber,
    this.accountNumberKhr = '',
  });

  @override
  State<SplitBillScreen> createState() => _SplitBillScreenState();
}

class _SplitBillScreenState extends State<SplitBillScreen> {
  final GlobalKey _qrKey = GlobalKey();
  final TextEditingController _totalController = TextEditingController(
    text: '40',
  );
  final TextEditingController _noteController = TextEditingController();

  String _currency = 'USD';
  int _peopleCount = 4;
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

  double get _totalAmount =>
      double.tryParse(_totalController.text.trim()) ?? 0.0;

  double get _perPersonAmount {
    if (_totalAmount <= 0 || _peopleCount <= 0) return 0.0;
    final raw = _totalAmount / _peopleCount;
    if (_currency == 'KHR') {
      return raw.roundToDouble();
    }
    return double.parse(raw.toStringAsFixed(2));
  }

  String _formatMoney(double amount) {
    return _currency == 'KHR'
        ? _formatKhr(amount)
        : '\$${amount.toStringAsFixed(2)}';
  }

  String _buildSplitQrPayload(bool isEn) {
    final note = _noteController.text.trim().isNotEmpty
        ? _noteController.text.trim()
        : _txt(
            isEn,
            'Split Bill ($_peopleCount people)',
            'Split Bill ($_peopleCount people)',
          );
    return KhqrCodec.encode(
      accountNo: _activeAccountNumber,
      ownerName: widget.fullName,
      currency: _currency,
      amount: _perPersonAmount > 0 ? _perPersonAmount : null,
      note: note,
    );
  }

  Future<File?> _captureSplitQrFile() async {
    final boundary =
        _qrKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;

    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return null;

    final tempDir = await getTemporaryDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = File(
      '${tempDir.path}/MyBank_SplitQR_${_activeAccountNumber}_$ts.png',
    );
    await file.writeAsBytes(byteData.buffer.asUint8List());
    return file;
  }

  Future<void> _saveSplitQr(bool isEn) async {
    if (_isSaving || _perPersonAmount <= 0) return;
    setState(() => _isSaving = true);
    try {
      final file = await _captureSplitQrFile();
      if (file == null) return;

      await Gal.putImage(file.path, album: 'My Bank');
      HapticFeedback.mediumImpact();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _txt(
              isEn,
              'បានរក្សាទុក Split Bill KHQR ចូល Gallery រួចរាល់!',
              'Split Bill KHQR saved to Gallery!',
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

  Future<void> _shareSplitQr(bool isEn) async {
    if (_isSharing || _perPersonAmount <= 0) return;
    setState(() => _isSharing = true);
    try {
      final file = await _captureSplitQrFile();
      if (file == null) return;

      final titleNote = _noteController.text.trim().isNotEmpty
          ? ' (${_noteController.text.trim()})'
          : '';
      final caption = _txt(
        isEn,
        'ចែកវិក្កយបត្រ$titleNote៖ សរុប ${_formatMoney(_totalAmount)} ÷ $_peopleCount នាក់ = ${_formatMoney(_perPersonAmount)}/ម្នាក់ • ស្កេន KHQR ដើម្បីបង់ប្រាក់មក ${widget.fullName}',
        'Split Bill$titleNote: Total ${_formatMoney(_totalAmount)} ÷ $_peopleCount = ${_formatMoney(_perPersonAmount)}/person • Scan KHQR to pay ${widget.fullName}',
      );

      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], text: caption),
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

  @override
  void dispose() {
    _totalController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEn = AppLanguageScope.of(context) == 'en';
    final cardColor =
        Theme.of(context).cardTheme.color ??
        Theme.of(context).colorScheme.surface;
    final perPerson = _perPersonAmount;
    final hasValidAmount = perPerson > 0;

    final notePresets = isEn
        ? const ['Lunch', 'Dinner', 'Coffee', 'Party']
        : const ['អាហារថ្ងៃត្រង់', 'ញ៉ាំអីជុំគ្នា', 'កាហ្វេ', 'ជប់លៀង'];

    return Scaffold(
      appBar: AppBar(
        title: Text(_txt(isEn, 'ចែកវិក្កយបត្រ (Split Bill)', 'Split Bill')),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  color: cardColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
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
                                  _totalController.text = '40';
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
                                  _totalController.text = '120000';
                                });
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _totalController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: _currency == 'USD'
                                ? _txt(
                                    isEn,
                                    'ទឹកប្រាក់សរុប (\$)',
                                    'Total Bill Amount (\$)',
                                  )
                                : _txt(
                                    isEn,
                                    'ទឹកប្រាក់សរុប (៛)',
                                    'Total Bill Amount (៛)',
                                  ),
                            prefixIcon: const Icon(Icons.receipt_long_outlined),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _txt(isEn, 'ចំនួនមនុស្សចែក', 'Number of People'),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                              ),
                            ),
                            Row(
                              children: [
                                IconButton.filledTonal(
                                  onPressed: _peopleCount > 2
                                      ? () => setState(() => _peopleCount--)
                                      : null,
                                  icon: const Icon(Icons.remove_rounded),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  child: Text(
                                    '$_peopleCount',
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                IconButton.filledTonal(
                                  onPressed: _peopleCount < 20
                                      ? () => setState(() => _peopleCount++)
                                      : null,
                                  icon: const Icon(Icons.add_rounded),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [2, 3, 4, 5, 6].map((n) {
                            return ChoiceChip(
                              label: Text('$n ${_txt(isEn, 'នាក់', 'ppl')}'),
                              selected: _peopleCount == n,
                              onSelected: (_) =>
                                  setState(() => _peopleCount = n),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _noteController,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: _txt(
                              isEn,
                              'ចំណាំ (ឧ. ថ្លៃញ៉ាំអីជុំគ្នា)',
                              'Note (e.g. Dinner with friends)',
                            ),
                            prefixIcon: const Icon(Icons.note_alt_outlined),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: notePresets.map((label) {
                            return ActionChip(
                              label: Text(
                                label,
                                style: const TextStyle(fontSize: 12),
                              ),
                              onPressed: () {
                                setState(() => _noteController.text = label);
                              },
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                if (hasValidAmount) ...[
                  RepaintBoundary(
                    key: _qrKey,
                    child: KhqrCard(
                      qrData: _buildSplitQrPayload(isEn),
                      fullName: widget.fullName,
                      accountNumber: _activeAccountNumber,
                      currency: _currency,
                      headerLabel: 'KHQR',
                      amountDisplay: _formatMoney(perPerson),
                      subtitle:
                          '${_formatMoney(_totalAmount)} ÷ $_peopleCount ${_txt(isEn, 'នាក់ (ចំណែកម្នាក់ៗ)', 'people (per person)')}',
                      note: _noteController.text.trim(),
                      qrSize: 215,
                    ),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _isSaving
                              ? null
                              : () => _saveSplitQr(isEn),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: cardColor,
                            padding: const EdgeInsets.symmetric(vertical: 14),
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
                          label: Text(_txt(isEn, 'រក្សាទុក', 'Save')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: _isSharing
                              ? null
                              : () => _shareSplitQr(isEn),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          icon: _isSharing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.share_rounded),
                          label: Text(
                            _txt(
                              isEn,
                              'ផ្ញើ QR ទៅមិត្តភក្តិ',
                              'Share Split QR',
                            ),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
