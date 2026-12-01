import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';

class LoanDepositScreen extends StatelessWidget {
  const LoanDepositScreen({super.key});

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  @override
  Widget build(BuildContext context) {
    final isEn = AppLanguageScope.of(context) == 'en';

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _txt(isEn, 'កម្ចី និងបញ្ញើមានកាលកំណត់', 'Loan & Fixed Deposit'),
          ),
          bottom: TabBar(
            tabs: [
              Tab(
                icon: const Icon(Icons.calculate_outlined),
                text: _txt(isEn, 'គណនាប្រាក់កម្ចី', 'Loan Calculator'),
              ),
              Tab(
                icon: const Icon(Icons.savings_outlined),
                text: _txt(isEn, 'បញ្ញើមានកាលកំណត់', 'Fixed Deposit'),
              ),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_LoanCalculatorTab(), _FixedDepositTab()],
        ),
      ),
    );
  }
}

class _LoanCalculatorTab extends StatefulWidget {
  const _LoanCalculatorTab();

  @override
  State<_LoanCalculatorTab> createState() => _LoanCalculatorTabState();
}

class _LoanCalculatorTabState extends State<_LoanCalculatorTab> {
  double _loanAmount = 5000;
  double _annualRate = 9.5;
  int _months = 24;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  @override
  Widget build(BuildContext context) {
    final isEn = AppLanguageScope.of(context) == 'en';
    final cardColor =
        Theme.of(context).cardTheme.color ??
        Theme.of(context).colorScheme.surface;

    final double monthlyRate = (_annualRate / 100.0) / 12.0;
    double monthlyPayment;
    if (monthlyRate == 0) {
      monthlyPayment = _loanAmount / _months;
    } else {
      final factor = pow(1 + monthlyRate, _months).toDouble();
      monthlyPayment = _loanAmount * (monthlyRate * factor) / (factor - 1);
    }

    final double totalPayment = monthlyPayment * _months;
    final double totalInterest = totalPayment - _loanAmount;
    final double principalRatio = totalPayment > 0
        ? (_loanAmount / totalPayment)
        : 1.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // លទ្ធផលគណនាការបង់ប្រចាំខែ
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F2942), Color(0xFF005B96)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    Text(
                      _txt(
                        isEn,
                        'ប្រាក់ត្រូវបង់ប្រចាំខែ (ប៉ាន់ស្មាន)',
                        'Estimated Monthly Payment',
                      ),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '\$${monthlyPayment.toStringAsFixed(2)} / ${_txt(isEn, 'ខែ', 'mo')}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(height: 1, color: Colors.white24),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _txt(isEn, 'ការប្រាក់សរុប', 'Total Interest'),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '\$${totalInterest.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  color: Colors.amberAccent,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _txt(
                                  isEn,
                                  'សរុបដើម និងការប្រាក់',
                                  'Total Repayment',
                                ),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '\$${totalPayment.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        minHeight: 8,
                        value: principalRatio.clamp(0.0, 1.0),
                        color: const Color(0xFF38BDF8),
                        backgroundColor: Colors.amberAccent,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '● ${_txt(isEn, 'ប្រាក់ដើម', 'Principal')} (${(principalRatio * 100).round()}%)',
                          style: const TextStyle(
                            color: Color(0xFF38BDF8),
                            fontSize: 11.5,
                          ),
                        ),
                        Text(
                          '● ${_txt(isEn, 'ការប្រាក់', 'Interest')} (${((1 - principalRatio) * 100).round()}%)',
                          style: const TextStyle(
                            color: Colors.amberAccent,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // របារកំណត់តម្លៃកម្ចី ការប្រាក់ និងរយៈពេល
              Card(
                color: cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _txt(isEn, 'ទំហំប្រាក់កម្ចី', 'Loan Amount'),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '\$${_loanAmount.round()}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Color(0xFF0077B6),
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: _loanAmount,
                        min: 500,
                        max: 50000,
                        divisions: 99,
                        onChanged: (val) => setState(() => _loanAmount = val),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _txt(
                              isEn,
                              'អត្រាការប្រាក់ប្រចាំឆ្នាំ',
                              'Annual Interest Rate',
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${_annualRate.toStringAsFixed(1)}% / ${_txt(isEn, 'ឆ្នាំ', 'yr')}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Color(0xFF0077B6),
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: _annualRate,
                        min: 3.0,
                        max: 24.0,
                        divisions: 42,
                        onChanged: (val) => setState(() => _annualRate = val),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _txt(isEn, 'រយៈពេលកម្ចី', 'Loan Term'),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '$_months ${_txt(isEn, 'ខែ', 'months')}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Color(0xFF0077B6),
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: _months.toDouble(),
                        min: 6,
                        max: 60,
                        divisions: 9,
                        onChanged: (val) =>
                            setState(() => _months = val.round()),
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
  }
}

class _FixedDepositTab extends StatefulWidget {
  const _FixedDepositTab();

  @override
  State<_FixedDepositTab> createState() => _FixedDepositTabState();
}

class _FixedDepositTabState extends State<_FixedDepositTab> {
  final TextEditingController _amountController = TextEditingController(
    text: '100',
  );
  int _selectedTermIndex = 2; // Default 12 months
  bool _isProcessing = false;

  static const List<(int months, double rate)> _plans = [
    (3, 4.5),
    (6, 5.5),
    (12, 6.8),
    (24, 7.5),
  ];

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  void _showMessage(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  Future<void> _openDepositWithPin(String uid) async {
    final isEn = AppSettings.isEnglish;
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount < 10) {
      _showMessage(
        _txt(
          isEn,
          'ចំនួនប្រាក់បញ្ញើអប្បបរមាគឺ \$10 USD',
          'Minimum fixed deposit is \$10 USD',
        ),
        isError: true,
      );
      return;
    }

    final pinCtrl = TextEditingController();
    final confirmedPin = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          _txt(isEn, 'បញ្ជាក់ការបើកគណនីបញ្ញើ', 'Confirm Fixed Deposit'),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _txt(
                isEn,
                'បញ្ចូលលេខ PIN 4 ខ្ទង់ដើម្បីដាក់ប្រាក់បញ្ញើ \$${amount.toStringAsFixed(2)}',
                'Enter your 4-digit PIN to deposit \$${amount.toStringAsFixed(2)}',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pinCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: _txt(isEn, 'លេខ PIN 4 ខ្ទង់', '4-Digit PIN'),
                prefixIcon: const Icon(Icons.pin_outlined),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_txt(isEn, 'បោះបង់', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, pinCtrl.text.trim()),
            child: Text(_txt(isEn, 'បញ្ជាក់', 'Confirm')),
          ),
        ],
      ),
    );

    if (confirmedPin == null) return;
    if (confirmedPin.length != 4) {
      _showMessage(
        _txt(isEn, 'សូមបញ្ចូល PIN ឱ្យគ្រប់ 4 ខ្ទង់', 'Enter 4-digit PIN'),
        isError: true,
      );
      return;
    }

    setState(() => _isProcessing = true);
    try {
      final plan = _plans[_selectedTermIndex];
      final months = plan.$1;
      final rate = plan.$2;
      final expectedInterest = double.parse(
        (amount * (rate / 100.0) * (months / 12.0)).toStringAsFixed(2),
      );
      final now = DateTime.now();
      final maturityDate = DateTime(now.year, now.month + months, now.day);

      final db = FirebaseFirestore.instance;
      final userRef = db.collection('users').doc(uid);
      final fdRef = userRef.collection('fixed_deposits').doc();
      final txRef = db.collection('transactions').doc();

      await db.runTransaction((transaction) async {
        final snap = await transaction.get(userRef);
        if (!snap.exists) {
          throw Exception(_txt(isEn, 'រកមិនឃើញគណនីទេ', 'Account not found'));
        }
        final data = snap.data()!;
        final savedPin = (data['pin'] ?? '').toString();
        if (savedPin != confirmedPin) {
          throw Exception(
            _txt(isEn, 'លេខ PIN មិនត្រឹមត្រូវទេ', 'Incorrect PIN'),
          );
        }

        final balance = ((data['balance'] ?? 0) as num).toDouble();
        if (balance < amount) {
          throw Exception(
            _txt(
              isEn,
              'សមតុល្យ USD ក្នុងគណនីមិនគ្រប់គ្រាន់ទេ',
              'Insufficient USD balance',
            ),
          );
        }

        transaction.update(userRef, {'balance': balance - amount});
        transaction.set(fdRef, {
          'principal': amount,
          'termMonths': months,
          'annualRate': rate,
          'expectedInterest': expectedInterest,
          'status': 'active',
          'createdAt': FieldValue.serverTimestamp(),
          'maturityDate': Timestamp.fromDate(maturityDate),
        });
        transaction.set(txRef, {
          'type': 'fixed_deposit_open',
          'currency': 'USD',
          'amount': amount,
          'senderId': uid,
          'senderName': (data['fullName'] ?? '').toString(),
          'senderAccount': (data['accountNumber'] ?? '').toString(),
          'receiverName': 'Term Deposit ($months M)',
          'participants': [uid],
          'pointsClaimed': true,
          'note': _txt(
            isEn,
            'បើកបញ្ញើមានកាលកំណត់ $months ខែ ($rate%/ឆ្នាំ)',
            'Opened $months-month Term Deposit ($rate% p.a.)',
          ),
          'timestamp': FieldValue.serverTimestamp(),
        });
      });

      HapticFeedback.mediumImpact();
      _showMessage(
        _txt(
          isEn,
          'បើកគណនីបញ្ញើមានកាលកំណត់បានជោគជ័យ!',
          'Term Deposit opened successfully!',
        ),
      );
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _redeemDeposit(
    String uid,
    String docId,
    double principal,
    double interest,
    int months,
  ) async {
    final isEn = AppSettings.isEnglish;
    final totalReturn = double.parse((principal + interest).toStringAsFixed(2));

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          _txt(isEn, 'ដកប្រាក់បញ្ញើ និងការប្រាក់?', 'Redeem Deposit?'),
        ),
        content: Text(
          _txt(
            isEn,
            'ប្រាក់ដើម \$${principal.toStringAsFixed(2)} + ការប្រាក់ \$${interest.toStringAsFixed(2)} (សរុប \$${totalReturn.toStringAsFixed(2)}) នឹងត្រូវបញ្ចូលក្នុងគណនី USD របស់អ្នកវិញ។',
            'Principal \$${principal.toStringAsFixed(2)} + Interest \$${interest.toStringAsFixed(2)} (Total \$${totalReturn.toStringAsFixed(2)}) will be credited back to your USD balance.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_txt(isEn, 'បោះបង់', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_txt(isEn, 'ដកប្រាក់ចូលគណនី', 'Redeem Now')),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isProcessing = true);
    try {
      final db = FirebaseFirestore.instance;
      final userRef = db.collection('users').doc(uid);
      final fdRef = userRef.collection('fixed_deposits').doc(docId);
      final txRef = db.collection('transactions').doc();

      await db.runTransaction((transaction) async {
        final userSnap = await transaction.get(userRef);
        final fdSnap = await transaction.get(fdRef);
        if (!userSnap.exists || !fdSnap.exists) return;

        final fdData = fdSnap.data()!;
        if (fdData['status'] != 'active') return;

        final userData = userSnap.data()!;
        final balance = ((userData['balance'] ?? 0) as num).toDouble();

        transaction.update(userRef, {'balance': balance + totalReturn});
        transaction.update(fdRef, {
          'status': 'closed',
          'closedAt': FieldValue.serverTimestamp(),
        });
        transaction.set(txRef, {
          'type': 'fixed_deposit_close',
          'currency': 'USD',
          'amount': totalReturn,
          'senderName': 'Term Deposit ($months M)',
          'receiverId': uid,
          'receiverName': (userData['fullName'] ?? '').toString(),
          'receiverAccount': (userData['accountNumber'] ?? '').toString(),
          'participants': [uid],
          'pointsClaimed': true,
          'note': _txt(
            isEn,
            'ទទួលប្រាក់បញ្ញើ + ការប្រាក់ (\$${interest.toStringAsFixed(2)})',
            'Term Deposit matured + interest (\$${interest.toStringAsFixed(2)})',
          ),
          'timestamp': FieldValue.serverTimestamp(),
        });
      });

      HapticFeedback.mediumImpact();
      _showMessage(
        _txt(
          isEn,
          'បានដក +\$${totalReturn.toStringAsFixed(2)} ចូលគណនី USD រួចរាល់!',
          'Credited +\$${totalReturn.toStringAsFixed(2)} to your USD account!',
        ),
      );
    } catch (e) {
      _showMessage('${_txt(isEn, 'មានបញ្ហា៖', 'Error:')} $e', isError: true);
    } finally {
      if (mounted) setState(() => _isProcessing = false);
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
      return const Center(child: CircularProgressIndicator());
    }

    final isEn = AppLanguageScope.of(context) == 'en';
    final cardColor =
        Theme.of(context).cardTheme.color ??
        Theme.of(context).colorScheme.surface;

    final plan = _plans[_selectedTermIndex];
    final parsedAmount = double.tryParse(_amountController.text.trim()) ?? 0;
    final previewInterest = parsedAmount * (plan.$2 / 100.0) * (plan.$1 / 12.0);
    final previewTotal = parsedAmount + previewInterest;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // បង្ហាញសមតុល្យ USD ដែលអាចដាក់បញ្ញើបាន
              StreamBuilder<DocumentSnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('users')
                    .doc(uid)
                    .snapshots(),
                builder: (context, snapshot) {
                  final data =
                      (snapshot.data?.data() as Map<String, dynamic>?) ?? {};
                  final usd = ((data['balance'] ?? 0) as num).toDouble();
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF065F46), Color(0xFF10B981)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _txt(
                            isEn,
                            'សមតុល្យ USD បច្ចុប្បន្ន',
                            'Available USD',
                          ),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13.5,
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
                  );
                },
              ),
              const SizedBox(height: 14),

              // ផ្ទាំងបើកគណនីបញ្ញើមានកាលកំណត់ថ្មី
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
                      Text(
                        _txt(
                          isEn,
                          'ជ្រើសរើសរយៈពេលបញ្ញើ (USD)',
                          'Choose Deposit Term (USD)',
                        ),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _plans.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 10,
                              mainAxisSpacing: 10,
                              childAspectRatio: 2.3,
                            ),
                        itemBuilder: (context, index) {
                          final item = _plans[index];
                          final selected = _selectedTermIndex == index;
                          return InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () =>
                                setState(() => _selectedTermIndex = index),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? const Color(
                                        0xFF10B981,
                                      ).withValues(alpha: 0.16)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected
                                      ? const Color(0xFF10B981)
                                      : Colors.grey.withValues(alpha: 0.3),
                                  width: selected ? 2 : 1,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${item.$1} ${_txt(isEn, 'ខែ', 'Months')}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  Text(
                                    '${item.$2}% / ${_txt(isEn, 'ឆ្នាំ', 'p.a.')}',
                                    style: const TextStyle(
                                      color: Color(0xFF10B981),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _amountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: _txt(
                            isEn,
                            'ចំនួនប្រាក់បញ្ញើ USD (អប្បបរមា \$10)',
                            'Deposit Amount USD (min \$10)',
                          ),
                          prefixIcon: const Icon(Icons.attach_money_rounded),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _txt(
                                    isEn,
                                    'ការប្រាក់ដែលទទួលបាន៖',
                                    'Est. Interest:',
                                  ),
                                ),
                                Text(
                                  '+\$${previewInterest.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _txt(
                                    isEn,
                                    'ទឹកប្រាក់សរុបពេលដល់កំណត់៖',
                                    'Maturity Total:',
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '\$${previewTotal.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: _isProcessing
                            ? null
                            : () => _openDepositWithPin(uid),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        icon: _isProcessing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.lock_clock_rounded),
                        label: Text(
                          _txt(
                            isEn,
                            'បើកគណនីបញ្ញើមានកាលកំណត់',
                            'Open Term Deposit',
                          ),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // បញ្ជីគណនីបញ្ញើមានកាលកំណត់របស់អ្នក
              Text(
                _txt(isEn, 'គណនីបញ្ញើរបស់អ្នក', 'Your Term Deposits'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('users')
                    .doc(uid)
                    .collection('fixed_deposits')
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  final docs = snapshot.data?.docs ?? [];
                  if (docs.isEmpty) {
                    return Card(
                      color: cardColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(22),
                        child: Text(
                          _txt(
                            isEn,
                            'មិនទាន់មានគណនីបញ្ញើមានកាលកំណត់នៅឡើយទេ',
                            'No fixed deposits yet',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.grey),
                        ),
                      ),
                    );
                  }

                  return Column(
                    children: docs.map((doc) {
                      final fd = doc.data() as Map<String, dynamic>;
                      final principal = ((fd['principal'] ?? 0) as num)
                          .toDouble();
                      final interest = ((fd['expectedInterest'] ?? 0) as num)
                          .toDouble();
                      final months = ((fd['termMonths'] ?? 12) as num).toInt();
                      final rate = ((fd['annualRate'] ?? 0) as num).toDouble();
                      final status = (fd['status'] ?? 'active').toString();
                      final isActive = status == 'active';
                      final maturityTs = fd['maturityDate'] as Timestamp?;
                      final maturityStr = maturityTs != null
                          ? _formatDate(maturityTs.toDate())
                          : '-';

                      return Card(
                        color: cardColor,
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '\$${principal.toStringAsFixed(2)}  •  $months ${_txt(isEn, 'ខែ', 'M')} ($rate%)',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    backgroundColor: isActive
                                        ? Colors.green.withValues(alpha: 0.16)
                                        : Colors.grey.withValues(alpha: 0.2),
                                    label: Text(
                                      isActive
                                          ? _txt(
                                              isEn,
                                              'កំពុងដំណើរការ',
                                              'Active',
                                            )
                                          : _txt(isEn, 'បានដករួច', 'Closed'),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: isActive
                                            ? Colors.green
                                            : Colors.grey,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${_txt(isEn, 'ការប្រាក់៖', 'Interest:')} +\$${interest.toStringAsFixed(2)}   |   ${_txt(isEn, 'ថ្ងៃផុតកំណត់៖', 'Maturity:')} $maturityStr',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Colors.grey,
                                ),
                              ),
                              if (isActive) ...[
                                const SizedBox(height: 10),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: OutlinedButton.icon(
                                    onPressed: _isProcessing
                                        ? null
                                        : () => _redeemDeposit(
                                            uid,
                                            doc.id,
                                            principal,
                                            interest,
                                            months,
                                          ),
                                    icon: const Icon(
                                      Icons.payments_outlined,
                                      size: 18,
                                    ),
                                    label: Text(
                                      _txt(
                                        isEn,
                                        'ដកប្រាក់ + ការប្រាក់',
                                        'Redeem + Interest',
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
