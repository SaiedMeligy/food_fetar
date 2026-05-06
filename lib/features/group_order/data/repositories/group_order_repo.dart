import 'package:shared_preferences/shared_preferences.dart';
import 'package:rxdart/rxdart.dart';
import '../../../../core/networking/api_service.dart';
import '../../../../core/networking/api_endpoints.dart';
import '../models/group_order_model.dart';
import '../models/store_profile_model.dart';
import '../models/group_member_model.dart';
import '../models/menu_item_model.dart';
import 'dart:async';

class GroupOrderRepo {
  final ApiService _apiService;
  final SharedPreferences _prefs;

  GroupOrderRepo(this._apiService, this._prefs);

  Future<Map<String, dynamic>> getUserProfile() async {
    final response = await _apiService.get(ApiEndpoints.profile);
    if (response.statusCode == 200) {
      return response.data;
    }
    throw Exception('فشل جلب الملف الشخصي');
  }

  GroupOrderModel? _currentOrder;
  final BehaviorSubject<GroupOrderModel?> _orderSubject = BehaviorSubject.seeded(null);
  final BehaviorSubject<List<GroupMemberModel>> _membersSubject = BehaviorSubject.seeded([]);
  
  // Mock internal storage for profile-related methods not yet in API
  final Map<String, StoreProfileModel> _storeProfiles = {};
  final List<GroupMemberModel> _contacts = [];

  // ── Store Profiles (Restaurants) ──

  Future<List<StoreProfileModel>> getAllStoreProfiles() async {
    try {
      final response = await _apiService.get(ApiEndpoints.restaurants);
      if (response.statusCode == 200) {
        return (response.data as List).map((json) {
          return StoreProfileModel(
            id: json['id'],
            name: json['name'],
          );
        }).toList();
      }
    } catch (e) {
      // Fallback to local if API fails or not implemented
    }
    return _storeProfiles.values.toList();
  }

  Future<StoreProfileModel?> getStoreProfile(String name) async {
    return _storeProfiles[name];
  }

  Future<void> saveStoreProfile(StoreProfileModel profile) async {
    _storeProfiles[profile.name] = profile;
  }

  Future<void> deleteStore(String name) async {
    _storeProfiles.remove(name);
  }

