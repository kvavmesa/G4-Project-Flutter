import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class BankService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const double usdToKhrRate = 4050.0;
  static const double khrToUsdRate = 4100.0;

  String _generateCardNumber(String brand) {
    final random = Random();
    final prefix = brand == 'MASTERCARD' ? '5412' : '4532';
    final rest = List.generate(12, (_) => random.nextInt(10)).join();
    return '$prefix$rest';
  }

  String _generateCvv() {
    final random = Random();
    return (100 + random.nextInt(900)).toString();
  }

  // ==================== ការកំណត់កម្មវិធី (Dark Mode & App Lock) ====================

  Future<void> updateAppSettings({bool? darkMode, bool? appLockEnabled}) async {
    final uid = _auth.currentUser!.uid;
    final updates = <String, dynamic>{};
    if (darkMode != null) updates['darkMode'] = darkMode;
    if (appLockEnabled != null) updates['appLockEnabled'] = appLockEnabled;
    if (updates.isNotEmpty) {
      await _db.collection('users').doc(uid).update(updates);
    }
  }

  // ==================== ការជូនដំណឹង & អ្នកទទួលញឹកញាប់ ====================

  Future<void> markAllNotificationsAsRead() async {
    final uid = _auth.currentUser!.uid;
    await _db.collection('users').doc(uid).update({
      'lastReadNotificationAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> addFavoriteContact({
    required String accountNumber,
    required String fullName,
    String phone = '',
  }) async {
    final cleanAcc = accountNumber.trim();
    if (cleanAcc.isEmpty) {
      throw Exception('លេខគណនីមិនត្រឹមត្រូវទេ');
    }

    final uid = _auth.currentUser!.uid;
    final userRef = _db.collection('users').doc(uid);

    await _db.runTransaction((transaction) async {
      final snap = await transaction.get(userRef);
      final data = snap.data() ?? {};
      final contacts = List.from(data['favoriteContacts'] ?? []);

      contacts.removeWhere((c) => (c as Map)['accountNumber'] == cleanAcc);
      contacts.insert(0, {
        'accountNumber': cleanAcc,
        'fullName': fullName.trim(),
        'phone': phone.trim(),
        'savedAt': DateTime.now().toIso8601String(),
      });

      transaction.update(userRef, {'favoriteContacts': contacts});
    });
  }

  Future<void> removeFavoriteContact(String accountNumber) async {
    final uid = _auth.currentUser!.uid;
    final userRef = _db.collection('users').doc(uid);

    await _db.runTransaction((transaction) async {
      final snap = await transaction.get(userRef);
      final data = snap.data() ?? {};
      final contacts = List.from(data['favoriteContacts'] ?? []);

      contacts.removeWhere(
        (c) => (c as Map)['accountNumber'] == accountNumber.trim(),
      );

      transaction.update(userRef, {'favoriteContacts': contacts});
    });
  }

  // ==================== កាតនិម្មិត (Virtual Card) ====================

  Future<void> ensureVirtualCard() async {
    final uid = _auth.currentUser!.uid;
    final userRef = _db.collection('users').doc(uid);
    final snap = await userRef.get();
    final data = snap.data() ?? {};

    if ((data['cardNumber'] ?? '').toString().isEmpty) {
      await userRef.update({
        'cardNumber': _generateCardNumber('VISA'),
        'cardExpiry': '11/30',
        'cardCvv': _generateCvv(),
        'cardBrand': 'VISA',
        'cardFrozen': false,
      });
    }
  }

  Future<void> verifyUserPin(String pin) async {
    final uid = _auth.currentUser!.uid;
    final snap = await _db.collection('users').doc(uid).get();
    final data = snap.data() ?? {};
    final savedPin = data['pin']?.toString() ?? '';

    if (savedPin.isEmpty) {
      throw Exception('គណនីនេះមិនទាន់មាន PIN ទេ (សូមចូល គណនី ដើម្បីកំណត់)');
    }
    if (savedPin != pin.trim()) {
      throw Exception('លេខសម្ងាត់ PIN 4 ខ្ទង់មិនត្រឹមត្រូវទេ');
    }
  }

  Future<void> toggleCardFreeze(bool freeze) async {
    final uid = _auth.currentUser!.uid;
    await _db.collection('users').doc(uid).update({'cardFrozen': freeze});
  }

  Future<void> switchCardBrand(String newBrand) async {
    final uid = _auth.currentUser!.uid;
    await _db.collection('users').doc(uid).update({
      'cardBrand': newBrand,
      'cardNumber': _generateCardNumber(newBrand),
      'cardCvv': _generateCvv(),
      'cardExpiry': '11/30',
      'cardFrozen': false,
    });
  }

  Future payWithVirtualCard({
    required String merchant,
    required double amount,
    required String pin,
  }) async {
    if (amount <= 0) {
      throw Exception('ចំនួនទឹកប្រាក់ត្រូវតែធំជាង 0');
    }

    final uid = _auth.currentUser!.uid;
    final userRef = _db.collection('users').doc(uid);
    final txRef = _db.collection('transactions').doc();

    Map<String, dynamic> receiptTxData = {};

    await _db.runTransaction((transaction) async {
      final userSnap = await transaction.get(userRef);
      final userData = userSnap.data()!;

      if (userData['cardFrozen'] == true) {
        throw Exception(
          'កាតរបស់អ្នកត្រូវបានចាក់សោ (Frozen)! សូមបើកដំណើរការកាតជាមុនសិន',
        );
      }

      final savedPin = userData['pin']?.toString() ?? '';
      if (savedPin.isEmpty) {
        throw Exception('គណនីនេះមិនទាន់មាន PIN ទេ');
      }
      if (savedPin != pin.trim()) {
        throw Exception('លេខសម្ងាត់ PIN 4 ខ្ទង់មិនត្រឹមត្រូវទេ');
      }

      final currentBalance = ((userData['balance'] ?? 0) as num).toDouble();
      if (currentBalance < amount) {
        throw Exception('សមតុល្យប្រាក់ដុល្លារ (USD) មិនគ្រប់គ្រាន់ទេ');
      }

      final cardNum = (userData['cardNumber'] ?? '').toString();
      final last4 = cardNum.length >= 4
          ? cardNum.substring(cardNum.length - 4)
          : cardNum;
      final brand = (userData['cardBrand'] ?? 'VISA').toString();

      transaction.update(userRef, {
        'balance': double.parse((currentBalance - amount).toStringAsFixed(2)),
      });

      final txData = {
        'senderId': uid,
        'receiverId': 'card_merchant',
        'senderAccount': userData['accountNumber'],
        'receiverAccount': '$brand •••• $last4',
        'senderName': userData['fullName'] ?? '',
        'receiverName': merchant.trim(),
        'provider': merchant.trim(),
        'cardBrand': brand,
        'cardLast4': last4,
        'amount': amount,
        'currency': 'USD',
        'type': 'card_payment',
        'note': 'ទូទាត់តាម $brand (•••• $last4) - ${merchant.trim()}',
        'participants': [uid],
        'timestamp': FieldValue.serverTimestamp(),
      };

      transaction.set(txRef, txData);
      receiptTxData = Map<String, dynamic>.from(txData);
      receiptTxData['timestamp'] = Timestamp.now();
    });

    return {'txId': txRef.id, 'tx': receiptTxData, 'uid': uid};
  }

  // ==================== គោលដៅសន្សំប្រាក់ (Savings Goal) ====================

  Future<void> createSavingsGoal({
    required String title,
    required double targetAmount,
    required String iconKey,
    required int colorValue,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw Exception('សូមបញ្ចូលឈ្មោះគោលដៅសន្សំ');
    }
    if (targetAmount <= 0) {
      throw Exception('ទឹកប្រាក់គោលដៅត្រូវតែធំជាង 0');
    }

    final uid = _auth.currentUser!.uid;
    final userRef = _db.collection('users').doc(uid);

    await _db.runTransaction((transaction) async {
      final userSnap = await transaction.get(userRef);
      final userData = userSnap.data() ?? {};
      final goals = List.from(userData['savingsGoals'] ?? []);

      goals.add({
        'id': 'goal_${DateTime.now().millisecondsSinceEpoch}',
        'title': cleanTitle,
        'targetAmount': double.parse(targetAmount.toStringAsFixed(2)),
        'savedAmount': 0.0,
        'icon': iconKey,
        'color': colorValue,
        'createdAt': DateTime.now().toIso8601String(),
      });

      transaction.update(userRef, {'savingsGoals': goals});
    });
  }

  Future<void> depositToSavingsGoal({
    required String goalId,
    required double amount,
    required String pin,
  }) async {
    if (amount <= 0) {
      throw Exception('ចំនួនទឹកប្រាក់ត្រូវតែធំជាង 0');
    }

    final uid = _auth.currentUser!.uid;
    final userRef = _db.collection('users').doc(uid);

    await _db.runTransaction((transaction) async {
      final userSnap = await transaction.get(userRef);
      final userData = userSnap.data()!;
      final savedPin = userData['pin']?.toString() ?? '';

      if (savedPin.isEmpty) {
        throw Exception('គណនីនេះមិនទាន់មាន PIN ទេ (សូមចូល គណនី ដើម្បីកំណត់)');
      }
      if (savedPin != pin.trim()) {
        throw Exception('លេខសម្ងាត់ PIN 4 ខ្ទង់មិនត្រឹមត្រូវទេ');
      }

      final currentBalance = ((userData['balance'] ?? 0) as num).toDouble();
      if (currentBalance < amount) {
        throw Exception('សមតុល្យប្រាក់ដុល្លារ (USD) មិនគ្រប់គ្រាន់ទេ');
      }

      final goals = List.from(userData['savingsGoals'] ?? []);
      final index = goals.indexWhere((g) => (g as Map)['id'] == goalId);
      if (index == -1) {
        throw Exception('រកមិនឃើញគោលដៅសន្សំនេះទេ');
      }

      final goal = Map<String, dynamic>.from(goals[index] as Map);
      final currentSaved = ((goal['savedAmount'] ?? 0) as num).toDouble();
      final goalTitle = (goal['title'] ?? 'សន្សំប្រាក់').toString();

      goal['savedAmount'] = double.parse(
        (currentSaved + amount).toStringAsFixed(2),
      );
      goals[index] = goal;

      transaction.update(userRef, {
        'balance': double.parse((currentBalance - amount).toStringAsFixed(2)),
        'savingsGoals': goals,
      });

      final txRef = _db.collection('transactions').doc();
      transaction.set(txRef, {
        'senderId': uid,
        'receiverId': uid,
        'senderAccount': userData['accountNumber'],
        'receiverAccount': goalTitle,
        'senderName': userData['fullName'] ?? '',
        'receiverName': goalTitle,
        'provider': goalTitle,
        'amount': amount,
        'currency': 'USD',
        'type': 'savings_in',
        'note': 'សន្សំចូលគោលដៅ៖ $goalTitle',
        'participants': [uid],
        'timestamp': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> withdrawFromSavingsGoal({
    required String goalId,
    required double amount,
    required String pin,
  }) async {
    if (amount <= 0) {
      throw Exception('ចំនួនទឹកប្រាក់ត្រូវតែធំជាង 0');
    }

    final uid = _auth.currentUser!.uid;
    final userRef = _db.collection('users').doc(uid);

    await _db.runTransaction((transaction) async {
      final userSnap = await transaction.get(userRef);
      final userData = userSnap.data()!;
      final savedPin = userData['pin']?.toString() ?? '';

      if (savedPin.isEmpty) {
        throw Exception('គណនីនេះមិនទាន់មាន PIN ទេ (សូមចូល គណនី ដើម្បីកំណត់)');
      }
      if (savedPin != pin.trim()) {
        throw Exception('លេខសម្ងាត់ PIN 4 ខ្ទង់មិនត្រឹមត្រូវទេ');
      }

      final goals = List.from(userData['savingsGoals'] ?? []);
      final index = goals.indexWhere((g) => (g as Map)['id'] == goalId);
      if (index == -1) {
        throw Exception('រកមិនឃើញគោលដៅសន្សំនេះទេ');
      }

      final goal = Map<String, dynamic>.from(goals[index] as Map);
      final currentSaved = ((goal['savedAmount'] ?? 0) as num).toDouble();
      final goalTitle = (goal['title'] ?? 'សន្សំប្រាក់').toString();

      if (currentSaved < amount) {
        throw Exception('ប្រាក់សន្សំក្នុងគោលដៅនេះមិនគ្រប់គ្រាន់សម្រាប់ដកទេ');
      }

      final currentBalance = ((userData['balance'] ?? 0) as num).toDouble();
      goal['savedAmount'] = double.parse(
        (currentSaved - amount).toStringAsFixed(2),
      );
      goals[index] = goal;

      transaction.update(userRef, {
        'balance': double.parse((currentBalance + amount).toStringAsFixed(2)),
        'savingsGoals': goals,
      });

      final txRef = _db.collection('transactions').doc();
      transaction.set(txRef, {
        'senderId': uid,
        'receiverId': uid,
        'senderAccount': goalTitle,
        'receiverAccount': userData['accountNumber'],
        'senderName': goalTitle,
        'receiverName': userData['fullName'] ?? '',
        'provider': goalTitle,
        'amount': amount,
        'currency': 'USD',
        'type': 'savings_out',
        'note': 'ដកពីគោលដៅសន្សំ៖ $goalTitle',
        'participants': [uid],
        'timestamp': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> deleteSavingsGoal({required String goalId}) async {
    final uid = _auth.currentUser!.uid;
    final userRef = _db.collection('users').doc(uid);

    await _db.runTransaction((transaction) async {
      final userSnap = await transaction.get(userRef);
      final userData = userSnap.data()!;
      final goals = List.from(userData['savingsGoals'] ?? []);
      final index = goals.indexWhere((g) => (g as Map)['id'] == goalId);
      if (index == -1) return;

      final goal = Map<String, dynamic>.from(goals[index] as Map);
      final savedAmount = ((goal['savedAmount'] ?? 0) as num).toDouble();
      final goalTitle = (goal['title'] ?? 'សន្សំប្រាក់').toString();
      final currentBalance = ((userData['balance'] ?? 0) as num).toDouble();

      goals.removeAt(index);

      transaction.update(userRef, {
        'balance': double.parse(
          (currentBalance + savedAmount).toStringAsFixed(2),
        ),
        'savingsGoals': goals,
      });

      if (savedAmount > 0) {
        final txRef = _db.collection('transactions').doc();
        transaction.set(txRef, {
          'senderId': uid,
          'receiverId': uid,
          'senderAccount': goalTitle,
          'receiverAccount': userData['accountNumber'],
          'senderName': goalTitle,
          'receiverName': userData['fullName'] ?? '',
          'provider': goalTitle,
          'amount': savedAmount,
          'currency': 'USD',
          'type': 'savings_out',
          'note': 'លុបគោលដៅ និងផ្ទេរប្រាក់ត្រឡប់វិញ៖ $goalTitle',
          'participants': [uid],
          'timestamp': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  // ==================== មុខងារធនាគារគោល (គាំទ្រ USD & KHR ពេញលេញ) ====================

  // ១. ដាក់ប្រាក់ចូលគណនី (USD & KHR)
  Future<void> depositMoney({
    required double amount,
    String currency = 'USD',
    String note = 'ដាក់ប្រាក់ចូលគណនី',
  }) async {
    if (amount <= 0) {
      throw Exception('ចំនួនទឹកប្រាក់ត្រូវតែធំជាង 0');
    }

    final uid = _auth.currentUser!.uid;
    final userRef = _db.collection('users').doc(uid);

    await _db.runTransaction((transaction) async {
      final userSnap = await transaction.get(userRef);
      final userData = userSnap.data()!;

      if (currency == 'KHR') {
        final currentKhr = ((userData['balanceKhr'] ?? 0) as num).toDouble();
        transaction.update(userRef, {'balanceKhr': currentKhr + amount});
      } else {
        final currentUsd = ((userData['balance'] ?? 0) as num).toDouble();
        transaction.update(userRef, {
          'balance': double.parse((currentUsd + amount).toStringAsFixed(2)),
        });
      }

      final txRef = _db.collection('transactions').doc();
      transaction.set(txRef, {
        'senderId': uid,
        'receiverId': uid,
        'senderAccount': userData['accountNumber'],
        'receiverAccount': userData['accountNumber'],
        'senderName': userData['fullName'] ?? '',
        'receiverName': userData['fullName'] ?? '',
        'amount': amount,
        'currency': currency,
        'type': 'deposit',
        'note': note.trim(),
        'participants': [uid],
        'timestamp': FieldValue.serverTimestamp(),
      });
    });
  }

  // ២. ដកប្រាក់ពីគណនី (គាំទ្រទាំង USD និង KHR)
  Future<void> withdrawMoney({
    required double amount,
    required String pin,
    String currency = 'USD',
    String note = 'ដកប្រាក់ពីគណនី',
  }) async {
    if (amount <= 0) {
      throw Exception('ចំនួនទឹកប្រាក់ត្រូវតែធំជាង 0');
    }

    final uid = _auth.currentUser!.uid;
    final userRef = _db.collection('users').doc(uid);

    await _db.runTransaction((transaction) async {
      final userSnap = await transaction.get(userRef);
      final userData = userSnap.data()!;
      final savedPin = userData['pin']?.toString();

      if (savedPin == null || savedPin.isEmpty) {
        throw Exception(
          'គណនីនេះមិនទាន់មាន PIN ទេ (សូមចូល Profile ដើម្បីកំណត់)',
        );
      }
      if (savedPin != pin.trim()) {
        throw Exception('លេខសម្ងាត់ PIN 4 ខ្ទង់មិនត្រឹមត្រូវទេ');
      }

      if (currency == 'KHR') {
        final currentKhr = ((userData['balanceKhr'] ?? 0) as num).toDouble();
        if (currentKhr < amount) {
          throw Exception('សមតុល្យប្រាក់រៀល (KHR) មិនគ្រប់គ្រាន់ទេ');
        }
        transaction.update(userRef, {'balanceKhr': currentKhr - amount});
      } else {
        final currentUsd = ((userData['balance'] ?? 0) as num).toDouble();
        if (currentUsd < amount) {
          throw Exception('សមតុល្យប្រាក់ដុល្លារ (USD) មិនគ្រប់គ្រាន់ទេ');
        }
        transaction.update(userRef, {
          'balance': double.parse((currentUsd - amount).toStringAsFixed(2)),
        });
      }

      final txRef = _db.collection('transactions').doc();
      transaction.set(txRef, {
        'senderId': uid,
        'receiverId': uid,
        'senderAccount': userData['accountNumber'],
        'receiverAccount': userData['accountNumber'],
        'senderName': userData['fullName'] ?? '',
        'receiverName': userData['fullName'] ?? '',
        'amount': amount,
        'currency': currency,
        'type': 'withdraw',
        'note': note.trim(),
        'participants': [uid],
        'timestamp': FieldValue.serverTimestamp(),
      });
    });
  }

  // ៣. ផ្ទេរប្រាក់តាមលេខគណនី ឬលេខទូរសព្ទ (គាំទ្រទាំង USD និង KHR)
  Future<void> transferMoney({
    required String receiverInput,
    required double amount,
    required String pin,
    String currency = 'USD',
    String note = '',
  }) async {
    if (amount <= 0) {
      throw Exception('ចំនួនទឹកប្រាក់ត្រូវតែធំជាង 0');
    }

    final cleanInput = receiverInput.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanInput.isEmpty) {
      throw Exception('សូមបញ្ចូលលេខគណនី ឬលេខទូរសព្ទអ្នកទទួល');
    }

    final senderUid = _auth.currentUser!.uid;
    final senderRef = _db.collection('users').doc(senderUid);

    var querySnap = await _db
        .collection('users')
        .where('accountNumber', isEqualTo: cleanInput)
        .limit(1)
        .get();

    if (querySnap.docs.isEmpty) {
      querySnap = await _db
          .collection('users')
          .where('phone', isEqualTo: cleanInput)
          .limit(1)
          .get();
    }

    if (querySnap.docs.isEmpty) {
      throw Exception('រកមិនឃើញលេខគណនី ឬលេខទូរសព្ទអ្នកទទួលទេ');
    }

    final receiverRef = querySnap.docs.first.reference;
    if (receiverRef.id == senderUid) {
      throw Exception('មិនអាចផ្ទេរប្រាក់ទៅគណនីខ្លួនឯងបានទេ');
    }

    await _db.runTransaction((transaction) async {
      final senderSnap = await transaction.get(senderRef);
      final receiverSnap = await transaction.get(receiverRef);

      final senderData = senderSnap.data()!;
      final receiverData = receiverSnap.data()!;
      final savedPin = senderData['pin']?.toString();

      if (savedPin == null || savedPin.isEmpty) {
        throw Exception(
          'គណនីនេះមិនទាន់មាន PIN ទេ (សូមចូល Profile ដើម្បីកំណត់)',
        );
      }
      if (savedPin != pin.trim()) {
        throw Exception('លេខសម្ងាត់ PIN 4 ខ្ទង់មិនត្រឹមត្រូវទេ');
      }

      if (currency == 'KHR') {
        final senderKhr = ((senderData['balanceKhr'] ?? 0) as num).toDouble();
        final receiverKhr = ((receiverData['balanceKhr'] ?? 0) as num)
            .toDouble();
        if (senderKhr < amount) {
          throw Exception('សមតុល្យប្រាក់រៀល (KHR) មិនគ្រប់គ្រាន់ទេ');
        }
        transaction.update(senderRef, {'balanceKhr': senderKhr - amount});
        transaction.update(receiverRef, {'balanceKhr': receiverKhr + amount});
      } else {
        final senderUsd = ((senderData['balance'] ?? 0) as num).toDouble();
        final receiverUsd = ((receiverData['balance'] ?? 0) as num).toDouble();
        if (senderUsd < amount) {
          throw Exception('សមតុល្យប្រាក់ដុល្លារ (USD) មិនគ្រប់គ្រាន់ទេ');
        }
        transaction.update(senderRef, {
          'balance': double.parse((senderUsd - amount).toStringAsFixed(2)),
        });
        transaction.update(receiverRef, {
          'balance': double.parse((receiverUsd + amount).toStringAsFixed(2)),
        });
      }

      final txRef = _db.collection('transactions').doc();
      transaction.set(txRef, {
        'senderId': senderUid,
        'receiverId': receiverRef.id,
        'senderAccount': senderData['accountNumber'],
        'receiverAccount': receiverData['accountNumber'],
        'senderName': senderData['fullName'] ?? '',
        'receiverName': receiverData['fullName'] ?? '',
        'amount': amount,
        'currency': currency,
        'type': 'transfer',
        'note': note.trim(),
        'participants': [senderUid, receiverRef.id],
        'timestamp': FieldValue.serverTimestamp(),
      });
    });
  }

  // ៤. បញ្ចូលកាតទូរសព្ទ (topup) និង បង់វិក្កយបត្រ (bill)
  Future payService({
    required String type,
    required String provider,
    required String targetNumber,
    required double amount,
    required String pin,
    String note = '',
  }) async {
    if (amount <= 0) {
      throw Exception('ចំនួនទឹកប្រាក់ត្រូវតែធំជាង 0');
    }

    final cleanTarget = targetNumber.trim();
    if (cleanTarget.isEmpty) {
      throw Exception('សូមបញ្ចូលលេខទូរសព្ទ ឬលេខសម្គាល់អតិថិជន');
    }

    final uid = _auth.currentUser!.uid;
    final userRef = _db.collection('users').doc(uid);
    final txRef = _db.collection('transactions').doc();

    Map<String, dynamic> receiptTxData = {};

    await _db.runTransaction((transaction) async {
      final userSnap = await transaction.get(userRef);
      final userData = userSnap.data()!;
      final savedPin = userData['pin']?.toString();

      if (savedPin == null || savedPin.isEmpty) {
        throw Exception(
          'គណនីនេះមិនទាន់មាន PIN ទេ (សូមចូល Profile ដើម្បីកំណត់)',
        );
      }
      if (savedPin != pin.trim()) {
        throw Exception('លេខសម្ងាត់ PIN 4 ខ្ទង់មិនត្រឹមត្រូវទេ');
      }

      final currentBalance = ((userData['balance'] ?? 0) as num).toDouble();
      if (currentBalance < amount) {
        throw Exception('សមតុល្យទឹកប្រាក់មិនគ្រប់គ្រាន់ទេ');
      }

      transaction.update(userRef, {
        'balance': double.parse((currentBalance - amount).toStringAsFixed(2)),
      });

      final txData = {
        'senderId': uid,
        'receiverId': 'service',
        'senderAccount': userData['accountNumber'],
        'receiverAccount': cleanTarget,
        'senderName': userData['fullName'] ?? '',
        'receiverName': provider,
        'provider': provider,
        'targetNumber': cleanTarget,
        'amount': amount,
        'currency': 'USD',
        'type': type,
        'note': note.trim().isNotEmpty
            ? note.trim()
            : '$provider ($cleanTarget)',
        'participants': [uid],
        'timestamp': FieldValue.serverTimestamp(),
      };

      transaction.set(txRef, txData);

      receiptTxData = Map<String, dynamic>.from(txData);
      receiptTxData['timestamp'] = Timestamp.now();
    });

    return {'txId': txRef.id, 'tx': receiptTxData, 'uid': uid};
  }

  // ៥. ប្តូរប្រាក់រវាង USD និង KHR (Exchange)
  Future exchangeCurrency({
    required String fromCurrency,
    required double amount,
    required String pin,
  }) async {
    if (amount <= 0) {
      throw Exception('ចំនួនទឹកប្រាក់ត្រូវតែធំជាង 0');
    }

    final uid = _auth.currentUser!.uid;
    final userRef = _db.collection('users').doc(uid);
    final txRef = _db.collection('transactions').doc();

    Map<String, dynamic> receiptTxData = {};

    await _db.runTransaction((transaction) async {
      final userSnap = await transaction.get(userRef);
      final userData = userSnap.data()!;
      final savedPin = userData['pin']?.toString();

      if (savedPin == null || savedPin.isEmpty) {
        throw Exception(
          'គណនីនេះមិនទាន់មាន PIN ទេ (សូមចូល Profile ដើម្បីកំណត់)',
        );
      }
      if (savedPin != pin.trim()) {
        throw Exception('លេខសម្ងាត់ PIN 4 ខ្ទង់មិនត្រឹមត្រូវទេ');
      }

      final currentUsd = ((userData['balance'] ?? 0) as num).toDouble();
      final currentKhr = ((userData['balanceKhr'] ?? 0) as num).toDouble();

      late String toCurrency;
      late double receivedAmount;
      late double rate;

      if (fromCurrency == 'USD') {
        if (currentUsd < amount) {
          throw Exception('សមតុល្យប្រាក់ដុល្លារ (USD) មិនគ្រប់គ្រាន់ទេ');
        }
        toCurrency = 'KHR';
        rate = usdToKhrRate;
        receivedAmount = (amount * rate).roundToDouble();

        transaction.update(userRef, {
          'balance': double.parse((currentUsd - amount).toStringAsFixed(2)),
          'balanceKhr': currentKhr + receivedAmount,
        });
      } else {
        if (currentKhr < amount) {
          throw Exception('សមតុល្យប្រាក់រៀល (KHR) មិនគ្រប់គ្រាន់ទេ');
        }
        toCurrency = 'USD';
        rate = khrToUsdRate;
        receivedAmount = double.parse((amount / rate).toStringAsFixed(2));
        if (receivedAmount <= 0) {
          throw Exception('ចំនួនប្រាក់រៀលតិចពេកសម្រាប់ប្តូរទៅដុល្លារ');
        }

        transaction.update(userRef, {
          'balance': double.parse(
            (currentUsd + receivedAmount).toStringAsFixed(2),
          ),
          'balanceKhr': currentKhr - amount,
        });
      }

      final txData = {
        'senderId': uid,
        'receiverId': uid,
        'senderAccount': userData['accountNumber'],
        'receiverAccount': userData['accountNumber'],
        'senderName': userData['fullName'] ?? '',
        'receiverName': userData['fullName'] ?? '',
        'amount': amount,
        'receivedAmount': receivedAmount,
        'fromCurrency': fromCurrency,
        'toCurrency': toCurrency,
        'rate': rate,
        'type': 'exchange',
        'note': 'ប្តូរប្រាក់ $fromCurrency → $toCurrency',
        'participants': [uid],
        'timestamp': FieldValue.serverTimestamp(),
      };

      transaction.set(txRef, txData);

      receiptTxData = Map<String, dynamic>.from(txData);
      receiptTxData['timestamp'] = Timestamp.now();
    });

    return {'txId': txRef.id, 'tx': receiptTxData, 'uid': uid};
  }
}
