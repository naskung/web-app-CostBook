import 'package:equatable/equatable.dart';

class BarcodeProductModel extends Equatable {
  const BarcodeProductModel({
    required this.code,
    required this.name,
    this.brand = '',
    this.quantity = '',
    this.source = sourceOpenFoodFacts,
  });

  static const String sourceOpenFoodFacts = 'open_food_facts';
  static const String sourceWeb = 'web';

  final String code;
  final String name;
  final String brand;
  final String quantity;
  final String source;

  String get details => [brand, quantity].where((text) => text.isNotEmpty).join(' · ');

  bool get isFromWeb => source == sourceWeb;

  factory BarcodeProductModel.fromJson(Map<String, dynamic> json) {
    return BarcodeProductModel(
      code: json['code'] as String? ?? '',
      name: json['name'] as String? ?? '',
      brand: json['brand'] as String? ?? '',
      quantity: json['quantity'] as String? ?? '',
      source: json['source'] as String? ?? sourceOpenFoodFacts,
    );
  }

  Map<String, dynamic> toJson() {
    return {'code': code, 'name': name, 'brand': brand, 'quantity': quantity, 'source': source};
  }

  @override
  List<Object?> get props => [code, name, brand, quantity, source];
}
