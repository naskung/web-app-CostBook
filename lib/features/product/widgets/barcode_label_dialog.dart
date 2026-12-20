import 'package:flutter/material.dart';

import 'package:costbook/core/helpers/pdf_helper.dart';
import 'package:costbook/core/lang/app_lang.dart';
import 'package:costbook/core/theme/app_colors.dart';
import 'package:costbook/core/theme/app_sizes.dart';
import 'package:costbook/features/product/models/product_model.dart';
import 'package:costbook/features/product/widgets/barcode_label_sheet.dart';
import 'package:costbook/shared/widgets/organisms/app_dialog.dart';

// ดูตัวอย่างป้ายบาร์โค้ด A4 แล้วพิมพ์ / ดาวน์โหลด PDF (ต้องเช็ค BarcodeUtil.canPrint(product.code) ก่อนเปิด)
class BarcodeLabelDialog extends StatefulWidget {
  const BarcodeLabelDialog({super.key, required this.product});

  final ProductModel product;

  static Future<void> show(BuildContext context, ProductModel product) {
    return showDialog<void>(context: context, builder: (_) => BarcodeLabelDialog(product: product));
  }

  @override
  State<BarcodeLabelDialog> createState() => _BarcodeLabelDialogState();
}

class _BarcodeLabelDialogState extends State<BarcodeLabelDialog> {
  final _sheetKey = GlobalKey();

  String get _fileName => 'barcode-${widget.product.code}';

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'product.barcode_print_title'.tr,
      subtitle: widget.product.name,
      icon: Icons.print_outlined,
      closeLabel: 'common.close'.tr,
      actions: [
        OutlinedButton.icon(
          onPressed: () => PdfHelper.printWidget(_sheetKey, _fileName),
          icon: const Icon(Icons.print_outlined),
          label: Text('invoice.print'.tr),
        ),
        FilledButton.icon(
          onPressed: () => PdfHelper.downloadWidget(_sheetKey, _fileName),
          icon: const Icon(Icons.download),
          label: Text('invoice.download'.tr),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'product.barcode_print_hint'.trParams({'count': '${BarcodeLabelSheet.labelCount}'}),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topCenter,
            child: DecoratedBox(
              decoration: BoxDecoration(border: Border.all(color: AppColors.border)),
              child: RepaintBoundary(key: _sheetKey, child: BarcodeLabelSheet(product: widget.product)),
            ),
          ),
        ],
      ),
    );
  }
}
