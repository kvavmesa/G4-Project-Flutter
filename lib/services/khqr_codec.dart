import 'dart:convert';

class KhqrPayload {
  final String gui;
  final String accountNo;
  final String currency; // 'USD' or 'KHR'
  final double? amount;
  final String ownerName;
  final String city;
  final String? note;
  final bool isDynamic;

  const KhqrPayload({
    required this.gui,
    required this.accountNo,
    required this.currency,
    this.amount,
    this.ownerName = '',
    this.city = 'Phnom Penh',
    this.note,
    this.isDynamic = false,
  });

  String get normalizedGui => gui.trim().toLowerCase();
}

class KhqrFormatException implements Exception {
  final String code;
  final String message;

  const KhqrFormatException(this.code, this.message);

  @override
  String toString() => message;
}

class KhqrCodec {
  static const String myBankGui = 'mybank@khqr';
  static const String demoBankGui = 'demobank@khqr';

  /// Compute CRC-16/CCITT-FALSE (poly 0x1021, init 0xFFFF) over UTF-8 bytes
  /// and return 4-character uppercase hex string.
  static String crc16CcittFalse(String input) {
    final bytes = utf8.encode(input);
    int crc = 0xFFFF;
    for (final byte in bytes) {
      crc ^= (byte & 0xFF) << 8;
      for (int i = 0; i < 8; i++) {
        if ((crc & 0x8000) != 0) {
          crc = ((crc << 1) ^ 0x1021) & 0xFFFF;
        } else {
          crc = (crc << 1) & 0xFFFF;
        }
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }

  static String _tlv(String tag, String value) {
    final len = value.length.toString().padLeft(2, '0');
    return '$tag$len$value';
  }

  static String _truncateUtf8Bytes(String input, int maxBytes) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) return '';
    final buffer = StringBuffer();
    int usedBytes = 0;
    for (final rune in trimmed.runes) {
      final char = String.fromCharCode(rune);
      final byteLen = utf8.encode(char).length;
      if (usedBytes + byteLen > maxBytes) break;
      buffer.write(char);
      usedBytes += byteLen;
    }
    return buffer.toString();
  }

  static String _formatAmount(double amount, String currency) {
    if (currency == 'KHR') {
      if (amount == amount.roundToDouble()) {
        return amount.round().toString();
      }
      return amount.toStringAsFixed(2);
    }
    return amount.toStringAsFixed(2);
  }

  /// Build an EMVCo Merchant Presented Mode KHQR string with Tag 63 CRC-16.
  static String encode({
    required String accountNo,
    required String ownerName,
    String currency = 'USD',
    double? amount,
    String gui = myBankGui,
    String city = 'Phnom Penh',
    String? note,
  }) {
    final cleanAcc = accountNo.trim();
    final upperCur = currency.trim().toUpperCase() == 'KHR' ? 'KHR' : 'USD';
    final hasAmount = amount != null && amount > 0;
    final cleanName = _truncateUtf8Bytes(
      ownerName.trim().isEmpty ? 'My Bank Customer' : ownerName,
      25,
    );
    final cleanCity = _truncateUtf8Bytes(
      city.trim().isEmpty ? 'Phnom Penh' : city,
      15,
    );

    final tag29Content =
        _tlv('00', gui.trim().toLowerCase()) + _tlv('01', cleanAcc);

    final sb = StringBuffer()
      ..write(_tlv('00', '01'))
      ..write(_tlv('01', hasAmount ? '12' : '11'))
      ..write(_tlv('29', tag29Content))
      ..write(_tlv('52', '5999'))
      ..write(_tlv('53', upperCur == 'KHR' ? '116' : '840'));

    if (hasAmount) {
      sb.write(_tlv('54', _formatAmount(amount, upperCur)));
    }

    sb
      ..write(_tlv('58', 'KH'))
      ..write(_tlv('59', cleanName))
      ..write(_tlv('60', cleanCity));

    final cleanNote = note != null ? _truncateUtf8Bytes(note, 25) : '';
    if (cleanNote.isNotEmpty) {
      sb.write(_tlv('62', _tlv('08', cleanNote)));
    }

    sb.write('6304');
    final crc = crc16CcittFalse(sb.toString());
    sb.write(crc);
    return sb.toString();
  }

