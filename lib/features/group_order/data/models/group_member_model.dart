import 'package:equatable/equatable.dart';
import 'menu_item_model.dart';

class GroupMemberModel extends Equatable {
  final String id;
  final String name;
  final String? phoneNumber;
  final List<MenuItemModel> orderedItems;

  const GroupMemberModel({
    required this.id,
    required this.name,
    this.phoneNumber,
    this.orderedItems = const [],
  });

  double get totalDue {
    return orderedItems.fold(0, (sum, item) => sum + (item.price * item.quantity));
  }

  int get totalItemsCount {
    return orderedItems.fold(0, (sum, item) => sum + (item.quantity as num).toInt());
  }

  GroupMemberModel copyWith({
    String? id,
    String? name,
    String? phoneNumber,
    List<MenuItemModel>? orderedItems,
  }) {
    return GroupMemberModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      orderedItems: orderedItems ?? this.orderedItems,
    );
  }

  factory GroupMemberModel.fromJson(Map<String, dynamic> json) {
    final userMap = json['user'] is Map ? json['user'] as Map<String, dynamic> : null;
    return GroupMemberModel(
      id: (userMap?['id'] ?? json['id']).toString(),
      name: (userMap?['name'] ?? json['name'] ?? 'مستخدم').toString(),
      phoneNumber: json['phone_number'] as String?,
      orderedItems: (json['items'] as List<dynamic>? ?? json['ordered_items'] as List<dynamic>?)
              ?.map((e) => MenuItemModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          <MenuItemModel>[],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'phone_number': phoneNumber,
      'ordered_items': orderedItems.map((e) => e.toJson()).toList(),
    };
  }

  @override
  List<Object?> get props => [id, name, phoneNumber, orderedItems];
}
