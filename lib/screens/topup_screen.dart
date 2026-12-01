import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';
import '../widgets/success_overlay.dart';
import 'receipt_screen.dart';

class TopUpScreen extends StatefulWidget {
  const TopUpScreen({super.key});

  @override
  State<TopUpScreen> createState() => _TopUpScreenState();
}

class _TopUpScreenState extends State<TopUpScreen> {
  final _phoneController = TextEditingController();
  final _amountController = TextEditingController(text: '2');
  final _pinController = TextEditingController();

  String _provider = 'Smart';
  String _currency = 'USD';
  bool _isSubmitting = false;

  static const List<(String name, Color color)> _providers = [
    ('Smart', Color(0xFF16A34A)),
    ('Cellcard', Color(0xFFF59E0B)),
    ('Metfone', Color(0xFFDC2626)),
  ];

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

  Future<void> _submitTopUp(String uid) async {
    final isEn = AppSettings.isEnglish;
    final phone = _phoneController.text.trim();
    final amount = double.tryParse(_amountController.text.trim());
    final pin = _pinController.text.trim();

    if (phone.length < 8) {
      _showError(
        _txt(
          isEn,
          'សូមបញ្ចូលលេខទូរស័ព្ទឱ្យបានត្រឹមត្រូវ',
          'Please enter a valid phone number',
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
          'type': 'topup',
          'provider': _provider,
          'currency': _currency,
          'amount': amount,
          'senderId': uid,
          'senderName': (data['fullName'] ?? '').toString(),
          'senderAccount': (data['accountNumber'] ?? '').toString(),
          'receiverName': '$_provider ($phone)',
          'participants': [uid],
          'note': '$_provider • $phone',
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
        title: _txt(isEn, 'បញ្ចូលកាតបានជោគជ័យ!', 'Top-up Successful!'),
        amountText: amountStr,
        subtitle: '$_provider  •  $phone',
        accentColor: const Color(0xFF22C55E),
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
    _phoneController.dispose();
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
    final quickAmounts = _currency == 'KHR'
        ? const ['4000', '8000', '20000', '40000']
        : const ['1', '2', '5', '10'];

    return Scaffold(
      appBar: AppBar(
        title: Text(_txt(isEn, 'បញ្ចូលកាតទូរស័ព្ទ', 'Mobile Top-up')),
      ),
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
                      _txt(isEn, 'ជ្រើសរើសប្រព័ន្ធទូរស័ព្ទ', 'Select Carrier'),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: _providers.map((item) {
                        final selected = _provider == item.$1;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => setState(() => _provider = item.$1),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? item.$2.withValues(alpha: 0.16)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: selected
                                        ? item.$2
                                        : Colors.grey.withValues(alpha: 0.3),
                                    width: selected ? 2 : 1,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.sim_card_rounded,
                                      color: item.$2,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item.$1,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: selected ? item.$2 : null,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        labelText: _txt(isEn, 'លេខទូរស័ព្ទ', 'Phone Number'),
                        hintText: '010 123 456',
                        prefixIcon: const Icon(Icons.phone_android_rounded),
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
                          onSelected: (_) {
                            setState(() {
                              _currency = 'USD';
                              _amountController.text = '2';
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
                              _amountController.text = '8000';
                            });
                          },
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
                        prefixIcon: const Icon(Icons.payments_outlined),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: quickAmounts.map((val) {
                        final label = _currency == 'KHR'
                            ? _formatKhr(double.parse(val))
                            : '\$$val';
                        return ActionChip(
                          label: Text(label),
                          onPressed: () =>
                              setState(() => _amountController.text = val),
                        );
                      }).toList(),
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
                      onPressed: _isSubmitting ? null : () => _submitTopUp(uid),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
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
                          : const Icon(Icons.flash_on_rounded),
                      label: Text(
                        _txt(isEn, 'បញ្ចូលកាតឥឡូវនេះ', 'Top Up Now'),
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
