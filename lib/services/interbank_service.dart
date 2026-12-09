import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

typedef JsonMap = Map<String, dynamic>;

class PartnerBankInfo {
  final String code;
  final String nameEn;
  final String nameKh;
  final String khqrGui;
  final bool isActive;

  const PartnerBankInfo({
    required this.code,
    required this.nameEn,
    required this.nameKh,
    required this.khqrGui,
    this.isActive = true,
  });

  factory PartnerBankInfo.fromMap(String docId, Map<String, dynamic> data) {
    return PartnerBankInfo(
      code: (data['code'] ?? docId).toString().trim().toUpperCase(),
      nameEn: (data['nameEn'] ?? docId).toString(),
      nameKh: (data['nameKh'] ?? data['nameEn'] ?? docId).toString(),
      khqrGui: (data['khqrGui'] ?? '').toString().trim().toLowerCase(),
      isActive: data['isActive'] != false,
    );
  }
}

class InterbankLookupResult {
  final bool exists;
  final String bankCode;
  final String accountNo;
  final String ownerName;
  final String currency;

  const InterbankLookupResult({
    required this.exists,
    required this.bankCode,
    required this.accountNo,
    required this.ownerName,
    required this.currency,
  });
}

class InterbankTransferReceipt {
  final String transactionId;
  final String? partnerTransactionId;
  final String reference;
  final int amountMinor;
  final String currency;
  final int balanceAfterMinor;
  final String senderAccountNo;
  final String senderName;
  final String toBankCode;
  final String toAccountNo;
  final String recipientName;

  const InterbankTransferReceipt({
    required this.transactionId,
    this.partnerTransactionId,
    required this.reference,
    required this.amountMinor,
    required this.currency,
    required this.balanceAfterMinor,
    required this.senderAccountNo,
    required this.senderName,
    required this.toBankCode,
    required this.toAccountNo,
    required this.recipientName,
  });
}

class InterBankService {
  static const String myBankCode = 'MYBANK';
  static const String myBankName = 'My Bank';
  static const String myKhqrGui = 'mybank@khqr';

  static const PartnerBankInfo defaultDemoBank = PartnerBankInfo(
    code: 'DEMOBANK',
    nameEn: 'Demo Bank',
    nameKh: 'ធនាគារសាកល្បង (Demo Bank)',
    khqrGui: 'demobank@khqr',
    isActive: true,
  );

  /// Paste your deployed backend gateway URL here after deploying `interbank-gateway`,
  /// or pass `--dart-define=INTERBANK_GATEWAY_URL=https://...` when running Flutter.
  static const String _envGatewayUrl = String.fromEnvironment(
    'INTERBANK_GATEWAY_URL',
    defaultValue: 'https://interbank-gateway.vercel.app',
  );