  Future<List<MenuItemModel>> getRestaurantMenu(int id) async {
    print("📡 Fetching menu for restaurant ID: $id");
    try {
      final response = await _apiService.get(ApiEndpoints.restaurantMenu(id));
      print("📥 API Response Status: ${response.statusCode}");
      print("📥 API Response Data: ${response.data}");

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = Map<String, dynamic>.from(response.data);
        final List<MenuItemModel> allItems = [];
        
        data.forEach((category, items) {
          if (items is List) {
            for (var itemJson in items) {
              allItems.add(MenuItemModel.fromJson(Map<String, dynamic>.from(itemJson)));
            }
          }
        });
        
        print("✅ Parsed ${allItems.length} items from menu");
        return allItems;
      } else {
        throw Exception('فشل جلب قائمة الطعام: ${response.statusCode}');
      }
    } catch (e) {
      print("❌ Error fetching menu: $e");
      throw Exception('فشل جلب قائمة الطعام: $e');
    }
  }

  // ── Real API Orders ──

  Future<int> createOrderApi(int restaurantId) async {
    final response = await _apiService.post(
      ApiEndpoints.orders,
      data: {'restaurant_id': restaurantId},
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      return response.data['id'];
    }
    throw Exception('فشل إنشاء الطلب');
  }

  Future<void> addItemToOrder(int orderId, int itemId, int count) async {
    final token = _prefs.getString('token');
    final response = await _apiService.post(
      ApiEndpoints.orderItems(orderId),
      data: {
        'item_id': itemId,
        'count': count,
      },
      headers: token != null ? {'Authorization': 'Bearer $token'} : null,
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('فشل إضافة الصنف');
    }
  }

  Future<void> updateOrderItem(int orderId, int itemId, int count) async {
    final token = _prefs.getString('token');
    final response = await _apiService.post(
      ApiEndpoints.orderItems(orderId),
      data: {
        'item_id': itemId,
        'count': count,
      },
      headers: token != null ? {'Authorization': 'Bearer $token'} : null,
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('فشل تحديث الصنف');
    }
  }

  Future<void> deleteOrderItem(int orderId, int itemId) async {
    final token = _prefs.getString('token');
    final response = await _apiService.delete(
      ApiEndpoints.orderItemAction(orderId, itemId),
      headers: token != null ? {'Authorization': 'Bearer $token'} : null,
    );
    if (response.statusCode != 200) {
      throw Exception('فشل حذف الصنف');
    }
  }

  Future<List<dynamic>> getOrdersByDate(String date) async {
    final response = await _apiService.get(
      ApiEndpoints.orders,
      queryParameters: {'date': date},
    );
    if (response.statusCode == 200) {
      final data = response.data;
      if (data is Map && data.containsKey('orders')) {
        return data['orders'] as List;
      }
      return [];
    }
    return [];
  }

  Future<GroupOrderModel> getOrderDetails(int orderId) async {
    // Workaround: Since /api/orders/{id} is 404, we fetch the list and find the order
    final today = DateTime.now().toIso8601String().split('T')[0];
    final orders = await getOrdersByDate(today);
    
    final orderJson = orders.firstWhere(
      (o) => o['id'] == orderId,
      orElse: () => throw Exception('الطلب غير موجود في قائمة اليوم'),
    );
    
    var model = GroupOrderModel.fromJson(orderJson);
    
    // Preserve menu and restaurant ID if we already fetched them
    if (_currentOrder != null && _currentOrder!.id == model.id) {
      model = model.copyWith(
        storeMenu: _currentOrder!.storeMenu.isNotEmpty ? _currentOrder!.storeMenu : model.storeMenu,
        restaurantId: _currentOrder!.restaurantId ?? model.restaurantId,
      );
    }

    _currentOrder = model;
    _orderSubject.add(model);
    _membersSubject.add(model.members);
    return model;
  }

  // ── Legacy Support (Keeping currentOrder for UI consistency for now) ──

  Future<GroupOrderModel?> getOrderOnce(String orderId) async {
    return _currentOrder;
  }

  Future<String> createOrder(GroupOrderModel order) async {
    _currentOrder = order;
    _orderSubject.add(order);
    _membersSubject.add(order.members);
    return order.id;
  }

  Stream<GroupOrderModel> streamOrder(String orderId) {
    return Rx.combineLatest2<GroupOrderModel?, List<GroupMemberModel>, GroupOrderModel>(
      _orderSubject,
      _membersSubject,
      (order, members) {
        if (order == null) return GroupOrderModel(id: orderId, storeName: '...', storeMenu: [], members: members);
        return order.copyWith(members: members);
      },
    );
  }

  // ── Members (Mocked for now until API for members is ready) ──

  Future<void> addMember(String orderId, GroupMemberModel member) async {
    final current = List<GroupMemberModel>.from(_membersSubject.value);
    current.add(member);
    _membersSubject.add(current);
  }

  Future<void> deleteMember(String memberId) async {
    final current = List<GroupMemberModel>.from(_membersSubject.value);
    current.removeWhere((m) => m.id == memberId);
    _membersSubject.add(current);
  }

  Stream<List<GroupMemberModel>> streamMembers(String orderId) {
    return _membersSubject.stream;
  }

  Future<void> updateOrderMenu(String orderId, List<dynamic> menuJson) async {
    if (_currentOrder != null && _currentOrder!.id == orderId) {
      _currentOrder = _currentOrder!.copyWith(
        storeMenu: menuJson.map((e) => MenuItemModel.fromJson(e)).toList(),
      );
      _orderSubject.add(_currentOrder);
    }
  }

  Future<void> updateMember(String memberId, Map<String, dynamic> updates) async {
    final current = List<GroupMemberModel>.from(_membersSubject.value);
    final index = current.indexWhere((m) => m.id == memberId);
    if (index != -1) {
      // Mock update logic: In a real app, this would merge updates
      // For now, we assume 'ordered_items' is the main update
      if (updates.containsKey('ordered_items')) {
        current[index] = current[index].copyWith(
          orderedItems: (updates['ordered_items'] as List)
              .map((e) => MenuItemModel.fromJson(e))
              .toList(),
        );
      }
      _membersSubject.add(current);
    }
  }

  // ── Contacts ──
  
  Future<void> saveContact(GroupMemberModel member) async {
    _contacts.add(member);
  }

  Future<List<GroupMemberModel>> getAllContacts() async {
    return _contacts;
  }
}
