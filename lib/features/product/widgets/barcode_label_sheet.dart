import 'package:flutter/material.dart';

import 'package:costbook/core/lang/app_lang.dart';
import 'package:costbook/core/theme/app_colors.dart';
import 'package:costbook/core/theme/app_sizes.dart';
import 'package:costbook/core/utils/money_util.dart';
import 'package:costbook/features/product/models/product_model.dart';
import 'package:costbook/features/product/widgets/barcode_image.dart';

// กระดาษ A4 เต็มแผ่นด้วยป้ายบาร์โค้ดของสินค้าเดียวกัน (ชื่อ / แท่งบาร์โค้ด / รหัส / ราคาขาย) มีเส้นไว้ตัด
// ซ้าย-ขวาแท่งบาร์โค้ดเว้นที่ว่าง (quiet zone) ไม่งั้นเครื่องยิงบางรุ่นอ่านไม่ออก
class BarcodeLabelSheet extends StatelessWidget {
  const BarcodeLabelSheet({super.key, required this.product});

  static const int columns = 3;
  static const int rows = 8;
  static const int labelCount = columns * rows;

  final ProductModel product;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSizes.paperWidth,
      height: AppSizes.paperHeight,
      color: AppColors.surface,
      padding: const EdgeInsets.all(AppSizes.labelSheetPadding),
      child: Column(
        children: [
          for (var row = 0; row < rows; row++)
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (var column = 0; column < columns; column++) Expanded(child: _label(context))],
              ),
            ),
        ],
      ),
    );
  }

  Widget _label(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final ink = textTheme.bodySmall?.copyWith(color: AppColors.barcodeInk);
    final hasPrice = product.forSale && product.sellPrice > 0;
    return Container(
      padding: const EdgeInsets.all(AppSizes.labelPadding),
      decoration: BoxDecoration(border: Border.all(color: AppColors.border)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            product.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ink?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSizes.spaceXSmall),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.labelQuietZone),
              child: BarcodeImage(code: product.code),
            ),
          ),
          Text(product.code, textAlign: TextAlign.center, style: ink),
          if (hasPrice)
            Text(
              '${MoneyUtil.format(product.sellPrice)} ${'common.baht'.tr}',
              textAlign: TextAlign.center,
              style: ink?.copyWith(fontWeight: FontWeight.w600),
            ),
        ],
      ),
    );
  }
}
