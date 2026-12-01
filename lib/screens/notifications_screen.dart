import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/app_strings.dart';
import 'background_picker_screen.dart';
import 'budget_screen.dart';
import 'loan_deposit_screen.dart';
import 'profile_screen.dart';
import 'receipt_screen.dart';
import 'rewards_screen.dart';
import 'scheduled_payments_screen.dart';
import 'virtual_card_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  @override
  void initState() {
    super.initState();
    _markAllAsRead();
  }

  Future<void> _markAllAsRead() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'lastReadNotificationAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  String _formatKhr(double amount) {
    final intStr = amount.round().toString();
    final formatted = intStr.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '$formatted ៛';
  }

  String _formatDate(dynamic rawTs) {
    if (rawTs is Timestamp) {
      final dt = rawTs.toDate();
      final d = dt.day.toString().padLeft(2, '0');
      final m = dt.month.toString().padLeft(2, '0');
      final h = dt.hour.toString().padLeft(2, '0');
      final min = dt.minute.toString().padLeft(2, '0');
      return '$d/$m/${dt.year} • $h:$min';
    }
    return '';
  }

  // ===========================================================================
  // TAB 1: ប្រតិបត្តិការ (Transactions)
  // ===========================================================================
  Widget _buildTransactionsTab(String uid, bool isEn, Color cardColor) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('transactions')
          .where('participants', arrayContains: uid)
          .orderBy('timestamp', descending: true)
          .limit(40)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 48,
                  color: Colors.grey[400],
                ),
                const SizedBox(height: 10),
                Text(
                  _txt(
                    isEn,
                    'មិនទាន់មានសារជូនដំណឹងប្រតិបត្តិការទេ',
                    'No transaction alerts yet',
                  ),
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final tx = doc.data() as Map<String, dynamic>;
            final type = (tx['type'] ?? 'transfer').toString();
            final currency = (tx['currency'] ?? 'USD').toString();
            final amount = ((tx['amount'] ?? 0) as num).toDouble();

            final isOutgoing =
                type == 'withdraw' ||
                type == 'topup' ||
                type == 'bill' ||
                type == 'card_payment' ||
                type == 'savings_in' ||
                type == 'fixed_deposit_open' ||
                (type == 'transfer' && tx['senderId'] == uid);

            final amtStr = currency == 'KHR'
                ? _formatKhr(amount)
                : '\$${amount.toStringAsFixed(2)}';
            final color = type == 'exchange'
                ? const Color(0xFF0EA5E9)
                : (isOutgoing ? Colors.redAccent : Colors.green);

            String title;
            if (type == 'exchange') {
              title =
                  '${_txt(isEn, 'ប្តូរប្រាក់ជោគជ័យ', 'Exchange Completed')} (${tx['fromCurrency']} → ${tx['toCurrency']})';
            } else if (type == 'cashback') {
              title = _txt(
                isEn,
                'ទទួលបានប្រាក់រង្វាន់ Cashback',
                'Cashback Reward Credited',
              );
            } else if (type == 'deposit') {
              title = _txt(isEn, 'ដាក់ប្រាក់ចូលគណនី', 'Account Deposit');
            } else if (type == 'withdraw') {
              title = _txt(isEn, 'ដកប្រាក់ពីគណនី', 'Account Withdrawal');
            } else if (type == 'bill') {
              title =
                  '${_txt(isEn, 'បង់វិក្កយបត្រ', 'Bill Paid')}: ${tx['provider'] ?? ''}';
            } else if (type == 'topup') {
              title =
                  '${_txt(isEn, 'បញ្ចូលកាត', 'Top-up')}: ${tx['provider'] ?? ''}';
            } else if (type == 'card_payment') {
              title =
                  '${_txt(isEn, 'ទូទាត់កាតនិម្មិត', 'Card Payment')}: ${tx['receiverName'] ?? ''}';
            } else if (type == 'savings_in') {
              title =
                  '${_txt(isEn, 'ដាក់ប្រាក់សន្សំ', 'Saved to Goal')}: ${tx['provider'] ?? ''}';
            } else if (type == 'savings_out') {
              title =
                  '${_txt(isEn, 'ដកពីប្រាក់សន្សំ', 'Savings Withdrawn')}: ${tx['provider'] ?? ''}';
            } else if (type == 'fixed_deposit_open') {
              title = _txt(isEn, 'បើកបញ្ញើមានកាលកំណត់', 'Opened Term Deposit');
            } else if (type == 'fixed_deposit_close') {
              title = _txt(isEn, 'ដកបញ្ញើ + ការប្រាក់', 'Term Deposit Payout');
            } else if (isOutgoing) {
              title =
                  '${_txt(isEn, 'ផ្ទេរប្រាក់ទៅ', 'Sent to')} ${tx['receiverName'] ?? tx['receiverAccount'] ?? ''}';
            } else {
              title =
                  '${_txt(isEn, 'ទទួលប្រាក់ពី', 'Received from')} ${tx['senderName'] ?? tx['senderAccount'] ?? ''}';
            }

            return Card(
              color: cardColor,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: ListTile(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          ReceiptScreen(txId: doc.id, tx: tx, currentUid: uid),
                    ),
                  );
                },
                leading: CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.14),
                  child: Icon(
                    isOutgoing
                        ? Icons.north_east_rounded
                        : Icons.south_west_rounded,
                    color: color,
                    size: 20,
                  ),
                ),
                title: Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  _formatDate(tx['timestamp']),
                  style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                ),
                trailing: Text(
                  type == 'exchange'
                      ? amtStr
                      : '${isOutgoing ? '-' : '+'}$amtStr',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ===========================================================================
  // TAB 2: សេចក្តីប្រកាស (Announcements)
  // ===========================================================================
  void _showAnnouncementDetail(_AnnouncementItem item, bool isEn) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: item.color.withValues(alpha: 0.15),
                    child: Icon(item.icon, color: item.color, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: item.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.tag,
                            style: TextStyle(
                              color: item.color,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.dateText,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                item.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                item.body,
                style: const TextStyle(fontSize: 14, height: 1.55),
              ),
              const SizedBox(height: 20),
              if (item.actionLabel != null && item.onAction != null)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: item.color,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    item.onAction!();
                  },
                  icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  label: Text(
                    item.actionLabel!,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                )
              else
                FilledButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: Text(_txt(isEn, 'យល់ព្រម', 'Got It')),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<_AnnouncementItem> _defaultAnnouncements(bool isEn) {
    return [
      _AnnouncementItem(
        tag: _txt(isEn, 'ប្រូម៉ូសិនពិសេស', 'Special Offer'),
        title: _txt(
          isEn,
          'បើកបញ្ញើមានកាលកំណត់ ទទួលការប្រាក់រហូតដល់ 7.5%/ឆ្នាំ!',
          'Open a Term Deposit & Earn up to 7.5% p.a.!',
        ),
        body: _txt(
          isEn,
          'បង្កើនប្រាក់ចំណូលរបស់អ្នកដោយសុវត្ថិភាពជាមួយគណនីបញ្ញើមានកាលកំណត់របស់ My Bank។ អ្នកអាចជ្រើសរើសរយៈពេល 3 ខែ, 6 ខែ ឬ 12 ខែ ហើយគណនាការប្រាក់ភ្លាមៗក្នុងកម្មវិធី។',
          'Grow your wealth safely with My Bank Fixed Deposits. Choose flexible terms from 3, 6, or 12 months and calculate your interest instantly in the app.',
        ),
        dateText: _txt(isEn, 'ថ្ងៃនេះ', 'Today'),
        icon: Icons.trending_up_rounded,
        color: const Color(0xFF10B981),
        actionLabel: _txt(isEn, 'មើលអត្រាការប្រាក់', 'Explore Term Deposits'),
        onAction: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LoanDepositScreen()),
          );
        },
      ),
      _AnnouncementItem(
        tag: _txt(isEn, 'មុខងារថ្មី', 'New Feature'),
        title: _txt(
          isEn,
          'កាត KHQR រចនាបថ Bakong ថ្មី + រក្សាទុកចូល Gallery បានភ្លាមៗ',
          'New Bakong-Style KHQR + Direct Gallery Save',
        ),
        body: _txt(
          isEn,
          'ឥឡូវនេះអ្នកអាចបង្កើត KHQR ជាមួយរូបសញ្ញា \$ / ៛ នៅចំកណ្តាល រក្សាទុកជារូបភាពច្បាស់ល្អចូលក្នុងទូរសព្ទ និងប្រើមុខងារ Split Bill ចែកវិក្កយបត្រជាមួយមិត្តភក្តិបានយ៉ាងងាយស្រួល។',
          'Generate KHQR cards with centered \$ / ៛ currency badges, save directly to your phone gallery, and split bills with friends in seconds.',
        ),
        dateText: _txt(isEn, 'ថ្មីៗនេះ', 'Recent'),
        icon: Icons.qr_code_2_rounded,
        color: const Color(0xFFE1232E),
      ),
      _AnnouncementItem(
        tag: _txt(isEn, 'រង្វាន់ Cashback', 'Rewards'),
        title: _txt(
          isEn,
          'សន្សំ 10 ពិន្ទុរាល់ការចំណាយ \$1 ហើយប្តូរជាលុយសុទ្ធ!',
          'Earn 10 Points per \$1 Spent & Redeem Cashback!',
        ),
        body: _txt(
          isEn,
          'រាល់ការផ្ទេរប្រាក់ បង់វិក្កយបត្រ បញ្ចូលកាតទូរសព្ទ និងទូទាត់កាតនិម្មិត អ្នកអាចចូលទទួលពិន្ទុ (Claim) ហើយប្តូរចូលសមតុល្យ USD វិញបានភ្លាមៗ (100 ពិន្ទុ = \$1.00)។',
          'Claim reward points on every transfer, bill payment, mobile top-up, and virtual card payment. Redeem 100 points directly for \$1.00 USD.',
        ),
        dateText: _txt(isEn, 'ប្រចាំខែ', 'Monthly'),
        icon: Icons.stars_rounded,
        color: const Color(0xFFD97706),
        actionLabel: _txt(isEn, 'ចូលមើលពិន្ទុសន្សំ', 'Open Rewards'),
        onAction: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const RewardsScreen()),
          );
        },
      ),
      _AnnouncementItem(
        tag: _txt(isEn, 'រចនាបថថ្មី', 'Themes'),
        title: _txt(
          isEn,
          'ផ្ទៃខាងក្រោយរចនាបថកម្ពុជា VIP & 3D ថ្មីចំនួន ១០ ម៉ូដ',
          '10 New Cambodia Heritage, VIP & 3D Wallpapers',
        ),
        body: _txt(
          isEn,
          'តុបតែងអេក្រង់ធនាគាររបស់អ្នកជាមួយរចនាបថ អង្គរវត្តថ្ងៃលិច, ក្បាច់ខ្មែរខៀវមាស, ភ្នំពេញពេលរាត្រី, ខ្មៅមាស VIP និង 3D Neon តាមចំណង់ចំណូលចិត្ត។',
          'Personalize your banking screen with Angkor Golden Sunset, Khmer Royal Gold, Phnom Penh Night, Obsidian Gold VIP, and Cyber Neon Mesh.',
        ),
        dateText: _txt(isEn, 'អាប់ដេតថ្មី', 'Update'),
        icon: Icons.wallpaper_rounded,
        color: const Color(0xFF0077B6),
        actionLabel: _txt(isEn, 'សាកល្បងផ្ទៃខាងក្រោយ', 'Try Wallpapers'),
        onAction: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const BackgroundPickerScreen()),
          );
        },
      ),
    ];
  }

  Widget _buildAnnouncementsTab(bool isEn, Color cardColor) {
    final defaults = _defaultAnnouncements(isEn);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('announcements')
          .orderBy('createdAt', descending: true)
          .limit(20)
          .snapshots(),
      builder: (context, snapshot) {
        final List<_AnnouncementItem> items = [];

        // ប្រសិនបើមានសេចក្តីប្រកាសពី Firestore ដាក់បង្ហាញនៅខាងលើគេ
        if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
          for (final doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            final title = isEn
                ? (data['titleEn'] ?? data['title'] ?? '').toString()
                : (data['titleKm'] ?? data['title'] ?? '').toString();
            final body = isEn
                ? (data['bodyEn'] ?? data['body'] ?? '').toString()
                : (data['bodyKm'] ?? data['body'] ?? '').toString();
            if (title.isEmpty) continue;

            items.add(
              _AnnouncementItem(
                tag: (data['tag'] ?? _txt(isEn, 'សេចក្តីប្រកាស', 'Notice'))
                    .toString(),
                title: title,
                body: body,
                dateText: _formatDate(data['createdAt']),
                icon: Icons.campaign_rounded,
                color: const Color(0xFF0077B6),
              ),
            );
          }
        }

        items.addAll(defaults);

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            return Card(
              color: cardColor,
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _showAnnouncementDetail(item, isEn),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: item.color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(item.icon, color: item.color, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: item.color.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    item.tag,
                                    style: TextStyle(
                                      color: item.color,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Text(
                                  item.dateText,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Colors.grey,
                                height: 1.4,
                              ),
                            ),
                          ],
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
    );
  }

  // ===========================================================================
  // TAB 3: ដំណឹងសំខាន់ (Important Alerts - ដាស់តឿនស្វ័យប្រវត្តិតាមគណនីជាក់ស្តែង)
  // ===========================================================================
  Widget _buildImportantTab(String uid, bool isEn, Color cardColor) {
    final now = DateTime.now();
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots(),
      builder: (context, userSnap) {
        if (!userSnap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final userData = (userSnap.data?.data() as Map<String, dynamic>?) ?? {};
        final hasPin = (userData['pin'] ?? '').toString().length == 4;
        final appLockEnabled = userData['appLockEnabled'] == true;
        final isCardFrozen = userData['virtualCardFrozen'] == true;
        final dailyLimit = ((userData['dailyTransferLimitUsd'] ?? 0) as num)
            .toDouble();
        final monthlyBudget = ((userData['monthlyBudgetUsd'] ?? 0) as num)
            .toDouble();

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .collection('scheduled_payments')
              .orderBy('dayOfMonth')
              .snapshots(),
          builder: (context, schedSnap) {
            final List<_ImportantAlert> alerts = [];

            // ១. ដំណឹងកាលវិភាគបង់ប្រាក់ដែលជិតដល់ថ្ងៃ ឬហួសកំណត់
            if (schedSnap.hasData) {
              for (final doc in schedSnap.data!.docs) {
                final item = doc.data() as Map<String, dynamic>;
                if ((item['lastPaidMonth'] ?? '') == monthKey) continue;
                final day = ((item['dayOfMonth'] ?? 1) as num).toInt();
                final diff = day - now.day;
                if (diff > 3) continue;

                final title = (item['title'] ?? '').toString();
                final statusMsg = diff < 0
                    ? _txt(
                        isEn,
                        'ហួសកំណត់ ${diff.abs()} ថ្ងៃហើយ! សូមពិនិត្យ និងបង់ប្រាក់។',
                        'Overdue by ${diff.abs()} days! Please review and pay.',
                      )
                    : (diff == 0
                          ? _txt(
                              isEn,
                              'ដល់ថ្ងៃកំណត់បង់ប្រាក់ថ្ងៃនេះហើយ!',
                              'Payment is due today!',
                            )
                          : _txt(
                              isEn,
                              'នៅសល់ $diff ថ្ងៃទៀតដល់ថ្ងៃត្រូវបង់ប្រាក់។',
                              'Payment is due in $diff days.',
                            ));

                alerts.add(
                  _ImportantAlert(
                    severity: diff <= 0
                        ? _txt(isEn, 'បន្ទាន់', 'Urgent')
                        : _txt(isEn, 'រំលឹក', 'Reminder'),
                    title: '${_txt(isEn, 'រំលឹកបង់ប្រាក់៖', 'Due:')} $title',
                    message: statusMsg,
                    icon: Icons.alarm_on_rounded,
                    color: diff < 0
                        ? Colors.redAccent
                        : const Color(0xFF6366F1),
                    actionLabel: _txt(isEn, 'បើកកាលវិភាគ', 'Open Reminders'),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ScheduledPaymentsScreen(),
                        ),
                      );
                    },
                  ),
                );
              }
            }

            // ២. មិនទាន់កំណត់លេខ PIN 4 ខ្ទង់
            if (!hasPin) {
              alerts.add(
                _ImportantAlert(
                  severity: _txt(isEn, 'សុវត្ថិភាពខ្ពស់', 'High Priority'),
                  title: _txt(
                    isEn,
                    'សូមកំណត់លេខសម្ងាត់ PIN 4 ខ្ទង់',
                    'Set Up Your 4-Digit Transaction PIN',
                  ),
                  message: _txt(
                    isEn,
                    'គណនីរបស់អ្នកមិនទាន់មានលេខ PIN នៅឡើយទេ។ សូមកំណត់ PIN ដើម្បីអាចផ្ទេរប្រាក់ បង់វិក្កយបត្រ និងបើកសោកម្មវិធី។',
                    'Your account has no PIN set yet. Set a 4-digit PIN to authorize transfers, bills, and App Lock.',
                  ),
                  icon: Icons.pin_outlined,
                  color: Colors.redAccent,
                  actionLabel: _txt(isEn, 'កំណត់ PIN ឥឡូវ', 'Set PIN Now'),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ProfileScreen()),
                    );
                  },
                ),
              );
            }

            // ៣. កាតនិម្មិតកំពុងត្រូវបានបង្កក
            if (isCardFrozen) {
              alerts.add(
                _ImportantAlert(
                  severity: _txt(isEn, 'ស្ថានភាពកាត', 'Card Status'),
                  title: _txt(
                    isEn,
                    'កាតនិម្មិតរបស់អ្នកកំពុងត្រូវបានបង្កក (Frozen)',
                    'Your Virtual Card is Currently Frozen',
                  ),
                  message: _txt(
                    isEn,
                    'ការទូទាត់អនឡាញតាមកាតត្រូវបានបិទជាបណ្តោះអាសន្ន។ ចុចទីនេះប្រសិនបើអ្នកចង់បើកដំណើរការកាតឡើងវិញ។',
                    'Online card payments are temporarily blocked. Tap here to unfreeze your card anytime.',
                  ),
                  icon: Icons.ac_unit_rounded,
                  color: Colors.orange,
                  actionLabel: _txt(isEn, 'គ្រប់គ្រងកាត', 'Manage Card'),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const VirtualCardScreen(),
                      ),
                    );
                  },
                ),
              );
            }

            // ៤. ណែនាំបើក App Lock / ក្រយៅដៃ
            if (hasPin && !appLockEnabled) {
              alerts.add(
                _ImportantAlert(
                  severity: _txt(isEn, 'ការការពារ', 'Security'),
                  title: _txt(
                    isEn,
                    'បើកការចាក់សោកម្មវិធីដោយ PIN / ក្រយៅដៃ',
                    'Enable PIN / Biometric App Lock',
                  ),
                  message: _txt(
                    isEn,
                    'បង្កើនសុវត្ថិភាពគណនីរបស់អ្នក ដោយបើកមុខងារស្កេនក្រយៅដៃ ឬ PIN រាល់ពេលបើកកម្មវិធី My Bank។',
                    'Protect your balance by enabling fingerprint or PIN lock whenever My Bank opens.',
                  ),
                  icon: Icons.fingerprint_rounded,
                  color: const Color(0xFF0077B6),
                  actionLabel: _txt(isEn, 'បើក App Lock', 'Enable Lock'),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ProfileScreen()),
                    );
                  },
                ),
              );
            }

            // ៥. ណែនាំកំណត់កម្រិតផ្ទេរប្រាក់ប្រចាំថ្ងៃ
            if (dailyLimit <= 0) {
              alerts.add(
                _ImportantAlert(
                  severity: _txt(isEn, 'ណែនាំសុវត្ថិភាព', 'Safety Tip'),
                  title: _txt(
                    isEn,
                    'កំណត់កម្រិតផ្ទេរប្រាក់ប្រចាំថ្ងៃ (Daily Limit)',
                    'Set a Daily Transfer Limit',
                  ),
                  message: _txt(
                    isEn,
                    'អ្នកមិនទាន់បានកំណត់ដែនកំណត់ផ្ទេរប្រាក់ប្រចាំថ្ងៃទេ។ ការកំណត់កម្រិតជួយការពារប្រាក់របស់អ្នកកាន់តែមានសុវត្ថិភាព។',
                    'You have not set a daily transfer cap yet. Adding one adds an extra layer of protection.',
                  ),
                  icon: Icons.shield_outlined,
                  color: const Color(0xFF0EA5E9),
                  actionLabel: _txt(isEn, 'កំណត់កម្រិត', 'Set Limit'),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ProfileScreen()),
                    );
                  },
                ),
              );
            }

            // ៦. ណែនាំកំណត់ថវិកាប្រចាំខែ
            if (monthlyBudget <= 0) {
              alerts.add(
                _ImportantAlert(
                  severity: _txt(isEn, 'គ្រប់គ្រងចំណាយ', 'Budgeting'),
                  title: _txt(
                    isEn,
                    'កំណត់ថវិកាចំណាយប្រចាំខែរបស់អ្នក',
                    'Set Your Monthly Spending Budget',
                  ),
                  message: _txt(
                    isEn,
                    'ទទួលការដាស់តឿនស្វ័យប្រវត្តិពេលចំណាយប្រចាំខែឈានដល់ 80% ឬលើសកម្រិតដែលអ្នកចង់សន្សំ។',
                    'Get automatic alerts when your monthly spending reaches 80% or exceeds your goal.',
                  ),
                  icon: Icons.track_changes_rounded,
                  color: const Color(0xFF10B981),
                  actionLabel: _txt(isEn, 'កំណត់ថវិកា', 'Set Budget'),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const BudgetScreen()),
                    );
                  },
                ),
              );
            }

            // ៧. សារព្រមានសុវត្ថិភាពធនាគារជានិច្ច
            alerts.add(
              _ImportantAlert(
                severity: _txt(isEn, 'សារសុវត្ថិភាព', 'Security Alert'),
                title: _txt(
                  isEn,
                  'សូមប្រុងប្រយ័ត្ន! កុំចែករំលែក PIN ឬពាក្យសម្ងាត់',
                  'Stay Safe! Never Share Your PIN or Password',
                ),
                message: _txt(
                  isEn,
                  'ធនាគារ My Bank មិនដែលទាក់ទងសុំលេខ PIN 4 ខ្ទង់ ពាក្យសម្ងាត់ ឬលេខកូដសម្ងាត់ពីអតិថិជនឡើយ។ បើមានករណីសង្ស័យ សូមទាក់ទង 023 999 888 ភ្លាម។',
                  'My Bank will never ask for your 4-digit PIN or password. If you notice suspicious activity, call our 24/7 hotline at 023 999 888 immediately.',
                ),
                icon: Icons.verified_user_outlined,
                color: const Color(0xFFD97706),
              ),
            );

            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              itemCount: alerts.length,
              itemBuilder: (context, index) {
                final alert = alerts[index];
                return Card(
                  color: cardColor,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: alert.color.withValues(alpha: 0.30),
                      width: 1,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              backgroundColor: alert.color.withValues(
                                alpha: 0.15,
                              ),
                              child: Icon(
                                alert.icon,
                                color: alert.color,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: alert.color.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      alert.severity,
                                      style: TextStyle(
                                        color: alert.color,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    alert.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    alert.message,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: Colors.grey,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (alert.actionLabel != null &&
                            alert.onTap != null) ...[
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                foregroundColor: alert.color,
                                backgroundColor: alert.color.withValues(
                                  alpha: 0.12,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                              ),
                              onPressed: alert.onTap,
                              icon: const Icon(
                                Icons.arrow_forward_rounded,
                                size: 16,
                              ),
                              label: Text(
                                alert.actionLabel!,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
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

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_txt(isEn, 'ប្រអប់ជូនដំណឹង', 'Notifications')),
          bottom: TabBar(
            labelStyle: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
            ),
            unselectedLabelStyle: const TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 12.5,
            ),
            tabs: [
              Tab(
                icon: const Icon(Icons.swap_horiz_rounded, size: 19),
                text: _txt(isEn, 'ប្រតិបត្តិការ', 'Transactions'),
              ),
              Tab(
                icon: const Icon(Icons.campaign_rounded, size: 19),
                text: _txt(isEn, 'សេចក្តីប្រកាស', 'Notices'),
              ),
              Tab(
                icon: const Icon(Icons.priority_high_rounded, size: 19),
                text: _txt(isEn, 'ដំណឹងសំខាន់', 'Important'),
              ),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildTransactionsTab(uid, isEn, cardColor),
            _buildAnnouncementsTab(isEn, cardColor),
            _buildImportantTab(uid, isEn, cardColor),
          ],
        ),
      ),
    );
  }
}

class _AnnouncementItem {
  final String tag;
  final String title;
  final String body;
  final String dateText;
  final IconData icon;
  final Color color;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _AnnouncementItem({
    required this.tag,
    required this.title,
    required this.body,
    required this.dateText,
    required this.icon,
    required this.color,
    this.actionLabel,
    this.onAction,
  });
}

class _ImportantAlert {
  final String severity;
  final String title;
  final String message;
  final IconData icon;
  final Color color;
  final String? actionLabel;
  final VoidCallback? onTap;

  const _ImportantAlert({
    required this.severity,
    required this.title,
    required this.message,
    required this.icon,
    required this.color,
    this.actionLabel,
    this.onTap,
  });
}
