import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/app_settings.dart';
import '../services/app_strings.dart';
import '../services/interbank_service.dart';
import '../widgets/favorite_contacts_bar.dart';
import '../widgets/success_overlay.dart';
import 'pin_lock_screen.dart';
import 'receipt_screen.dart';

class _MatchedReceiver {
  final String uid;
  final String fullName;
  final String currency;

  const _MatchedReceiver({
    required this.uid,
    required this.fullName,
    required this.currency,
  });
}

class TransferScreen extends StatefulWidget {
  final String? initialAccount;
  final double? initialAmount;
  final String? initialCurrency;
  final String? initialNote;
  final String? initialBankCode; // 'MYBANK' ឬ 'DEMOBANK'
  final String? initialReceiverName;
  final bool isQrPayment;

  const TransferScreen({
    super.key,
    this.initialAccount,
    this.initialAmount,
    this.initialCurrency,
    this.initialNote,
    this.initialBankCode,
    this.initialReceiverName,
    this.isQrPayment = false,
  });

  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen> {
  final _accountController = TextEditingController();
  final _amountController = TextEditingController();
  String _initialNote = '';

  Timer? _lookupDebounce;

  List<PartnerBankInfo> _partnerBanks = const [
    InterBankService.defaultDemoBank,
  ];
  String _selectedBank = InterBankService.myBankCode; // 'MYBANK' | 'DEMOBANK'
  String _selectedCurrency = 'USD';
  bool _isSubmitting = false;
  bool _isCheckingAccount = false;
  String? _receiverUid;
  String? _receiverName;
  String? _matchedAccountCurrency;
  String? _accountCheckError;

  String _txt(bool isEn, String km, String en) => isEn ? en : km;

  String _formatKhr(double amount) {
    final intStr = amount.round().toString();
    final formatted = intStr.replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
    return '$formatted ៛';
  }

  @override
  void initState() {
    super.initState();
    _loadPartnerBanks();

    final initBank = (widget.initialBankCode ?? '').trim().toUpperCase();
    if (initBank.isNotEmpty) {
      _selectedBank = initBank == 'FRIENDBANK' ? 'DEMOBANK' : initBank;
    }
    if (widget.initialCurrency == 'USD' || widget.initialCurrency == 'KHR') {
      _selectedCurrency = widget.initialCurrency!;
    }
    if (widget.initialAccount != null &&
        widget.initialAccount!.trim().isNotEmpty) {
      _accountController.text = widget.initialAccount!.trim();
      if (widget.initialReceiverName != null &&
          widget.initialReceiverName!.trim().isNotEmpty &&
          _selectedBank != InterBankService.myBankCode) {
        _receiverUid = '$_selectedBank:${_accountController.text}';
        _receiverName = widget.initialReceiverName!.trim();
        _matchedAccountCurrency = _selectedCurrency;
      } else {
        _lookupReceiver(_accountController.text);
      }
    }
    if (widget.initialAmount != null && widget.initialAmount! > 0) {
      _amountController.text = _selectedCurrency == 'KHR'
          ? widget.initialAmount!.round().toString()
          : widget.initialAmount!.toStringAsFixed(2);
    }
    if (widget.initialNote != null && widget.initialNote!.trim().isNotEmpty) {
      _initialNote = widget.initialNote!.trim();
    }
  }

  Future<void> _loadPartnerBanks() async {
    final banks = await InterBankService.fetchPartnerBanks();
    if (!mounted || banks.isEmpty) return;
    setState(() => _partnerBanks = banks);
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

  void _onSelectBank(String bankCode) {
    if (_selectedBank == bankCode) return;
    _lookupDebounce?.cancel();
    setState(() {
      _selectedBank = bankCode;
      _receiverUid = null;
      _receiverName = null;
      _matchedAccountCurrency = null;
      _accountCheckError = null;
      _isCheckingAccount = false;
    });
    if (_accountController.text.trim().isNotEmpty) {
      _lookupReceiver(_accountController.text);
    }
  }

  void _onAccountChanged(String val) {
    setState(() {});
    _lookupDebounce?.cancel();
    if (_selectedBank != InterBankService.myBankCode) {
      final clean = val.replaceAll(RegExp(r'\s+'), '').trim();
      if (clean.length == 9) {
        _lookupDebounce = Timer(const Duration(milliseconds: 350), () {
          _lookupReceiver(clean);
        });
      } else {
        setState(() {
          _receiverUid = null;
          _receiverName = null;
          _matchedAccountCurrency = null;
          _accountCheckError = null;
          _isCheckingAccount = false;
        });
      }
    } else {
      _lookupReceiver(val);
    }
  }

  Future<_MatchedReceiver?> _findReceiverByAccount(String account) async {
    final db = FirebaseFirestore.instance;
    final usdQuery = await db
        .collection('users')
        .where('accountNumber', isEqualTo: account)
        .limit(1)
        .get();
    if (usdQuery.docs.isNotEmpty) {
      final doc = usdQuery.docs.first;
      return _MatchedReceiver(
        uid: doc.id,
        fullName: (doc.data()['fullName'] ?? 'My Bank User').toString(),
        currency: 'USD',
      );
    }

    final khrQuery = await db
        .collection('users')
        .where('accountNumberKhr', isEqualTo: account)
        .limit(1)
        .get();
    if (khrQuery.docs.isNotEmpty) {
      final doc = khrQuery.docs.first;
      return _MatchedReceiver(
        uid: doc.id,
        fullName: (doc.data()['fullName'] ?? 'My Bank User').toString(),
        currency: 'KHR',
      );
    }
    return null;
  }

  Future<double> _getTodayTransferredUsd(String uid) async {
    final now = DateTime.now();
    final snap = await FirebaseFirestore.instance
        .collection('transactions')
        .where('participants', arrayContains: uid)
        .orderBy('timestamp', descending: true)
        .limit(50)
        .get();

    double totalUsd = 0;
    for (final doc in snap.docs) {
      final tx = doc.data();
      final txType = (tx['type'] ?? '').toString();
      final isOutTransfer =
          (txType == 'transfer' ||
              txType == 'transfer_out' ||
              txType == 'qr_payment') &&
          tx['senderId'] == uid;
      if (!isOutTransfer) continue;
      final ts = tx['timestamp'] as Timestamp?;
      if (ts == null) continue;
      final dt = ts.toDate();
      if (dt.year != now.year || dt.month != now.month || dt.day != now.day) {
        continue;
      }
      final cur = (tx['currency'] ?? 'USD').toString();
      final amt = ((tx['amount'] ?? 0) as num).toDouble();
      totalUsd += cur == 'KHR' ? (amt / 4000.0) : amt;
    }
    return totalUsd;
  }

  Future<void> _lookupReceiver(String rawAccount) async {
    final account = rawAccount.trim();
    final currentBank = _selectedBank;

    if (account.length < 4) {
      if (mounted) {
        setState(() {
          _receiverUid = null;
          _receiverName = null;
          _matchedAccountCurrency = null;
          _accountCheckError = null;
          _isCheckingAccount = false;
        });
      }
      return;
    }

    setState(() {
      _isCheckingAccount = true;
      _accountCheckError = null;
    });

    try {
      if (currentBank != InterBankService.myBankCode) {
        if (!RegExp(r'^\d{9}$').hasMatch(account)) {
          if (mounted) {
            setState(() {
              _receiverUid = null;
              _receiverName = null;
              _matchedAccountCurrency = null;
              _accountCheckError = _txt(
                AppSettings.isEnglish,
                'លេខគណនី $currentBank ត្រូវមាន 9 ខ្ទង់',
                '$currentBank account number must be 9 digits',
              );
              _isCheckingAccount = false;
            });
          }
          return;
        }

        final partnerData = await InterBankService.lookupPartnerAccount(
          bankCode: currentBank,
          accountNo: account,
          currency: _selectedCurrency,
        );
        if (!mounted ||
            _accountController.text.trim() != account ||
            _selectedBank != currentBank) {
          return;
        }

        if (partnerData == null) {
          setState(() {
            _receiverUid = null;
            _receiverName = null;
            _matchedAccountCurrency = null;
            _accountCheckError = _txt(
              AppSettings.isEnglish,
              'រកមិនឃើញលេខគណនីនៅ $currentBank ទេ',
              'Account number not found at $currentBank',
            );
          });
        } else {
          setState(() {
            _receiverUid = '$currentBank:$account';
            _receiverName = partnerData.ownerName;
            _matchedAccountCurrency = partnerData.currency;
            _accountCheckError = null;
          });
        }
        return;
      }

      // ស្វែងរកគណនីផ្ទៃក្នុង My Bank
      final currentUid = FirebaseAuth.instance.currentUser?.uid;
      final found = await _findReceiverByAccount(account);

      if (!mounted ||
          _accountController.text.trim() != account ||
          _selectedBank != InterBankService.myBankCode) {
        return;
      }

      if (found == null) {
        setState(() {
          _receiverUid = null;
          _receiverName = null;
          _matchedAccountCurrency = null;
          _accountCheckError = _txt(
            AppSettings.isEnglish,
            'រកមិនឃើញលេខគណនីនេះទេ',
            'Account number not found',
          );
        });
      } else if (found.uid == currentUid) {
        setState(() {
          _receiverUid = null;
          _receiverName = null;
          _matchedAccountCurrency = null;
          _accountCheckError = _txt(
            AppSettings.isEnglish,
            'មិនអាចផ្ទេរប្រាក់ចូលគណនីខ្លួនឯងបានទេ',
            'Cannot transfer to your own account',
          );
        });
      } else {
        setState(() {
          _receiverUid = found.uid;
          _receiverName = found.fullName;
          _matchedAccountCurrency = found.currency;
          _selectedCurrency = found.currency;
          _accountCheckError = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _receiverUid = null;
        _receiverName = null;
        _matchedAccountCurrency = null;
        if (currentBank != InterBankService.myBankCode) {
          _accountCheckError = e.toString().replaceFirst('Exception: ', '');
        }
      });
    } finally {
      if (mounted) setState(() => _isCheckingAccount = false);
    }
  }

  Future<String?> _promptPinScreen({
    required bool isEn,
    required String targetAccount,
    required double amount,
    required String savedPin,
  }) async {
    final amountStr = _selectedCurrency == 'KHR'
        ? _formatKhr(amount)
        : '\$${amount.toStringAsFixed(2)}';
    final receiverLabel = (_receiverName != null && _receiverName!.isNotEmpty)
        ? '$_receiverName ($targetAccount)'
        : targetAccount;

    final verified = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (pinCtx) => PinLockScreen(
          fullName: _txt(
            isEn,
            'បញ្ជាក់ការផ្ទេរប្រាក់ $amountStr',
            'Confirm Transfer $amountStr',
          ),
          subtitle: '$receiverLabel  •  $_selectedBank',
          correctPin: savedPin,
          showCloseButton: true,
          headerIcon: Icons.shield_outlined,
          onUnlocked: () => Navigator.pop(pinCtx, true),
        ),
      ),
    );

    if (verified == true) {
      return savedPin;
    }
    return null;
  }

  Future<void> _submitTransfer() async {
    final isEn = AppSettings.isEnglish;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final targetAccount = _accountController.text.trim();
    final amount = double.tryParse(_amountController.text.trim());
    final note = _initialNote;

    if (targetAccount.isEmpty) {
      _showMessage(
        _txt(isEn, 'សូមបញ្ចូលលេខគណនីអ្នកទទួល', 'Please enter receiver account'),
        isError: true,
      );
      return;
    }
    if (amount == null || amount <= 0) {
      _showMessage(
        _txt(
          isEn,
          'សូមបញ្ចូលចំនួនទឹកប្រាក់ធំជាង 0',
          'Please enter an amount greater than 0',
        ),
        isError: true,
      );
      return;
    }

    if (_selectedBank != InterBankService.myBankCode &&
        !RegExp(r'^\d{9}$').hasMatch(targetAccount)) {
      _showMessage(
        _txt(
          isEn,
          'លេខគណនី $_selectedBank ត្រូវមាន 9 ខ្ទង់',
          '$_selectedBank account number must be 9 digits',
        ),
        isError: true,
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final db = FirebaseFirestore.instance;

      // ១. ទាញព័ត៌មានអ្នកផ្ញើ និងពិនិត្យ PIN + កម្រិតផ្ទេរប្រាក់ប្រចាំថ្ងៃ
      final senderPreSnap = await db.collection('users').doc(uid).get();
      final senderPreData = senderPreSnap.data() ?? {};
      final userSavedPin = (senderPreData['pin'] ?? '').toString().trim();
      if (userSavedPin.length != 4) {
        throw Exception(
          _txt(
            isEn,
            'សូមកំណត់លេខ PIN 4 ខ្ទង់ក្នុងគណនីជាមុនសិន',
            'Please set a 4-digit PIN in Profile first',
          ),
        );
      }

      final dailyLimitUsd =
          ((senderPreData['dailyTransferLimitUsd'] ?? 0) as num).toDouble();

      if (dailyLimitUsd > 0) {
        final todaySpentUsd = await _getTodayTransferredUsd(uid);
        final thisTransferUsd = _selectedCurrency == 'KHR'
            ? (amount / 4000.0)
            : amount;
        if (todaySpentUsd + thisTransferUsd > dailyLimitUsd) {
          final remaining = (dailyLimitUsd - todaySpentUsd).clamp(
            0.0,
            dailyLimitUsd,
          );
          throw Exception(
            _txt(
              isEn,
              'លើសកម្រិតផ្ទេរប្រាក់ប្រចាំថ្ងៃ (\$${dailyLimitUsd.toStringAsFixed(0)})! ថ្ងៃនេះនៅសល់ \$${remaining.toStringAsFixed(2)}',
              'Exceeds daily limit (\$${dailyLimitUsd.toStringAsFixed(0)})! Remaining today: \$${remaining.toStringAsFixed(2)}',
            ),
          );
        }
      }

      if (!mounted) return;
      final confirmedPin = await _promptPinScreen(
        isEn: isEn,
        targetAccount: targetAccount,
        amount: amount,
        savedPin: userSavedPin,
      );
      if (confirmedPin == null) return;
      final pin = confirmedPin;

      // ២. ករណីផ្ទេរឆ្លងធនាគារតាម Server-to-Server Gateway (MYBANK -> DEMOBANK)
      if (_selectedBank != InterBankService.myBankCode) {
        if (!RegExp(r'^\d{9}$').hasMatch(targetAccount)) {
          throw Exception(
            _txt(
              isEn,
              'លេខគណនី $_selectedBank ត្រូវមាន 9 ខ្ទង់',
              '$_selectedBank account number must be 9 digits',
            ),
          );
        }

        final savedPin = (senderPreData['pin'] ?? '').toString();
        if (savedPin.length != 4) {
          throw Exception(
            _txt(
              isEn,
              'សូមកំណត់លេខ PIN 4 ខ្ទង់ក្នុងគណនីជាមុនសិន',
              'Please set a 4-digit PIN in Profile first',
            ),
          );
        }
        if (savedPin != pin) {
          throw Exception(
            _txt(isEn, 'លេខ PIN មិនត្រឹមត្រូវទេ', 'Incorrect PIN'),
          );
        }

        String partnerReceiverName = _receiverName ?? '';
        if (partnerReceiverName.isEmpty) {
          final partnerData = await InterBankService.lookupPartnerAccount(
            bankCode: _selectedBank,
            accountNo: targetAccount,
            currency: _selectedCurrency,
          );
          if (partnerData == null) {
            throw Exception(
              _txt(
                isEn,
                'រកមិនឃើញគណនីអ្នកទទួលនៅ $_selectedBank ទេ',
                'Receiver account not found at $_selectedBank',
              ),
            );
          }
          partnerReceiverName = partnerData.ownerName;
        }

        final isKhr = _selectedCurrency == 'KHR';
        final senderUsdAcc = (senderPreData['accountNumber'] ?? '').toString();
        final senderKhrAcc = (senderPreData['accountNumberKhr'] ?? '')
            .toString();
        final senderAccount = (isKhr && senderKhrAcc.isNotEmpty)
            ? senderKhrAcc
            : senderUsdAcc;

        final txNote = note.isNotEmpty
            ? note
            : _txt(
                isEn,
                'ផ្ទេរឆ្លងធនាគារទៅ $partnerReceiverName ($_selectedBank)',
                'Inter-bank transfer to $partnerReceiverName ($_selectedBank)',
              );

        final amountMinor = InterBankService.toMinorUnits(amount);
        final receipt = await InterBankService.sendInterbankTransfer(
          fromAccountNo: senderAccount,
          toBankCode: _selectedBank,
          toAccountNo: targetAccount,
          toOwnerName: partnerReceiverName,
          amountMinor: amountMinor,
          currency: _selectedCurrency,
          pin: pin,
          note: txNote,
          isQrPayment: widget.isQrPayment,
        );

        final receiptTx = {
          'type': widget.isQrPayment ? 'qr_payment' : 'transfer_out',
          'direction': 'interbank',
          'fromBankCode': InterBankService.myBankCode,
          'toBankCode': receipt.toBankCode,
          'counterpartyAccount': receipt.toAccountNo,
          'counterpartyName': receipt.recipientName,
          'amountMinor': receipt.amountMinor,
          'currency': receipt.currency,
          'amount': InterBankService.fromMinorUnits(receipt.amountMinor),
          'reference': receipt.reference,
          'senderId': uid,
          'senderName': receipt.senderName,
          'senderAccount': receipt.senderAccountNo,
          'receiverId': '${receipt.toBankCode}:${receipt.toAccountNo}',
          'receiverName': receipt.recipientName,
          'receiverAccount': receipt.toAccountNo,
          'note': txNote,
          'status': 'success',
          'timestamp': Timestamp.now(),
        };

        if (!mounted) return;
        final amountFormatted = isKhr
            ? _formatKhr(amount)
            : '\$${amount.toStringAsFixed(2)}';

        final viewReceipt = await showSuccessOverlay(
          context,
          title: _txt(
            isEn,
            'ផ្ទេរប្រាក់ឆ្លងធនាគារជោគជ័យ!',
            'Inter-Bank Transfer Successful!',
          ),
          amountText: amountFormatted,
          subtitle:
              '${_txt(isEn, 'ទៅកាន់៖', 'To:')} ${receipt.recipientName} (${receipt.toBankCode})',
        );

        if (!mounted) return;
        if (viewReceipt) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => ReceiptScreen(
                txId: receipt.transactionId.isNotEmpty
                    ? receipt.transactionId
                    : receipt.reference,
                tx: receiptTx,
                currentUid: uid,
              ),
            ),
          );
        } else {
          Navigator.pop(context);
        }
        return;
      }

      // ៣. ករណីផ្ទេរផ្ទៃក្នុង MY BANK (Firestore)
      String receiverUid = _receiverUid ?? '';
      if (receiverUid.isEmpty) {
        final found = await _findReceiverByAccount(targetAccount);
        if (found == null) {
          throw Exception(
            _txt(
              isEn,
              'រកមិនឃើញគណនីអ្នកទទួលនេះទេ',
              'Receiver account not found',
            ),
          );
        }
        receiverUid = found.uid;
      }

      if (receiverUid == uid) {
        throw Exception(
          _txt(
            isEn,
            'មិនអាចផ្ទេរប្រាក់ចូលគណនីខ្លួនឯងបានទេ',
            'Cannot transfer to your own account',
          ),
        );
      }

      final senderRef = db.collection('users').doc(uid);
      final receiverRef = db.collection('users').doc(receiverUid);
      final txRef = db.collection('transactions').doc();

      Map<String, dynamic> receiptTx = {};
      String finalReceiverName = targetAccount;

      await db.runTransaction((transaction) async {
        final senderSnap = await transaction.get(senderRef);
        final receiverSnap = await transaction.get(receiverRef);

        if (!senderSnap.exists || !receiverSnap.exists) {
          throw Exception(
            _txt(isEn, 'រកមិនឃើញព័ត៌មានគណនីទេ', 'Account data not found'),
          );
        }

        final senderData = senderSnap.data()!;
        final receiverData = receiverSnap.data()!;

        final savedPin = (senderData['pin'] ?? '').toString();
        if (savedPin.length != 4) {
          throw Exception(
            _txt(
              isEn,
              'សូមកំណត់លេខ PIN 4 ខ្ទង់ក្នុងគណនីជាមុនសិន',
              'Please set a 4-digit PIN in Profile first',
            ),
          );
        }
        if (savedPin != pin) {
          throw Exception(
            _txt(isEn, 'លេខ PIN មិនត្រឹមត្រូវទេ', 'Incorrect PIN'),
          );
        }

        final isKhr = _selectedCurrency == 'KHR';
        final balanceField = isKhr ? 'balanceKhr' : 'balance';
        final senderBalance = ((senderData[balanceField] ?? 0) as num)
            .toDouble();
        final receiverBalance = ((receiverData[balanceField] ?? 0) as num)
            .toDouble();

        if (senderBalance < amount) {
          throw Exception(
            _txt(
              isEn,
              'សមតុល្យ $_selectedCurrency ក្នុងគណនីមិនគ្រប់គ្រាន់ទេ',
              'Insufficient $_selectedCurrency balance',
            ),
          );
        }

        final senderName = (senderData['fullName'] ?? '').toString();
        final senderUsdAcc = (senderData['accountNumber'] ?? '').toString();
        final senderKhrAcc = (senderData['accountNumberKhr'] ?? '').toString();
        final senderAccount = (isKhr && senderKhrAcc.isNotEmpty)
            ? senderKhrAcc
            : senderUsdAcc;

        final receiverName = (receiverData['fullName'] ?? '').toString();
        final receiverUsdAcc = (receiverData['accountNumber'] ?? targetAccount)
            .toString();
        final receiverKhrAcc = (receiverData['accountNumberKhr'] ?? '')
            .toString();
        final receiverAccount = (isKhr && receiverKhrAcc.isNotEmpty)
            ? receiverKhrAcc
            : receiverUsdAcc;

        finalReceiverName = receiverName.isNotEmpty
            ? receiverName
            : receiverAccount;

        final txNote = note.isNotEmpty
            ? note
            : _txt(
                isEn,
                'ផ្ទេរប្រាក់ទៅ $finalReceiverName',
                'Transfer to $finalReceiverName',
              );

        transaction.update(senderRef, {balanceField: senderBalance - amount});
        transaction.update(receiverRef, {
          balanceField: receiverBalance + amount,
        });

        final txPayload = {
          'type': 'transfer',
          'currency': _selectedCurrency,
          'amount': amount,
          'senderId': uid,
          'senderName': senderName,
          'senderAccount': senderAccount,
          'receiverId': receiverUid,
          'receiverName': receiverName,
          'receiverAccount': receiverAccount,
          'participants': [uid, receiverUid],
          'note': txNote,
          'timestamp': FieldValue.serverTimestamp(),
        };

        transaction.set(txRef, txPayload);
        receiptTx = {...txPayload, 'timestamp': Timestamp.now()};
      });

      if (!mounted) return;
      final amountFormatted = _selectedCurrency == 'KHR'
          ? _formatKhr(amount)
          : '\$${amount.toStringAsFixed(2)}';

      final viewReceipt = await showSuccessOverlay(
        context,
        title: _txt(isEn, 'ផ្ទេរប្រាក់បានជោគជ័យ!', 'Transfer Successful!'),
        amountText: amountFormatted,
        subtitle: '${_txt(isEn, 'ទៅកាន់៖', 'To:')} $finalReceiverName',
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
      _showMessage(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  void dispose() {
    _lookupDebounce?.cancel();
    _accountController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final isEn = AppLanguageScope.of(context) == 'en';
    final cardColor =
        Theme.of(context).cardTheme.color ??
        Theme.of(context).colorScheme.surface;
    final isInterbank = _selectedBank != InterBankService.myBankCode;

    final quickAmounts = _selectedCurrency == 'KHR'
        ? const ['20000', '50000', '100000', '200000']
        : const ['5', '10', '20', '50'];

    return Scaffold(
      appBar: AppBar(title: Text(_txt(isEn, 'ផ្ទេរប្រាក់', 'Transfer Money'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (uid != null)
                  StreamBuilder<DocumentSnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('users')
                        .doc(uid)
                        .snapshots(),
                    builder: (context, snapshot) {
                      final data =
                          (snapshot.data?.data() as Map<String, dynamic>?) ??
                          {};
                      final usd = ((data['balance'] ?? 0) as num).toDouble();
                      final khr = ((data['balanceKhr'] ?? 0) as num).toDouble();
                      final usdAcc = (data['accountNumber'] ?? '').toString();
                      final khrAcc = (data['accountNumberKhr'] ?? '')
                          .toString();
                      final dailyLimit =
                          ((data['dailyTransferLimitUsd'] ?? 0) as num)
                              .toDouble();

                      return Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF002E5D), Color(0xFF0077B6)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _txt(
                                          isEn,
                                          'សមតុល្យ USD',
                                          'USD Balance',
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '\$${usd.toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 19,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      if (usdAcc.isNotEmpty)
                                        Text(
                                          usdAcc,
                                          style: const TextStyle(
                                            color: Colors.white60,
                                            fontSize: 11,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 44,
                                  color: Colors.white24,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _txt(
                                          isEn,
                                          'សមតុល្យ KHR',
                                          'KHR Balance',
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _formatKhr(khr),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 17.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      if (khrAcc.isNotEmpty)
                                        Text(
                                          khrAcc,
                                          style: const TextStyle(
                                            color: Colors.white60,
                                            fontSize: 11,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (dailyLimit > 0) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF0EA5E9,
                                ).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.shield_outlined,
                                    size: 16,
                                    color: Color(0xFF0EA5E9),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '${_txt(isEn, 'កម្រិតផ្ទេរប្រាក់ប្រចាំថ្ងៃ៖', 'Daily Transfer Limit:')} \$${dailyLimit.toStringAsFixed(0)} USD',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF0EA5E9),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                const SizedBox(height: 14),
                FavoriteContactsBar(
                  currentAccount: _accountController.text,
                  onSelect: (accountNumber, name) {
                    setState(() {
                      _selectedBank = 'MYBANK';
                      _accountController.text = accountNumber;
                    });
                    _lookupReceiver(accountNumber);
                  },
                ),
                const SizedBox(height: 14),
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
                        // ជ្រើសរើសធនាគារគោលដៅ (My Bank ឬ Friend Bank)
                        Text(
                          _txt(isEn, 'ធនាគារអ្នកទទួល', 'Destination Bank'),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _BankOptionChip(
                                title: 'My Bank',
                                subtitle: _txt(isEn, 'ផ្ទៃក្នុង', 'Internal'),
                                icon: Icons.account_balance_rounded,
                                selected: !isInterbank,
                                activeColor: const Color(0xFF005B96),
                                onTap: () =>
                                    _onSelectBank(InterBankService.myBankCode),
                              ),
                            ),
                            ..._partnerBanks.map((bank) {
                              final selected = _selectedBank == bank.code;
                              return Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 10),
                                  child: _BankOptionChip(
                                    title: bank.code,
                                    subtitle: _txt(
                                      isEn,
                                      'ឆ្លងធនាគារ',
                                      bank.nameEn,
                                    ),
                                    icon: Icons.swap_horizontal_circle_rounded,
                                    selected: selected,
                                    activeColor: const Color(0xFF0D9488),
                                    onTap: () => _onSelectBank(bank.code),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // ជ្រើសរើសរូបិយប័ណ្ណ USD / KHR
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ChoiceChip(
                              label: const Text('USD (\$)'),
                              selected: _selectedCurrency == 'USD',
                              onSelected: (_) {
                                setState(() => _selectedCurrency = 'USD');
                                if (isInterbank &&
                                    _accountController.text.trim().length ==
                                        9) {
                                  _lookupReceiver(_accountController.text);
                                }
                              },
                            ),
                            const SizedBox(width: 12),
                            ChoiceChip(
                              label: const Text('KHR (៛)'),
                              selected: _selectedCurrency == 'KHR',
                              onSelected: (_) {
                                setState(() => _selectedCurrency = 'KHR');
                                if (isInterbank &&
                                    _accountController.text.trim().length ==
                                        9) {
                                  _lookupReceiver(_accountController.text);
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _accountController,
                          keyboardType: TextInputType.number,
                          onChanged: _onAccountChanged,
                          decoration: InputDecoration(
                            labelText: isInterbank
                                ? _txt(
                                    isEn,
                                    'លេខគណនី $_selectedBank (9 ខ្ទង់)',
                                    '$_selectedBank Account (9 digits)',
                                  )
                                : _txt(
                                    isEn,
                                    'លេខគណនីអ្នកទទួល (USD ឬ KHR)',
                                    'Receiver Account (USD or KHR)',
                                  ),
                            prefixIcon: Icon(
                              isInterbank
                                  ? Icons.account_balance_rounded
                                  : Icons.account_balance_wallet_outlined,
                            ),
                            suffixIcon: _isCheckingAccount
                                ? const Padding(
                                    padding: EdgeInsets.all(12),
                                    child: SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                : (_receiverName != null
                                      ? const Icon(
                                          Icons.verified_rounded,
                                          color: Colors.green,
                                        )
                                      : null),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        if (_receiverName != null) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(
                                Icons.person_outline,
                                size: 16,
                                color: Colors.green,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${_txt(isEn, 'ឈ្មោះគណនី៖', 'Account Holder:')} $_receiverName',
                                  style: const TextStyle(
                                    color: Colors.green,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              if (isInterbank)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF0D9488,
                                    ).withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    _selectedBank,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF0D9488),
                                    ),
                                  ),
                                )
                              else if (_matchedAccountCurrency != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        (_matchedAccountCurrency == 'KHR'
                                                ? const Color(0xFFE1232E)
                                                : const Color(0xFF0077B6))
                                            .withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${_txt(isEn, 'កុង', 'Acc')} $_matchedAccountCurrency',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: _matchedAccountCurrency == 'KHR'
                                          ? const Color(0xFFE1232E)
                                          : const Color(0xFF0077B6),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ] else if (_accountCheckError != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _accountCheckError!,
                            style: const TextStyle(
                              color: Colors.redAccent,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        TextField(
                          controller: _amountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: _selectedCurrency == 'USD'
                                ? _txt(
                                    isEn,
                                    'ចំនួនទឹកប្រាក់ (\$)',
                                    'Amount (\$)',
                                  )
                                : _txt(
                                    isEn,
                                    'ចំនួនទឹកប្រាក់ (៛)',
                                    'Amount (៛)',
                                  ),
                            hintText: _selectedCurrency == 'USD'
                                ? '10.00'
                                : '40000',
                            prefixIcon: const Icon(Icons.payments_outlined),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: quickAmounts.map((val) {
                            final label = _selectedCurrency == 'KHR'
                                ? _formatKhr(double.parse(val))
                                : '\$$val';
                            return ActionChip(
                              label: Text(
                                label,
                                style: const TextStyle(fontSize: 12),
                              ),
                              onPressed: () {
                                setState(() {
                                  _amountController.text = val;
                                });
                              },
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _isSubmitting ? null : _submitTransfer,
                          style: FilledButton.styleFrom(
                            backgroundColor: isInterbank
                                ? const Color(0xFF0D9488)
                                : null,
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
                              : const Icon(Icons.send_rounded),
                          label: Text(
                            isInterbank
                                ? _txt(
                                    isEn,
                                    'ផ្ទេរទៅ $_selectedBank',
                                    'Send to $_selectedBank',
                                  )
                                : _txt(
                                    isEn,
                                    'បញ្ជាក់ការផ្ទេរប្រាក់',
                                    'Confirm Transfer',
                                  ),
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BankOptionChip extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  const _BankOptionChip({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? activeColor.withValues(alpha: isDark ? 0.24 : 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? activeColor : Colors.grey.withValues(alpha: 0.35),
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: selected ? activeColor : Colors.grey),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: selected
                          ? activeColor
                          : (isDark ? Colors.white : const Color(0xFF0F172A)),
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: selected ? activeColor : Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