  static String get gatewayBaseUrl {
    if (_envGatewayUrl.isNotEmpty) {
      return _envGatewayUrl.replaceAll(RegExp(r'/+$'), '');
    }
    if (kIsWeb) return 'http://localhost:3000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:3000';
    }
    return 'http://localhost:3000';
  }

  /// Minor units standard: factor 100 for BOTH USD ($1.00 = 100) and KHR (40,000 KHR = 4,000,000).
  static int toMinorUnits(double amount) => (amount * 100).round();

  static double fromMinorUnits(int amountMinor) => amountMinor / 100.0;

  static String generateUuidV4() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20, 32)}';
  }

  static Future<Map<String, String>> _authHeaders() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('សូមចូលគណនីជាមុនសិន (Not signed in)');
    }
    final idToken = await user.getIdToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $idToken',
    };
  }

  /// Load active partner banks from Firestore `banks` collection (always ensures DEMOBANK fallback).
  static Future<List<PartnerBankInfo>> fetchPartnerBanks() async {
    try {
      final snap = await FirebaseFirestore.instance.collection('banks').get();
      final banks = snap.docs
          .map((d) => PartnerBankInfo.fromMap(d.id, d.data()))
          .where((b) => b.isActive && b.code != myBankCode)
          .toList();
      if (banks.isEmpty) return const [defaultDemoBank];
      return banks;
    } catch (_) {
      return const [defaultDemoBank];
    }
  }

  /// Server-to-server partner account lookup via OUR backend gateway.
  static Future<InterbankLookupResult?> lookupPartnerAccount({
    required String bankCode,
    required String accountNo,
    String? currency,
  }) async {
    final cleanAcc = accountNo.replaceAll(RegExp(r'\s+'), '').trim();
    if (!RegExp(r'^\d{9}$').hasMatch(cleanAcc)) {
      return null;
    }

    final headers = await _authHeaders();
    final res = await http
        .post(
          Uri.parse('$gatewayBaseUrl/api/interbank/lookup'),
          headers: headers,
          body: jsonEncode({
            'bankCode': bankCode.trim().toUpperCase(),
            'accountNo': cleanAcc,
            if (currency != null && currency.isNotEmpty)
              'currency': currency.trim().toUpperCase(),
          }),
        )
        .timeout(const Duration(seconds: 15));

    JsonMap data = {};
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is JsonMap) data = decoded;
    } catch (_) {}

    if (res.statusCode == 200 && data['exists'] == true) {
      return InterbankLookupResult(
        exists: true,
        bankCode: (data['bankCode'] ?? bankCode).toString().toUpperCase(),
        accountNo: (data['accountNo'] ?? cleanAcc).toString(),
        ownerName: (data['ownerName'] ?? '$bankCode Customer').toString(),
        currency: (data['currency'] ?? currency ?? 'USD')
            .toString()
            .toUpperCase(),
      );
    }

    if (res.statusCode == 400 && data['error'] == 'CURRENCY_MISMATCH') {
      throw Exception(
        'រូបិយប័ណ្ណគណនីអ្នកទទួលមិនត្រូវគ្នាទេ (Currency mismatch)',
      );
    }

    if (res.statusCode == 404 || data['exists'] == false) {
      return null;
    }

    throw Exception(
      (data['message'] ?? data['error'] ?? 'មិនអាចពិនិត្យគណនីធនាគារដៃគូបានទេ')
          .toString(),
    );
  }

  /// Server-to-server outbound interbank transfer with atomic debit + partner credit + rollback on failure.
  static Future<InterbankTransferReceipt> sendInterbankTransfer({
    required String fromAccountNo,
    required String toBankCode,
    required String toAccountNo,
    required int amountMinor,
    required String currency,
    required String pin,
    String? toOwnerName,
    String note = '',
    bool isQrPayment = false,
    String? idempotencyKey,
  }) async {
    if (amountMinor <= 0) {
      throw Exception('ចំនួនទឹកប្រាក់ត្រូវតែធំជាង 0');
    }

    final key = (idempotencyKey == null || idempotencyKey.trim().isEmpty)
        ? generateUuidV4()
        : idempotencyKey.trim();

    final headers = await _authHeaders();
    final res = await http
        .post(
          Uri.parse('$gatewayBaseUrl/api/interbank/transfer'),
          headers: headers,
          body: jsonEncode({
            'fromAccountNo': fromAccountNo.trim(),
            'toBankCode': toBankCode.trim().toUpperCase(),
            'toAccountNo': toAccountNo.trim(),
            'toOwnerName': toOwnerName?.trim(),
            'amountMinor': amountMinor,
            'currency': currency.trim().toUpperCase(),
            'pin': pin.trim(),
            'note': note.trim(),
            'isQrPayment': isQrPayment,
            'idempotencyKey': key,
          }),
        )
        .timeout(const Duration(seconds: 25));

    JsonMap data = {};
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is JsonMap) data = decoded;
    } catch (_) {}

    if (res.statusCode == 200 && data['status'] == 'success') {
      return InterbankTransferReceipt(
        transactionId: (data['transactionId'] ?? '').toString(),
        partnerTransactionId: data['partnerTransactionId']?.toString(),
        reference: (data['reference'] ?? '').toString(),
        amountMinor: ((data['amountMinor'] ?? amountMinor) as num).toInt(),
        currency: (data['currency'] ?? currency).toString().toUpperCase(),
        balanceAfterMinor: ((data['balanceAfterMinor'] ?? 0) as num).toInt(),
        senderAccountNo: (data['senderAccountNo'] ?? fromAccountNo).toString(),
        senderName: (data['senderName'] ?? '').toString(),
        toBankCode: (data['toBankCode'] ?? toBankCode).toString().toUpperCase(),
        toAccountNo: (data['toAccountNo'] ?? toAccountNo).toString(),
        recipientName:
            (data['recipientName'] ?? toOwnerName ?? 'Partner Customer')
                .toString(),
      );
    }

    final errCode = (data['error'] ?? '').toString();
    if (errCode == 'INCORRECT_PIN') {
      throw Exception('លេខ PIN មិនត្រឹមត្រូវទេ');
    }
    if (errCode == 'INSUFFICIENT_FUNDS') {
      throw Exception('សមតុល្យក្នុងគណនីមិនគ្រប់គ្រាន់ទេ');
    }
    if (data['refunded'] == true) {
      throw Exception(
        'ប្រតិបត្តិការជាមួយ $toBankCode បរាជ័យ (${data['message'] ?? errCode}) — ប្រាក់ត្រូវបានបង្វិលសងវិញដោយស្វ័យប្រវត្តិ!',
      );
    }

    throw Exception(
      (data['message'] ?? data['error'] ?? 'ប្រតិបត្តិការឆ្លងធនាគារបរាជ័យ')
          .toString(),
    );
  }
}
