import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';
import '../widgets/success_overlay.dart';
import 'receipt_screen.dart';

class ExchangeScreen extends StatefulWidget {
  const ExchangeScreen({super.key});

  @override
  State<ExchangeScreen> createState() => _ExchangeScreenState();
}

class _ExchangeScreenState extends State<ExchangeScreen> {
  static const double _rate = 4000.0;
  final TextEditingController _amountController = TextEditingController();
  String _fromCurrency = 'USD';
  bool _isSubmitting = false;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  String get _toCurrency => _fromCurrency == 'USD' ? 'KHR' : 'USD';

  String _formatKhr(double amount) {
    final intStr = amount.round().toString();
    final formatted = intStr.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '$formatted ៛';
  }

  double _convertAmount(double input) {
    if (_fromCurrency == 'USD') {
      return (input * _rate).roundToDouble();
    }
    return double.parse((input / _rate).toStringAsFixed(2));
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  Future<void> _submitExchange(String uid) async {
    final isEn = AppSettings.isEnglish;
    final amount = double.tryParse(_amountController.text.trim());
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

    final received = _convertAmount(amount);
    if (received <= 0) {
      _showError(
        _txt(
          isEn,
          'ចំនួនទឹកប្រាក់តូចពេកមិនអាចប្តូរបានទេ',
          'Amount is too small to convert',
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
        final fromField = _fromCurrency == 'USD' ? 'balance' : 'balanceKhr';
        final toField = _toCurrency == 'USD' ? 'balance' : 'balanceKhr';
        final fromBal = ((data[fromField] ?? 0) as num).toDouble();
        final toBal = ((data[toField] ?? 0) as num).toDouble();

        if (fromBal < amount) {
          throw Exception(
            _txt(
              isEn,
              'សមតុល្យ $_fromCurrency មិនគ្រប់គ្រាន់ទេ',
              'Insufficient $_fromCurrency balance',
            ),
          );
        }

        transaction.update(userRef, {
          fromField: fromBal - amount,
          toField: toBal + received,
        });

        final txPayload = {
          'type': 'exchange',
          'currency': _fromCurrency,
          'fromCurrency': _fromCurrency,
          'toCurrency': _toCurrency,
          'amount': amount,
          'receivedAmount': received,
          'rate': _rate,
          'senderId': uid,
          'senderName': (data['fullName'] ?? '').toString(),
          'senderAccount': (data['accountNumber'] ?? '').toString(),
          'participants': [uid],
          'pointsClaimed': true,
          'note': '$_fromCurrency → $_toCurrency (1 USD = 4,000 ៛)',
          'timestamp': FieldValue.serverTimestamp(),
        };

        transaction.set(txRef, txPayload);
        receiptTx = {...txPayload, 'timestamp': Timestamp.now()};
      });

      if (!mounted) return;
      _amountController.clear();
      final receivedStr = _toCurrency == 'KHR'
          ? '+${_formatKhr(received)}'
          : '+\$${received.toStringAsFixed(2)}';
      final fromStr = _fromCurrency == 'KHR'
          ? _formatKhr(amount)
          : '\$${amount.toStringAsFixed(2)}';

      final viewReceipt = await showSuccessOverlay(
        context,
        title: _txt(isEn, 'ប្តូរប្រាក់បានជោគជ័យ!', 'Exchange Successful!'),
        amountText: receivedStr,
        subtitle: '$fromStr  →  $receivedStr',
        accentColor: const Color(0xFF06B6D4),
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
      }
    } catch (e) {
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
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

    final parsed = double.tryParse(_amountController.text.trim()) ?? 0;
    final converted = parsed > 0 ? _convertAmount(parsed) : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: Text(_txt(isEn, 'ប្តូរប្រាក់ (USD ↔ KHR)', 'Currency Exchange')),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StreamBuilder<DocumentSnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .doc(uid)
                      .snapshots(),
                  builder: (context, snapshot) {
                    final data =
                        (snapshot.data?.data() as Map<String, dynamic>?) ?? {};
                    final usd = ((data['balance'] ?? 0) as num).toDouble();
                    final khr = ((data['balanceKhr'] ?? 0) as num).toDouble();

                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0E7490), Color(0xFF06B6D4)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _txt(isEn, 'សមតុល្យ USD', 'USD Balance'),
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                    Text(
                                      '\$${usd.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 21,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: 1,
                                height: 34,
                                color: Colors.white24,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _txt(isEn, 'សមតុល្យ KHR', 'KHR Balance'),
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12,
                                      ),
                                    ),
                                    Text(
                                      _formatKhr(khr),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 19,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${_txt(isEn, 'អត្រាប្តូរប្រាក់៖', 'Exchange Rate:')} 1 USD = 4,000 ៛',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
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
                            Chip(
                              label: Text(
                                '${_txt(isEn, 'ពី', 'From')} $_fromCurrency',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            IconButton.filledTonal(
                              tooltip: _txt(isEn, 'ប្តូរទិសដៅ', 'Swap'),
                              onPressed: () {
                                setState(() {
                                  _fromCurrency = _toCurrency;
                                  _amountController.clear();
                                });
                              },
                              icon: const Icon(Icons.swap_horiz_rounded),
                            ),
                            const SizedBox(width: 10),
                            Chip(
                              label: Text(
                                '${_txt(isEn, 'ទៅ', 'To')} $_toCurrency',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _amountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: _fromCurrency == 'USD'
                                ? _txt(
                                    isEn,
                                    'ចំនួនប្រាក់ដុល្លារ (\$)',
                                    'Amount in USD (\$)',
                                  )
                                : _txt(
                                    isEn,
                                    'ចំនួនប្រាក់រៀល (៛)',
                                    'Amount in KHR (៛)',
                                  ),
                            hintText: _fromCurrency == 'USD' ? '10' : '40000',
                            prefixIcon: const Icon(
                              Icons.currency_exchange_rounded,
                            ),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF06B6D4,
                            ).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _txt(isEn, 'អ្នកនឹងទទួលបាន៖', 'You will get:'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                _toCurrency == 'KHR'
                                    ? _formatKhr(converted)
                                    : '\$${converted.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF06B6D4),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _isSubmitting
                              ? null
                              : () => _submitExchange(uid),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF0891B2),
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
                              : const Icon(Icons.currency_exchange_rounded),
                          label: Text(
                            _txt(
                              isEn,
                              'បញ្ជាក់ការប្តូរប្រាក់',
                              'Confirm Exchange',
                            ),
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
