import 'package:bank_app/services/khqr_codec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CRC-16/CCITT-FALSE matches standard EMVCo check vector', () {
    expect(KhqrCodec.crc16CcittFalse('123456789'), '29B1');
  });

  test('Encodes and decodes static and dynamic KHQR payloads with valid CRC', () {
    final staticQr = KhqrCodec.encode(
      accountNo: '001123456',
      ownerName: 'Dara Vong',
      currency: 'USD',
    );
    final decodedStatic = KhqrCodec.decodeAndVerify(staticQr);
    expect(decodedStatic.gui, 'mybank@khqr');
    expect(decodedStatic.accountNo, '001123456');
    expect(decodedStatic.currency, 'USD');
    expect(decodedStatic.isDynamic, false);
    expect(decodedStatic.amount, isNull);
    expect(decodedStatic.ownerName, 'Dara Vong');

    final dynamicQr = KhqrCodec.encode(
      accountNo: '111222333',
      ownerName: 'Sokha M.',
      currency: 'KHR',
      amount: 40000,
      gui: 'demobank@khqr',
      note: 'Dinner',
    );
    final decodedDynamic = KhqrCodec.decodeAndVerify(dynamicQr);
    expect(decodedDynamic.gui, 'demobank@khqr');
    expect(decodedDynamic.accountNo, '111222333');
    expect(decodedDynamic.currency, 'KHR');
    expect(decodedDynamic.isDynamic, true);
    expect(decodedDynamic.amount, 40000);
    expect(decodedDynamic.note, 'Dinner');
  });

  test('Rejects tampered KHQR with invalid CRC-16', () {
    final validQr = KhqrCodec.encode(
      accountNo: '001123456',
      ownerName: 'Dara Vong',
      currency: 'USD',
      amount: 12.50,
    );
    final tampered =
        '${validQr.substring(0, validQr.length - 1)}${validQr.endsWith('0') ? '1' : '0'}';
    expect(
      () => KhqrCodec.decodeAndVerify(tampered),
      throwsA(isA<KhqrFormatException>()),
    );
  });
}
