import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';
import 'receipt_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final TextEditingController _searchController = TextEditingController();

  String _currencyFilter = 'ALL'; // 'ALL', 'USD', 'KHR'
  String _typeFilter = 'all'; // 'all', 'in', 'out'
  bool _isExportingPdf = false;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  String _formatKhr(double amount, {bool asciiOnly = false}) {
    final intStr = amount.round().toString();
    final formatted = intStr.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return asciiOnly ? '$formatted KHR' : '$formatted ៛';
  }

  String _formatDate(dynamic rawTs) {
    if (rawTs is Timestamp) {
      final dt = rawTs.toDate();
      final d = dt.day.toString().padLeft(2, '0');
      final m = dt.month.toString().padLeft(2, '0');
      final h = dt.hour.toString().padLeft(2, '0');
      final min = dt.minute.toString().padLeft(2, '0');
      return '$d/$m/${dt.year} $h:$min';
    }
    return '-';
  }

  /// សម្អាតអក្សរមិនមែន ASCII សម្រាប់ Font ស្តង់ដារក្នុងឯកសារ PDF
  String _pdfSafe(String input, {String fallback = '-'}) {
    final cleaned = input
        .replaceAll(RegExp(r'[^\x20-\x7E]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.isEmpty ? fallback : cleaned;
  }

  bool _isOutgoingTx(Map<String, dynamic> tx, String uid) {
    final type = (tx['type'] ?? 'transfer').toString();
    return type == 'withdraw' ||
        type == 'topup' ||
        type == 'bill' ||
        type == 'card_payment' ||
        type == 'savings_in' ||
        type == 'fixed_deposit_open' ||
        type == 'transfer_out' ||
        type == 'qr_payment' ||
        (type == 'transfer' && tx['senderId'] == uid);
  }

  bool _isIncomingTx(Map<String, dynamic> tx, String uid) {
    final type = (tx['type'] ?? 'transfer').toString();
    return type == 'deposit' ||
        type == 'savings_out' ||
        type == 'cashback' ||
        type == 'fixed_deposit_close' ||
        type == 'transfer_in' ||
        (type == 'transfer' && tx['senderId'] != uid);
  }

  double _txAmount(Map<String, dynamic> tx) {
    final rawAmt = tx['amount'];
    if (rawAmt is num) return rawAmt.toDouble();
    final minor = tx['amountMinor'];
    if (minor is num) return minor.toDouble() / 100.0;
    return 0.0;
  }

  String? _interbankPartnerCode(Map<String, dynamic> tx, bool isOutgoing) {
    final dir = (tx['direction'] ?? '').toString().toLowerCase();
    final fromBank = (tx['fromBankCode'] ?? '').toString().trim().toUpperCase();
    final toBank = (tx['toBankCode'] ?? '').toString().trim().toUpperCase();
    if (dir == 'interbank') {
      final partner = isOutgoing ? toBank : fromBank;
      if (partner.isNotEmpty && partner != 'MYBANK') return partner;
    }
    if (fromBank.isNotEmpty && fromBank != 'MYBANK') return fromBank;
    if (toBank.isNotEmpty && toBank != 'MYBANK') return toBank;
    return null;
  }

  bool _matchesCurrency(Map<String, dynamic> tx) {
    if (_currencyFilter == 'ALL') return true;
    final type = (tx['type'] ?? 'transfer').toString();
    if (type == 'exchange') {
      final fromCur = (tx['fromCurrency'] ?? '').toString().toUpperCase();
      final toCur = (tx['toCurrency'] ?? '').toString().toUpperCase();
      return fromCur == _currencyFilter || toCur == _currencyFilter;
    }
    final currency = (tx['currency'] ?? 'USD').toString().toUpperCase();
    return currency == _currencyFilter;
  }

  bool _matchesType(Map<String, dynamic> tx, String uid) {
    if (_typeFilter == 'all') return true;
    if (_typeFilter == 'in') return _isIncomingTx(tx, uid);
    if (_typeFilter == 'out') return _isOutgoingTx(tx, uid);
    return true;
  }

  bool _matchesSearch(Map<String, dynamic> tx, String query) {
    if (query.isEmpty) return true;
    final q = query.toLowerCase();
    final fields = [
      tx['receiverName'],
      tx['senderName'],
      tx['counterpartyName'],
      tx['counterpartyAccount'],
      tx['fromBankCode'],
      tx['toBankCode'],
      tx['reference'],
      tx['receiverAccount'],
      tx['senderAccount'],
      tx['provider'],
      tx['note'],
      tx['type'],
      tx['currency'],
    ];
    return fields.any((f) => (f ?? '').toString().toLowerCase().contains(q));
  }

  String _pdfDescription(Map<String, dynamic> tx, String uid) {
    final type = (tx['type'] ?? 'transfer').toString();
    final isOut = _isOutgoingTx(tx, uid);

    if (type == 'exchange') {
      return 'Exchange ${tx['fromCurrency'] ?? 'USD'} -> ${tx['toCurrency'] ?? 'KHR'}';
    }
    if (type == 'deposit') return 'Deposit (${tx['currency'] ?? 'USD'})';
    if (type == 'withdraw') return 'Withdrawal (${tx['currency'] ?? 'USD'})';
    if (type == 'cashback') return 'Rewards Cashback';
    if (type == 'fixed_deposit_open') return 'Opened Term Deposit';
    if (type == 'fixed_deposit_close') return 'Term Deposit Payout';
    if (type == 'topup') {
      return 'Mobile Top-up: ${_pdfSafe((tx['provider'] ?? '').toString())}';
    }
    if (type == 'bill') {
      return 'Bill Payment: ${_pdfSafe((tx['provider'] ?? '').toString())}';
    }
    if (type == 'card_payment') {
      return 'Virtual Card: ${_pdfSafe((tx['receiverName'] ?? '').toString())}';
    }
    if (type == 'savings_in') {
      return 'Savings Deposit: ${_pdfSafe((tx['provider'] ?? '').toString())}';
    }
    if (type == 'savings_out') {
      return 'Savings Withdraw: ${_pdfSafe((tx['provider'] ?? '').toString())}';
    }
    if (isOut) {
      final acc = (tx['counterpartyAccount'] ?? tx['receiverAccount'] ?? '')
          .toString();
      final name = _pdfSafe(
        (tx['counterpartyName'] ?? tx['receiverName'] ?? '').toString(),
        fallback: '',
      );
      final bank = _interbankPartnerCode(tx, true);
      final suffix = bank != null ? ' [$bank]' : '';
      return name.isNotEmpty
          ? 'Transfer to $name ($acc)$suffix'
          : 'Transfer to $acc$suffix';
    } else {
      final acc = (tx['counterpartyAccount'] ?? tx['senderAccount'] ?? '')
          .toString();
      final name = _pdfSafe(
        (tx['counterpartyName'] ?? tx['senderName'] ?? '').toString(),
        fallback: '',
      );
      final bank = _interbankPartnerCode(tx, false);
      final suffix = bank != null ? ' [$bank]' : '';
      return name.isNotEmpty
          ? 'Received from $name ($acc)$suffix'
          : 'Received from $acc$suffix';
    }
  }

  String _pdfAmount(Map<String, dynamic> tx, String uid) {
    final type = (tx['type'] ?? 'transfer').toString();
    final amount = ((tx['amount'] ?? 0) as num).toDouble();

    if (type == 'exchange') {
      final fromCur = (tx['fromCurrency'] ?? 'USD').toString();
      final toCur = (tx['toCurrency'] ?? 'KHR').toString();
      final received = ((tx['receivedAmount'] ?? 0) as num).toDouble();
      final fromStr = fromCur == 'KHR'
          ? _formatKhr(amount, asciiOnly: true)
          : '\$${amount.toStringAsFixed(2)}';
      final toStr = toCur == 'KHR'
          ? _formatKhr(received, asciiOnly: true)
          : '\$${received.toStringAsFixed(2)}';
      return '-$fromStr / +$toStr';
    }

    final isOut = _isOutgoingTx(tx, uid);
    final currency = (tx['currency'] ?? 'USD').toString();
    final formatted = currency == 'KHR'
        ? _formatKhr(amount, asciiOnly: true)
        : '\$${amount.toStringAsFixed(2)}';
    return '${isOut ? '-' : '+'}$formatted';
  }

  Future<void> _exportPdfStatement({
    required String uid,
    required Map<String, dynamic> userData,
    required List<QueryDocumentSnapshot> filteredDocs,
  }) async {
    if (_isExportingPdf) return;
    final isEn = AppSettings.isEnglish;
    setState(() => _isExportingPdf = true);

    try {
      final fullName = _pdfSafe(
        (userData['fullName'] ?? 'My Bank User').toString(),
        fallback: 'My Bank User',
      );
      final phone = _pdfSafe((userData['phone'] ?? '-').toString());
      final usdAcc = (userData['accountNumber'] ?? '-').toString();
      final khrAcc = (userData['accountNumberKhr'] ?? '-').toString();
      final balanceUsd = ((userData['balance'] ?? 0) as num).toDouble();
      final balanceKhr = ((userData['balanceKhr'] ?? 0) as num).toDouble();

      double totalInUsd = 0;
      double totalOutUsd = 0;
      double totalInKhr = 0;
      double totalOutKhr = 0;

      for (final doc in filteredDocs) {
        final tx = doc.data() as Map<String, dynamic>;
        final type = (tx['type'] ?? 'transfer').toString();
        final amount = ((tx['amount'] ?? 0) as num).toDouble();

        if (type == 'exchange') {
          final fromCur = (tx['fromCurrency'] ?? 'USD').toString();
          final toCur = (tx['toCurrency'] ?? 'KHR').toString();
          final received = ((tx['receivedAmount'] ?? 0) as num).toDouble();
          if (fromCur == 'USD') totalOutUsd += amount;
          if (fromCur == 'KHR') totalOutKhr += amount;
          if (toCur == 'USD') totalInUsd += received;
          if (toCur == 'KHR') totalInKhr += received;
        } else {
          final cur = (tx['currency'] ?? 'USD').toString();
          if (cur == 'USD') {
            if (_isIncomingTx(tx, uid)) totalInUsd += amount;
            if (_isOutgoingTx(tx, uid)) totalOutUsd += amount;
          } else if (cur == 'KHR') {
            if (_isIncomingTx(tx, uid)) totalInKhr += amount;
            if (_isOutgoingTx(tx, uid)) totalOutKhr += amount;
          }
        }
      }

      final now = DateTime.now();
      final generatedAt =
          '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year} '
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

      final pdf = pw.Document();

      final tableRows = filteredDocs.map((doc) {
        final tx = doc.data() as Map<String, dynamic>;
        final cur = (tx['type'] == 'exchange')
            ? '${tx['fromCurrency']}/${tx['toCurrency']}'
            : (tx['currency'] ?? 'USD').toString();
        return [
          _formatDate(tx['timestamp']),
          cur,
          _pdfDescription(tx, uid),
          _pdfAmount(tx, uid),
        ];
      }).toList();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          build: (pw.Context ctx) => [
            // ក្បាលរបាយការណ៍ធនាគារ
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#002E5D'),
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'MY BANK',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 20,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        'OFFICIAL ACCOUNT STATEMENT',
                        style: const pw.TextStyle(
                          color: PdfColors.grey300,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'Generated: $generatedAt',
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 9.5,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        'Currency Filter: $_currencyFilter',
                        style: const pw.TextStyle(
                          color: PdfColors.grey300,
                          fontSize: 9.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),

            // ព័ត៌មានម្ចាស់គណនី និងលេខគណនី USD + KHR
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        'Account Holder: $fullName',
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                      pw.Text(
                        'Phone: $phone',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 8),
                  pw.Divider(color: PdfColors.grey300),
                  pw.SizedBox(height: 6),
                  pw.Row(
                    children: [
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'USD Account Number',
                              style: const pw.TextStyle(
                                fontSize: 9,
                                color: PdfColors.grey700,
                              ),
                            ),
                            pw.Text(
                              usdAcc,
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              'Current Balance: \$${balanceUsd.toStringAsFixed(2)}',
                              style: const pw.TextStyle(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      pw.Expanded(
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'KHR Account Number',
                              style: const pw.TextStyle(
                                fontSize: 9,
                                color: PdfColors.grey700,
                              ),
                            ),
                            pw.Text(
                              khrAcc,
                              style: pw.TextStyle(
                                fontSize: 11,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 3),
                            pw.Text(
                              'Current Balance: ${_formatKhr(balanceKhr, asciiOnly: true)}',
                              style: const pw.TextStyle(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 12),

            // សង្ខេបចំណូល និងចំណាយតាមចម្រោះ
            pw.Row(
              children: [
                if (_currencyFilter == 'ALL' || _currencyFilter == 'USD')
                  pw.Expanded(
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(10),
                      decoration: pw.BoxDecoration(
                        color: PdfColor.fromHex('#F1F5F9'),
                        borderRadius: pw.BorderRadius.circular(6),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'USD Summary',
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            'In: +\$${totalInUsd.toStringAsFixed(2)}   |   Out: -\$${totalOutUsd.toStringAsFixed(2)}',
                            style: const pw.TextStyle(fontSize: 9.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_currencyFilter == 'ALL') pw.SizedBox(width: 10),
                if (_currencyFilter == 'ALL' || _currencyFilter == 'KHR')
                  pw.Expanded(
                    child: pw.Container(
                      padding: const pw.EdgeInsets.all(10),
                      decoration: pw.BoxDecoration(
                        color: PdfColor.fromHex('#F1F5F9'),
                        borderRadius: pw.BorderRadius.circular(6),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            'KHR Summary',
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            'In: +${_formatKhr(totalInKhr, asciiOnly: true)}   |   Out: -${_formatKhr(totalOutKhr, asciiOnly: true)}',
                            style: const pw.TextStyle(fontSize: 9.5),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            pw.SizedBox(height: 14),

            // តារាងប្រតិបត្តិការ
            pw.Text(
              'Transactions (${filteredDocs.length})',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),

            if (tableRows.isEmpty)
              pw.Text(
                'No transactions found for the selected filter.',
                style: const pw.TextStyle(color: PdfColors.grey600),
              )
            else
              pw.TableHelper.fromTextArray(
                headers: const ['Date', 'Currency', 'Description', 'Amount'],
                data: tableRows,
                headerStyle: pw.TextStyle(
                  color: PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                  fontSize: 9.5,
                ),
                headerDecoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#005B96'),
                ),
                cellStyle: const pw.TextStyle(fontSize: 8.8),
                cellPadding: const pw.EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 5,
                ),
                border: pw.TableBorder.all(
                  color: PdfColors.grey300,
                  width: 0.5,
                ),
                columnWidths: const {
                  0: pw.FlexColumnWidth(2.1),
                  1: pw.FlexColumnWidth(1.2),
                  2: pw.FlexColumnWidth(3.8),
                  3: pw.FlexColumnWidth(2.1),
                },
                cellAlignments: const {
                  0: pw.Alignment.centerLeft,
                  1: pw.Alignment.center,
                  2: pw.Alignment.centerLeft,
                  3: pw.Alignment.centerRight,
                },
              ),
          ],
        ),
      );

      final bytes = await pdf.save();
      final tempDir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final file = File(
        '${tempDir.path}/MyBank_Statement_${_currencyFilter}_$ts.pdf',
      );
      await file.writeAsBytes(bytes);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: _txt(
            isEn,
            'របាយការណ៍ធនាគារ My Bank ($_currencyFilter) - USD: $usdAcc / KHR: $khrAcc',
            'My Bank Statement ($_currencyFilter) - USD: $usdAcc / KHR: $khrAcc',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_txt(isEn, 'បង្កើត PDF បរាជ័យ៖', 'PDF export failed:')} $e',
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isExportingPdf = false);
    }
  }

  void _copyAccount(String currency, String acc, bool isEn) {
    if (acc.isEmpty) return;
    Clipboard.setData(ClipboardData(text: acc));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _txt(
            isEn,
            'បានចម្លងលេខគណនី $currency ($acc)!',
            'Copied $currency Account ($acc)!',
          ),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _buildAccountSummaryBox({
    required String currency,
    required String accNumber,
    required String balanceText,
    required Color accentColor,
    required bool isSelected,
    required Color cardBg,
    required bool isEn,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          setState(() {
            _currencyFilter = isSelected ? 'ALL' : currency;
          });
        },
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected
                  ? accentColor
                  : accentColor.withValues(alpha: 0.25),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      currency,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _copyAccount(currency, accNumber, isEn),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Icon(
                        Icons.copy_rounded,
                        size: 15,
                        color: accentColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                balanceText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 15.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                accNumber.isNotEmpty ? accNumber : '...',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Colors.grey,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isEn = AppLanguageScope.of(context) == 'en';
    final cardColor =
        Theme.of(context).cardTheme.color ??
        Theme.of(context).colorScheme.surface;

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots(),
      builder: (context, userSnap) {
        final userData = (userSnap.data?.data() as Map<String, dynamic>?) ?? {};
        final usdAcc = (userData['accountNumber'] ?? '').toString();
        final khrAcc = (userData['accountNumberKhr'] ?? '').toString();
        final balanceUsd = ((userData['balance'] ?? 0) as num).toDouble();
        final balanceKhr = ((userData['balanceKhr'] ?? 0) as num).toDouble();

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('transactions')
              .where('participants', arrayContains: uid)
              .orderBy('timestamp', descending: true)
              .snapshots(),
          builder: (context, txSnap) {
            final allDocs = txSnap.data?.docs ?? [];
            final query = _searchController.text.trim();

            final filteredDocs = allDocs.where((doc) {
              final tx = doc.data() as Map<String, dynamic>;
              return _matchesCurrency(tx) &&
                  _matchesType(tx, uid) &&
                  _matchesSearch(tx, query);
            }).toList();

            double totalInUsd = 0;
            double totalOutUsd = 0;
            double totalInKhr = 0;
            double totalOutKhr = 0;

            for (final doc in filteredDocs) {
              final tx = doc.data() as Map<String, dynamic>;
              if ((tx['status'] ?? 'success').toString() == 'failed') continue;
              final type = (tx['type'] ?? 'transfer').toString();
              final amount = _txAmount(tx);

              if (type == 'exchange') {
                final fromCur = (tx['fromCurrency'] ?? 'USD').toString();
                final toCur = (tx['toCurrency'] ?? 'KHR').toString();
                final received = ((tx['receivedAmount'] ?? 0) as num)
                    .toDouble();
                if (fromCur == 'USD') totalOutUsd += amount;
                if (fromCur == 'KHR') totalOutKhr += amount;
                if (toCur == 'USD') totalInUsd += received;
                if (toCur == 'KHR') totalInKhr += received;
              } else {
                final cur = (tx['currency'] ?? 'USD').toString();
                if (cur == 'USD') {
                  if (_isIncomingTx(tx, uid)) totalInUsd += amount;
                  if (_isOutgoingTx(tx, uid)) totalOutUsd += amount;
                } else if (cur == 'KHR') {
                  if (_isIncomingTx(tx, uid)) totalInKhr += amount;
                  if (_isOutgoingTx(tx, uid)) totalOutKhr += amount;
                }
              }
            }

            return Scaffold(
              appBar: AppBar(
                title: Text(
                  _txt(isEn, 'ប្រវត្តិប្រតិបត្តិការ', 'Transaction History'),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: FilledButton.tonalIcon(
                      onPressed: _isExportingPdf || !txSnap.hasData
                          ? null
                          : () => _exportPdfStatement(
                              uid: uid,
                              userData: userData,
                              filteredDocs: filteredDocs,
                            ),
                      icon: _isExportingPdf
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.picture_as_pdf_rounded, size: 18),
                      label: const Text(
                        'PDF',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
              body: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // កាតបង្ហាញលេខគណនី USD និង KHR ទាំង ២ (ចុចដើម្បីចម្រោះ ឬចុចរូប Copy)
                        Row(
                          children: [
                            _buildAccountSummaryBox(
                              currency: 'USD',
                              accNumber: usdAcc,
                              balanceText: '\$${balanceUsd.toStringAsFixed(2)}',
                              accentColor: const Color(0xFF0077B6),
                              isSelected: _currencyFilter == 'USD',
                              cardBg: cardColor,
                              isEn: isEn,
                            ),
                            const SizedBox(width: 10),
                            _buildAccountSummaryBox(
                              currency: 'KHR',
                              accNumber: khrAcc,
                              balanceText: _formatKhr(balanceKhr),
                              accentColor: const Color(0xFFE1232E),
                              isSelected: _currencyFilter == 'KHR',
                              cardBg: cardColor,
                              isEn: isEn,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // ប្រអប់ស្វែងរក
                        TextField(
                          controller: _searchController,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: _txt(
                              isEn,
                              'ស្វែងរកឈ្មោះ លេខគណនី ឬចំណាំ...',
                              'Search name, account, or note...',
                            ),
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _searchController.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() {});
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: cardColor,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 0,
                              horizontal: 14,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide(
                                color: Colors.grey.withValues(alpha: 0.25),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // ចម្រោះរូបិយប័ណ្ណ (ទាំងអស់ / USD / KHR)
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              ChoiceChip(
                                label: Text(
                                  _txt(isEn, 'ទាំងអស់', 'All Currencies'),
                                ),
                                selected: _currencyFilter == 'ALL',
                                onSelected: (_) =>
                                    setState(() => _currencyFilter = 'ALL'),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('USD (\$)'),
                                selected: _currencyFilter == 'USD',
                                onSelected: (_) =>
                                    setState(() => _currencyFilter = 'USD'),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('KHR (៛)'),
                                selected: _currencyFilter == 'KHR',
                                onSelected: (_) =>
                                    setState(() => _currencyFilter = 'KHR'),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                width: 1,
                                height: 22,
                                color: Colors.grey.withValues(alpha: 0.3),
                              ),
                              const SizedBox(width: 12),
                              ChoiceChip(
                                label: Text(_txt(isEn, 'ចូល', 'In')),
                                selected: _typeFilter == 'in',
                                onSelected: (sel) => setState(
                                  () => _typeFilter = sel ? 'in' : 'all',
                                ),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: Text(_txt(isEn, 'ចេញ', 'Out')),
                                selected: _typeFilter == 'out',
                                onSelected: (sel) => setState(
                                  () => _typeFilter = sel ? 'out' : 'all',
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        // សរុបចំណូល / ចំណាយតាមរូបិយប័ណ្ណដែលបានជ្រើស
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: cardColor,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.green.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _txt(isEn, 'សរុបប្រាក់ចូល', 'Total In'),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    if (_currencyFilter != 'KHR')
                                      Text(
                                        '+\$${totalInUsd.toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          color: Colors.green,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    if (_currencyFilter != 'USD')
                                      Text(
                                        '+${_formatKhr(totalInKhr)}',
                                        style: const TextStyle(
                                          color: Colors.green,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: cardColor,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.red.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _txt(isEn, 'សរុបប្រាក់ចេញ', 'Total Out'),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    if (_currencyFilter != 'KHR')
                                      Text(
                                        '-\$${totalOutUsd.toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          color: Colors.redAccent,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    if (_currencyFilter != 'USD')
                                      Text(
                                        '-${_formatKhr(totalOutKhr)}',
                                        style: const TextStyle(
                                          color: Colors.redAccent,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // បញ្ជីប្រតិបត្តិការ
                  Expanded(
                    child: !txSnap.hasData
                        ? const Center(child: CircularProgressIndicator())
                        : filteredDocs.isEmpty
                        ? Center(
                            child: Text(
                              _txt(
                                isEn,
                                'រកមិនឃើញប្រតិបត្តិការសម្រាប់ចម្រោះនេះទេ',
                                'No transactions found for this filter',
                              ),
                              style: const TextStyle(color: Colors.grey),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                            itemCount: filteredDocs.length,
                            itemBuilder: (context, index) {
                              final doc = filteredDocs[index];
                              final tx = doc.data() as Map<String, dynamic>;
                              final type = (tx['type'] ?? 'transfer')
                                  .toString();
                              final currency = (tx['currency'] ?? 'USD')
                                  .toString();
                              final amount = _txAmount(tx);
                              final isOutgoing = _isOutgoingTx(tx, uid);
                              final isExchange = type == 'exchange';
                              final partnerBank = _interbankPartnerCode(
                                tx,
                                isOutgoing,
                              );
                              final txStatus = (tx['status'] ?? 'success')
                                  .toString()
                                  .toLowerCase();

                              String title;
                              String subAccount = '';
                              IconData icon;
                              Color color;
                              String amountText;

                              if (isExchange) {
                                final fromCur = (tx['fromCurrency'] ?? 'USD')
                                    .toString();
                                final toCur = (tx['toCurrency'] ?? 'KHR')
                                    .toString();
                                final received =
                                    ((tx['receivedAmount'] ?? 0) as num)
                                        .toDouble();
                                title =
                                    '${_txt(isEn, 'ប្តូរប្រាក់', 'Exchange')} $fromCur → $toCur';
                                icon = Icons.currency_exchange_rounded;
                                color = const Color(0xFF0EA5E9);
                                amountText = toCur == 'KHR'
                                    ? '+${_formatKhr(received)}'
                                    : '+\$${received.toStringAsFixed(2)}';
                              } else {
                                color = txStatus == 'failed'
                                    ? Colors.grey
                                    : (isOutgoing
                                          ? Colors.redAccent
                                          : Colors.green);
                                final amtStr = currency == 'KHR'
                                    ? _formatKhr(amount)
                                    : '\$${amount.toStringAsFixed(2)}';
                                amountText = '${isOutgoing ? '-' : '+'}$amtStr';

                                if (type == 'deposit') {
                                  title =
                                      '${_txt(isEn, 'ដាក់ប្រាក់', 'Deposit')} ($currency)';
                                  icon = Icons.add_circle_outline;
                                } else if (type == 'withdraw') {
                                  title =
                                      '${_txt(isEn, 'ដកប្រាក់', 'Withdraw')} ($currency)';
                                  icon = Icons.atm_rounded;
                                } else if (type == 'cashback') {
                                  title = _txt(
                                    isEn,
                                    'ប្រាក់រង្វាន់ Cashback',
                                    'Rewards Cashback',
                                  );
                                  icon = Icons.stars_rounded;
                                } else if (type == 'fixed_deposit_open') {
                                  title = _txt(
                                    isEn,
                                    'បើកបញ្ញើមានកាលកំណត់',
                                    'Opened Term Deposit',
                                  );
                                  icon = Icons.lock_clock_rounded;
                                } else if (type == 'fixed_deposit_close') {
                                  title = _txt(
                                    isEn,
                                    'ដកបញ្ញើ + ការប្រាក់',
                                    'Term Deposit Payout',
                                  );
                                  icon = Icons.payments_rounded;
                                } else if (type == 'topup') {
                                  title =
                                      '${_txt(isEn, 'បញ្ចូលកាត', 'Top-up')} ${tx['provider'] ?? ''}';
                                  icon = Icons.phone_android_rounded;
                                } else if (type == 'bill') {
                                  title =
                                      '${_txt(isEn, 'បង់វិក្កយបត្រ', 'Bill')} ${tx['provider'] ?? ''}';
                                  icon = Icons.receipt_long_rounded;
                                } else if (type == 'card_payment') {
                                  title =
                                      '${_txt(isEn, 'ទូទាត់កាត', 'Card Pay')} ${tx['receiverName'] ?? ''}';
                                  icon = Icons.credit_card_rounded;
                                } else if (type == 'savings_in') {
                                  title =
                                      '${_txt(isEn, 'ដាក់ប្រាក់សន្សំ', 'Saved')} ${tx['provider'] ?? ''}';
                                  icon = Icons.savings_rounded;
                                } else if (type == 'savings_out') {
                                  title =
                                      '${_txt(isEn, 'ដកពីសន្សំ', 'Savings Out')} ${tx['provider'] ?? ''}';
                                  icon = Icons.savings_outlined;
                                } else if (isOutgoing) {
                                  final name =
                                      (tx['counterpartyName'] ??
                                              tx['receiverName'] ??
                                              '')
                                          .toString();
                                  final acc =
                                      (tx['counterpartyAccount'] ??
                                              tx['receiverAccount'] ??
                                              '')
                                          .toString();
                                  final prefix = type == 'qr_payment'
                                      ? _txt(isEn, 'ស្កេន KHQR', 'QR Pay')
                                      : _txt(isEn, 'ផ្ទេរទៅ', 'To');
                                  title =
                                      '$prefix ${name.isNotEmpty ? name : acc}';
                                  subAccount = acc;
                                  icon = type == 'qr_payment'
                                      ? Icons.qr_code_scanner_rounded
                                      : Icons.arrow_upward_rounded;
                                } else {
                                  final name =
                                      (tx['counterpartyName'] ??
                                              tx['senderName'] ??
                                              '')
                                          .toString();
                                  final acc =
                                      (tx['counterpartyAccount'] ??
                                              tx['senderAccount'] ??
                                              '')
                                          .toString();
                                  title =
                                      '${_txt(isEn, 'ទទួលពី', 'From')} ${name.isNotEmpty ? name : acc}';
                                  subAccount = acc;
                                  icon = Icons.arrow_downward_rounded;
                                }
                              }

                              final dateStr = _formatDate(
                                tx['timestamp'] ?? tx['createdAt'],
                              );
                              final subtitle = subAccount.isNotEmpty
                                  ? '$subAccount • $dateStr'
                                  : dateStr;

                              return Card(
                                color: cardColor,
                                margin: const EdgeInsets.only(bottom: 8),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: ListTile(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ReceiptScreen(
                                          txId: doc.id,
                                          tx: tx,
                                          currentUid: uid,
                                        ),
                                      ),
                                    );
                                  },
                                  leading: CircleAvatar(
                                    backgroundColor: color.withValues(
                                      alpha: 0.14,
                                    ),
                                    child: Icon(icon, color: color, size: 20),
                                  ),
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      if (partnerBank != null) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(
                                              0xFF0D9488,
                                            ).withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          ),
                                          child: Text(
                                            partnerBank,
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF0D9488),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  subtitle: Text(
                                    txStatus == 'failed'
                                        ? '$subtitle • FAILED'
                                        : subtitle,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: txStatus == 'failed'
                                          ? Colors.redAccent
                                          : Colors.grey,
                                    ),
                                  ),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        amountText,
                                        style: TextStyle(
                                          color: color,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        isExchange ? 'FX' : currency,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: currency == 'KHR'
                                              ? const Color(0xFFE1232E)
                                              : const Color(0xFF0077B6),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
