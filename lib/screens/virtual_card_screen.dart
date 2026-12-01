import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';
import '../widgets/bank_card_themes.dart';
import '../widgets/success_overlay.dart';
import 'receipt_screen.dart';

class VirtualCardScreen extends StatefulWidget {
  const VirtualCardScreen({super.key});

  @override
  State<VirtualCardScreen> createState() => _VirtualCardScreenState();
}

class _VirtualCardScreenState extends State<VirtualCardScreen> {
  final _merchantController = TextEditingController();
  final _amountController = TextEditingController();
  final _pinController = TextEditingController();

  bool _showCardDetails = false;
  bool _isSubmitting = false;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  String _buildCardNumber(String accountNumber, String network) {
    final digits = accountNumber.replaceAll(RegExp(r'\D'), '');
    final padded = digits.padRight(12, '8').substring(0, 12);
    final prefix = network == 'MASTERCARD' ? '5412' : '4532';
    final full = '$prefix$padded';
    return '${full.substring(0, 4)} ${full.substring(4, 8)} ${full.substring(8, 12)} ${full.substring(12, 16)}';
  }

  String _maskCardNumber(String formatted) {
    final parts = formatted.split(' ');
    if (parts.length != 4) return '•••• •••• •••• ••••';
    return '${parts[0]} •••• •••• ${parts[3]}';
  }

