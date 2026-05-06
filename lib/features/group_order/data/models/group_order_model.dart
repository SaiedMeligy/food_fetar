import 'package:equatable/equatable.dart';
import 'group_member_model.dart';
import 'menu_item_model.dart';

class GroupOrderModel extends Equatable {
  final String id;
  final String? restaurantId;
  final String storeName;
  final List<MenuItemModel> storeMenu;
  final List<GroupMemberModel> members;

  const GroupOrderModel({
    required this.id,
    this.restaurantId,
    required this.storeName,
    this.storeMenu = const [],
    this.members = const [],
  });

  double get totalOrderCost {
    return members.fold(0, (sum, member) => sum + member.totalDue);
  }

  int get totalItemsCount {
    return members.fold(0, (sum, member) => sum + member.totalItemsCount);
  }

  GroupOrderModel copyWith({
    String? id,
    String? restaurantId,
    String? storeName,
    List<MenuItemModel>? storeMenu,
    List<GroupMemberModel>? members,
  }) {
    return GroupOrderModel(
      id: id ?? this.id,
      restaurantId: restaurantId ?? this.restaurantId,
      storeName: storeName ?? this.storeName,
      storeMenu: storeMenu ?? this.storeMenu,
      members: members ?? this.members,
    );
  }

  factory GroupOrderModel.fromJson(Map<String, dynamic> json) {
    return GroupOrderModel(
      id: json['id'].toString(),
      restaurantId: json['restaurant_id']?.toString(),
      storeName: (json['restaurant'] ?? json['store_name'] ?? 'مطعم').toString(),
      storeMenu: (json['store_menu'] as List<dynamic>?)
              ?.map((e) => MenuItemModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          <MenuItemModel>[],
      members: (json['users'] as List<dynamic>? ?? json['members'] as List<dynamic>?)
              ?.map((e) => GroupMemberModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          <GroupMemberModel>[],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'restaurant_id': restaurantId,
      'store_name': storeName,
      'store_menu': storeMenu.map((e) => e.toJson()).toList(),
      'members': members.map((e) => e.toJson()).toList(),
    };
  }

  @override
  List<Object?> get props => [id, restaurantId, storeName, storeMenu, members];
}
