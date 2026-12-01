import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/app_strings.dart';
import 'bill_payment_screen.dart';
import 'transfer_screen.dart';

class ScheduledPaymentsScreen extends StatefulWidget {
  const ScheduledPaymentsScreen({super.key});

  @override
  State<ScheduledPaymentsScreen> createState() =>
      _ScheduledPaymentsScreenState();
}

class _ScheduledPaymentsScreenState extends State<ScheduledPaymentsScreen> {
  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  String _currentMonthKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  String _formatKhr(double amount) {
    final intStr = amount.round().toString();
    final formatted = intStr.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '$formatted ៛';
  }

  Future<void> _showAddReminderSheet(String uid, bool isEn) async {
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final accountCtrl = TextEditingController();
    String type = 'bill'; // 'bill' ឬ 'transfer'
    String currency = 'USD';
    int dayOfMonth = DateTime.now().day;

    final presets = isEn
        ? const [
            ('Room Rent', 'transfer'),
            ('Electricity (EDC)', 'bill'),
            ('Water Bill', 'bill'),
            ('Wi-Fi Internet', 'bill'),
            ('Send to Family', 'transfer'),
          ]
        : const [
            ('ថ្លៃបន្ទប់', 'transfer'),
            ('ថ្លៃភ្លើង EDC', 'bill'),
            ('ថ្លៃទឹក', 'bill'),
            ('ថ្លៃអ៊ីនធឺណិត', 'bill'),
            ('ផ្ញើប្រាក់គ្រួសារ', 'transfer'),
          ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              MediaQuery.of(sheetContext).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _txt(
                      isEn,
                      'បន្ថែមកាលវិភាគរំលឹកបង់ប្រាក់',
                      'Add Payment Reminder',
                    ),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: presets.map((item) {
                      return ActionChip(
                        label: Text(
                          item.$1,
                          style: const TextStyle(fontSize: 12),
                        ),
                        onPressed: () {
                          setSheetState(() {
                            titleCtrl.text = item.$1;
                            type = item.$2;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 12),

                  // ប្រភេទ៖ បង់វិក្កយបត្រ ឬ ផ្ទេរប្រាក់
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: Center(
                            child: Text(
                              _txt(isEn, 'បង់វិក្កយបត្រ', 'Bill Pay'),
                            ),
                          ),
                          selected: type == 'bill',
                          onSelected: (_) => setSheetState(() => type = 'bill'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ChoiceChip(
                          label: Center(
                            child: Text(_txt(isEn, 'ផ្ទេរប្រាក់', 'Transfer')),
                          ),
                          selected: type == 'transfer',
                          onSelected: (_) =>
                              setSheetState(() => type = 'transfer'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: titleCtrl,
                    decoration: InputDecoration(
                      labelText: _txt(
                        isEn,
                        'ឈ្មោះកាលវិភាគ (ឧ. ថ្លៃបន្ទប់)',
                        'Reminder Title (e.g. Rent)',
                      ),
                      prefixIcon: const Icon(Icons.event_note_outlined),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (type == 'transfer') ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: accountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: _txt(
                          isEn,
                          'លេខគណនីអ្នកទទួល (សម្រាប់ចុចផ្ទេរ ១ ប៉ះ)',
                          'Receiver Account (for 1-tap transfer)',
                        ),
                        prefixIcon: const Icon(
                          Icons.account_balance_wallet_outlined,
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      ChoiceChip(
                        label: const Text('USD (\$)'),
                        selected: currency == 'USD',
                        onSelected: (_) =>
                            setSheetState(() => currency = 'USD'),
                      ),
                      const SizedBox(width: 10),
                      ChoiceChip(
                        label: const Text('KHR (៛)'),
                        selected: currency == 'KHR',
                        onSelected: (_) =>
                            setSheetState(() => currency = 'KHR'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  TextField(
                    controller: amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: currency == 'USD'
                          ? _txt(isEn, 'ចំនួនទឹកប្រាក់ (\$)', 'Amount (\$)')
                          : _txt(isEn, 'ចំនួនទឹកប្រាក់ (៛)', 'Amount (៛)'),
                      hintText: currency == 'USD' ? '50' : '200000',
                      prefixIcon: const Icon(Icons.payments_outlined),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _txt(isEn, 'ថ្ងៃត្រូវបង់ប្រចាំខែ៖', 'Monthly Due Day:'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      DropdownButton<int>(
                        value: dayOfMonth,
                        items: List.generate(
                          31,
                          (i) => DropdownMenuItem(
                            value: i + 1,
                            child: Text(
                              '${_txt(isEn, 'ថ្ងៃទី', 'Day')} ${i + 1}',
                            ),
                          ),
                        ),
                        onChanged: (val) {
                          if (val != null) {
                            setSheetState(() => dayOfMonth = val);
                          }
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () async {
                      final title = titleCtrl.text.trim();
                      final amount = double.tryParse(amountCtrl.text.trim());
                      if (title.isEmpty || amount == null || amount <= 0) {
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text(
                              _txt(
                                isEn,
                                'សូមបញ្ចូលឈ្មោះ និងចំនួនទឹកប្រាក់ឱ្យត្រឹមត្រូវ',
                                'Please enter a valid title and amount',
                              ),
                            ),
                            backgroundColor: Colors.red,
                          ),
                        );
                        return;
                      }

                      await FirebaseFirestore.instance
                          .collection('users')
                          .doc(uid)
                          .collection('scheduled_payments')
                          .add({
                            'title': title,
                            'type': type,
                            'accountNumber': accountCtrl.text.trim(),
                            'amount': amount,
                            'currency': currency,
                            'dayOfMonth': dayOfMonth,
                            'lastPaidMonth': '',
                            'createdAt': FieldValue.serverTimestamp(),
                          });

                      if (sheetContext.mounted) Navigator.pop(sheetContext);
                    },
                    icon: const Icon(Icons.save_rounded),
                    label: Text(
                      _txt(isEn, 'រក្សាទុកកាលវិភាគ', 'Save Reminder'),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _togglePaidThisMonth(
    String uid,
    String docId,
    bool currentlyPaid,
  ) async {
    HapticFeedback.lightImpact();
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('scheduled_payments')
        .doc(docId)
        .update({'lastPaidMonth': currentlyPaid ? '' : _currentMonthKey()});
  }

  Future<void> _deleteReminder(String uid, String docId) async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('scheduled_payments')
        .doc(docId)
        .delete();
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
    final todayDay = DateTime.now().day;
    final monthKey = _currentMonthKey();

    return Scaffold(
      appBar: AppBar(
        title: Text(_txt(isEn, 'កាលវិភាគរំលឹកបង់ប្រាក់', 'Scheduled Payments')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddReminderSheet(uid, isEn),
        icon: const Icon(Icons.add_alarm_rounded),
        label: Text(_txt(isEn, 'បន្ថែមរំលឹក', 'Add Reminder')),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('scheduled_payments')
            .orderBy('dayOfMonth')
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs;

          double monthlyTotalUsd = 0;
          int unpaidCount = 0;
          for (final doc in docs) {
            final item = doc.data() as Map<String, dynamic>;
            final amt = ((item['amount'] ?? 0) as num).toDouble();
            final cur = (item['currency'] ?? 'USD').toString();
            monthlyTotalUsd += cur == 'KHR' ? (amt / 4000.0) : amt;
            if ((item['lastPaidMonth'] ?? '') != monthKey) {
              unpaidCount++;
            }
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // កាតសង្ខេបចំណាយប្រចាំខែដែលបានកំណត់
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF4338CA), Color(0xFF6366F1)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.calendar_month_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _txt(
                                    isEn,
                                    'សរុបកាលវិភាគប្រចាំខែ (USD Eq.)',
                                    'Total Monthly Scheduled',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '\$${monthlyTotalUsd.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 25,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  unpaidCount > 0
                                      ? '$unpaidCount ${_txt(isEn, 'កាលវិភាគមិនទាន់បង់ខែនេះ', 'unpaid this month')}'
                                      : _txt(
                                          isEn,
                                          'បានបង់គ្រប់កាលវិភាគខែនេះហើយ!',
                                          'All caught up for this month!',
                                        ),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (docs.isEmpty)
                      Card(
                        color: cardColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Text(
                            _txt(
                              isEn,
                              'មិនទាន់មានកាលវិភាគរំលឹកបង់ប្រាក់នៅឡើយទេ\nចុច "+ បន្ថែមរំលឹក" ដើម្បីកត់ត្រាថ្លៃបន្ទប់ ភ្លើង ឬទឹក!',
                              'No payment reminders yet.\nTap "+ Add Reminder" to schedule rent, bills, or transfers!',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ),
                      )
                    else
                      ...docs.map((doc) {
                        final item = doc.data() as Map<String, dynamic>;
                        final title = (item['title'] ?? '').toString();
                        final type = (item['type'] ?? 'bill').toString();
                        final account = (item['accountNumber'] ?? '')
                            .toString();
                        final amount = ((item['amount'] ?? 0) as num)
                            .toDouble();
                        final currency = (item['currency'] ?? 'USD').toString();
                        final day = ((item['dayOfMonth'] ?? 1) as num).toInt();
                        final isPaid =
                            (item['lastPaidMonth'] ?? '') == monthKey;
                        final diff = day - todayDay;

                        final amtStr = currency == 'KHR'
                            ? _formatKhr(amount)
                            : '\$${amount.toStringAsFixed(2)}';

                        Color badgeColor;
                        String badgeText;
                        if (isPaid) {
                          badgeColor = Colors.green;
                          badgeText = _txt(isEn, 'បានបង់ខែនេះ', 'Paid');
                        } else if (diff < 0) {
                          badgeColor = Colors.redAccent;
                          badgeText = _txt(
                            isEn,
                            'ហួស ${diff.abs()} ថ្ងៃ',
                            'Overdue ${diff.abs()}d',
                          );
                        } else if (diff == 0) {
                          badgeColor = Colors.orange;
                          badgeText = _txt(isEn, 'ដល់ថ្ងៃនេះ!', 'Due Today!');
                        } else if (diff <= 3) {
                          badgeColor = Colors.orange;
                          badgeText = _txt(
                            isEn,
                            'នៅសល់ $diff ថ្ងៃ',
                            'In $diff days',
                          );
                        } else {
                          badgeColor = const Color(0xFF6366F1);
                          badgeText = '${_txt(isEn, 'ថ្ងៃទី', 'Day')} $day';
                        }

                        return Card(
                          color: cardColor,
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: badgeColor.withValues(
                                        alpha: 0.14,
                                      ),
                                      child: Icon(
                                        type == 'transfer'
                                            ? Icons.send_rounded
                                            : Icons.receipt_long_rounded,
                                        color: badgeColor,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            title,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            '${_txt(isEn, 'រៀងរាល់ថ្ងៃទី', 'Every month on day')} $day${account.isNotEmpty ? '  •  $account' : ''}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          amtStr,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 15,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: badgeColor.withValues(
                                              alpha: 0.15,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                          ),
                                          child: Text(
                                            badgeText,
                                            style: TextStyle(
                                              color: badgeColor,
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: isPaid
                                              ? Colors.grey
                                              : const Color(0xFF4F46E5),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                        ),
                                        onPressed: () {
                                          if (type == 'transfer') {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => TransferScreen(
                                                  initialAccount: account,
                                                  initialAmount: amount,
                                                  initialCurrency: currency,
                                                  initialNote: title,
                                                ),
                                              ),
                                            );
                                          } else {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    const BillPaymentScreen(),
                                              ),
                                            );
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.flash_on_rounded,
                                          size: 17,
                                        ),
                                        label: Text(
                                          type == 'transfer'
                                              ? _txt(
                                                  isEn,
                                                  'ផ្ទេរប្រាក់ឥឡូវ',
                                                  'Transfer Now',
                                                )
                                              : _txt(
                                                  isEn,
                                                  'បង់ប្រាក់ឥឡូវ',
                                                  'Pay Now',
                                                ),
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton.icon(
                                      onPressed: () => _togglePaidThisMonth(
                                        uid,
                                        doc.id,
                                        isPaid,
                                      ),
                                      icon: Icon(
                                        isPaid
                                            ? Icons.undo_rounded
                                            : Icons.check_circle_outline,
                                        size: 17,
                                        color: isPaid
                                            ? Colors.grey
                                            : Colors.green,
                                      ),
                                      label: Text(
                                        isPaid
                                            ? _txt(isEn, 'ដកវិញ', 'Undo')
                                            : _txt(isEn, 'បង់រួច', 'Paid'),
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: _txt(isEn, 'លុប', 'Delete'),
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        color: Colors.grey,
                                        size: 20,
                                      ),
                                      onPressed: () =>
                                          _deleteReminder(uid, doc.id),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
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
