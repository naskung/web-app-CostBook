import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' show Barcode, BarcodeBar;

import 'package:costbook/core/theme/app_colors.dart';
import 'package:costbook/core/utils/barcode_util.dart';

// แท่งบาร์โค้ดของรหัส: EAN-13 ที่ถูกต้อง = แบบ EAN-13 / รหัสอื่น เช่น CF001 = แบบ Code 128 (เครื่องยิงอ่านได้ทั้งคู่)
// ขยายเต็มที่ที่ได้ (วางใน Expanded / SizedBox) / ต้องเช็ค BarcodeUtil.canPrint(code) ก่อนใช้
class BarcodeImage extends StatelessWidget {
  const BarcodeImage({super.key, required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _BarcodePainter(code), size: Size.infinite);
  }
}

class _BarcodePainter extends CustomPainter {
  _BarcodePainter(this.code);

  final String code;

  @override
  void paint(Canvas canvas, Size size) {
    final barcode = BarcodeUtil.isEan13(code) ? Barcode.ean13() : Barcode.code128();
    final paint = Paint()..color = AppColors.barcodeInk;
    for (final element in barcode.make(code, width: size.width, height: size.height)) {
      if (element is BarcodeBar && element.black) {
        canvas.drawRect(Rect.fromLTWH(element.left, element.top, element.width, element.height), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_BarcodePainter oldDelegate) => oldDelegate.code != code;
}
