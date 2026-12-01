import 'dart:io';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class _DeviceDetails {
  final String deviceModel;
  final String osVersion;
  final String platform;

  const _DeviceDetails({
    required this.deviceModel,
    required this.osVersion,
    required this.platform,
  });
}

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const String _emailDomain = 'mybank.com';
  static const double referralBonusUsd = 5.0;
  static const int referralBonusPoints = 200;

  String _cleanPhone(String phone) {
    return phone.replaceAll(RegExp(r'\s+'), '').trim();
  }

  String _phoneToEmail(String phone) {
    return '${_cleanPhone(phone)}@$_emailDomain';
  }

  String _generateAccountNumber(String prefix) {
    final random = Random.secure();
    final digits = (100000 + random.nextInt(900000)).toString();
    return '$prefix$digits';
  }

  String generateReferralCode() {
    final random = Random.secure();
    final digits = (1000 + random.nextInt(9000)).toString();
    return 'MYBANK$digits';
  }

  /// ចាប់យកឈ្មោះម៉ូឌែលទូរសព្ទ និងជំនាន់ប្រព័ន្ធប្រតិបត្តិការ
  Future<_DeviceDetails> _getDeviceDetails() async {
    final deviceInfo = DeviceInfoPlugin();
    try {
      if (kIsWeb) {
        final web = await deviceInfo.webBrowserInfo;
        return _DeviceDetails(
          deviceModel: web.browserName.name.toUpperCase(),
          osVersion: web.platform ?? 'Web Browser',
          platform: 'web',
        );
      }
      if (Platform.isAndroid) {
        final android = await deviceInfo.androidInfo;
        final brand = android.brand.toUpperCase();
        final model = android.model;
        final label = model.toUpperCase().startsWith(brand)
            ? model
            : '$brand $model';
        return _DeviceDetails(
          deviceModel: label,
          osVersion: 'Android ${android.version.release}',
          platform: 'android',
        );
      }
      if (Platform.isIOS) {
        final ios = await deviceInfo.iosInfo;
        return _DeviceDetails(
          deviceModel: '${ios.name} (${ios.utsname.machine})',
          osVersion: 'iOS ${ios.systemVersion}',
          platform: 'ios',
        );
      }
    } catch (_) {}

    return _DeviceDetails(
      deviceModel: kIsWeb ? 'Web Browser' : Platform.operatingSystem,
      osVersion: kIsWeb ? 'Web' : Platform.operatingSystemVersion,
      platform: kIsWeb ? 'web' : Platform.operatingSystem,
    );
  }

  /// កត់ត្រាប្រវត្តិការចូលគណនី ឬប្តូរពាក្យសម្ងាត់
  Future<void> recordLoginHistory(String uid, {String action = 'login'}) async {
    try {
      final device = await _getDeviceDetails();
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('login_history')
          .add({
            'action': action,
            'deviceModel': device.deviceModel,
            'osVersion': device.osVersion,
            'platform': device.platform,
            'timestamp': FieldValue.serverTimestamp(),
          });
    } catch (_) {}
  }

  /// ចូលគណនីដោយប្រើលេខទូរសព្ទ និងពាក្យសម្ងាត់ + កត់ត្រាប្រវត្តិ Login
  Future<UserCredential> login(String phone, String password) async {
    final cleanPhone = _cleanPhone(phone);
    if (cleanPhone.length < 8) {
      throw Exception('សូមបញ្ចូលលេខទូរសព្ទឱ្យបានត្រឹមត្រូវ');
    }

    final email = _phoneToEmail(cleanPhone);
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );

    final uid = credential.user?.uid;
    if (uid != null) {
      await recordLoginHistory(uid, action: 'login');

      // បង្កើត Referral Code ស្វ័យប្រវត្តិសម្រាប់គណនីចាស់ដែលមិនទាន់មាន
      try {
        final userRef = _firestore.collection('users').doc(uid);
        final snap = await userRef.get();
        final existingCode = (snap.data()?['referralCode'] ?? '').toString();
        if (existingCode.isEmpty) {
          await userRef.set({
            'referralCode': generateReferralCode(),
          }, SetOptions(merge: true));
        }
      } catch (_) {}
    }

    return credential;
  }

  /// ចុះឈ្មោះគណនីថ្មី (គាំទ្រលេខកុង USD & KHR + កូដណែនាំមិត្តភក្តិ Referral Code)
  Future<bool> register({
    required String fullName,
    required String phone,
    required String password,
    required String pin,
    String referralCode = '',
  }) async {
    final cleanName = fullName.trim();
    final cleanPhone = _cleanPhone(phone);
    final cleanPin = pin.trim();
    final cleanRefCode = referralCode.trim().toUpperCase();

    if (cleanName.length < 2) {
      throw Exception('សូមបញ្ចូលឈ្មោះពេញរបស់អ្នក');
    }
    if (cleanPhone.length < 8) {
      throw Exception('សូមបញ្ចូលលេខទូរសព្ទឱ្យបានត្រឹមត្រូវ');
    }
    if (password.length < 6) {
      throw Exception('ពាក្យសម្ងាត់ត្រូវមានយ៉ាងតិច 6 តួអក្សរ');
    }
    if (cleanPin.isNotEmpty && cleanPin.length != 4) {
      throw Exception('លេខ PIN ត្រូវមាន 4 ខ្ទង់');
    }

    final email = _phoneToEmail(cleanPhone);
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    final uid = credential.user!.uid;
    final accountNumberUsd = _generateAccountNumber('001');
    final accountNumberKhr = _generateAccountNumber('002');
    final ownReferralCode = generateReferralCode();

    // ពិនិត្យកូដណែនាំមិត្តភក្តិ (បើបានបញ្ចូល)
    String referrerUid = '';
    String referrerName = '';
    String referrerUsdAcc = '';
    bool referralApplied = false;

    if (cleanRefCode.isNotEmpty) {
      try {
        final refQuery = await _firestore
            .collection('users')
            .where('referralCode', isEqualTo: cleanRefCode)
            .limit(1)
            .get();
        if (refQuery.docs.isNotEmpty && refQuery.docs.first.id != uid) {
          final refDoc = refQuery.docs.first;
          referrerUid = refDoc.id;
          referrerName = (refDoc.data()['fullName'] ?? 'Friend').toString();
          referrerUsdAcc = (refDoc.data()['accountNumber'] ?? '').toString();
          referralApplied = true;
        }
      } catch (_) {}
    }

    final initialUsd = 100.0 + (referralApplied ? referralBonusUsd : 0.0);
    final initialPoints = referralApplied ? referralBonusPoints : 0;

    await _firestore.collection('users').doc(uid).set({
      'fullName': cleanName,
      'phone': cleanPhone,
      'email': email,
      'accountNumber': accountNumberUsd,
      'accountNumberKhr': accountNumberKhr,
      'referralCode': ownReferralCode,
      'referredByUid': referrerUid,
      'referredByCode': referralApplied ? cleanRefCode : '',
      'referralCount': 0,
      'referralBonusEarned': 0.0,
      'pin': cleanPin,
      'balance': initialUsd,
      'balanceKhr': 0.0,
      'rewardPoints': initialPoints,
      'monthlyBudgetUsd': 0.0,
      'dailyTransferLimitUsd': 0.0,
      'darkMode': false,
      'appLockEnabled': false,
      'virtualCardFrozen': false,
      'cardThemeId': 'visa',
      'language': 'km',
      'bgType': 'none',
      'bgPresetId': '',
      'bgCustomBase64': '',
      'photoBase64': '',
      'createdAt': FieldValue.serverTimestamp(),
    });

    // កត់ត្រាប្រវត្តិប្រាក់ស្វាគមន៍ $100 USD
    await _firestore.collection('transactions').add({
      'type': 'deposit',
      'currency': 'USD',
      'amount': 100.0,
      'senderId': 'SYSTEM',
      'senderName': 'My Bank',
      'senderAccount': 'MYBANK',
      'receiverId': uid,
      'receiverName': cleanName,
      'receiverAccount': accountNumberUsd,
      'participants': [uid],
      'pointsClaimed': true,
      'note': 'ប្រាក់ស្វាគមន៍បើកគណនីថ្មី (Welcome Bonus)',
      'timestamp': FieldValue.serverTimestamp(),
    });

    // ផ្តល់ប្រាក់រង្វាន់ និងពិន្ទុទាំងសងខាងបើប្រើកូដណែនាំត្រឹមត្រូវ
    if (referralApplied && referrerUid.isNotEmpty) {
      try {
        await _firestore.collection('users').doc(referrerUid).update({
          'balance': FieldValue.increment(referralBonusUsd),
          'rewardPoints': FieldValue.increment(referralBonusPoints),
          'referralCount': FieldValue.increment(1),
          'referralBonusEarned': FieldValue.increment(referralBonusUsd),
        });

        // ប្រតិបត្តិការរង្វាន់សម្រាប់អ្នកចុះឈ្មោះថ្មី
        await _firestore.collection('transactions').add({
          'type': 'cashback',
          'currency': 'USD',
          'amount': referralBonusUsd,
          'senderId': 'SYSTEM',
          'senderName': 'My Bank Referral',
          'senderAccount': cleanRefCode,
          'receiverId': uid,
          'receiverName': cleanName,
          'receiverAccount': accountNumberUsd,
          'participants': [uid],
          'pointsClaimed': true,
          'note': 'រង្វាន់កូដណែនាំ $cleanRefCode (+$referralBonusPoints pts)',
          'timestamp': FieldValue.serverTimestamp(),
        });

        // ប្រតិបត្តិការរង្វាន់សម្រាប់អ្នកណែនាំ
        await _firestore.collection('transactions').add({
          'type': 'cashback',
          'currency': 'USD',
          'amount': referralBonusUsd,
          'senderId': 'SYSTEM',
          'senderName': 'My Bank Referral',
          'senderAccount': ownReferralCode,
          'receiverId': referrerUid,
          'receiverName': referrerName,
          'receiverAccount': referrerUsdAcc,
          'participants': [referrerUid],
          'pointsClaimed': true,
          'note':
              'រង្វាន់ណែនាំមិត្តភក្តិ $cleanName (+$referralBonusPoints pts)',
          'timestamp': FieldValue.serverTimestamp(),
        });
      } catch (_) {}
    }

    await recordLoginHistory(uid, action: 'register');
    return referralApplied;
  }

  /// ប្តូរពាក្យសម្ងាត់ចូលគណនី (Login Password)
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw Exception('សូមចូលគណនីជាមុនសិន');
    }
    if (newPassword.length < 6) {
      throw Exception('ពាក្យសម្ងាត់ថ្មីត្រូវមានយ៉ាងតិច 6 តួអក្សរ');
    }
    if (currentPassword == newPassword) {
      throw Exception('ពាក្យសម្ងាត់ថ្មីត្រូវខុសពីពាក្យសម្ងាត់ចាស់');
    }

    try {
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
      await recordLoginHistory(user.uid, action: 'password_changed');
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        throw Exception('ពាក្យសម្ងាត់ចាស់មិនត្រឹមត្រូវទេ');
      }
      if (e.code == 'weak-password') {
        throw Exception('ពាក្យសម្ងាត់ថ្មីខ្សោយពេក');
      }
      if (e.code == 'requires-recent-login') {
        throw Exception('សូមចាកចេញ ហើយចូលគណនីម្តងទៀតដើម្បីប្តូរពាក្យសម្ងាត់');
      }
      throw Exception(e.message ?? 'ការប្តូរពាក្យសម្ងាត់បរាជ័យ');
    }
  }

  /// កែប្រែឈ្មោះពេញ
  Future<void> updateFullName(String newName) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('សូមចូលគណនីជាមុនសិន');

    final trimmed = newName.trim();
    if (trimmed.length < 2) {
      throw Exception('សូមបញ្ចូលឈ្មោះឱ្យបានត្រឹមត្រូវ');
    }

    await _firestore.collection('users').doc(uid).set({
      'fullName': trimmed,
    }, SetOptions(merge: true));
  }

  /// រក្សាទុករូបភាព Profile (Base64)
  Future<void> updateProfilePhoto(String base64Photo) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('សូមចូលគណនីជាមុនសិន');

    await _firestore.collection('users').doc(uid).set({
      'photoBase64': base64Photo,
    }, SetOptions(merge: true));
  }

  /// លុបរូបភាព Profile
  Future<void> removeProfilePhoto() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('សូមចូលគណនីជាមុនសិន');

    await _firestore.collection('users').doc(uid).set({
      'photoBase64': '',
    }, SetOptions(merge: true));
  }

  /// កំណត់ ឬផ្លាស់ប្តូរលេខ PIN 4 ខ្ទង់
  Future<void> changePin({
    required String oldPin,
    required String newPin,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('សូមចូលគណនីជាមុនសិន');

    if (newPin.length != 4) {
      throw Exception('លេខ PIN ថ្មីត្រូវមាន 4 ខ្ទង់');
    }

    final userRef = _firestore.collection('users').doc(uid);
    final snap = await userRef.get();
    final savedPin = (snap.data()?['pin'] ?? '').toString();

    if (savedPin.length == 4 && savedPin != oldPin) {
      throw Exception('លេខ PIN ចាស់មិនត្រឹមត្រូវទេ');
    }

    await userRef.set({'pin': newPin}, SetOptions(merge: true));
  }

  /// ចាកចេញពីគណនី
  Future<void> logout() async {
    await _auth.signOut();
  }
}
