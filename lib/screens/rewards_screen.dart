import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';

class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen> {
  final TextEditingController _pointsController = TextEditingController();
  bool _isClaiming = false;
  bool _isRedeeming = false;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  bool _isEligibleForPoints(
    String txId,
    Map<String, dynamic> tx,
    String uid,
    Set<String> claimedIds,
  ) {
    if (tx['pointsClaimed'] == true || claimedIds.contains(txId)) return false;
    final type = (tx['type'] ?? '').toString();
    return type == 'bill' ||
        type == 'topup' ||
        type == 'card_payment' ||
        (type == 'transfer' && tx['senderId'] == uid);
  }

  int _calculateTxPoints(Map<String, dynamic> tx) {
    final currency = (tx['currency'] ?? 'USD').toString();
    final amount = ((tx['amount'] ?? 0) as num).toDouble();
    if (amount <= 0) return 0;
    final usdEquivalent = currency == 'KHR' ? (amount / 4000.0) : amount;
    final pts = (usdEquivalent * 10).round();
    if (pts < 5) return 5;
    if (pts > 5000) return 5000;
    return pts;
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

  Future<void> _claimPendingPoints(
    String uid,
    List<QueryDocumentSnapshot> pendingDocs,
  ) async {
    if (_isClaiming || pendingDocs.isEmpty) return;
    final isEn = AppSettings.isEnglish;
    setState(() => _isClaiming = true);

    try {
      int totalPoints = 0;
      final List<String> newClaimedIds = [];

      for (final doc in pendingDocs) {
        final tx = doc.data() as Map<String, dynamic>;
        totalPoints += _calculateTxPoints(tx);
        newClaimedIds.add(doc.id);
      }

      // អាប់ដេតតែលើ Document users/{uid} របស់អ្នកផ្ទាល់ មិនប៉ះពាល់ transactions ទេ
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'rewardPoints': FieldValue.increment(totalPoints),
        'claimedRewardTxIds': FieldValue.arrayUnion(newClaimedIds),
      }, SetOptions(merge: true));

      HapticFeedback.mediumImpact();

      _showMessage(
        _txt(
          isEn,
          'អ្នកទទួលបាន +$totalPoints ពិន្ទុសន្សំដោយជោគជ័យ!',
          'Claimed +$totalPoints reward points!',
        ),
      );
    } catch (e) {
      _showMessage('${_txt(isEn, 'មានបញ្ហា៖', 'Error:')} $e', isError: true);
    } finally {
      if (mounted) setState(() => _isClaiming = false);
    }
  }

  Future<void> _redeemPoints(String uid, int pointsToRedeem) async {
    final isEn = AppSettings.isEnglish;
    if (_isRedeeming) return;

    if (pointsToRedeem < 50) {
      _showMessage(
        _txt(
          isEn,
          'ត្រូវការយ៉ាងតិច 50 ពិន្ទុ (\$0.50) ដើម្បីប្តូរជាសាច់ប្រាក់',
          'Minimum 50 points (\$0.50) required to redeem',
        ),
        isError: true,
      );
      return;
    }

    setState(() => _isRedeeming = true);
    try {
      final db = FirebaseFirestore.instance;
      final userRef = db.collection('users').doc(uid);
      final txRef = db.collection('transactions').doc();
      final cashbackUsd = double.parse(
        (pointsToRedeem / 100.0).toStringAsFixed(2),
      );

      await db.runTransaction((transaction) async {
        final snap = await transaction.get(userRef);
        if (!snap.exists) {
          throw Exception(_txt(isEn, 'រកមិនឃើញគណនីទេ', 'Account not found'));
        }

        final data = snap.data()!;
        final currentPoints = ((data['rewardPoints'] ?? 0) as num).toInt();
        final currentBalance = ((data['balance'] ?? 0) as num).toDouble();
        final fullName = (data['fullName'] ?? '').toString();
        final accountNumber = (data['accountNumber'] ?? '').toString();

        if (currentPoints < pointsToRedeem) {
          throw Exception(
            _txt(
              isEn,
              'ពិន្ទុសន្សំរបស់អ្នកមិនគ្រប់គ្រាន់ទេ',
              'Insufficient reward points',
            ),
          );
        }

        transaction.update(userRef, {
          'rewardPoints': currentPoints - pointsToRedeem,
          'balance': currentBalance + cashbackUsd,
        });

        transaction.set(txRef, {
          'type': 'cashback',
          'currency': 'USD',
          'amount': cashbackUsd,
          'senderId': uid,
          'senderName': 'My Bank Rewards',
          'senderAccount': 'REWARDS',
          'receiverId': uid,
          'receiverName': fullName,
          'receiverAccount': accountNumber,
          'participants': [uid],
          'pointsClaimed': true,
          'note': _txt(
            isEn,
            'ប្តូរពិន្ទុសន្សំ $pointsToRedeem ពិន្ទុ ជាប្រាក់ Cashback',
            'Redeemed $pointsToRedeem pts for Cashback',
          ),
          'timestamp': FieldValue.serverTimestamp(),
        });
      });

      _pointsController.clear();
      HapticFeedback.mediumImpact();
      _showMessage(
        _txt(
          isEn,
          'ប្តូរបានជោគជ័យ! បានបញ្ចូល +\$${cashbackUsd.toStringAsFixed(2)} ចូលគណនី USD របស់អ្នក',
          'Success! +\$${cashbackUsd.toStringAsFixed(2)} added to your USD balance',
        ),
      );
    } catch (e) {
      _showMessage(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isRedeeming = false);
    }
  }

  @override
  void dispose() {
    _pointsController.dispose();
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
        title: Text(
          _txt(isEn, 'ពិន្ទុសន្សំ និង Cashback', 'Rewards & Cashback'),
        ),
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
          final currentPoints = ((userData['rewardPoints'] ?? 0) as num)
              .toInt();
          final cashbackValue = currentPoints / 100.0;
          final claimedIds = Set<String>.from(
            (userData['claimedRewardTxIds'] as List<dynamic>? ?? const []).map(
              (e) => e.toString(),
            ),
          );

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('transactions')
                .where('participants', arrayContains: uid)
                .orderBy('timestamp', descending: true)
                .snapshots(),
            builder: (context, txSnap) {
              final allDocs = txSnap.data?.docs ?? [];
              final pendingDocs = allDocs.where((doc) {
                final tx = doc.data() as Map<String, dynamic>;
                return _isEligibleForPoints(doc.id, tx, uid, claimedIds);
              }).toList();

              int pendingPoints = 0;
              for (final doc in pendingDocs) {
                pendingPoints += _calculateTxPoints(
                  doc.data() as Map<String, dynamic>,
                );
              }

              final cashbackHistory = allDocs.where((doc) {
                final tx = doc.data() as Map<String, dynamic>;
                return tx['type'] == 'cashback';
              }).toList();

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // កាតពិន្ទុសន្សំពណ៌មាស
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                Color(0xFF78350F),
                                Color(0xFFD97706),
                                Color(0xFFF59E0B),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(22),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFFD97706,
                                ).withValues(alpha: 0.35),
                                blurRadius: 16,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.stars_rounded,
                                        color: Colors.white,
                                        size: 24,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'MY BANK REWARDS',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.2,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Text(
                                      '100 pts = \$1.00',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                '$currentPoints ${_txt(isEn, 'ពិន្ទុ', 'pts')}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 34,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${_txt(isEn, 'តម្លៃសាច់ប្រាក់ស្មើនឹង៖', 'Cashback Value:')} \$${cashbackValue.toStringAsFixed(2)} USD',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _txt(
                                  isEn,
                                  'ទទួលបាន 10 ពិន្ទុ រាល់ការផ្ទេរប្រាក់ បង់វិក្កយបត្រ ឬបញ្ចូលកាត \$1',
                                  'Earn 10 pts for every \$1 spent on transfers, bills & top-ups',
                                ),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // ផ្ទាំងទទួលពិន្ទុថ្មីៗ
                        if (pendingPoints > 0) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.green.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.green.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              children: [
                                const CircleAvatar(
                                  backgroundColor: Colors.green,
                                  child: Icon(
                                    Icons.card_giftcard_rounded,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _txt(
                                          isEn,
                                          'មាន +$pendingPoints ពិន្ទុរង់ចាំទទួល!',
                                          '+$pendingPoints points ready to claim!',
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        _txt(
                                          isEn,
                                          'ពី ${pendingDocs.length} ប្រតិបត្តិការថ្មីៗរបស់អ្នក',
                                          'From ${pendingDocs.length} recent transactions',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.green,
                                  ),
                                  onPressed: _isClaiming
                                      ? null
                                      : () => _claimPendingPoints(
                                          uid,
                                          pendingDocs,
                                        ),
                                  child: _isClaiming
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(_txt(isEn, 'ទទួល', 'Claim')),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],

                        // ផ្ទាំងប្តូរពិន្ទុជាប្រាក់ដុល្លារ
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
                                    'ប្តូរពិន្ទុជាប្រាក់ដុល្លារ (Redeem Cashback)',
                                    'Redeem Points to USD Balance',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    ActionChip(
                                      label: const Text('50 pts (\$0.50)'),
                                      onPressed: () {
                                        _pointsController.text = '50';
                                      },
                                    ),
                                    ActionChip(
                                      label: const Text('100 pts (\$1.00)'),
                                      onPressed: () {
                                        _pointsController.text = '100';
                                      },
                                    ),
                                    ActionChip(
                                      label: const Text('200 pts (\$2.00)'),
                                      onPressed: () {
                                        _pointsController.text = '200';
                                      },
                                    ),
                                    if (currentPoints >= 50)
                                      ActionChip(
                                        label: Text(
                                          '${_txt(isEn, 'ទាំងអស់', 'All')} ($currentPoints pts)',
                                        ),
                                        onPressed: () {
                                          _pointsController.text =
                                              '$currentPoints';
                                        },
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                TextField(
                                  controller: _pointsController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  decoration: InputDecoration(
                                    labelText: _txt(
                                      isEn,
                                      'ចំនួនពិន្ទុដែលចង់ប្តូរ (អប្បបរមា 50)',
                                      'Points to redeem (min 50)',
                                    ),
                                    prefixIcon: const Icon(
                                      Icons.monetization_on_outlined,
                                    ),
                                    border: const OutlineInputBorder(),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                FilledButton.icon(
                                  onPressed: _isRedeeming
                                      ? null
                                      : () {
                                          final pts =
                                              int.tryParse(
                                                _pointsController.text.trim(),
                                              ) ??
                                              0;
                                          _redeemPoints(uid, pts);
                                        },
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    backgroundColor: const Color(0xFFD97706),
                                  ),
                                  icon: _isRedeeming
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.redeem_rounded),
                                  label: Text(
                                    _txt(
                                      isEn,
                                      'ប្តូរជាប្រាក់ដុល្លារចូលគណនី',
                                      'Redeem to USD Balance',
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
                        const SizedBox(height: 16),

                        // ប្រវត្តិការប្តូរ Cashback
                        Text(
                          _txt(
                            isEn,
                            'ប្រវត្តិការប្តូរ Cashback',
                            'Cashback Redemption History',
                          ),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        if (cashbackHistory.isEmpty)
                          Card(
                            color: cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(22),
                              child: Text(
                                _txt(
                                  isEn,
                                  'មិនទាន់មានប្រវត្តិការប្តូរពិន្ទុនៅឡើយទេ',
                                  'No cashback redemptions yet',
                                ),
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.grey),
                              ),
                            ),
                          )
                        else
                          Card(
                            color: cardColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: cashbackHistory.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final tx =
                                    cashbackHistory[index].data()
                                        as Map<String, dynamic>;
                                final amount = ((tx['amount'] ?? 0) as num)
                                    .toDouble();
                                return ListTile(
                                  leading: const CircleAvatar(
                                    backgroundColor: Color(0x33F59E0B),
                                    child: Icon(
                                      Icons.stars_rounded,
                                      color: Color(0xFFD97706),
                                    ),
                                  ),
                                  title: Text(
                                    _txt(isEn, 'ប្រាក់ Cashback', 'Cashback'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    (tx['note'] ?? '').toString(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: Text(
                                    '+\$${amount.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      color: Colors.green,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                );
                              },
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
