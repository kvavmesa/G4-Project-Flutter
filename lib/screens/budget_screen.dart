import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  final TextEditingController _budgetController = TextEditingController();
  bool _isSaving = false;
  bool _initialized = false;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  bool _isSpendingTx(Map<String, dynamic> tx, String uid) {
    final type = (tx['type'] ?? '').toString();
    return type == 'withdraw' ||
        type == 'topup' ||
        type == 'bill' ||
        type == 'card_payment' ||
        (type == 'transfer' && tx['senderId'] == uid);
  }

  Future<void> _saveBudget(String uid, double amount) async {
    final isEn = AppSettings.isEnglish;
    setState(() => _isSaving = true);
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'monthlyBudgetUsd': amount,
      }, SetOptions(merge: true));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            amount > 0
                ? _txt(
                    isEn,
                    'បានកំណត់ថវិកាប្រចាំខែ \$${amount.toStringAsFixed(0)} រួចរាល់!',
                    'Monthly budget set to \$${amount.toStringAsFixed(0)}!',
                  )
                : _txt(
                    isEn,
                    'បានបិទការកំណត់ថវិកាប្រចាំខែ',
                    'Monthly budget limit turned off',
                  ),
          ),
          backgroundColor: Colors.green,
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
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _budgetController.dispose();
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
    final now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: Text(_txt(isEn, 'កម្រិតចំណាយប្រចាំខែ', 'Monthly Budget Limit')),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .snapshots(),
        builder: (context, userSnap) {
          if (!userSnap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final userData =
              (userSnap.data!.data() as Map<String, dynamic>?) ?? {};
          final budgetLimit = ((userData['monthlyBudgetUsd'] ?? 0) as num)
              .toDouble();

          if (!_initialized && budgetLimit > 0) {
            _budgetController.text = budgetLimit.toStringAsFixed(0);
            _initialized = true;
          }

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('transactions')
                .where('participants', arrayContains: uid)
                .orderBy('timestamp', descending: true)
                .snapshots(),
            builder: (context, txSnap) {
              double spentTotalUsd = 0;
              final Map<String, double> categoryTotals = {
                'transfer': 0,
                'bill': 0,
                'topup': 0,
                'card_payment': 0,
                'withdraw': 0,
              };

              if (txSnap.hasData) {
                for (final doc in txSnap.data!.docs) {
                  final tx = doc.data() as Map<String, dynamic>;
                  if (!_isSpendingTx(tx, uid)) continue;

                  final ts = tx['timestamp'] as Timestamp?;
                  if (ts != null) {
                    final dt = ts.toDate();
                    if (dt.year != now.year || dt.month != now.month) continue;
                  }

                  final currency = (tx['currency'] ?? 'USD').toString();
                  final amount = ((tx['amount'] ?? 0) as num).toDouble();
                  final usdValue = currency == 'KHR'
                      ? (amount / 4000.0)
                      : amount;
                  spentTotalUsd += usdValue;

                  final type = (tx['type'] ?? 'transfer').toString();
                  if (categoryTotals.containsKey(type)) {
                    categoryTotals[type] = categoryTotals[type]! + usdValue;
                  }
                }
              }

              final double ratio = budgetLimit > 0
                  ? (spentTotalUsd / budgetLimit)
                  : 0.0;
              final int percent = (ratio * 100).round();
              final double remaining = budgetLimit - spentTotalUsd;

              Color statusColor = Colors.green;
              IconData statusIcon = Icons.check_circle_outline_rounded;
              String statusText;

              if (budgetLimit <= 0) {
                statusColor = const Color(0xFF0077B6);
                statusIcon = Icons.info_outline_rounded;
                statusText = _txt(
                  isEn,
                  'អ្នកមិនទាន់បានកំណត់កម្រិតចំណាយប្រចាំខែទេ សូមកំណត់ខាងក្រោម',
                  'No monthly budget limit set yet. Set one below!',
                );
              } else if (ratio >= 1.0) {
                statusColor = Colors.redAccent;
                statusIcon = Icons.warning_amber_rounded;
                statusText = _txt(
                  isEn,
                  'ដាស់តឿន! អ្នកបានចំណាយលើសថវិកាប្រចាំខែចំនួន \$${remaining.abs().toStringAsFixed(2)}',
                  'Alert! You exceeded your budget by \$${remaining.abs().toStringAsFixed(2)}',
                );
              } else if (ratio >= 0.8) {
                statusColor = Colors.orange;
                statusIcon = Icons.notifications_active_outlined;
                statusText = _txt(
                  isEn,
                  'ប្រុងប្រយ័ត្ន! ការចំណាយដល់ $percent% នៃថវិកាហើយ (នៅសល់ \$${remaining.toStringAsFixed(2)})',
                  'Warning! Reached $percent% of budget (\$${remaining.toStringAsFixed(2)} left)',
                );
              } else {
                statusText = _txt(
                  isEn,
                  'ល្អណាស់! ការចំណាយស្ថិតក្នុងកម្រិតសុវត្ថិភាព (នៅសល់ \$${remaining.toStringAsFixed(2)})',
                  'Great! Spending is on track (\$${remaining.toStringAsFixed(2)} remaining)',
                );
              }

              final categories = [
                (
                  'transfer',
                  _txt(isEn, 'ផ្ទេរប្រាក់', 'Transfers'),
                  Icons.send_rounded,
                  const Color(0xFF0077B6),
                ),
                (
                  'bill',
                  _txt(isEn, 'បង់វិក្កយបត្រ', 'Bill Payments'),
                  Icons.receipt_long_rounded,
                  const Color(0xFFA855F7),
                ),
                (
                  'topup',
                  _txt(isEn, 'បញ្ចូលកាតទូរស័ព្ទ', 'Mobile Top-up'),
                  Icons.phone_android_rounded,
                  const Color(0xFF22C55E),
                ),
                (
                  'card_payment',
                  _txt(isEn, 'ទូទាត់កាតនិម្មិត', 'Virtual Card'),
                  Icons.credit_card_rounded,
                  const Color(0xFF3B82F6),
                ),
                (
                  'withdraw',
                  _txt(isEn, 'ដកប្រាក់', 'Withdrawals'),
                  Icons.atm_rounded,
                  const Color(0xFFF97316),
                ),
              ];

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // កាតស្ថានភាពចំណាយខែនេះ
                        Card(
                          color: cardColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      '${_txt(isEn, 'ការចំណាយខែ', 'Spending Month')} ${now.month}/${now.year}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    if (budgetLimit > 0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: statusColor.withValues(
                                            alpha: 0.16,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Text(
                                          '$percent%',
                                          style: TextStyle(
                                            color: statusColor,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '\$${spentTotalUsd.toStringAsFixed(2)}',
                                      style: TextStyle(
                                        fontSize: 30,
                                        fontWeight: FontWeight.w900,
                                        color: budgetLimit > 0
                                            ? statusColor
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 5),
                                      child: Text(
                                        budgetLimit > 0
                                            ? '/ \$${budgetLimit.toStringAsFixed(2)}'
                                            : _txt(
                                                isEn,
                                                '(មិនទាន់កំណត់)',
                                                '(No limit)',
                                              ),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          color: Colors.grey,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: LinearProgressIndicator(
                                    minHeight: 12,
                                    value: budgetLimit > 0
                                        ? ratio.clamp(0.0, 1.0)
                                        : 0.0,
                                    color: statusColor,
                                    backgroundColor: Colors.grey.withValues(
                                      alpha: 0.2,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: statusColor.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(statusIcon, color: statusColor),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          statusText,
                                          style: TextStyle(
                                            color: statusColor,
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // កំណត់ ឬកែប្រែថវិកាប្រចាំខែ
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
                                    'កំណត់ថវិកាអតិបរមាប្រចាំខែ (USD)',
                                    'Set Monthly Budget Limit (USD)',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  children: ['100', '300', '500', '1000']
                                      .map(
                                        (v) => ActionChip(
                                          label: Text('\$$v'),
                                          onPressed: () {
                                            _budgetController.text = v;
                                          },
                                        ),
                                      )
                                      .toList(),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _budgetController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration: InputDecoration(
                                    labelText: _txt(
                                      isEn,
                                      'ថវិកាប្រចាំខែ (\$)',
                                      'Monthly Limit (\$)',
                                    ),
                                    hintText: '300',
                                    prefixIcon: const Icon(
                                      Icons.account_balance_wallet_outlined,
                                    ),
                                    border: const OutlineInputBorder(),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    if (budgetLimit > 0) ...[
                                      Expanded(
                                        child: OutlinedButton(
                                          onPressed: _isSaving
                                              ? null
                                              : () {
                                                  _budgetController.clear();
                                                  _saveBudget(uid, 0);
                                                },
                                          child: Text(
                                            _txt(isEn, 'បិទកម្រិត', 'Turn Off'),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                    ],
                                    Expanded(
                                      flex: 2,
                                      child: FilledButton.icon(
                                        onPressed: _isSaving
                                            ? null
                                            : () {
                                                final val = double.tryParse(
                                                  _budgetController.text.trim(),
                                                );
                                                if (val == null || val <= 0) {
                                                  ScaffoldMessenger.of(
                                                    context,
                                                  ).showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        _txt(
                                                          isEn,
                                                          'សូមបញ្ចូលចំនួនទឹកប្រាក់ធំជាង 0',
                                                          'Please enter an amount > 0',
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                  return;
                                                }
                                                _saveBudget(uid, val);
                                              },
                                        icon: const Icon(Icons.save_rounded),
                                        label: Text(
                                          _txt(
                                            isEn,
                                            'រក្សាទុកថវិកា',
                                            'Save Budget',
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // បែងចែកការចំណាយខែនេះតាមប្រភេទ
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
                                Text(
                                  _txt(
                                    isEn,
                                    'ការចំណាយខែនេះតាមប្រភេទ',
                                    'This Month by Category',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ...categories.map((cat) {
                                  final amount = categoryTotals[cat.$1] ?? 0;
                                  final catRatio = spentTotalUsd > 0
                                      ? (amount / spentTotalUsd)
                                      : 0.0;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Column(
                                      children: [
                                        Row(
                                          children: [
                                            Icon(
                                              cat.$3,
                                              size: 18,
                                              color: cat.$4,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                cat.$2,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13.5,
                                                ),
                                              ),
                                            ),
                                            Text(
                                              '\$${amount.toStringAsFixed(2)}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          child: LinearProgressIndicator(
                                            minHeight: 6,
                                            value: catRatio.clamp(0.0, 1.0),
                                            color: cat.$4,
                                            backgroundColor: Colors.grey
                                                .withValues(alpha: 0.16),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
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
          );
        },
      ),
    );
  }
}
