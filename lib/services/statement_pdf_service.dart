import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

class StatementPdfService {
  /// សម្អាតតួអក្សរឱ្យសមស្របជាមួយពុម្ពអក្សរស្តង់ដារ PDF ដើម្បីកុំឱ្យចេញប្រអប់ការ៉េ
  static String _safeText(String input, {String fallback = '-'}) {
    final cleaned = input
        .replaceAll(RegExp(r'[^\x20-\x7E]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.isEmpty ? fallback : cleaned;
  }

  static String _formatKhr(double amount) {
    final intStr = amount.round().toString();
    final formatted = intStr.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '$formatted KHR';
  }

  static String _formatDate(dynamic rawTs) {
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

  static String _typeLabel(Map<String, dynamic> tx, String uid) {
    final type = (tx['type'] ?? 'transfer').toString();
    switch (type) {
      case 'deposit':
        return 'Account Deposit';
      case 'withdraw':
        return 'Account Withdrawal';
      case 'exchange':
        return 'Exchange ${tx['fromCurrency'] ?? ''}->${tx['toCurrency'] ?? ''}';
      case 'topup':
        return 'Top-up ${_safeText((tx['provider'] ?? '').toString(), fallback: '')}';
      case 'bill':
        return 'Bill ${_safeText((tx['provider'] ?? '').toString(), fallback: '')}';
      case 'card_payment':
        return 'Card ${_safeText((tx['receiverName'] ?? '').toString(), fallback: '')}';
      case 'savings_in':
        return 'Savings Deposit';
      case 'savings_out':
        return 'Savings Withdraw';
      case 'cashback':
        return 'Rewards Cashback';
      case 'fixed_deposit_open':
        return 'Open Term Deposit';
      case 'fixed_deposit_close':
        return 'Term Deposit Payout';
      default:
        final isOut = tx['senderId'] == uid;
        if (isOut) {
          final target = _safeText(
            (tx['receiverName'] ?? tx['receiverAccount'] ?? '').toString(),
          );
          return 'Transfer to $target';
        } else {
          final source = _safeText(
            (tx['senderName'] ?? tx['senderAccount'] ?? '').toString(),
          );
          return 'Received from $source';
        }
    }
  }

  static bool _isOutgoing(Map<String, dynamic> tx, String uid) {
    final type = (tx['type'] ?? 'transfer').toString();
    return type == 'withdraw' ||
        type == 'topup' ||
        type == 'bill' ||
        type == 'card_payment' ||
        type == 'savings_in' ||
        type == 'fixed_deposit_open' ||
        (type == 'transfer' && tx['senderId'] == uid);
  }

  static Future<void> exportAndShare({
    required String uid,
    required int year,
    required int month, // 0 = All time
  }) async {
    final db = FirebaseFirestore.instance;
    final userSnap = await db.collection('users').doc(uid).get();
    final userData = userSnap.data() ?? {};

    final fullName = _safeText(
      (userData['fullName'] ?? 'My Bank User').toString(),
      fallback: 'My Bank User',
    );
    final accountNumber = (userData['accountNumber'] ?? '-').toString();
    final phone = (userData['phone'] ?? '-').toString();
    final balanceUsd = ((userData['balance'] ?? 0) as num).toDouble();
    final balanceKhr = ((userData['balanceKhr'] ?? 0) as num).toDouble();

    final txSnap = await db
        .collection('transactions')
        .where('participants', arrayContains: uid)
        .orderBy('timestamp', descending: true)
        .get();

    final filtered = txSnap.docs.where((doc) {
      if (month == 0) return true;
      final ts = doc.data()['timestamp'] as Timestamp?;
      if (ts == null) return false;
      final dt = ts.toDate();
      return dt.year == year && dt.month == month;
    }).toList();

    double totalInUsd = 0;
    double totalOutUsd = 0;

    for (final doc in filtered) {
      final tx = doc.data();
      final type = (tx['type'] ?? 'transfer').toString();
      final currency = (tx['currency'] ?? 'USD').toString();
      final amount = ((tx['amount'] ?? 0) as num).toDouble();
      if (type == 'exchange') {
        if (tx['fromCurrency'] == 'USD') totalOutUsd += amount;
        if (tx['toCurrency'] == 'USD') {
          totalInUsd += ((tx['receivedAmount'] ?? 0) as num).toDouble();
        }
      } else if (currency == 'USD') {
        if (_isOutgoing(tx, uid)) {
          totalOutUsd += amount;
        } else {
          totalInUsd += amount;
        }
      }
    }

    final periodLabel = month == 0
        ? 'All Transactions'
        : '${month.toString().padLeft(2, '0')}/$year';
    final now = DateTime.now();
    final generatedDate =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';

    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          // ក្បាលឯកសាររបាយការណ៍ធនាគារ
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
                      'Period: $periodLabel',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'Generated: $generatedDate',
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
          pw.SizedBox(height: 16),

          // ព័ត៌មានគណនី និងសង្ខេបសមតុល្យ
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey300),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Account Holder',
                        style: const pw.TextStyle(
                          fontSize: 9.5,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.Text(
                        fullName,
                        style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Account No: $accountNumber',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                      pw.Text(
                        'Phone: $phone',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#F4F7FB'),
                    border: pw.Border.all(color: PdfColors.grey300),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Current Balance',
                        style: const pw.TextStyle(
                          fontSize: 9.5,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.Text(
                        '\$${balanceUsd.toStringAsFixed(2)} USD',
                        style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        _formatKhr(balanceKhr),
                        style: const pw.TextStyle(fontSize: 10.5),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'In: +\$${totalInUsd.toStringAsFixed(2)} | Out: -\$${totalOutUsd.toStringAsFixed(2)}',
                        style: const pw.TextStyle(
                          fontSize: 9.5,
                          color: PdfColors.grey800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 18),

          pw.Text(
            'Transactions (${filtered.length})',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),

          if (filtered.isEmpty)
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(18),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: PdfColors.grey300),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Text(
                'No transactions recorded for this period.',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(color: PdfColors.grey700),
              ),
            )
          else
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.6),
              columnWidths: const {
                0: pw.FlexColumnWidth(2.2),
                1: pw.FlexColumnWidth(3.4),
                2: pw.FlexColumnWidth(2.4),
                3: pw.FlexColumnWidth(2.0),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#E2E8F0'),
                  ),
                  children: [
                    _cell('Date & Time', bold: true),
                    _cell('Description', bold: true),
                    _cell('Note', bold: true),
                    _cell('Amount', bold: true, right: true),
                  ],
                ),
                ...filtered.map((doc) {
                  final tx = doc.data();
                  final type = (tx['type'] ?? 'transfer').toString();
                  final currency = (tx['currency'] ?? 'USD').toString();
                  final amount = ((tx['amount'] ?? 0) as num).toDouble();
                  final isOut = _isOutgoing(tx, uid);

                  String amtStr;
                  if (type == 'exchange') {
                    final toCur = (tx['toCurrency'] ?? 'KHR').toString();
                    final rec = ((tx['receivedAmount'] ?? 0) as num).toDouble();
                    amtStr = toCur == 'KHR'
                        ? '+${_formatKhr(rec)}'
                        : '+\$${rec.toStringAsFixed(2)}';
                  } else {
                    final raw = currency == 'KHR'
                        ? _formatKhr(amount)
                        : '\$${amount.toStringAsFixed(2)}';
                    amtStr = '${isOut ? '-' : '+'}$raw';
                  }

                  return pw.TableRow(
                    children: [
                      _cell(_formatDate(tx['timestamp'])),
                      _cell(_typeLabel(tx, uid)),
                      _cell(_safeText((tx['note'] ?? '').toString())),
                      _cell(
                        amtStr,
                        bold: true,
                        right: true,
                        color: type == 'exchange'
                            ? PdfColors.blue800
                            : (isOut ? PdfColors.red700 : PdfColors.green700),
                      ),
                    ],
                  );
                }),
              ],
            ),
          pw.SizedBox(height: 18),
          pw.Text(
            'This is a computer-generated statement from My Bank Mobile App.',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
          ),
        ],
      ),
    );

    final bytes = await pdf.save();
    final tempDir = await getTemporaryDirectory();
    final periodFile = month == 0
        ? 'all'
        : '${year}_${month.toString().padLeft(2, '0')}';
    final file = File(
      '${tempDir.path}/MyBank_Statement_${accountNumber}_$periodFile.pdf',
    );
    await file.writeAsBytes(bytes);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: 'My Bank Statement ($periodLabel)',
      ),
    );
  }

  static pw.Widget _cell(
    String text, {
    bool bold = false,
    bool right = false,
    PdfColor? color,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: pw.Text(
        text,
        textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          fontSize: 9,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color ?? PdfColors.black,
        ),
      ),
    );
  }
}
