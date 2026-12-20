import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:costbook/core/lang/app_lang.dart';
import 'package:costbook/core/theme/app_theme.dart';
import 'package:costbook/features/product/models/product_model.dart';
import 'package:costbook/features/product/widgets/barcode_image.dart';
import 'package:costbook/features/product/widgets/barcode_label_dialog.dart';
import 'package:costbook/features/product/widgets/barcode_label_sheet.dart';

void main() {
  const cookie = ProductModel(id: 'p1', name: 'คุกกี้เนยสด', code: '2000000000015', sellPrice: 35);
  const pla = ProductModel(id: 'p2', name: 'เส้น PLA', code: 'PLA-01', forSale: false);

  setUpAll(() async {
    await AppLang.load('th');
  });

  Future<void> pumpDialog(WidgetTester tester, ProductModel product, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: Scaffold(body: BarcodeLabelDialog(product: product))),
    );
  }

  testWidgets('แผ่น A4 มีป้าย 24 ดวง ทุกดวงมีชื่อ / แท่งบาร์โค้ด / รหัส / ราคาขาย', (tester) async {
    await pumpDialog(tester, cookie, const Size(1280, 1000));
    expect(BarcodeLabelSheet.labelCount, 24);
    expect(find.byType(BarcodeImage), findsNWidgets(24));
    expect(find.text('คุกกี้เนยสด'), findsNWidgets(25));
    expect(find.text('2000000000015'), findsNWidgets(24));
    expect(find.text('35.00 บาท'), findsNWidgets(24));
    expect(tester.takeException(), isNull);
  });

  testWidgets('รหัสที่ร้านตั้งเอง (PLA-01) ก็พิมพ์ได้ / วัสดุไม่ได้ขาย ไม่มีราคาบนป้าย', (tester) async {
    await pumpDialog(tester, pla, const Size(1280, 1000));
    expect(find.text('PLA-01'), findsNWidgets(24));
    expect(find.textContaining('บาท'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('มือถือ: ย่อแผ่นให้พอดีจอ ไม่ล้น มีปุ่มพิมพ์ / ดาวน์โหลด PDF', (tester) async {
    await pumpDialog(tester, cookie, const Size(375, 812));
    expect(find.text('invoice.print'.tr), findsOneWidget);
    expect(find.text('invoice.download'.tr), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
