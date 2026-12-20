import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:costbook/core/constants/app_status.dart';
import 'package:costbook/core/constants/product_form_block.dart';
import 'package:costbook/core/helpers/image_pick_helper.dart';
import 'package:costbook/core/lang/app_lang.dart';
import 'package:costbook/core/theme/app_colors.dart';
import 'package:costbook/core/theme/app_sizes.dart';
import 'package:costbook/core/utils/barcode_util.dart';
import 'package:costbook/core/utils/cost_util.dart';
import 'package:costbook/core/utils/form_layout_util.dart';
import 'package:costbook/core/utils/money_util.dart';
import 'package:costbook/core/utils/validator_util.dart';
import 'package:costbook/features/category/models/product_category_model.dart';
import 'package:costbook/features/product/bloc/product_bloc.dart';
import 'package:costbook/features/product/models/barcode_product_model.dart';
import 'package:costbook/features/product/models/product_model.dart';
import 'package:costbook/features/product/widgets/barcode_lookup_note.dart';
import 'package:costbook/features/product/widgets/custom_field_input.dart';
import 'package:costbook/features/product/widgets/product_image.dart';
import 'package:costbook/features/settings/models/product_field_model.dart';
import 'package:costbook/shared/widgets/atoms/app_dropdown.dart';
import 'package:costbook/shared/widgets/atoms/app_image_box.dart';
import 'package:costbook/shared/widgets/atoms/app_text_field.dart';
import 'package:costbook/shared/widgets/organisms/barcode_scan_button.dart';
import 'package:costbook/shared/widgets/organisms/form_dialog.dart';

class ProductFormDialog extends StatefulWidget {
  const ProductFormDialog({
    super.key,
    required this.product,
    required this.fields,
    required this.categories,
    this.order = const [],
  });

  final ProductModel product;
  final List<ProductFieldModel> fields;
  final List<ProductCategoryModel> categories;
  final List<String> order;

  static Future<void> show(
    BuildContext context,
    ProductModel product,
    List<ProductFieldModel> fields,
    List<ProductCategoryModel> categories, {
    List<String> order = const [],
  }) {
    final bloc = context.read<ProductBloc>();
    return showDialog<void>(
      context: context,
      builder:
          (_) => BlocProvider.value(
            value: bloc,
            child: ProductFormDialog(product: product, fields: fields, categories: categories, order: order),
          ),
    );
  }

  @override
  State<ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<ProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(text: widget.product.name);
  late final _codeController = TextEditingController(text: widget.product.code);
  // หมวดที่เลือก ('' = ไม่มีหมวด) — หมวดที่ถูกลบไปแล้วถือว่าไม่มีหมวด
  late String _categoryId =
      widget.categories.any((category) => category.id == widget.product.categoryId) ? widget.product.categoryId : '';
  late final _unitController = TextEditingController(text: widget.product.unit);
  late final _costController = TextEditingController(text: _numberText(widget.product.costPrice));
  late final _sellController = TextEditingController(text: _numberText(widget.product.sellPrice));
  late final _minStockController = TextEditingController(text: widget.product.minStock.toString());
  late final _descriptionController = TextEditingController(text: widget.product.description);
  late bool _trackStock = widget.product.trackStock;
  late bool _forSale = widget.product.forSale;
  late final Map<String, String> _customValues = {...widget.product.customFields};
  bool _isSubmitted = false;

  // เลขบาร์โค้ดที่ฟอร์มนี้สั่งหาชื่อไป ('' = ยังไม่ได้หา) — ผลของเลขอื่น / ฟอร์มก่อนหน้า ไม่เอามากรอก
  String _lookedUpCode = '';

  // คิดต้นทุนจากราคาที่ซื้อ: ซื้อมาราคาเท่าไหร่ ได้กี่หน่วย → ใส่ต้นทุน/หน่วยให้ (ไม่ได้ส่งไปหลังบ้าน)
  bool _showsPurchase = false;
  final _purchasePriceController = TextEditingController();
  final _purchaseQuantityController = TextEditingController();

