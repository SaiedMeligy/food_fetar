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
      print("📡 Fetching all restaurants...");
      final response = await _apiService.get(ApiEndpoints.restaurants);
      print("📥 Restaurants Response: ${response.statusCode}");
      
      if (response.statusCode == 200) {
        final data = response.data;
        List<dynamic> list = [];
        
        if (data is List) {
          list = data;
        } else if (data is Map && data.containsKey('data')) {
          list = data['data'] as List;
        } else if (data is Map && data.containsKey('restaurants')) {
          list = data['restaurants'] as List;
        }

        final profiles = list.map((json) {
          return StoreProfileModel(
            id: json['id'],
            name: json['name'],
          );
        }).toList();
        
        print("✅ Found ${profiles.length} restaurants");
        return profiles;
      }
    } catch (e) {
      print("❌ Error fetching restaurants: $e");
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

  Future<int> createRestaurant(Map<String, dynamic> data) async {
    final token = _prefs.getString('token');
    final response = await _apiService.post(
      ApiEndpoints.restaurants,
      data: data,
      headers: token != null ? {'Authorization': 'Bearer $token'} : null,
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      return response.data['restaurant']['id'] ?? 0;
    }
    throw Exception('فشل إنشاء المطعم');
  }

  Future<void> updateRestaurant(int id, Map<String, dynamic> data) async {
    final token = _prefs.getString('token');
    final response = await _apiService.put(
      ApiEndpoints.restaurant(id),
      data: data,
      headers: token != null ? {'Authorization': 'Bearer $token'} : null,
    );
    if (response.statusCode != 200) {
      throw Exception('فشل تحديث المطعم');
    }
  }

  Future<List<MenuItemModel>> getRestaurantMenu(int id) async {
    print("📡 Fetching menu for restaurant ID: $id");
    try {
      final response = await _apiService.get(ApiEndpoints.restaurantMenu(id));
      print("📥 API Response Status: ${response.statusCode}");
      print("📥 API Response Data: ${response.data}");

      if (response.statusCode == 200) {
        final List<MenuItemModel> allItems = [];
        final dynamic rawData = response.data;
        
        if (rawData is List) {
          // Flat list of items
          for (var item in rawData) {
            if (item is Map) {
              allItems.add(MenuItemModel.fromJson(Map<String, dynamic>.from(item)));
            }
          }
        } else if (rawData is Map) {
          // Categorized items
          rawData.forEach((category, items) {
            if (items is List) {
              for (var itemJson in items) {
                if (itemJson is Map) {
                  allItems.add(MenuItemModel.fromJson(Map<String, dynamic>.from(itemJson)));
                }
              }
            }
          });
        }
        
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

  Future<void> addMenu(Map<String, dynamic> data) async {
    final token = _prefs.getString('token');
    final response = await _apiService.post(
      ApiEndpoints.menuAdd,
      data: data,
      headers: token != null ? {'Authorization': 'Bearer $token'} : null,
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('فشل إضافة الصنف للقائمة');
    }
  }

  Future<void> updateMenu(int id, Map<String, dynamic> data) async {
    final token = _prefs.getString('token');
    final response = await _apiService.put(
      ApiEndpoints.menu(id),
      data: data,
      headers: token != null ? {'Authorization': 'Bearer $token'} : null,
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('فشل تحديث الصنف');
    }
  }

  Future<void> deleteMenu(int id) async {
    final token = _prefs.getString('token');
    final response = await _apiService.delete(
      ApiEndpoints.menu(id),
      headers: token != null ? {'Authorization': 'Bearer $token'} : null,
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('فشل حذف الصنف');
    }
  }

  // ── Real API Orders ──

  Future<int> createOrderApi(int restaurantId) async {
    final response = await _apiService.post(
      ApiEndpoints.orders,
      data: {'restaurant_id': restaurantId},
    );
    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = response.data;
      if (data['id'] != null) return data['id'];
      if (data['order'] != null && data['order']['id'] != null) return data['order']['id'];
      return 0;
    }
    throw Exception('فشل إنشاء الطلب');
  }

  Future<void> addItemToOrder(int orderId, int itemId, int count) async {
    final token = _prefs.getString('token');
    final response = await _apiService.post(
      ApiEndpoints.orderAddItem,
      data: {
        'order_id': orderId,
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
      ApiEndpoints.orderUpdateItem,
      data: {
        'order_id': orderId,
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
    final response = await _apiService.post(
      ApiEndpoints.orderDeleteItem,
      data: {
        'order_id': orderId,
        'item_id': itemId,
      },
      headers: token != null ? {'Authorization': 'Bearer $token'} : null,
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('فشل حذف الصنف');
    }
  }

  Future<void> editOrderItem(int orderId, int itemId, String type) async {
    // type should be "increment" or "decrement"
    final token = _prefs.getString('token');
    final response = await _apiService.post(
      ApiEndpoints.orderEditItem,
      data: {
        'order_id': orderId,
        'item_id': itemId,
        'type': type,
      },
      headers: token != null ? {'Authorization': 'Bearer $token'} : null,
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('فشل تعديل الصنف');
    }
  }

  Future<void> bulkOrder(int orderId, List<Map<String, dynamic>> usersData) async {
    final token = _prefs.getString('token');
    final response = await _apiService.post(
      ApiEndpoints.orderBulk,
      data: {
        'order_id': orderId,
        'users_data': usersData,
      },
      headers: token != null ? {'Authorization': 'Bearer $token'} : null,
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('فشل إرسال الطلب المجمع');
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