  static Map<String, String> _parseTlvMap(String raw) {
    final result = <String, String>{};
    int index = 0;
    while (index < raw.length) {
      if (index + 4 > raw.length) {
        throw const KhqrFormatException(
          'INVALID_TLV',
          'Malformed KHQR TLV header',
        );
      }
      final tag = raw.substring(index, index + 2);
      final lenStr = raw.substring(index + 2, index + 4);
      final len = int.tryParse(lenStr);
      if (len == null || len < 0 || index + 4 + len > raw.length) {
        throw KhqrFormatException(
          'INVALID_TLV_LENGTH',
          'Invalid length for KHQR tag $tag',
        );
      }
      final val = raw.substring(index + 4, index + 4 + len);
      result[tag] = val;
      index += 4 + len;
    }
    return result;
  }

  static bool looksLikeEmvKhqr(String raw) {
    final trimmed = raw.trim();
    return trimmed.startsWith('000201') && trimmed.length >= 16;
  }

  /// Decode and strictly verify CRC-16/CCITT-FALSE checksum of an EMVCo KHQR string.
  static KhqrPayload decodeAndVerify(String raw) {
    final trimmed = raw.trim();
    if (!looksLikeEmvKhqr(trimmed)) {
      throw const KhqrFormatException(
        'NOT_EMV_KHQR',
        'Payload is not an EMVCo KHQR string',
      );
    }

    if (trimmed.length < 8) {
      throw const KhqrFormatException(
        'MISSING_CRC',
        'Missing CRC-16 checksum',
      );
    }

    // Tag 63 (CRC) must be the final 8 characters: "6304XXXX"
    final crcPrefix = trimmed.substring(trimmed.length - 8, trimmed.length - 4);
    if (crcPrefix != '6304') {
      throw const KhqrFormatException(
        'MISSING_CRC_TAG',
        'Missing Tag 63 CRC-16 at end of KHQR',
      );
    }

    final bodyWithPrefix = trimmed.substring(0, trimmed.length - 4);
    final providedCrc = trimmed.substring(trimmed.length - 4).toUpperCase();
    final expectedCrc = crc16CcittFalse(bodyWithPrefix);

    if (providedCrc != expectedCrc) {
      throw KhqrFormatException(
        'INVALID_CRC',
        'KHQR CRC-16 mismatch (expected $expectedCrc, got $providedCrc)',
      );
    }

    final topTags = _parseTlvMap(trimmed);
    final tag29Raw = topTags['29'] ?? topTags['30'] ?? '';
    if (tag29Raw.isEmpty) {
      throw const KhqrFormatException(
        'MISSING_MERCHANT_INFO',
        'Missing Tag 29 merchant account info',
      );
    }

    final sub29 = _parseTlvMap(tag29Raw);
    final gui = (sub29['00'] ?? '').trim().toLowerCase();
    final accountNo = (sub29['01'] ?? '').trim();
    if (gui.isEmpty || accountNo.isEmpty) {
      throw const KhqrFormatException(
        'INVALID_TAG_29',
        'Missing GUI or account number in Tag 29',
      );
    }

    final curCode = topTags['53'] ?? '840';
    final currency = curCode == '116' ? 'KHR' : 'USD';
    final rawAmt = topTags['54'];
    final amount = rawAmt != null ? double.tryParse(rawAmt) : null;

    String? note;
    final tag62Raw = topTags['62'];
    if (tag62Raw != null && tag62Raw.isNotEmpty) {
      try {
        final sub62 = _parseTlvMap(tag62Raw);
        final purpose = sub62['08']?.trim();
        if (purpose != null && purpose.isNotEmpty) {
          note = purpose;
        }
      } catch (_) {}
    }

    return KhqrPayload(
      gui: gui,
      accountNo: accountNo,
      currency: currency,
      amount: amount,
      ownerName: (topTags['59'] ?? '').trim(),
      city: (topTags['60'] ?? 'Phnom Penh').trim(),
      note: note,
      isDynamic: topTags['01'] == '12',
    );
  }
}
