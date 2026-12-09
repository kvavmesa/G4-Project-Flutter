import 'dart:io';
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../services/app_strings.dart';

class ReceiptScreen extends StatefulWidget {
  final String txId;
  final Map<String, dynamic> tx;
  final String currentUid;

  const ReceiptScreen({
    super.key,
    required this.txId,
    required this.tx,
    required this.currentUid,
  });

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  final GlobalKey _receiptKey = GlobalKey();
  bool _isSharing = false;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  String _formatKhr(double amount) {
    final intStr = amount.round().toString();
    final formatted = intStr.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '$formatted ៛';
  }

  String _formatTimestamp(dynamic rawTs) {
    if (rawTs is Timestamp) {
      final dt = rawTs.toDate();
      final d = dt.day.toString().padLeft(2, '0');
      final m = dt.month.toString().padLeft(2, '0');
      final y = dt.year.toString();
      final h = dt.hour.toString().padLeft(2, '0');
      final min = dt.minute.toString().padLeft(2, '0');
      return '$d/$m/$y  $h:$min';
    }
    return '-';
  }

  Future<void> _shareReceiptImage(bool isEn) async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    try {
      final boundary =
          _receiptKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return;

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final tempDir = await getTemporaryDirectory();
      final safeId = widget.txId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
      final file = File('${tempDir.path}/mybank_receipt_$safeId.png');
      await file.writeAsBytes(byteData.buffer.asUint8List());

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: _txt(
            isEn,
            'វិក្កយបត្រប្រតិបត្តិការ My Bank (Ref: ${widget.txId})',
            'My Bank E-Receipt (Ref: ${widget.txId})',
          ),
        ),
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