  // รูปใหม่ที่เลือก (ยังไม่ได้ส่ง) / กดลบรูปเดิม / error ของรูปก่อนส่ง เช่น ใหญ่เกิน
  Uint8List? _newImage;
  bool _removeImage = false;
  String _imageErrorCode = '';

  bool get _showsImage => _newImage != null || (widget.product.hasImage && !_removeImage);

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _unitController.dispose();
    _costController.dispose();
    _sellController.dispose();
    _minStockController.dispose();
    _descriptionController.dispose();
    _purchasePriceController.dispose();
    _purchaseQuantityController.dispose();
    super.dispose();
  }

  String _numberText(double value) {
    if (value == 0) return '';
    return value.toString();
  }

  String get _unitText {
    final unit = _unitController.text.trim();
    return unit.isEmpty ? 'common.unit'.tr : unit;
  }

  double get _purchasePerUnit {
    return CostUtil.perUnit(
      total: MoneyUtil.parse(_purchasePriceController.text),
      quantity: MoneyUtil.parse(_purchaseQuantityController.text),
    );
  }

  // กรอกราคาที่ซื้อ / จำนวน ครบ → ใส่ต้นทุน/หน่วยให้ (ปัด 2 ตำแหน่งเท่าที่ระบบเก็บ)
  void _onPurchaseChanged(String _) {
    final perUnit = _purchasePerUnit;
    if (perUnit > 0) _costController.text = _numberText(MoneyUtil.round2(perUnit));
    setState(() {});
  }

  void _onCodeScanned(String code) {
    setState(() => _codeController.text = code);
    _lookUpBarcode(code);
  }

  // สินค้าที่ร้านทำเอง ไม่มีบาร์โค้ด → สร้างบาร์โค้ดของร้านให้ (บันทึกแล้วพิมพ์ป้ายได้ที่เมนู ⋮ ของสินค้า)
  void _createShopCode() {
    setState(() => _codeController.text = BarcodeUtil.newShopCode(Random()));
  }

  // ยังไม่มีชื่อสินค้า + เป็นเลขบาร์โค้ดสากล → หาชื่อจากฐานข้อมูลฟรีมากรอกให้ (แก้สินค้าที่มีชื่อแล้ว ไม่หา)
  void _lookUpBarcode(String text) {
    final code = text.trim();
    if (_nameController.text.trim().isNotEmpty || !BarcodeUtil.isGlobalCode(code)) return;
    setState(() => _lookedUpCode = code);
    context.read<ProductBloc>().add(ProductBarcodeLookupRequested(code));
  }

  // กรอกเฉพาะช่องที่ยังว่าง (ระหว่างรอ ผู้ใช้อาจพิมพ์เองไปแล้ว)
  void _fillFromBarcode(BarcodeProductModel? found) {
    if (found == null || found.code != _lookedUpCode) return;
    if (_nameController.text.trim().isEmpty) _nameController.text = found.name;
    if (_descriptionController.text.trim().isEmpty) _descriptionController.text = found.details;
  }

  void _setCustomValue(String fieldId, String value) {
    _customValues[fieldId] = value;
  }

  Future<void> _pickImage() async {
    final bytes = await ImagePickHelper.pick();
    if (bytes == null) return;
    if (bytes.length > ImagePickHelper.maxBytes) {
      setState(() => _imageErrorCode = 'product_image_too_large');
      return;
    }
    setState(() {
      _newImage = bytes;
      _removeImage = false;
      _imageErrorCode = '';
    });
  }

  void _clearImage() {
    setState(() {
      _newImage = null;
      _removeImage = true;
      _imageErrorCode = '';
    });
  }

  void _onSave() {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;
    setState(() => _isSubmitted = true);
    final product = ProductModel(
      id: widget.product.id,
      code: _codeController.text.trim(),
      name: _nameController.text.trim(),
      categoryId: _categoryId,
      description: _descriptionController.text.trim(),
      unit: _unitController.text.trim(),
      costPrice: MoneyUtil.parse(_costController.text),
      // วัสดุไม่ได้ขาย → ไม่มีราคาขาย (ไม่เก็บค่าที่ซ่อนอยู่)
      sellPrice: _forSale ? MoneyUtil.parse(_sellController.text) : 0,
      minStock: int.tryParse(_minStockController.text.trim()) ?? 0,
      trackStock: _trackStock,
      forSale: _forSale,
      customFields: Map.fromEntries(_customValues.entries.where((entry) => entry.value.isNotEmpty)),
    );
    context.read<ProductBloc>().add(ProductSaved(product, image: _newImage, removeImage: _removeImage));
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ProductBloc, ProductState>(
      listenWhen:
          (previous, current) =>
              previous.barcodeStatus != current.barcodeStatus && current.barcodeStatus == AppStatus.success,
      listener: (context, state) => _fillFromBarcode(state.barcodeProduct),
      child: _dialog(),
    );
  }

  Widget _dialog() {
    return BlocConsumer<ProductBloc, ProductState>(
      listenWhen:
          (previous, current) => previous.saveStatus == AppStatus.loading && current.saveStatus == AppStatus.success,
      listener: (context, state) => Navigator.pop(context),
      builder: (context, state) {
        final hasError = _isSubmitted && state.saveStatus == AppStatus.failure;
        return FormDialog(
          title: widget.product.isNew ? 'product.add'.tr : 'product.edit'.tr,
          icon: Icons.inventory_2_outlined,
          saveLabel: 'common.save'.tr,
          cancelLabel: 'common.cancel'.tr,
          isSaving: state.saveStatus == AppStatus.loading,
          errorText: hasError ? 'error.${state.saveErrorCode}'.tr : '',
          onSave: _onSave,
          child: _form(context),
        );
      },
    );
  }

  // เรียงช่องตามที่ร้านจัดไว้ในหน้าตั้งค่า (ช่องหลัก + ช่องที่ร้านเพิ่ม) — ไม่มีลำดับ = แบบเดิม
  Widget _form(BuildContext context) {
    final order = FormLayoutUtil.order(widget.order, [for (final field in widget.fields) field.id]);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < order.length; index++) ...[
            if (index > 0) const SizedBox(height: AppSizes.spaceMedium),
            _block(context, order[index]),
          ],
        ],
      ),
    );
  }

  Widget _block(BuildContext context, String key) {
    return switch (key) {
      ProductFormBlock.image => _imageSection(context),
      ProductFormBlock.name => AppTextField(
        label: 'product.name'.tr,
        hint: 'product.name_hint'.tr,
        controller: _nameController,
        validator: ValidatorUtil.required,
      ),
      ProductFormBlock.codeCategory => _codeCategoryRow(),
      ProductFormBlock.unit => AppTextField(
        label: 'common.unit'.tr,
        hint: 'product.unit_hint'.tr,
        controller: _unitController,
        onChanged: (_) => setState(() {}),
      ),
      ProductFormBlock.prices => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _priceRow(),
          const SizedBox(height: AppSizes.spaceSmall),
          Text('product.cost_note'.tr, style: Theme.of(context).textTheme.bodySmall),
          if (!_forSale) ...[
            const SizedBox(height: AppSizes.spaceXSmall),
            Text('product.sell_price_material_note'.tr, style: Theme.of(context).textTheme.bodySmall),
          ],
          _purchaseSection(context),
        ],
      ),
      ProductFormBlock.saleStock => _stockFields(context),
      ProductFormBlock.description => AppTextField(
        label: 'product.description'.tr,
        hint: 'product.description_hint'.tr,
        controller: _descriptionController,
        maxLines: 2,
      ),
      _ => _customField(key),
    };
  }

  // สแกนด้วยกล้อง / เครื่องยิงบาร์โค้ด (พิมพ์เลขแล้วกด Enter) → ใส่รหัส + หาชื่อสินค้าให้
  Widget _codeCategoryRow() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _twoFields(
          AppTextField(
            label: 'product.code'.tr,
            hint: 'product.code_hint'.tr,
            controller: _codeController,
            onChanged: (_) => setState(() {}),
            onSubmitted: _lookUpBarcode,
            suffix: BarcodeScanButton(onScanned: _onCodeScanned),
          ),
          AppDropdown<String>(
            label: 'product.category'.tr,
            value: _categoryId,
            items: {'': 'product.no_category'.tr, for (final category in widget.categories) category.id: category.name},
            onChanged: (value) => setState(() => _categoryId = value ?? ''),
          ),
        ),
        BlocBuilder<ProductBloc, ProductState>(
          buildWhen:
              (previous, current) =>
                  previous.barcodeStatus != current.barcodeStatus || previous.barcodeCode != current.barcodeCode,
          builder: (context, state) {
            if (_lookedUpCode.isEmpty || state.barcodeCode != _lookedUpCode) return const SizedBox.shrink();
            return BarcodeLookupNote(
              status: state.barcodeStatus,
              errorCode: state.barcodeErrorCode,
              isFromWeb: state.barcodeProduct?.isFromWeb ?? false,
            );
          },
        ),
        _shopCode(context),
      ],
    );
  }

  // ช่องรหัสว่าง = ปุ่มสร้างบาร์โค้ดของร้าน / เป็นบาร์โค้ดของร้านแล้ว = บอกว่าใช้ได้แค่ในร้าน + พิมพ์ป้ายได้ที่ไหน
  Widget _shopCode(BuildContext context) {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _createShopCode,
          icon: const Icon(Icons.auto_awesome_outlined),
          label: Text('product.shop_code_create'.tr),
        ),
      );
    }
    if (!BarcodeUtil.isShopCode(code)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSizes.spaceXSmall),
      child: Text('product.shop_code_note'.tr, style: Theme.of(context).textTheme.bodySmall),
    );
  }

  Widget _customField(String id) {
    for (final field in widget.fields) {
      if (field.id != id) continue;
      return CustomFieldInput(
        field: field,
        value: _customValues[field.id] ?? '',
        onChanged: (value) => _setCustomValue(field.id, value),
      );
    }
    return const SizedBox.shrink();
  }

  // รูปสินค้า: ตัวอย่างรูป + ปุ่มเลือก / ลบ (ส่งรูปตอนกดบันทึก)
  Widget _imageSection(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final preview =
        _newImage != null
            ? AppImageBox(bytes: _newImage, width: AppSizes.productImagePreview, height: AppSizes.productImagePreview)
            : ProductImage(
              product: _removeImage ? const ProductModel(name: '') : widget.product,
              width: AppSizes.productImagePreview,
              height: AppSizes.productImagePreview,
            );
    return Row(
      children: [
        preview,
        const SizedBox(width: AppSizes.spaceMedium),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('product.image'.tr, style: textTheme.titleSmall),
              const SizedBox(height: AppSizes.spaceXSmall),
              Text('product.image_hint'.tr, style: textTheme.bodySmall),
              const SizedBox(height: AppSizes.spaceSmall),
              Wrap(
                spacing: AppSizes.spaceSmall,
                runSpacing: AppSizes.spaceXSmall,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickImage,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(_showsImage ? 'product.image_change'.tr : 'product.image_pick'.tr),
                  ),
                  if (_showsImage)
                    TextButton.icon(
                      onPressed: _clearImage,
                      style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                      icon: const Icon(Icons.delete_outline),
                      label: Text('product.image_remove'.tr),
                    ),
                ],
              ),
              if (_imageErrorCode.isNotEmpty) ...[
                const SizedBox(height: AppSizes.spaceXSmall),
                Text('error.$_imageErrorCode'.tr, style: textTheme.bodySmall?.copyWith(color: AppColors.danger)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _twoFields(Widget first, Widget second) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Expanded(child: first), const SizedBox(width: AppSizes.spaceMedium), Expanded(child: second)],
    );
  }

  // ราคาขายมีเฉพาะสินค้าที่ขาย — วัสดุ (ปิด "ขายสินค้านี้") มีแค่ต้นทุน
  Widget _priceRow() {
    final cost = AppTextField(
      label: 'product.cost_price'.tr,
      controller: _costController,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      validator: ValidatorUtil.zeroOrMore,
      suffixText: 'common.baht'.tr,
    );
    if (!_forSale) return cost;
    return _twoFields(
      cost,
      AppTextField(
        label: 'product.sell_price'.tr,
        controller: _sellController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        validator: ValidatorUtil.zeroOrMore,
        suffixText: 'common.baht'.tr,
      ),
    );
  }

  Widget _purchaseSection(BuildContext context) {
    if (!_showsPurchase) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => setState(() => _showsPurchase = true),
          icon: const Icon(Icons.calculate_outlined),
          label: Text('product.purchase_open'.tr),
        ),
      );
    }
    final textTheme = Theme.of(context).textTheme;
    final perUnit = _purchasePerUnit;
    return Container(
      margin: const EdgeInsets.only(top: AppSizes.spaceSmall),
      padding: const EdgeInsets.all(AppSizes.spaceMedium),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppSizes.radius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.calculate_outlined, size: AppSizes.iconSmall),
              const SizedBox(width: AppSizes.spaceSmall),
              Expanded(child: Text('product.purchase_title'.tr, style: textTheme.titleSmall)),
              IconButton(
                tooltip: 'common.close'.tr,
                onPressed: () => setState(() => _showsPurchase = false),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.spaceSmall),
          _twoFields(
            AppTextField(
              label: 'product.purchase_price'.tr,
              controller: _purchasePriceController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: ValidatorUtil.zeroOrMore,
              suffixText: 'common.baht'.tr,
              onChanged: _onPurchaseChanged,
            ),
            AppTextField(
              label: 'product.purchase_quantity'.tr,
              controller: _purchaseQuantityController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: ValidatorUtil.zeroOrMore,
              suffixText: _unitText,
              onChanged: _onPurchaseChanged,
            ),
          ),
          const SizedBox(height: AppSizes.spaceSmall),
          if (perUnit > 0)
            Text(
              'product.purchase_result'.trParams({
                'price': MoneyUtil.formatShort(MoneyUtil.parse(_purchasePriceController.text)),
                'quantity': MoneyUtil.formatShort(MoneyUtil.parse(_purchaseQuantityController.text)),
                'cost': MoneyUtil.format(perUnit),
                'unit': _unitText,
              }),
              style: textTheme.bodyMedium?.copyWith(color: AppColors.success, fontWeight: FontWeight.w600),
            )
          else
            Text('product.purchase_hint'.tr, style: textTheme.bodySmall),
        ],
      ),
    );
  }

  Widget _stockFields(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('product.for_sale'.tr),
          subtitle: Text(_forSale ? 'product.for_sale_on'.tr : 'product.for_sale_off'.tr),
          value: _forSale,
          onChanged: (value) => setState(() => _forSale = value),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('product.track_stock'.tr),
          subtitle: Text(_trackStock ? 'product.stock_note'.tr : 'product.track_stock_off'.tr),
          value: _trackStock,
          onChanged: (value) => setState(() => _trackStock = value),
        ),
        const SizedBox(height: AppSizes.spaceSmall),
        if (_trackStock)
          AppTextField(
            label: 'product.min_stock'.tr,
            hint: 'product.min_stock_hint'.tr,
            controller: _minStockController,
            keyboardType: TextInputType.number,
            validator: ValidatorUtil.zeroOrMore,
          ),
        if (!_trackStock)
          Text(
            'product.track_stock_off_note'.tr,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textSecondary),
          ),
      ],
    );
  }
}
