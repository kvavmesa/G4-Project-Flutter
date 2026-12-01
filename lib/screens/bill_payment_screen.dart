import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';
import '../widgets/success_overlay.dart';
import 'receipt_screen.dart';

class BillPaymentScreen extends StatefulWidget {
  const BillPaymentScreen({super.key});

  @override
  State<BillPaymentScreen> createState() => _BillPaymentScreenState();
}

class _BillPaymentScreenState extends State<BillPaymentScreen> {
  final _billIdController = TextEditingController();
  final _amountController = TextEditingController();
  final _pinController = TextEditingController();

  String _selectedBiller = 'EDC';
  String _currency = 'USD';
  bool _isSubmitting = false;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  String _formatKhr(double amount) {
    final intStr = amount.round().toString();
    final formatted = intStr.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '$formatted ៛';
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  Future<void> _submitBill(String uid) async {
    final isEn = AppSettings.isEnglish;
    final billId = _billIdController.text.trim();
    final amount = double.tryParse(_amountController.text.trim());
    final pin = _pinController.text.trim();

    if (billId.isEmpty) {
      _showError(
        _txt(
          isEn,
          'សូមបញ្ចូលលេខកូដអតិថិជន ឬលេខវិក្កយបត្រ',
          'Please enter customer ID or invoice number',
        ),
      );
      return;
    }
    if (amount == null || amount <= 0) {
      _showError(
        _txt(
          isEn,
          'សូមបញ្ចូលចំនួនទឹកប្រាក់ធំជាង 0',
          'Please enter an amount greater than 0',
        ),
      );
      return;
    }
    if (pin.length != 4) {
      _showError(
        _txt(
          isEn,
          'សូមបញ្ចូល PIN ឱ្យគ្រប់ 4 ខ្ទង់',
          'Please enter your 4-digit PIN',
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final db = FirebaseFirestore.instance;
      final userRef = db.collection('users').doc(uid);
      final txRef = db.collection('transactions').doc();
      Map<String, dynamic> receiptTx = {};

      await db.runTransaction((transaction) async {
        final snap = await transaction.get(userRef);
        if (!snap.exists) {
          throw Exception(_txt(isEn, 'រកមិនឃើញគណនីទេ', 'Account not found'));
        }
        final data = snap.data()!;
        final savedPin = (data['pin'] ?? '').toString();
        if (savedPin != pin) {
          throw Exception(
            _txt(isEn, 'លេខ PIN មិនត្រឹមត្រូវទេ', 'Incorrect PIN'),
          );
        }

        final field = _currency == 'KHR' ? 'balanceKhr' : 'balance';
        final bal = ((data[field] ?? 0) as num).toDouble();
        if (bal < amount) {
          throw Exception(
            _txt(
              isEn,
              'សមតុល្យ $_currency មិនគ្រប់គ្រាន់ទេ',
              'Insufficient $_currency balance',
            ),
          );
        }

        transaction.update(userRef, {field: bal - amount});

        final txPayload = {
          'type': 'bill',
          'provider': _selectedBiller,
          'currency': _currency,
          'amount': amount,
          'senderId': uid,
          'senderName': (data['fullName'] ?? '').toString(),
          'senderAccount': (data['accountNumber'] ?? '').toString(),
          'receiverName': '$_selectedBiller ($billId)',
          'participants': [uid],
          'note': '$_selectedBiller • ID: $billId',
          'timestamp': FieldValue.serverTimestamp(),
        };

        transaction.set(txRef, txPayload);
        receiptTx = {...txPayload, 'timestamp': Timestamp.now()};
      });

      if (!mounted) return;
      _pinController.clear();
      final amountStr = _currency == 'KHR'
          ? _formatKhr(amount)
          : '\$${amount.toStringAsFixed(2)}';

      final viewReceipt = await showSuccessOverlay(
        context,
        title: _txt(isEn, 'បង់វិក្កយបត្រជោគជ័យ!', 'Bill Paid Successfully!'),
        amountText: amountStr,
        subtitle: '$_selectedBiller  •  ID: $billId',
        accentColor: const Color(0xFFA855F7),
      );

      if (!mounted) return;
      if (viewReceipt) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) =>
                ReceiptScreen(txId: txRef.id, tx: receiptTx, currentUid: uid),
          ),
        );
      } else {
        Navigator.pop(context);
      }
    } catch (e) {
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  void dispose() {
    _billIdController.dispose();
    _amountController.dispose();
    _pinController.dispose();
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

    final billers = [
      (
        'EDC',
        _txt(isEn, 'អគ្គិសនី EDC', 'EDC Electricity'),
        Icons.bolt_rounded,
        Colors.amber,
      ),
      (
        'PPWSA',
        _txt(isEn, 'រដ្ឋាករទឹក', 'Water Supply'),
        Icons.water_drop_rounded,
        Colors.blue,
      ),
      (
        'Internet',
        _txt(isEn, 'អ៊ីនធឺណិត Wi-Fi', 'Internet / Wi-Fi'),
        Icons.wifi_rounded,
        Colors.purple,
      ),
      (
        'Waste',
        _txt(isEn, 'សំរាម / ផ្សេងៗ', 'Waste & Utilities'),
        Icons.delete_outline_rounded,
        Colors.teal,
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(_txt(isEn, 'បង់វិក្កយបត្រ', 'Bill Payment'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              color: cardColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _txt(isEn, 'ជ្រើសរើសសេវាវិក្កយបត្រ', 'Select Biller'),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 10),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: billers.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            childAspectRatio: 2.35,
                          ),
                      itemBuilder: (context, index) {
                        final item = billers[index];
                        final selected = _selectedBiller == item.$1;
                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () =>
                              setState(() => _selectedBiller = item.$1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: selected
                                  ? item.$4.withValues(alpha: 0.16)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected
                                    ? item.$4
                                    : Colors.grey.withValues(alpha: 0.3),
                                width: selected ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(item.$3, color: item.$4, size: 22),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    item.$2,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _billIdController,
                      decoration: InputDecoration(
                        labelText: _txt(
                          isEn,
                          'លេខកូដអតិថិជន / លេខវិក្កយបត្រ',
                          'Customer ID / Invoice No.',
                        ),
                        prefixIcon: const Icon(Icons.confirmation_num_outlined),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ChoiceChip(
                          label: const Text('USD (\$)'),
                          selected: _currency == 'USD',
                          onSelected: (_) => setState(() => _currency = 'USD'),
                        ),
                        const SizedBox(width: 12),
                        ChoiceChip(
                          label: const Text('KHR (៛)'),
                          selected: _currency == 'KHR',
                          onSelected: (_) => setState(() => _currency = 'KHR'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: _currency == 'USD'
                            ? _txt(isEn, 'ចំនួនទឹកប្រាក់ (\$)', 'Amount (\$)')
                            : _txt(isEn, 'ចំនួនទឹកប្រាក់ (៛)', 'Amount (៛)'),
                        hintText: _currency == 'USD' ? '15.00' : '60000',
                        prefixIcon: const Icon(Icons.payments_outlined),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _pinController,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: _txt(
                          isEn,
                          'បញ្ចូល PIN 4 ខ្ទង់ដើម្បីបញ្ជាក់',
                          'Enter 4-digit PIN to confirm',
                        ),
                        prefixIcon: const Icon(Icons.pin_outlined),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _isSubmitting ? null : () => _submitBill(uid),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF9333EA),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.receipt_long_rounded),
                      label: Text(
                        _txt(isEn, 'បញ្ជាក់ការបង់វិក្កយបត្រ', 'Pay Bill Now'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