  Widget _buildRow(String label, String value, {bool boldValue = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Text(
              value.isNotEmpty ? value : '-',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: const Color(0xFF0F172A),
                fontSize: 13.5,
                fontWeight: boldValue ? FontWeight.bold : FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEn = AppLanguageScope.of(context) == 'en';
    final tx = widget.tx;
    final type = (tx['type'] ?? 'transfer').toString();
    final currency = (tx['currency'] ?? 'USD').toString();
    final amount = tx['amount'] is num
        ? (tx['amount'] as num).toDouble()
        : (((tx['amountMinor'] ?? 0) as num).toDouble() / 100.0);

    final isOutgoing =
        type == 'withdraw' ||
        type == 'topup' ||
        type == 'bill' ||
        type == 'card_payment' ||
        type == 'savings_in' ||
        type == 'transfer_out' ||
        type == 'qr_payment' ||
        (type == 'transfer' && tx['senderId'] == widget.currentUid);

    String amountDisplay;
    Color amountColor;
    if (type == 'exchange') {
      final toCur = (tx['toCurrency'] ?? 'KHR').toString();
      final received = ((tx['receivedAmount'] ?? 0) as num).toDouble();
      amountDisplay = toCur == 'KHR'
          ? '+${_formatKhr(received)}'
          : '+\$${received.toStringAsFixed(2)}';
      amountColor = const Color(0xFF0077B6);
    } else {
      final formatted = currency == 'KHR'
          ? _formatKhr(amount)
          : '\$${amount.toStringAsFixed(2)}';
      amountDisplay = '${isOutgoing ? '-' : '+'}$formatted';
      amountColor = isOutgoing ? Colors.redAccent : Colors.green;
    }

    String typeLabel;
    switch (type) {
      case 'deposit':
        typeLabel = _txt(isEn, 'ដាក់ប្រាក់ចូលគណនី', 'Account Deposit');
        break;
      case 'withdraw':
        typeLabel = _txt(isEn, 'ដកប្រាក់ពីគណនី', 'Account Withdrawal');
        break;
      case 'exchange':
        typeLabel = _txt(isEn, 'ប្តូរប្រាក់', 'Currency Exchange');
        break;
      case 'topup':
        typeLabel = _txt(isEn, 'បញ្ចូលកាតទូរស័ព្ទ', 'Mobile Top-up');
        break;
      case 'bill':
        typeLabel = _txt(isEn, 'បង់វិក្កយបត្រ', 'Bill Payment');
        break;
      case 'card_payment':
        typeLabel = _txt(isEn, 'ទូទាត់តាមកាតនិម្មិត', 'Virtual Card Payment');
        break;
      case 'savings_in':
        typeLabel = _txt(isEn, 'ដាក់ប្រាក់សន្សំ', 'Savings Deposit');
        break;
      case 'savings_out':
        typeLabel = _txt(isEn, 'ដកប្រាក់សន្សំ', 'Savings Withdrawal');
        break;
      case 'qr_payment':
        typeLabel = _txt(isEn, 'ទូទាត់ KHQR ឆ្លងធនាគារ', 'Interbank KHQR Payment');
        break;
      case 'transfer_out':
        typeLabel = _txt(isEn, 'ផ្ទេរប្រាក់ឆ្លងធនាគារចេញ', 'Interbank Transfer Out');
        break;
      case 'transfer_in':
        typeLabel = _txt(isEn, 'ទទួលប្រាក់ឆ្លងធនាគារចូល', 'Interbank Transfer In');
        break;
      default:
        typeLabel = isOutgoing
            ? _txt(isEn, 'ផ្ទេរប្រាក់ចេញ', 'Money Transfer')
            : _txt(isEn, 'ទទួលប្រាក់ចូល', 'Money Received');
    }

    final fromBank = (tx['fromBankCode'] ?? '').toString().trim().toUpperCase();
    final toBank = (tx['toBankCode'] ?? '').toString().trim().toUpperCase();
    final reference = (tx['reference'] ?? '').toString().trim();
    final partnerBank = isOutgoing
        ? (toBank.isNotEmpty && toBank != 'MYBANK' ? toBank : '')
        : (fromBank.isNotEmpty && fromBank != 'MYBANK' ? fromBank : '');

    final senderName = (tx['senderName'] ??
            (!isOutgoing ? tx['counterpartyName'] : '') ??
            '')
        .toString();
    final senderAcc = (tx['senderAccount'] ??
            (!isOutgoing ? tx['counterpartyAccount'] : '') ??
            '')
        .toString();
    final receiverName = (tx['receiverName'] ??
            (isOutgoing ? tx['counterpartyName'] : '') ??
            tx['provider'] ??
            '')
        .toString();
    final receiverAcc = (tx['receiverAccount'] ??
            (isOutgoing ? tx['counterpartyAccount'] : '') ??
            '')
        .toString();
    final note = (tx['note'] ?? '').toString();
    final dateStr = _formatTimestamp(tx['timestamp'] ?? tx['createdAt']);

    return Scaffold(
      appBar: AppBar(
        title: Text(_txt(isEn, 'វិក្កយបត្រអេឡិចត្រូនិក', 'E-Receipt')),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ផ្ទាំងវិក្កយបត្រដែលត្រូវបម្លែងជារូបភាព PNG
                RepaintBoundary(
                  key: _receiptKey,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Column(
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              vertical: 20,
                              horizontal: 16,
                            ),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF002E5D), Color(0xFF0077B6)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: Column(
                              children: [
                                const CircleAvatar(
                                  radius: 26,
                                  backgroundColor: Colors.white,
                                  child: Icon(
                                    Icons.check_circle_rounded,
                                    color: Color(0xFF10B981),
                                    size: 38,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'MY BANK',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 2,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _txt(
                                    isEn,
                                    'ប្រតិបត្តិការជោគជ័យ',
                                    'Transaction Successful',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                Text(
                                  amountDisplay,
                                  style: TextStyle(
                                    color: amountColor,
                                    fontSize: 30,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  typeLabel,
                                  style: const TextStyle(
                                    color: Color(0xFF475569),
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Divider(color: Color(0xFFE2E8F0)),
                                _buildRow(
                                  _txt(isEn, 'លេខយោង (Ref ID)', 'Reference ID'),
                                  reference.isNotEmpty
                                      ? reference
                                      : (widget.txId.length > 14
                                            ? widget.txId.substring(0, 14)
                                            : widget.txId),
                                ),
                                if (partnerBank.isNotEmpty)
                                  _buildRow(
                                    _txt(isEn, 'ធនាគារដៃគូ', 'Partner Bank'),
                                    partnerBank,
                                    boldValue: true,
                                  ),
                                _buildRow(
                                  _txt(isEn, 'កាលបរិច្ឆេទ', 'Date & Time'),
                                  dateStr,
                                ),
                                if (senderName.isNotEmpty ||
                                    senderAcc.isNotEmpty)
                                  _buildRow(
                                    _txt(isEn, 'គណនីផ្ញើ', 'From'),
                                    senderName.isNotEmpty &&
                                            senderAcc.isNotEmpty
                                        ? '$senderName\n$senderAcc'
                                        : (senderName.isNotEmpty
                                              ? senderName
                                              : senderAcc),
                                  ),
                                if (receiverName.isNotEmpty ||
                                    receiverAcc.isNotEmpty)
                                  _buildRow(
                                    _txt(isEn, 'គណនីទទួល', 'To'),
                                    receiverName.isNotEmpty &&
                                            receiverAcc.isNotEmpty
                                        ? '$receiverName\n$receiverAcc'
                                        : (receiverName.isNotEmpty
                                              ? receiverName
                                              : receiverAcc),
                                    boldValue: true,
                                  ),
                                if (type == 'exchange')
                                  _buildRow(
                                    _txt(isEn, 'ប្តូរពី', 'Converted From'),
                                    tx['fromCurrency'] == 'KHR'
                                        ? _formatKhr(amount)
                                        : '\$${amount.toStringAsFixed(2)}',
                                  ),
                                if (note.isNotEmpty)
                                  _buildRow(_txt(isEn, 'ចំណាំ', 'Note'), note),
                                const SizedBox(height: 12),
                                const Divider(color: Color(0xFFE2E8F0)),
                                const SizedBox(height: 6),
                                Text(
                                  _txt(
                                    isEn,
                                    'សូមអរគុណដែលបានប្រើប្រាស់សេវាកម្ម My Bank',
                                    'Thank you for banking with My Bank',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // ប៊ូតុង Save / Share វិក្កយបត្រជារូបភាព PNG
                FilledButton.icon(
                  onPressed: _isSharing ? null : () => _shareReceiptImage(isEn),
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
                      'រក្សាទុក / ចែករំលែកវិក្កយបត្រ (PNG)',
                      'Save / Share E-Receipt (PNG)',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: widget.txId));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          _txt(
                            isEn,
                            'បានចម្លងលេខយោងប្រតិបត្តិការរួចរាល់!',
                            'Reference ID copied!',
                          ),
                        ),
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.surface.withValues(alpha: 0.9),
                  ),
                  icon: const Icon(Icons.copy_rounded),
                  label: Text(
                    _txt(
                      isEn,
                      'ចម្លងលេខយោង (Copy Ref ID)',
                      'Copy Reference ID',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
