import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';
import '../widgets/success_overlay.dart';

class SavingsGoalScreen extends StatefulWidget {
  const SavingsGoalScreen({super.key});

  @override
  State<SavingsGoalScreen> createState() => _SavingsGoalScreenState();
}

class _SavingsGoalScreenState extends State<SavingsGoalScreen> {
  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
  }

  Future<void> _showCreateGoalDialog(String uid, bool isEn) async {
    final nameCtrl = TextEditingController();
    final targetCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_txt(isEn, 'បង្កើតគោលដៅសន្សំថ្មី', 'New Savings Goal')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: InputDecoration(
                labelText: _txt(
                  isEn,
                  'ឈ្មោះគោលដៅ (ឧ. ទិញទូរស័ព្ទ)',
                  'Goal Name (e.g. New Phone)',
                ),
                prefixIcon: const Icon(Icons.flag_outlined),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: targetCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: _txt(
                  isEn,
                  'ទឹកប្រាក់គោលដៅ (USD)',
                  'Target Amount (USD)',
                ),
                hintText: '500',
                prefixIcon: const Icon(Icons.attach_money_rounded),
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
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final target = double.tryParse(targetCtrl.text.trim());
              if (name.isEmpty || target == null || target <= 0) return;

              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .collection('savings_goals')
                  .add({
                    'name': name,
                    'targetAmount': target,
                    'savedAmount': 0.0,
                    'createdAt': FieldValue.serverTimestamp(),
                  });

              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: Text(_txt(isEn, 'បង្កើត', 'Create')),
          ),
        ],
      ),
    );
  }

  Future<void> _showDepositOrWithdrawDialog({
    required String uid,
    required String goalId,
    required String goalName,
    required bool isDeposit,
  }) async {
    final isEn = AppSettings.isEnglish;
    final amountCtrl = TextEditingController();
    bool submitting = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            isDeposit
                ? '${_txt(isEn, 'សន្សំចូល៖', 'Save to:')} $goalName'
                : '${_txt(isEn, 'ដកពីសន្សំ៖', 'Withdraw from:')} $goalName',
          ),
          content: TextField(
            controller: amountCtrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: _txt(isEn, 'ចំនួនទឹកប្រាក់ (USD)', 'Amount (USD)'),
              hintText: '20',
              prefixIcon: const Icon(Icons.savings_outlined),
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(dialogContext),
              child: Text(_txt(isEn, 'បោះបង់', 'Cancel')),
            ),
            FilledButton(
              onPressed: submitting
                  ? null
                  : () async {
                      final amount = double.tryParse(amountCtrl.text.trim());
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

                      setDialogState(() => submitting = true);
                      try {
                        final db = FirebaseFirestore.instance;
                        final userRef = db.collection('users').doc(uid);
                        final goalRef = userRef
                            .collection('savings_goals')
                            .doc(goalId);
                        final txRef = db.collection('transactions').doc();

                        await db.runTransaction((transaction) async {
                          final userSnap = await transaction.get(userRef);
                          final goalSnap = await transaction.get(goalRef);
                          if (!userSnap.exists || !goalSnap.exists) return;

                          final userData = userSnap.data()!;
                          final goalData = goalSnap.data()!;
                          final balance = ((userData['balance'] ?? 0) as num)
                              .toDouble();
                          final saved = ((goalData['savedAmount'] ?? 0) as num)
                              .toDouble();

                          if (isDeposit) {
                            if (balance < amount) {
                              throw Exception(
                                _txt(
                                  isEn,
                                  'សមតុល្យ USD មិនគ្រប់គ្រាន់ទេ',
                                  'Insufficient USD balance',
                                ),
                              );
                            }
                            transaction.update(userRef, {
                              'balance': balance - amount,
                            });
                            transaction.update(goalRef, {
                              'savedAmount': saved + amount,
                            });
                          } else {
                            if (saved < amount) {
                              throw Exception(
                                _txt(
                                  isEn,
                                  'ប្រាក់សន្សំក្នុងគោលដៅនេះមិនគ្រប់គ្រាន់ទេ',
                                  'Insufficient saved amount in this goal',
                                ),
                              );
                            }
                            transaction.update(userRef, {
                              'balance': balance + amount,
                            });
                            transaction.update(goalRef, {
                              'savedAmount': saved - amount,
                            });
                          }

                          transaction.set(txRef, {
                            'type': isDeposit ? 'savings_in' : 'savings_out',
                            'provider': goalName,
                            'currency': 'USD',
                            'amount': amount,
                            'senderId': uid,
                            'senderName': (userData['fullName'] ?? '')
                                .toString(),
                            'senderAccount': (userData['accountNumber'] ?? '')
                                .toString(),
                            'receiverId': uid,
                            'receiverName': goalName,
                            'participants': [uid],
                            'pointsClaimed': true,
                            'note': isDeposit
                                ? '${_txt(isEn, 'ដាក់សន្សំចូល', 'Saved to')} $goalName'
                                : '${_txt(isEn, 'ដកពីសន្សំ', 'Withdrawn from')} $goalName',
                            'timestamp': FieldValue.serverTimestamp(),
                          });
                        });

                        if (dialogContext.mounted) Navigator.pop(dialogContext);
                        if (!mounted) return;
                        await showSuccessOverlay(
                          this.context,
                          title: isDeposit
                              ? _txt(
                                  isEn,
                                  'ដាក់ប្រាក់សន្សំជោគជ័យ!',
                                  'Savings Added!',
                                )
                              : _txt(
                                  isEn,
                                  'ដកប្រាក់សន្សំជោគជ័យ!',
                                  'Savings Withdrawn!',
                                ),
                          amountText: '\$${amount.toStringAsFixed(2)}',
                          subtitle: goalName,
                          showReceiptButton: false,
                          accentColor: const Color(0xFFEC4899),
                        );
                      } catch (e) {
                        setDialogState(() => submitting = false);
                        _showError(
                          e.toString().replaceFirst('Exception: ', ''),
                        );
                      }
                    },
              child: submitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(_txt(isEn, 'បញ្ជាក់', 'Confirm')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteGoal(
    String uid,
    String goalId,
    String goalName,
    double savedAmount,
    bool isEn,
  ) async {
    if (savedAmount > 0) {
      _showError(
        _txt(
          isEn,
          'សូមដកប្រាក់ដែលបានសន្សំចេញឱ្យអស់ជាមុនសិន មុននឹងលុបគោលដៅនេះ',
          'Please withdraw all saved funds before deleting this goal',
        ),
      );
      return;
    }

    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('savings_goals')
        .doc(goalId)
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

    return Scaffold(
      appBar: AppBar(
        title: Text(_txt(isEn, 'គោលដៅសន្សំប្រាក់', 'Savings Goals')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateGoalDialog(uid, isEn),
        icon: const Icon(Icons.add_rounded),
        label: Text(_txt(isEn, 'បន្ថែមគោលដៅ', 'New Goal')),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('savings_goals')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs;

          double totalSaved = 0;
          for (final doc in docs) {
            final g = doc.data() as Map<String, dynamic>;
            totalSaved += ((g['savedAmount'] ?? 0) as num).toDouble();
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF9D174D), Color(0xFFEC4899)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _txt(isEn, 'ប្រាក់សន្សំសរុប', 'Total Savings'),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '\$${totalSaved.toStringAsFixed(2)} USD',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${docs.length} ${_txt(isEn, 'គោលដៅកំពុងសន្សំ', 'active goals')}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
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
                              'មិនទាន់មានគោលដៅសន្សំនៅឡើយទេ\nចុច "+ បន្ថែមគោលដៅ" ដើម្បីចាប់ផ្តើម!',
                              'No savings goals yet.\nTap "+ New Goal" to start saving!',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.grey),
                          ),
                        ),
                      )
                    else
                      ...docs.map((doc) {
                        final g = doc.data() as Map<String, dynamic>;
                        final name = (g['name'] ?? '').toString();
                        final target = ((g['targetAmount'] ?? 1) as num)
                            .toDouble();
                        final saved = ((g['savedAmount'] ?? 0) as num)
                            .toDouble();
                        final progress = target > 0
                            ? (saved / target).clamp(0.0, 1.0)
                            : 0.0;
                        final pct = (progress * 100).round();

                        return Card(
                          color: cardColor,
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        name,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '$pct%',
                                      style: const TextStyle(
                                        color: Color(0xFFEC4899),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        size: 20,
                                        color: Colors.grey,
                                      ),
                                      onPressed: () => _deleteGoal(
                                        uid,
                                        doc.id,
                                        name,
                                        saved,
                                        isEn,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  '\$${saved.toStringAsFixed(2)} / \$${target.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: LinearProgressIndicator(
                                    minHeight: 9,
                                    value: progress,
                                    color: const Color(0xFFEC4899),
                                    backgroundColor: Colors.grey.withValues(
                                      alpha: 0.18,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: const Color(
                                            0xFFEC4899,
                                          ),
                                        ),
                                        onPressed: () =>
                                            _showDepositOrWithdrawDialog(
                                              uid: uid,
                                              goalId: doc.id,
                                              goalName: name,
                                              isDeposit: true,
                                            ),
                                        icon: const Icon(
                                          Icons.add_rounded,
                                          size: 18,
                                        ),
                                        label: Text(
                                          _txt(isEn, 'ដាក់សន្សំ', 'Save'),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: saved > 0
                                            ? () =>
                                                  _showDepositOrWithdrawDialog(
                                                    uid: uid,
                                                    goalId: doc.id,
                                                    goalName: name,
                                                    isDeposit: false,
                                                  )
                                            : null,
                                        icon: const Icon(
                                          Icons.remove_rounded,
                                          size: 18,
                                        ),
                                        label: Text(
                                          _txt(isEn, 'ដកប្រាក់', 'Withdraw'),
                                        ),
                                      ),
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
