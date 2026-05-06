import 'package:equatable/equatable.dart';

class MenuItemModel extends Equatable {
  final String id;
  final String name;
  final double price;
  final int quantity;
  final String? category;

  const MenuItemModel({
    required this.id,
    required this.name,
    required this.price,
    this.quantity = 1,
    this.category,
  });

  MenuItemModel copyWith({
    String? id,
    String? name,
    double? price,
    int? quantity,
    String? category,
  }) {
    return MenuItemModel(
      id: id ?? this.id,
      name: name ?? this.name,
      price: price ?? this.price,
      quantity: quantity ?? this.quantity,
      category: category ?? this.category,
    );
  }

  factory MenuItemModel.fromJson(Map<String, dynamic> json) {
    return MenuItemModel(
      id: json['id'].toString(),
      name: json['name'] as String,
      price: double.tryParse((json['unit_price'] ?? json['price'] ?? 0.0).toString()) ?? 0.0,
      quantity: (json['count'] ?? json['quantity']) as int? ?? 1,
      category: json['menu_category']?['name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'price': price,
      'quantity': quantity,
      'category': category,
    };
  }

  @override
  List<Object?> get props => [id, name, price, quantity, category];
}
