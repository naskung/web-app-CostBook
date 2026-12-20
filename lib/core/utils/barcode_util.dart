import 'dart:math';

class BarcodeUtil {
  static const List<int> _globalCodeLengths = [8, 12, 13, 14];
  static const String _shopPrefix = '20';
  static const int _shopRandomDigits = 10;

  // กล้องอ่านได้หลายค่าพร้อมกัน → ใช้รหัสแรกที่ไม่ว่าง (ตัดช่องว่างหัวท้าย) / อ่านไม่ได้เลย = ''
  static String firstCode(Iterable<String?> values) {
    for (final value in values) {
      final code = value?.trim() ?? '';
      if (code.isNotEmpty) return code;
    }
    return '';
  }

  // เลขบาร์โค้ดสากล (EAN-8 / UPC-A / EAN-13 / GTIN-14) = ตัวเลขล้วน 8 / 12 / 13 / 14 หลัก
  // รหัสที่ร้านตั้งเอง เช่น CF001 / บาร์โค้ดของร้าน (ขึ้นต้นด้วย 2) ไม่ใช่ → ไม่ต้องไปหาชื่อจากฐานข้อมูลสากล
  static bool isGlobalCode(String code) {
    if (!_globalCodeLengths.contains(code.length)) return false;
    if (isShopCode(code)) return false;
    return _isDigits(code);
  }

  // บาร์โค้ดที่ใช้เฉพาะในร้าน: EAN-13 ขึ้นต้นด้วย 2 (มาตรฐาน GS1 กันเลข 20-29 ไว้ให้ร้านใช้เอง ไม่ซ้ำสินค้าจริง)
  static bool isShopCode(String code) {
    return code.length == 13 && code.startsWith('2') && _isDigits(code);
  }

  // สร้างบาร์โค้ดของร้านใหม่: 20 + สุ่ม 10 หลัก + หลักตรวจสอบ (ซ้ำกับสินค้าอื่น → บันทึกไม่ผ่าน กดสร้างใหม่ได้)
  static String newShopCode(Random random) {
    final buffer = StringBuffer(_shopPrefix);
    for (var index = 0; index < _shopRandomDigits; index++) {
      buffer.write(random.nextInt(10));
    }
    final digits = buffer.toString();
    return '$digits${checkDigit(digits)}';
  }

  // หลักสุดท้ายของ EAN-13 จาก 12 หลักแรก: หลักที่ 1, 3, 5... คูณ 1 / หลักที่ 2, 4, 6... คูณ 3
  static int checkDigit(String twelveDigits) {
    var sum = 0;
    for (var index = 0; index < twelveDigits.length; index++) {
      final digit = int.parse(twelveDigits[index]);
      sum += index.isEven ? digit : digit * 3;
    }
    return (10 - sum % 10) % 10;
  }

  // EAN-13 ที่ถูกต้อง (13 หลัก + หลักตรวจสอบตรง) → พิมพ์เป็นบาร์โค้ดแบบ EAN-13 ได้
  static bool isEan13(String code) {
    if (code.length != 13 || !_isDigits(code)) return false;
    return checkDigit(code.substring(0, 12)) == int.parse(code[12]);
  }

  // พิมพ์เป็นบาร์โค้ดได้: ไม่ว่าง + มีแต่ตัวอังกฤษ / ตัวเลข / เครื่องหมาย (รหัสภาษาไทยทำเป็นบาร์โค้ดไม่ได้)
  static bool canPrint(String code) {
    if (code.isEmpty) return false;
    return code.codeUnits.every((unit) => unit >= 32 && unit <= 126);
  }

  static bool _isDigits(String code) => RegExp(r'^[0-9]+$').hasMatch(code);
}
