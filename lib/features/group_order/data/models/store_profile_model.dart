import 'dart:io';
import 'package:equatable/equatable.dart';
import 'menu_item_model.dart';
import 'group_member_model.dart';

class StoreProfileModel extends Equatable {
  final int? id;
  final String name;
  final String? imagePath;
  final String? menuImagePath;
  final List<MenuItemModel> savedMenu;
  final List<GroupMemberModel> savedMembers;

  const StoreProfileModel({
    this.id,
    required this.name,
    this.imagePath,
    this.menuImagePath,
    this.savedMenu = const [],
    this.savedMembers = const [],
  });

  File? get imageFile => imagePath != null ? File(imagePath!) : null;
  File? get menuImageFile => menuImagePath != null ? File(menuImagePath!) : null;

  StoreProfileModel copyWith({
    int? id,
    String? name,
    String? imagePath,
    String? menuImagePath,
    List<MenuItemModel>? savedMenu,
    List<GroupMemberModel>? savedMembers,
  }) {
    return StoreProfileModel(
      id: id ?? this.id,
      name: name ?? this.name,
      imagePath: imagePath ?? this.imagePath,
      menuImagePath: menuImagePath ?? this.menuImagePath,
      savedMenu: savedMenu ?? this.savedMenu,
      savedMembers: savedMembers ?? this.savedMembers,
    );
  }

  factory StoreProfileModel.fromJson(Map<String, dynamic> json) {
    return StoreProfileModel(
      id: json['id'] as int?,
      name: json['name'] as String,
      imagePath: json['image_path'] as String?,
      menuImagePath: json['menu_image_path'] as String?,
      savedMenu: (json['saved_menu'] as List<dynamic>?)
              ?.map((e) => MenuItemModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      savedMembers: (json['saved_members'] as List<dynamic>?)
              ?.map((e) => GroupMemberModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'image_path': imagePath,
      'menu_image_path': menuImagePath,
      'saved_menu': savedMenu.map((e) => e.toJson()).toList(),
      'saved_members': savedMembers.map((e) => e.toJson()).toList(),
    };
  }

  @override
  List<Object?> get props => [id, name, imagePath, menuImagePath, savedMenu, savedMembers];
}
