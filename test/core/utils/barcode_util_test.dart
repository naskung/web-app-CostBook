import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:costbook/core/utils/barcode_util.dart';

void main() {
  group('BarcodeUtil.firstCode', () {
    test('ได้รหัสแรกที่อ่านได้', () {
      expect(BarcodeUtil.firstCode(['8851234567890', '123']), '8851234567890');
    });

    test('ข้ามค่าว่าง / null และตัดช่องว่างหัวท้าย', () {
      expect(BarcodeUtil.firstCode([null, '  ', ' 8850999 ']), '8850999');
    });

    test('อ่านไม่ได้เลย = ว่าง', () {
      expect(BarcodeUtil.firstCode([]), '');
      expect(BarcodeUtil.firstCode([null, '']), '');
    });
  });

  group('BarcodeUtil.isGlobalCode', () {
    test('EAN-13 ของไทย / EAN-8 / UPC-A 12 หลัก / GTIN-14 เป็นบาร์โค้ดสากล', () {
      expect(BarcodeUtil.isGlobalCode('8850124003850'), isTrue);
      expect(BarcodeUtil.isGlobalCode('96385074'), isTrue);
      expect(BarcodeUtil.isGlobalCode('036000291452'), isTrue);
      expect(BarcodeUtil.isGlobalCode('18850124003857'), isTrue);
    });

    test('รหัสที่ร้านตั้งเอง / ความยาวไม่ตรง / ว่าง ไม่ใช่บาร์โค้ดสากล', () {
      expect(BarcodeUtil.isGlobalCode('CF001'), isFalse);
      expect(BarcodeUtil.isGlobalCode('885012400385A'), isFalse);
      expect(BarcodeUtil.isGlobalCode('1234567890'), isFalse);
      expect(BarcodeUtil.isGlobalCode(''), isFalse);
    });

    test('บาร์โค้ดของร้าน (EAN-13 ขึ้นต้นด้วย 2) ไม่ใช่บาร์โค้ดสากล → ไม่ต้องไปหาชื่อ', () {
      expect(BarcodeUtil.isGlobalCode('2000000000015'), isFalse);
    });
  });

  group('BarcodeUtil.checkDigit', () {
    test('หลักตรวจสอบของ EAN-13 ตัวอย่างมาตรฐาน 400638133393 = 1', () {
      expect(BarcodeUtil.checkDigit('400638133393'), 1);
    });

    test('ของไทย 885012400385 = 0 / ผลรวมลงตัว 10 ได้ 0', () {
      expect(BarcodeUtil.checkDigit('885012400385'), 0);
      expect(BarcodeUtil.checkDigit('000000000000'), 0);
    });
  });

  group('BarcodeUtil.newShopCode', () {
    test('ได้ 13 หลัก ขึ้นต้นด้วย 20 หลักสุดท้ายถูกต้อง', () {
      final code = BarcodeUtil.newShopCode(Random(1));
      expect(code.length, 13);
      expect(code.startsWith('20'), isTrue);
      expect(BarcodeUtil.isEan13(code), isTrue);
      expect(BarcodeUtil.isShopCode(code), isTrue);
    });

    test('กดสร้างหลายครั้งได้เลขไม่ซ้ำกัน', () {
      final random = Random(7);
      final codes = {for (var index = 0; index < 50; index++) BarcodeUtil.newShopCode(random)};
      expect(codes.length, 50);
    });
  });

  group('BarcodeUtil.isShopCode', () {
    test('EAN-13 ขึ้นต้นด้วย 2 = บาร์โค้ดของร้าน', () {
      expect(BarcodeUtil.isShopCode('2000000000015'), isTrue);
      expect(BarcodeUtil.isShopCode('2912345678901'), isTrue);
    });

    test('บาร์โค้ดสินค้าทั่วไป / ไม่ครบ 13 หลัก / มีตัวอักษร ไม่ใช่', () {
      expect(BarcodeUtil.isShopCode('8850124003850'), isFalse);
      expect(BarcodeUtil.isShopCode('200000000001'), isFalse);
      expect(BarcodeUtil.isShopCode('20000000000A5'), isFalse);
      expect(BarcodeUtil.isShopCode(''), isFalse);
    });
  });

  group('BarcodeUtil.isEan13', () {
    test('หลักตรวจสอบตรง = EAN-13', () {
      expect(BarcodeUtil.isEan13('8850124003850'), isTrue);
      expect(BarcodeUtil.isEan13('4006381333931'), isTrue);
    });

    test('หลักตรวจสอบผิด / ความยาวไม่ใช่ 13 / มีตัวอักษร ไม่ใช่', () {
      expect(BarcodeUtil.isEan13('8850124003851'), isFalse);
      expect(BarcodeUtil.isEan13('96385074'), isFalse);
      expect(BarcodeUtil.isEan13('CF00112345678'), isFalse);
      expect(BarcodeUtil.isEan13(''), isFalse);
    });
  });

  group('BarcodeUtil.canPrint', () {
    test('ตัวเลข / ตัวอังกฤษ / เครื่องหมาย พิมพ์เป็นบาร์โค้ดได้', () {
      expect(BarcodeUtil.canPrint('2000000000015'), isTrue);
      expect(BarcodeUtil.canPrint('CF-001'), isTrue);
    });

    test('ว่าง / มีภาษาไทย พิมพ์ไม่ได้', () {
      expect(BarcodeUtil.canPrint(''), isFalse);
      expect(BarcodeUtil.canPrint('คุกกี้01'), isFalse);
    });
  });
}
