import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/app_strings.dart';
import '../services/bank_service.dart';
import '../widgets/bank_card_themes.dart';
import '../widgets/connection_status_banner.dart';
import '../widgets/success_overlay.dart';
import 'analytics_screen.dart';
import 'background_picker_screen.dart';
import 'bill_payment_screen.dart';
import 'budget_screen.dart';
import 'exchange_screen.dart';
import 'history_screen.dart';
import 'loan_deposit_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'qr_screen.dart';
import 'receipt_screen.dart';
import 'rewards_screen.dart';
import 'savings_goal_screen.dart';
import 'scan_qr_screen.dart';
import 'scheduled_payments_screen.dart';
import 'topup_screen.dart';
import 'transfer_screen.dart';
import 'virtual_card_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentTab = 0; // 0: ដើម, 1: ប្រវត្តិ, 2: My QR, 3: គណនី
  bool _hideBalance = false;
  bool _ensuringKhrAccount = false;
  String _selectedFilter = 'all'; // 'all', 'in', 'out'

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  String _formatKhr(double amount) {
    final intStr = amount.round().toString();
    final formatted = intStr.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '$formatted ៛';
  }

  /// បង្កើតលេខគណនី KHR (002xxxxxx) ស្វ័យប្រវត្តិសម្រាប់គណនីចាស់ដែលមិនទាន់មាន
  Future<void> _ensureKhrAccountNumber(String uid, String usdAccount) async {
    if (_ensuringKhrAccount) return;
    _ensuringKhrAccount = true;
    try {
      final random = Random.secure();
      String generated = '002${100000 + random.nextInt(900000)}';
      if (generated == usdAccount) {
        generated = '002${100000 + random.nextInt(900000)}';
      }
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'accountNumberKhr': generated,
      }, SetOptions(merge: true));
    } catch (_) {
      _ensuringKhrAccount = false;
    }
  }

  Uint8List? _decodePhoto(String base64Str) {
    if (base64Str.isEmpty) return null;
    try {
      return base64Decode(base64Str);
    } catch (_) {
      return null;
    }
  }

  bool _isOutgoingTx(Map<String, dynamic> tx, String uid) {
    final type = (tx['type'] ?? 'transfer').toString();
    return type == 'withdraw' ||
        type == 'topup' ||
        type == 'bill' ||
        type == 'card_payment' ||
        type == 'savings_in' ||
        type == 'fixed_deposit_open' ||
        type == 'transfer_out' ||
        type == 'qr_payment' ||
        (type == 'transfer' && tx['senderId'] == uid);
  }

  bool _isIncomingTx(Map<String, dynamic> tx, String uid) {
    final type = (tx['type'] ?? 'transfer').toString();
    return type == 'deposit' ||
        type == 'savings_out' ||
        type == 'cashback' ||
        type == 'fixed_deposit_close' ||
        type == 'transfer_in' ||
        (type == 'transfer' && tx['senderId'] != uid);
  }

  bool _isBudgetSpendingTx(Map<String, dynamic> tx, String uid) {
    final type = (tx['type'] ?? 'transfer').toString();
    return type == 'withdraw' ||
        type == 'topup' ||
        type == 'bill' ||
        type == 'card_payment' ||
        type == 'transfer_out' ||
        type == 'qr_payment' ||
        (type == 'transfer' && tx['senderId'] == uid);
  }

  Future<void> _handleRefresh({
    required String uid,
    required String fullName,
    required String usdAccount,
    required String khrAccount,
    required bool isEn,
  }) async {
    HapticFeedback.lightImpact();
    final online = await ConnectionStatusBanner.checkNow();

    if (online) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 4));
      } catch (_) {}
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          online
              ? _txt(
                  isEn,
                  'បានធ្វើបច្ចុប្បន្នភាពទិន្នន័យរួចរាល់!',
                  'Data refreshed!',
                )
              : _txt(
                  isEn,
                  'គ្មានសេវាអ៊ីនធឺណិតទេ សូមពិនិត្យការភ្ជាប់',
                  'Offline — please check your internet',
                ),
        ),
        backgroundColor: online ? Colors.green : Colors.red,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _buildNotificationBell(String uid, Timestamp? lastRead) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('transactions')
          .where('participants', arrayContains: uid)
          .orderBy('timestamp', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        int unreadCount = 0;
        if (snapshot.hasData) {
          for (final doc in snapshot.data!.docs) {
            final tx = doc.data() as Map<String, dynamic>;
            final ts = tx['timestamp'] as Timestamp?;
            if (lastRead == null || ts == null || ts.compareTo(lastRead) > 0) {
              unreadCount++;
            }
          }
        }

        return IconButton(
          tooltip: AppStrings.tr(context, 'notifications_tooltip'),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            );
          },
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.notifications_outlined),
              if (unreadCount > 0)
                Positioned(
                  right: -4,
                  top: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 18,
                      minHeight: 18,
                    ),
                    child: Text(
                      unreadCount > 9 ? '9+' : '$unreadCount',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDueReminderBanner(String uid, bool isEn) {
    final now = DateTime.now();
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('scheduled_payments')
          .orderBy('dayOfMonth')
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();

        final dueSoon = snapshot.data!.docs.where((doc) {
          final item = doc.data() as Map<String, dynamic>;
          if ((item['lastPaidMonth'] ?? '') == monthKey) return false;
          final day = ((item['dayOfMonth'] ?? 1) as num).toInt();
          return (day - now.day) <= 3;
        }).toList();

        if (dueSoon.isEmpty) return const SizedBox.shrink();

        final first = dueSoon.first.data() as Map<String, dynamic>;
        final title = (first['title'] ?? '').toString();
        final day = ((first['dayOfMonth'] ?? 1) as num).toInt();
        final diff = day - now.day;

        final statusMsg = diff < 0
            ? _txt(
                isEn,
                'ហួសកំណត់ ${diff.abs()} ថ្ងៃ',
                'Overdue ${diff.abs()}d',
              )
            : (diff == 0
                  ? _txt(isEn, 'ដល់ថ្ងៃបង់ថ្ងៃនេះ!', 'Due today!')
                  : _txt(isEn, 'នៅសល់ $diff ថ្ងៃទៀត', 'Due in $diff days'));

        final extra = dueSoon.length > 1 ? ' (+${dueSoon.length - 1})' : '';

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ScheduledPaymentsScreen(),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF4F46E5).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFF6366F1).withValues(alpha: 0.55),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.alarm_on_rounded,
                    color: Color(0xFF6366F1),
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${_txt(isEn, 'រំលឹកបង់ប្រាក់៖', 'Reminder:')} $title$extra — $statusMsg',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: Color(0xFF6366F1),
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFF6366F1),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showDepositDialog(BuildContext hostContext) {
    final amountController = TextEditingController();
    final messenger = ScaffoldMessenger.of(hostContext);
    String selectedCurrency = 'USD';
    bool isSubmitting = false;

    showDialog(
      context: hostContext,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogBodyContext, setDialogState) {
            return AlertDialog(
              title: Text(AppStrings.tr(dialogBodyContext, 'deposit_title')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ChoiceChip(
                        label: const Text('USD (\$)'),
                        selected: selectedCurrency == 'USD',
                        onSelected: (_) {
                          setDialogState(() => selectedCurrency = 'USD');
                        },
                      ),
                      const SizedBox(width: 12),
                      ChoiceChip(
                        label: const Text('KHR (៛)'),
                        selected: selectedCurrency == 'KHR',
                        onSelected: (_) {
                          setDialogState(() => selectedCurrency = 'KHR');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: selectedCurrency == 'USD'
                          ? AppStrings.tr(dialogBodyContext, 'amount_usd')
                          : AppStrings.tr(dialogBodyContext, 'amount_khr'),
                      hintText: selectedCurrency == 'USD'
                          ? AppStrings.tr(dialogBodyContext, 'hint_usd_deposit')
                          : AppStrings.tr(
                              dialogBodyContext,
                              'hint_khr_deposit',
                            ),
                      prefixIcon: const Icon(Icons.add_card),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: Text(AppStrings.tr(dialogBodyContext, 'cancel')),
                ),
                FilledButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final amount = double.tryParse(
                            amountController.text.trim(),
                          );
                          if (amount == null || amount <= 0) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(AppStrings.t('invalid_amount')),
                              ),
                            );
                            return;
                          }

                          setDialogState(() => isSubmitting = true);
                          try {
                            await BankService().depositMoney(
                              amount: amount,
                              currency: selectedCurrency,
                              note:
                                  '${AppStrings.t('tx_deposit')} ($selectedCurrency)',
                            );
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }
                            if (!mounted) return;
                            await showSuccessOverlay(
                              context,
                              title: AppStrings.t('deposit_success'),
                              amountText: selectedCurrency == 'KHR'
                                  ? '+${_formatKhr(amount)}'
                                  : '+\$${amount.toStringAsFixed(2)}',
                              showReceiptButton: false,
                              accentColor: const Color(0xFF10B981),
                            );
                          } catch (e) {
                            setDialogState(() => isSubmitting = false);
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceFirst('Exception: ', ''),
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        },
                  child: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(AppStrings.tr(dialogBodyContext, 'ok')),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showWithdrawDialog(BuildContext hostContext) {
    final amountController = TextEditingController();
    final pinController = TextEditingController();
    final messenger = ScaffoldMessenger.of(hostContext);
    String selectedCurrency = 'USD';
    bool isSubmitting = false;

    showDialog(
      context: hostContext,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogBodyContext, setDialogState) {
            return AlertDialog(
              title: Text(AppStrings.tr(dialogBodyContext, 'withdraw_title')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ChoiceChip(
                        label: const Text('USD (\$)'),
                        selected: selectedCurrency == 'USD',
                        onSelected: (_) {
                          setDialogState(() => selectedCurrency = 'USD');
                        },
                      ),
                      const SizedBox(width: 12),
                      ChoiceChip(
                        label: const Text('KHR (៛)'),
                        selected: selectedCurrency == 'KHR',
                        onSelected: (_) {
                          setDialogState(() => selectedCurrency = 'KHR');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: selectedCurrency == 'USD'
                          ? AppStrings.tr(dialogBodyContext, 'amount_usd')
                          : AppStrings.tr(dialogBodyContext, 'amount_khr'),
                      hintText: selectedCurrency == 'USD'
                          ? AppStrings.tr(
                              dialogBodyContext,
                              'hint_usd_withdraw',
                            )
                          : AppStrings.tr(
                              dialogBodyContext,
                              'hint_khr_withdraw',
                            ),
                      prefixIcon: const Icon(Icons.atm),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: pinController,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: AppStrings.tr(dialogBodyContext, 'enter_pin'),
                      prefixIcon: const Icon(Icons.pin),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: Text(AppStrings.tr(dialogBodyContext, 'cancel')),
                ),
                FilledButton(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          final amount = double.tryParse(
                            amountController.text.trim(),
                          );
                          final pin = pinController.text.trim();
                          if (amount == null || amount <= 0) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(AppStrings.t('invalid_amount')),
                              ),
                            );
                            return;
                          }
                          if (pin.length != 4) {
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(AppStrings.t('invalid_pin_len')),
                              ),
                            );
                            return;
                          }

                          setDialogState(() => isSubmitting = true);
                          try {
                            await BankService().withdrawMoney(
                              amount: amount,
                              pin: pin,
                              currency: selectedCurrency,
                              note:
                                  '${AppStrings.t('tx_withdraw')} ($selectedCurrency)',
                            );
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }
                            if (!mounted) return;
                            await showSuccessOverlay(
                              context,
                              title: AppStrings.t('withdraw_success'),
                              amountText: selectedCurrency == 'KHR'
                                  ? '-${_formatKhr(amount)}'
                                  : '-\$${amount.toStringAsFixed(2)}',
                              showReceiptButton: false,
                              accentColor: const Color(0xFFF97316),
                            );
                          } catch (e) {
                            setDialogState(() => isSubmitting = false);
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  e.toString().replaceFirst('Exception: ', ''),
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        },
                  child: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(AppStrings.tr(dialogBodyContext, 'confirm')),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _copyAccountNumber(String currency, String accNumber) {
    if (accNumber.isEmpty) return;
    Clipboard.setData(ClipboardData(text: accNumber));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${AppStrings.t('copied_account')} ($currency: $accNumber)',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _buildGradientBankCard({
    required String fullName,
    required String accountNumber,
    required String accountNumberKhr,
    required String phone,
    required double balanceUsd,
    required double balanceKhr,
    required String cardThemeId,
  }) {
    final cardTheme = BankCardThemes.findById(cardThemeId);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: cardTheme.colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: cardTheme.accentColor.withValues(alpha: 0.38),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -30,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            Positioned(
              right: 40,
              bottom: -50,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.account_balance,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cardTheme.tierLabel,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              Text(
                                fullName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Material(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => showCardThemePicker(
                                context,
                                currentThemeId: cardTheme.id,
                              ),
                              child: const Padding(
                                padding: EdgeInsets.all(7),
                                child: Icon(
                                  Icons.palette_outlined,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Material(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                setState(() => _hideBalance = !_hideBalance);
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      _hideBalance
                                          ? Icons.visibility_off
                                          : Icons.visibility,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      AppStrings.tr(
                                        context,
                                        _hideBalance ? 'show' : 'hide',
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // សមតុល្យ និងលេខគណនីដាច់ដោយឡែកសម្រាប់ USD និង KHR
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppStrings.tr(context, 'usd_label'),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _hideBalance
                                  ? '••••••'
                                  : '\$${balanceUsd.toStringAsFixed(2)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 23,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 5),
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () =>
                                  _copyAccountNumber('USD', accountNumber),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      accountNumber,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.copy_rounded,
                                      color: Colors.white60,
                                      size: 13,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(width: 1, height: 62, color: Colors.white24),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppStrings.tr(context, 'khr_label'),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _hideBalance ? '••••••' : _formatKhr(balanceKhr),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 5),
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () =>
                                  _copyAccountNumber('KHR', accountNumberKhr),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      accountNumberKhr.isNotEmpty
                                          ? accountNumberKhr
                                          : '...',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(
                                      Icons.copy_rounded,
                                      color: Colors.white60,
                                      size: 13,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(height: 1, color: Colors.white24),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.phone_outlined,
                            color: Colors.white70,
                            size: 14,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            phone,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      CardNetworkLogo(network: cardTheme.network),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickAction({
    required IconData icon,
    required String label,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          child: Column(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFinanceCardTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required Color cardBg,
    required Color headingColor,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.28)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: headingColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: color,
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
  }

  Widget _buildNavItem({
    required IconData icon,
    required IconData activeIcon,
    required String label,
    required int index,
    required bool isDark,
  }) {
    final isSelected = _currentTab == index;
    final primary = isDark ? const Color(0xFF38BDF8) : const Color(0xFF005B96);

    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _currentTab = index),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isSelected ? activeIcon : icon,
                color: isSelected ? primary : Colors.grey[500],
                size: 23,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? primary : Colors.grey[500],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHomeTab({
    required String uid,
    required String fullName,
    required String accountNumber,
    required String accountNumberKhr,
    required String phone,
    required String photoBase64,
    required double balanceUsd,
    required double balanceKhr,
    required Timestamp? lastReadNotificationAt,
    required String bgType,
    required String bgPresetId,
    required String bgCustomBase64,
    required String cardThemeId,
    required int rewardPoints,
    required double monthlyBudgetUsd,
  }) {
    final photoBytes = _decodePhoto(photoBase64);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isEn = AppLanguageScope.of(context) == 'en';
    final hasBg =
        bgType == 'preset' || (bgType == 'custom' && bgCustomBase64.isNotEmpty);
    final baseSurface = Theme.of(context).colorScheme.surface;
    final cardBg = hasBg
        ? baseSurface.withValues(alpha: isDark ? 0.86 : 0.90)
        : baseSurface;
    final headingColor = isDark ? Colors.white : const Color(0xFF0F2942);

    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          onTap: () => setState(() => _currentTab = 3),
          borderRadius: BorderRadius.circular(12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xFF005B96),
                backgroundImage: photoBytes != null
                    ? MemoryImage(photoBytes)
                    : null,
                child: photoBytes == null
                    ? Text(
                        fullName.isNotEmpty ? fullName[0].toUpperCase() : 'M',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.tr(context, 'greeting'),
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    Text(
                      fullName.isNotEmpty ? fullName : 'My Bank',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [_buildNotificationBell(uid, lastReadNotificationAt)],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          AppBackgroundLayer(
            bgType: bgType,
            bgPresetId: bgPresetId,
            bgCustomBase64: bgCustomBase64,
            isDark: isDark,
          ),
          Column(
            children: [
              const ConnectionStatusBanner(),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => _handleRefresh(
                    uid: uid,
                    fullName: fullName,
                    usdAccount: accountNumber,
                    khrAccount: accountNumberKhr,
                    isEn: isEn,
                  ),
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildGradientBankCard(
                          fullName: fullName,
                          accountNumber: accountNumber,
                          accountNumberKhr: accountNumberKhr,
                          phone: phone,
                          balanceUsd: balanceUsd,
                          balanceKhr: balanceKhr,
                          cardThemeId: cardThemeId,
                        ),
                        const SizedBox(height: 16),

                        // ផ្ទាំងសេវាកម្មរហ័សទាំង 8
                        Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 8,
                          ),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: isDark ? 0.2 : 0.06,
                                ),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  _buildQuickAction(
                                    icon: Icons.send_rounded,
                                    label: AppStrings.tr(context, 'transfer'),
                                    color: const Color(0xFF0077B6),
                                    isDark: isDark,
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const TransferScreen(),
                                        ),
                                      );
                                    },
                                  ),
                                  _buildQuickAction(
                                    icon: Icons.add_card_rounded,
                                    label: AppStrings.tr(context, 'deposit'),
                                    color: const Color(0xFF10B981),
                                    isDark: isDark,
                                    onTap: () => _showDepositDialog(context),
                                  ),
                                  _buildQuickAction(
                                    icon: Icons.atm_rounded,
                                    label: AppStrings.tr(context, 'withdraw'),
                                    color: const Color(0xFFF97316),
                                    isDark: isDark,
                                    onTap: () => _showWithdrawDialog(context),
                                  ),
                                  _buildQuickAction(
                                    icon: Icons.currency_exchange_rounded,
                                    label: AppStrings.tr(context, 'exchange'),
                                    color: const Color(0xFF06B6D4),
                                    isDark: isDark,
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const ExchangeScreen(),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  _buildQuickAction(
                                    icon: Icons.phone_android_rounded,
                                    label: AppStrings.tr(context, 'topup'),
                                    color: const Color(0xFF22C55E),
                                    isDark: isDark,
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => const TopUpScreen(),
                                        ),
                                      );
                                    },
                                  ),
                                  _buildQuickAction(
                                    icon: Icons.receipt_long_rounded,
                                    label: AppStrings.tr(context, 'bills'),
                                    color: const Color(0xFFA855F7),
                                    isDark: isDark,
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const BillPaymentScreen(),
                                        ),
                                      );
                                    },
                                  ),
                                  _buildQuickAction(
                                    icon: Icons.credit_card_rounded,
                                    label: AppStrings.tr(
                                      context,
                                      'virtual_card',
                                    ),
                                    color: const Color(0xFF3B82F6),
                                    isDark: isDark,
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const VirtualCardScreen(),
                                        ),
                                      );
                                    },
                                  ),
                                  _buildQuickAction(
                                    icon: Icons.savings_rounded,
                                    label: AppStrings.tr(context, 'savings'),
                                    color: const Color(0xFFEC4899),
                                    isDark: isDark,
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const SavingsGoalScreen(),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // មុខងារហិរញ្ញវត្ថុទាំង 4
                        Row(
                          children: [
                            _buildFinanceCardTile(
                              icon: Icons.stars_rounded,
                              title: _txt(isEn, 'ពិន្ទុសន្សំ', 'Rewards'),
                              subtitle: '$rewardPoints pts',
                              color: const Color(0xFFD97706),
                              cardBg: cardBg,
                              headingColor: headingColor,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const RewardsScreen(),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 10),
                            _buildFinanceCardTile(
                              icon: Icons.track_changes_rounded,
                              title: _txt(isEn, 'ថវិកាប្រចាំខែ', 'Budget'),
                              subtitle: monthlyBudgetUsd > 0
                                  ? '\$${monthlyBudgetUsd.toStringAsFixed(0)}/${_txt(isEn, 'ខែ', 'mo')}'
                                  : _txt(isEn, 'កំណត់កម្រិត', 'Set limit'),
                              color: const Color(0xFF0EA5E9),
                              cardBg: cardBg,
                              headingColor: headingColor,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const BudgetScreen(),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _buildFinanceCardTile(
                              icon: Icons.calculate_rounded,
                              title: _txt(isEn, 'កម្ចី & បញ្ញើ', 'Loan & FD'),
                              subtitle: '4.5% - 7.5%',
                              color: const Color(0xFF10B981),
                              cardBg: cardBg,
                              headingColor: headingColor,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const LoanDepositScreen(),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 10),
                            _buildFinanceCardTile(
                              icon: Icons.calendar_month_rounded,
                              title: _txt(isEn, 'រំលឹកបង់ប្រាក់', 'Reminders'),
                              subtitle: _txt(isEn, 'កាលវិភាគខែ', 'Monthly'),
                              color: const Color(0xFF6366F1),
                              cardBg: cardBg,
                              headingColor: headingColor,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        const ScheduledPaymentsScreen(),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        _buildDueReminderBanner(uid, isEn),

                        InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AnalyticsScreen(),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(
                                  0xFF0077B6,
                                ).withValues(alpha: 0.22),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(9),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF0077B6,
                                    ).withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.pie_chart_rounded,
                                    color: Color(0xFF38BDF8),
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        AppStrings.tr(
                                          context,
                                          'analytics_title',
                                        ),
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                          color: headingColor,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        AppStrings.tr(
                                          context,
                                          'analytics_subtitle',
                                        ),
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 16,
                                  color: Color(0xFF38BDF8),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        Container(
                          padding: hasBg
                              ? const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 2,
                                )
                              : EdgeInsets.zero,
                          decoration: hasBg
                              ? BoxDecoration(
                                  color: cardBg,
                                  borderRadius: BorderRadius.circular(12),
                                )
                              : null,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                AppStrings.tr(context, 'recent_tx'),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: headingColor,
                                ),
                              ),
                              TextButton(
                                onPressed: () =>
                                    setState(() => _currentTab = 1),
                                child: Text(AppStrings.tr(context, 'see_all')),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),

                        StreamBuilder<QuerySnapshot>(
                          stream: FirebaseFirestore.instance
                              .collection('transactions')
                              .where('participants', arrayContains: uid)
                              .orderBy('timestamp', descending: true)
                              .snapshots(),
                          builder: (context, snapshot) {
                            if (snapshot.hasError) {
                              return Center(
                                child: Text(
                                  '${AppStrings.tr(context, 'error_prefix')} ${snapshot.error}',
                                  style: const TextStyle(
                                    color: Colors.red,
                                    fontSize: 12,
                                  ),
                                ),
                              );
                            }
                            if (!snapshot.hasData) {
                              return const Padding(
                                padding: EdgeInsets.all(24),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              );
                            }

                            final allDocs = snapshot.data!.docs;
                            final now = DateTime.now();

                            double totalInUsd = 0;
                            double totalOutUsd = 0;
                            double thisMonthSpentUsd = 0;

                            for (final doc in allDocs) {
                              final tx = doc.data() as Map<String, dynamic>;
                              final type = (tx['type'] ?? 'transfer')
                                  .toString();
                              final currency = (tx['currency'] ?? 'USD')
                                  .toString();
                              final amount = ((tx['amount'] ?? 0) as num)
                                  .toDouble();

                              if (type == 'exchange') {
                                if (tx['fromCurrency'] == 'USD') {
                                  totalOutUsd += amount;
                                }
                                if (tx['toCurrency'] == 'USD') {
                                  totalInUsd +=
                                      ((tx['receivedAmount'] ?? 0) as num)
                                          .toDouble();
                                }
                              } else if (currency == 'USD') {
                                if (_isIncomingTx(tx, uid)) {
                                  totalInUsd += amount;
                                }
                                if (_isOutgoingTx(tx, uid)) {
                                  totalOutUsd += amount;
                                }
                              }

                              if (_isBudgetSpendingTx(tx, uid)) {
                                final ts = tx['timestamp'] as Timestamp?;
                                if (ts == null ||
                                    (ts.toDate().year == now.year &&
                                        ts.toDate().month == now.month)) {
                                  thisMonthSpentUsd += currency == 'KHR'
                                      ? (amount / 4000.0)
                                      : amount;
                                }
                              }
                            }

                            final double budgetRatio = monthlyBudgetUsd > 0
                                ? (thisMonthSpentUsd / monthlyBudgetUsd)
                                : 0.0;

                            final docs = allDocs.where((doc) {
                              final tx = doc.data() as Map<String, dynamic>;
                              if (_selectedFilter == 'in') {
                                return _isIncomingTx(tx, uid);
                              }
                              if (_selectedFilter == 'out') {
                                return _isOutgoingTx(tx, uid);
                              }
                              return true;
                            }).toList();

                            final displayDocs = docs.length > 10
                                ? docs.sublist(0, 10)
                                : docs;

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (monthlyBudgetUsd > 0 &&
                                    budgetRatio >= 0.8) ...[
                                  InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => const BudgetScreen(),
                                        ),
                                      );
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.all(12),
                                      margin: const EdgeInsets.only(bottom: 10),
                                      decoration: BoxDecoration(
                                        color:
                                            (budgetRatio >= 1.0
                                                    ? Colors.redAccent
                                                    : Colors.orange)
                                                .withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: budgetRatio >= 1.0
                                              ? Colors.redAccent
                                              : Colors.orange,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            budgetRatio >= 1.0
                                                ? Icons.warning_amber_rounded
                                                : Icons
                                                      .notifications_active_outlined,
                                            color: budgetRatio >= 1.0
                                                ? Colors.redAccent
                                                : Colors.orange,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              budgetRatio >= 1.0
                                                  ? _txt(
                                                      isEn,
                                                      'ដាស់តឿន! ចំណាយខែនេះ (\$${thisMonthSpentUsd.toStringAsFixed(0)}) លើសថវិកា \$${monthlyBudgetUsd.toStringAsFixed(0)} ហើយ',
                                                      'Alert! Monthly spending (\$${thisMonthSpentUsd.toStringAsFixed(0)}) exceeded \$${monthlyBudgetUsd.toStringAsFixed(0)} limit',
                                                    )
                                                  : _txt(
                                                      isEn,
                                                      'ប្រុងប្រយ័ត្ន! ចំណាយខែនេះដល់ ${(budgetRatio * 100).round()}% នៃថវិកាហើយ',
                                                      'Warning! Reached ${(budgetRatio * 100).round()}% of monthly budget',
                                                    ),
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 12.5,
                                                color: budgetRatio >= 1.0
                                                    ? Colors.redAccent
                                                    : Colors.orange,
                                              ),
                                            ),
                                          ),
                                          const Icon(
                                            Icons.chevron_right_rounded,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],

                                Row(
                                  children: [
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: cardBg,
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: Colors.green.withValues(
                                              alpha: 0.25,
                                            ),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              AppStrings.tr(
                                                context,
                                                'money_in_usd',
                                              ),
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Colors.grey,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _hideBalance
                                                  ? '••••'
                                                  : '+\$${totalInUsd.toStringAsFixed(2)}',
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.green,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 12,
                                        ),
                                        decoration: BoxDecoration(
                                          color: cardBg,
                                          borderRadius: BorderRadius.circular(
                                            14,
                                          ),
                                          border: Border.all(
                                            color: Colors.red.withValues(
                                              alpha: 0.25,
                                            ),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              AppStrings.tr(
                                                context,
                                                'money_out_usd',
                                              ),
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Colors.grey,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _hideBalance
                                                  ? '••••'
                                                  : '-\$${totalOutUsd.toStringAsFixed(2)}',
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.red,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    ChoiceChip(
                                      label: Text(
                                        AppStrings.tr(context, 'filter_all'),
                                      ),
                                      selected: _selectedFilter == 'all',
                                      onSelected: (_) {
                                        setState(() => _selectedFilter = 'all');
                                      },
                                    ),
                                    const SizedBox(width: 8),
                                    ChoiceChip(
                                      label: Text(
                                        AppStrings.tr(context, 'filter_in'),
                                      ),
                                      selected: _selectedFilter == 'in',
                                      onSelected: (_) {
                                        setState(() => _selectedFilter = 'in');
                                      },
                                    ),
                                    const SizedBox(width: 8),
                                    ChoiceChip(
                                      label: Text(
                                        AppStrings.tr(context, 'filter_out'),
                                      ),
                                      selected: _selectedFilter == 'out',
                                      onSelected: (_) {
                                        setState(() => _selectedFilter = 'out');
                                      },
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                if (displayDocs.isEmpty)
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(28),
                                    decoration: BoxDecoration(
                                      color: cardBg,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Text(
                                      AppStrings.tr(context, 'no_tx'),
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.grey,
                                      ),
                                    ),
                                  )
                                else
                                  Container(
                                    decoration: BoxDecoration(
                                      color: cardBg,
                                      borderRadius: BorderRadius.circular(16),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: isDark ? 0.18 : 0.04,
                                          ),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: ListView.separated(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      itemCount: displayDocs.length,
                                      separatorBuilder: (_, _) => Divider(
                                        height: 1,
                                        indent: 68,
                                        color: Colors.grey.withValues(
                                          alpha: 0.15,
                                        ),
                                      ),
                                      itemBuilder: (context, index) {
                                        final doc = displayDocs[index];
                                        final tx =
                                            doc.data() as Map<String, dynamic>;
                                        final type = (tx['type'] ?? 'transfer')
                                            .toString();
                                        final currency =
                                            (tx['currency'] ?? 'USD')
                                                .toString();
                                        final isDeposit = type == 'deposit';
                                        final isWithdraw = type == 'withdraw';
                                        final isTopUp = type == 'topup';
                                        final isBill = type == 'bill';
                                        final isCardPay =
                                            type == 'card_payment';
                                        final isSavingsIn =
                                            type == 'savings_in';
                                        final isSavingsOut =
                                            type == 'savings_out';
                                        final isCashback = type == 'cashback';
                                        final isFdOpen =
                                            type == 'fixed_deposit_open';
                                        final isFdClose =
                                            type == 'fixed_deposit_close';
                                        final isExchange = type == 'exchange';
                                        final isOutgoing = _isOutgoingTx(
                                          tx,
                                          uid,
                                        );
                                        final amount =
                                            ((tx['amount'] ?? 0) as num)
                                                .toDouble();

                                        String title;
                                        IconData leadingIcon;
                                        Color amountColor;
                                        Color avatarBg;
                                        String trailingText;

                                        if (isExchange) {
                                          final fromCur =
                                              (tx['fromCurrency'] ?? 'USD')
                                                  .toString();
                                          final toCur =
                                              (tx['toCurrency'] ?? 'KHR')
                                                  .toString();
                                          final received =
                                              ((tx['receivedAmount'] ?? 0)
                                                      as num)
                                                  .toDouble();
                                          title =
                                              '${AppStrings.tr(context, 'tx_exchange')} $fromCur → $toCur';
                                          leadingIcon = Icons.currency_exchange;
                                          amountColor = const Color(0xFF38BDF8);
                                          avatarBg = const Color(
                                            0xFF0077B6,
                                          ).withValues(alpha: 0.15);
                                          trailingText = toCur == 'KHR'
                                              ? '+${_formatKhr(received)}'
                                              : '+\$${received.toStringAsFixed(2)}';
                                        } else {
                                          amountColor = isOutgoing
                                              ? Colors.redAccent
                                              : Colors.green;
                                          avatarBg = amountColor.withValues(
                                            alpha: 0.14,
                                          );
                                          final amountStr = currency == 'KHR'
                                              ? _formatKhr(amount)
                                              : '\$${amount.toStringAsFixed(2)}';
                                          trailingText =
                                              '${isOutgoing ? '-' : '+'}$amountStr';

                                          if (isDeposit) {
                                            if (tx['senderId'] ==
                                                'FRIENDBANK') {
                                              title =
                                                  (tx['senderName'] ??
                                                          'Friend Bank')
                                                      .toString();
                                              leadingIcon =
                                                  Icons.account_balance_rounded;
                                            } else {
                                              title =
                                                  '${AppStrings.tr(context, 'tx_deposit')} ($currency)';
                                              leadingIcon = Icons.add_circle;
                                            }
                                          } else if (isWithdraw) {
                                            title =
                                                '${AppStrings.tr(context, 'tx_withdraw')} ($currency)';
                                            leadingIcon = Icons.atm;
                                          } else if (isCashback) {
                                            title = _txt(
                                              isEn,
                                              'ប្រាក់រង្វាន់ Cashback',
                                              'Rewards Cashback',
                                            );
                                            leadingIcon = Icons.stars_rounded;
                                          } else if (isFdOpen) {
                                            title = _txt(
                                              isEn,
                                              'បើកបញ្ញើមានកាលកំណត់',
                                              'Opened Term Deposit',
                                            );
                                            leadingIcon =
                                                Icons.lock_clock_rounded;
                                          } else if (isFdClose) {
                                            title = _txt(
                                              isEn,
                                              'ដកបញ្ញើ + ការប្រាក់',
                                              'Term Deposit Payout',
                                            );
                                            leadingIcon =
                                                Icons.payments_rounded;
                                          } else if (isTopUp) {
                                            final provider =
                                                (tx['provider'] ?? '')
                                                    .toString();
                                            title =
                                                '${AppStrings.tr(context, 'tx_topup')} $provider';
                                            leadingIcon = Icons.phone_android;
                                          } else if (isBill) {
                                            final provider =
                                                (tx['provider'] ?? '')
                                                    .toString();
                                            title =
                                                '${AppStrings.tr(context, 'tx_bill')} $provider';
                                            leadingIcon = Icons.receipt_long;
                                          } else if (isCardPay) {
                                            final merchant =
                                                (tx['receiverName'] ?? '')
                                                    .toString();
                                            title =
                                                '${AppStrings.tr(context, 'tx_card_pay')} $merchant';
                                            leadingIcon = Icons.credit_card;
                                          } else if (isSavingsIn) {
                                            final goalName =
                                                (tx['provider'] ?? '')
                                                    .toString();
                                            title =
                                                '${AppStrings.tr(context, 'tx_savings_in')} $goalName';
                                            leadingIcon = Icons.savings;
                                          } else if (isSavingsOut) {
                                            final goalName =
                                                (tx['provider'] ?? '')
                                                    .toString();
                                            title =
                                                '${AppStrings.tr(context, 'tx_savings_out')} $goalName';
                                            leadingIcon =
                                                Icons.savings_outlined;
                                          } else if (isOutgoing) {
                                            final name =
                                                (tx['counterpartyName'] ??
                                                        tx['receiverName'] ??
                                                        '')
                                                    .toString();
                                            final acc =
                                                (tx['counterpartyAccount'] ??
                                                        tx['receiverAccount'] ??
                                                        '')
                                                    .toString();
                                            final toBank =
                                                (tx['toBankCode'] ?? '')
                                                    .toString()
                                                    .toUpperCase();
                                            final bankTag =
                                                toBank.isNotEmpty &&
                                                    toBank != 'MYBANK'
                                                ? ' ($toBank)'
                                                : '';
                                            title =
                                                '${AppStrings.tr(context, 'tx_transfer_to')} ${name.isNotEmpty ? name : acc}$bankTag';
                                            leadingIcon = type == 'qr_payment'
                                                ? Icons.qr_code_scanner_rounded
                                                : Icons.arrow_upward;
                                          } else {
                                            final name =
                                                (tx['counterpartyName'] ??
                                                        tx['senderName'] ??
                                                        '')
                                                    .toString();
                                            final acc =
                                                (tx['counterpartyAccount'] ??
                                                        tx['senderAccount'] ??
                                                        '')
                                                    .toString();
                                            final fromBank =
                                                (tx['fromBankCode'] ?? '')
                                                    .toString()
                                                    .toUpperCase();
                                            final bankTag =
                                                fromBank.isNotEmpty &&
                                                    fromBank != 'MYBANK'
                                                ? ' ($fromBank)'
                                                : '';
                                            title =
                                                '${AppStrings.tr(context, 'tx_received_from')} ${name.isNotEmpty ? name : acc}$bankTag';
                                            leadingIcon = Icons.arrow_downward;
                                          }
                                        }

                                        return ListTile(
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) => ReceiptScreen(
                                                  txId: doc.id,
                                                  tx: tx,
                                                  currentUid: uid,
                                                ),
                                              ),
                                            );
                                          },
                                          leading: CircleAvatar(
                                            backgroundColor: avatarBg,
                                            child: Icon(
                                              leadingIcon,
                                              color: amountColor,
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
                                            (tx['note'] ?? '').toString(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                          trailing: Text(
                                            trailingText,
                                            style: TextStyle(
                                              color: amountColor,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),

                        const SizedBox(height: 22),

                        Center(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(24),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const BackgroundPickerScreen(),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(
                                  color: const Color(
                                    0xFF0077B6,
                                  ).withValues(alpha: 0.35),
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: isDark ? 0.22 : 0.06,
                                    ),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.wallpaper_rounded,
                                    size: 18,
                                    color: Color(0xFF0077B6),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AppStrings.tr(context, 'edit_home_screen'),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: headingColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final uid = user.uid;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final data = snapshot.data!.data() as Map<String, dynamic>;
        final fullName = (data['fullName'] ?? '').toString();
        final accountNumber = (data['accountNumber'] ?? '').toString();
        final accountNumberKhr = (data['accountNumberKhr'] ?? '').toString();
        final phone = (data['phone'] ?? '').toString();
        final photoBase64 = (data['photoBase64'] ?? '').toString();
        final balanceUsd = ((data['balance'] ?? 0) as num).toDouble();
        final balanceKhr = ((data['balanceKhr'] ?? 0) as num).toDouble();
        final lastReadAt = data['lastReadNotificationAt'] as Timestamp?;
        final bgType = (data['bgType'] ?? 'none').toString();
        final bgPresetId = (data['bgPresetId'] ?? '').toString();
        final bgCustomBase64 = (data['bgCustomBase64'] ?? '').toString();
        final cardThemeId = (data['cardThemeId'] ?? 'visa').toString();
        final rewardPoints = ((data['rewardPoints'] ?? 0) as num).toInt();
        final monthlyBudgetUsd = ((data['monthlyBudgetUsd'] ?? 0) as num)
            .toDouble();

        // បើគណនីចាស់មិនទាន់មានលេខគណនី KHR បង្កើតជូនស្វ័យប្រវត្តិភ្លាមៗ
        if (accountNumberKhr.isEmpty && !_ensuringKhrAccount) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _ensureKhrAccountNumber(uid, accountNumber);
          });
        }

        Widget activePage;
        if (_currentTab == 0) {
          activePage = _buildHomeTab(
            uid: uid,
            fullName: fullName,
            accountNumber: accountNumber,
            accountNumberKhr: accountNumberKhr,
            phone: phone,
            photoBase64: photoBase64,
            balanceUsd: balanceUsd,
            balanceKhr: balanceKhr,
            lastReadNotificationAt: lastReadAt,
            bgType: bgType,
            bgPresetId: bgPresetId,
            bgCustomBase64: bgCustomBase64,
            cardThemeId: cardThemeId,
            rewardPoints: rewardPoints,
            monthlyBudgetUsd: monthlyBudgetUsd,
          );
        } else if (_currentTab == 1) {
          activePage = const HistoryScreen();
        } else if (_currentTab == 2) {
          activePage = QrScreen(
            fullName: fullName,
            accountNumber: accountNumber,
            accountNumberKhr: accountNumberKhr,
            phone: phone,
          );
        } else {
          activePage = const ProfileScreen();
        }

        return Scaffold(
          resizeToAvoidBottomInset: false,
          body: activePage,
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerDocked,
          floatingActionButton: FloatingActionButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ScanQrScreen()),
              );
            },
            backgroundColor: const Color(0xFF005B96),
            foregroundColor: Colors.white,
            elevation: 4,
            shape: const CircleBorder(),
            tooltip: AppStrings.tr(context, 'scan_qr_tooltip'),
            child: const Icon(Icons.qr_code_scanner, size: 28),
          ),
          bottomNavigationBar: BottomAppBar(
            shape: const CircularNotchedRectangle(),
            notchMargin: 8,
            color: isDark ? const Color(0xFF152033) : Colors.white,
            elevation: 10,
            padding: EdgeInsets.zero,
            height: 64,
            child: Row(
              children: [
                _buildNavItem(
                  icon: Icons.home_outlined,
                  activeIcon: Icons.home,
                  label: AppStrings.tr(context, 'nav_home'),
                  index: 0,
                  isDark: isDark,
                ),
                _buildNavItem(
                  icon: Icons.history_outlined,
                  activeIcon: Icons.history,
                  label: AppStrings.tr(context, 'nav_history'),
                  index: 1,
                  isDark: isDark,
                ),
                const SizedBox(width: 56),
                _buildNavItem(
                  icon: Icons.qr_code_outlined,
                  activeIcon: Icons.qr_code,
                  label: AppStrings.tr(context, 'nav_qr'),
                  index: 2,
                  isDark: isDark,
                ),
                _buildNavItem(
                  icon: Icons.person_outline,
                  activeIcon: Icons.person,
                  label: AppStrings.tr(context, 'nav_profile'),
                  index: 3,
                  isDark: isDark,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
