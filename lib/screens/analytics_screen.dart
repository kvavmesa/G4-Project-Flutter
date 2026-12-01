import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/app_strings.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  String _period = 'month'; // 'month' ឬ 'all'

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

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
        title: Text(_txt(isEn, 'ក្រាហ្វិកវិភាគចំណាយ', 'Spending Analytics')),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('transactions')
            .where('participants', arrayContains: uid)
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          double totalIncomeUsd = 0;
          double totalExpenseUsd = 0;
          final Map<String, double> expenseByCat = {
            'transfer': 0,
            'bill': 0,
            'topup': 0,
            'card_payment': 0,
            'withdraw': 0,
            'savings_in': 0,
          };

          for (final doc in snapshot.data!.docs) {
            final tx = doc.data() as Map<String, dynamic>;
            if (_period == 'month') {
              final ts = tx['timestamp'] as Timestamp?;
              if (ts != null) {
                final dt = ts.toDate();
                if (dt.year != now.year || dt.month != now.month) continue;
              }
            }

            final type = (tx['type'] ?? 'transfer').toString();
            final currency = (tx['currency'] ?? 'USD').toString();
            final amount = ((tx['amount'] ?? 0) as num).toDouble();
            final usdVal = currency == 'KHR' ? (amount / 4000.0) : amount;

            if (type == 'exchange') continue;

            final isOutgoing =
                type == 'withdraw' ||
                type == 'topup' ||
                type == 'bill' ||
                type == 'card_payment' ||
                type == 'savings_in' ||
                type == 'fixed_deposit_open' ||
                (type == 'transfer' && tx['senderId'] == uid);

            if (isOutgoing) {
              totalExpenseUsd += usdVal;
              if (expenseByCat.containsKey(type)) {
                expenseByCat[type] = expenseByCat[type]! + usdVal;
              }
            } else {
              totalIncomeUsd += usdVal;
            }
          }

          final double netFlow = totalIncomeUsd - totalExpenseUsd;
          final double combined = totalIncomeUsd + totalExpenseUsd;
          final double incomeShare = combined > 0
              ? (totalIncomeUsd / combined)
              : 0.5;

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
            (
              'savings_in',
              _txt(isEn, 'ដាក់ប្រាក់សន្សំ', 'Savings'),
              Icons.savings_rounded,
              const Color(0xFFEC4899),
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ChoiceChip(
                          label: Text(_txt(isEn, 'ខែនេះ', 'This Month')),
                          selected: _period == 'month',
                          onSelected: (_) => setState(() => _period = 'month'),
                        ),
                        const SizedBox(width: 10),
                        ChoiceChip(
                          label: Text(_txt(isEn, 'ទាំងអស់', 'All Time')),
                          selected: _period == 'all',
                          onSelected: (_) => setState(() => _period = 'all'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // កាតសង្ខេបចំណូល និងចំណាយ
                    Card(
                      color: cardColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            Text(
                              _txt(
                                isEn,
                                'លំហូរសាច់ប្រាក់សុទ្ធ (USD Eq.)',
                                'Net Cash Flow (USD Eq.)',
                              ),
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${netFlow >= 0 ? '+' : '-'}\$${netFlow.abs().toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w900,
                                color: netFlow >= 0
                                    ? Colors.green
                                    : Colors.redAccent,
                              ),
                            ),
                            const SizedBox(height: 16),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: LinearProgressIndicator(
                                minHeight: 12,
                                value: incomeShare.clamp(0.0, 1.0),
                                color: Colors.green,
                                backgroundColor: Colors.redAccent,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _txt(isEn, 'ចំណូលសរុប', 'Total Income'),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    Text(
                                      '+\$${totalIncomeUsd.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        color: Colors.green,
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      _txt(isEn, 'ចំណាយសរុប', 'Total Expense'),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    Text(
                                      '-\$${totalExpenseUsd.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        color: Colors.redAccent,
                                        fontSize: 17,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // ការបែងចែកចំណាយតាមប្រភេទ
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
                                'ការវិភាគចំណាយតាមប្រភេទ',
                                'Expense Breakdown by Category',
                              ),
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 14),
                            ...categories.map((cat) {
                              final amount = expenseByCat[cat.$1] ?? 0;
                              final ratio = totalExpenseUsd > 0
                                  ? (amount / totalExpenseUsd)
                                  : 0.0;
                              final pct = (ratio * 100).round();

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 16,
                                          backgroundColor: cat.$4.withValues(
                                            alpha: 0.14,
                                          ),
                                          child: Icon(
                                            cat.$3,
                                            size: 16,
                                            color: cat.$4,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            cat.$2,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '\$${amount.toStringAsFixed(2)} ($pct%)',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        minHeight: 7,
                                        value: ratio.clamp(0.0, 1.0),
                                        color: cat.$4,
                                        backgroundColor: Colors.grey.withValues(
                                          alpha: 0.16,
                                        ),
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
      ),
    );
  }
}