  String _buildCvv(String accountNumber) {
    final digits = accountNumber.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 3) {
      return digits.substring(digits.length - 3);
    }
    return '749';
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  Future<void> _toggleFreeze(String uid, bool currentFrozen, bool isEn) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'virtualCardFrozen': !currentFrozen,
      }, SetOptions(merge: true));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            !currentFrozen
                ? _txt(
                    isEn,
                    'បានបង្កកកាតនិម្មិតរួចរាល់!',
                    'Virtual card frozen!',
                  )
                : _txt(
                    isEn,
                    'បានបើកដំណើរការកាតឡើងវិញ!',
                    'Virtual card unfrozen!',
                  ),
          ),
          backgroundColor: !currentFrozen ? Colors.orange : Colors.green,
        ),
      );
    } catch (e) {
      _showError('${_txt(isEn, 'មានបញ្ហា៖', 'Error:')} $e');
    }
  }

  Future<void> _payOnline(String uid, bool isFrozen) async {
    final isEn = AppSettings.isEnglish;
    if (isFrozen) {
      _showError(
        _txt(
          isEn,
          'កាតរបស់អ្នកកំពុងត្រូវបានបង្កក សូមបើកដំណើរការវិញជាមុនសិន',
          'Your card is frozen. Unfreeze it first to pay.',
        ),
      );
      return;
    }

    final merchant = _merchantController.text.trim();
    final amount = double.tryParse(_amountController.text.trim());
    final pin = _pinController.text.trim();

    if (merchant.isEmpty) {
      _showError(
        _txt(
          isEn,
          'សូមបញ្ចូលឈ្មោះហាង ឬសេវាអនឡាញ',
          'Please enter merchant or service name',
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

        final bal = ((data['balance'] ?? 0) as num).toDouble();
        if (bal < amount) {
          throw Exception(
            _txt(
              isEn,
              'សមតុល្យ USD មិនគ្រប់គ្រាន់ទេ',
              'Insufficient USD balance',
            ),
          );
        }

        transaction.update(userRef, {'balance': bal - amount});

        final txPayload = {
          'type': 'card_payment',
          'currency': 'USD',
          'amount': amount,
          'senderId': uid,
          'senderName': (data['fullName'] ?? '').toString(),
          'senderAccount': (data['accountNumber'] ?? '').toString(),
          'receiverName': merchant,
          'participants': [uid],
          'note': _txt(
            isEn,
            'ទូទាត់អនឡាញតាមកាតនិម្មិត • $merchant',
            'Online Card Payment • $merchant',
          ),
          'timestamp': FieldValue.serverTimestamp(),
        };

        transaction.set(txRef, txPayload);
        receiptTx = {...txPayload, 'timestamp': Timestamp.now()};
      });

      if (!mounted) return;
      _merchantController.clear();
      _amountController.clear();
      _pinController.clear();

      final viewReceipt = await showSuccessOverlay(
        context,
        title: _txt(isEn, 'ទូទាត់តាមកាតបានជោគជ័យ!', 'Card Payment Successful!'),
        amountText: '\$${amount.toStringAsFixed(2)}',
        subtitle: merchant,
        accentColor: const Color(0xFF3B82F6),
      );

      if (!mounted) return;
      if (viewReceipt) {
        Navigator.push(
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
    _merchantController.dispose();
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

    return Scaffold(
      appBar: AppBar(
        title: Text(_txt(isEn, 'កាតនិម្មិត (Virtual Card)', 'Virtual Card')),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final fullName = (data['fullName'] ?? 'MY BANK USER').toString();
          final accountNumber = (data['accountNumber'] ?? '000000000')
              .toString();
          final balanceUsd = ((data['balance'] ?? 0) as num).toDouble();
          final cardThemeId = (data['cardThemeId'] ?? 'visa').toString();
          final isFrozen = data['virtualCardFrozen'] == true;
          final theme = BankCardThemes.findById(cardThemeId);

          final fullCardNum = _buildCardNumber(accountNumber, theme.network);
          final displayCardNum = _showCardDetails
              ? fullCardNum
              : _maskCardNumber(fullCardNum);
          final cvv = _showCardDetails ? _buildCvv(accountNumber) : '•••';

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // រូបកាតនិម្មិត 3D
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isFrozen
                              ? const [Color(0xFF475569), Color(0xFF64748B)]
                              : theme.colors,
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: (isFrozen ? Colors.grey : theme.accentColor)
                                .withValues(alpha: 0.35),
                            blurRadius: 16,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                theme.tierLabel,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: isFrozen
                                      ? Colors.orange.withValues(alpha: 0.9)
                                      : Colors.green.withValues(alpha: 0.85),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  isFrozen
                                      ? _txt(isEn, 'បានបង្កក', 'FROZEN')
                                      : _txt(isEn, 'សកម្ម', 'ACTIVE'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          const Icon(
                            Icons.memory_rounded,
                            color: Colors.amberAccent,
                            size: 32,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            displayCardNum,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.8,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _txt(isEn, 'ម្ចាស់កាត', 'CARD HOLDER'),
                                    style: const TextStyle(
                                      color: Colors.white60,
                                      fontSize: 9.5,
                                    ),
                                  ),
                                  Text(
                                    fullName.toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _txt(isEn, 'ផុតកំណត់', 'EXPIRES'),
                                    style: const TextStyle(
                                      color: Colors.white60,
                                      fontSize: 9.5,
                                    ),
                                  ),
                                  const Text(
                                    '12/29',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'CVV',
                                    style: TextStyle(
                                      color: Colors.white60,
                                      fontSize: 9.5,
                                    ),
                                  ),
                                  Text(
                                    cvv,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              CardNetworkLogo(
                                network: theme.network,
                                scale: 0.9,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // ប៊ូតុងគ្រប់គ្រងកាតទាំង 3
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: cardColor,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () {
                              setState(
                                () => _showCardDetails = !_showCardDetails,
                              );
                            },
                            icon: Icon(
                              _showCardDetails
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              size: 18,
                            ),
                            label: Text(
                              _showCardDetails
                                  ? _txt(isEn, 'លាក់លេខ', 'Hide')
                                  : _txt(isEn, 'មើលលេខ', 'Show'),
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: cardColor,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () => _toggleFreeze(uid, isFrozen, isEn),
                            icon: Icon(
                              isFrozen
                                  ? Icons.lock_open_rounded
                                  : Icons.ac_unit_rounded,
                              size: 18,
                              color: isFrozen ? Colors.green : Colors.orange,
                            ),
                            label: Text(
                              isFrozen
                                  ? _txt(isEn, 'បើកកាត', 'Unfreeze')
                                  : _txt(isEn, 'បង្កកកាត', 'Freeze'),
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: cardColor,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () => showCardThemePicker(
                              context,
                              currentThemeId: theme.id,
                            ),
                            icon: const Icon(Icons.credit_card, size: 18),
                            label: Text(
                              _txt(isEn, 'ប្តូរកាត', 'Switch'),
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // ផ្ទាំងសាកល្បងទូទាត់អនឡាញតាមកាត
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
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _txt(
                                    isEn,
                                    'ទូទាត់អនឡាញ (Online Pay)',
                                    'Online Card Payment',
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                Text(
                                  'USD: \$${balanceUsd.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    color: Color(0xFF0077B6),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              children: ['Netflix', 'Spotify', 'Amazon', 'Grab']
                                  .map(
                                    (m) => ActionChip(
                                      label: Text(m),
                                      onPressed: () =>
                                          _merchantController.text = m,
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _merchantController,
                              decoration: InputDecoration(
                                labelText: _txt(
                                  isEn,
                                  'ឈ្មោះហាង ឬសេវាអនឡាញ',
                                  'Merchant / Service Name',
                                ),
                                prefixIcon: const Icon(
                                  Icons.shopping_bag_outlined,
                                ),
                                border: const OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _amountController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: _txt(
                                  isEn,
                                  'ចំនួនទឹកប្រាក់ (USD)',
                                  'Amount (USD)',
                                ),
                                hintText: '9.99',
                                prefixIcon: const Icon(
                                  Icons.attach_money_rounded,
                                ),
                                border: const OutlineInputBorder(),
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _pinController,
                              obscureText: true,
                              keyboardType: TextInputType.number,
                              maxLength: 4,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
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
                            const SizedBox(height: 8),
                            FilledButton.icon(
                              onPressed: _isSubmitting
                                  ? null
                                  : () => _payOnline(uid, isFrozen),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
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
                                  : const Icon(Icons.payment_rounded),
                              label: Text(
                                _txt(
                                  isEn,
                                  'ទូទាត់ឥឡូវនេះ',
                                  'Pay with Virtual Card',
                                ),
                                style: const TextStyle(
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
          );
        },
      ),
    );
  }
}
