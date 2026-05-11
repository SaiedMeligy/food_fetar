import 'dart:async';
import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dio/dio.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../data/models/group_order_model.dart';
import '../data/models/group_member_model.dart';
import '../data/models/menu_item_model.dart';
import '../data/models/store_profile_model.dart';
import '../data/repositories/group_order_repo.dart';
import 'group_order_state.dart';

class GroupOrderCubit extends Cubit<GroupOrderState> {
  final GroupOrderRepo _repo;
  final SharedPreferences _prefs;
  final Uuid _uuid = const Uuid();
  StreamSubscription? _orderSub;

  Map<String, StoreProfileModel> _storeProfilesCache = {};
  List<StoreProfileModel> _recentStoresCache = [];
  List<GroupOrderModel> _activeOrdersCache = [];
  String? _currentUserName;

  GroupOrderCubit(this._repo, this._prefs) : super(const GroupOrderInitial());
  
  String? get currentUserName => _currentUserName;

  // ── Initialization & Caching ──

  Future<void> init() async {
    await _refreshCaches();
    await fetchActiveOrders();
    try {
      final profile = await _repo.getUserProfile();
      _currentUserName = profile['name'];
    } catch (e) {
      print("❌ Error fetching user profile: $e");
    }
    final savedOrderId = _prefs.getString('current_order_id');
    if (savedOrderId != null) {
      await loadOrder(orderId: savedOrderId);
    } else if (_activeOrdersCache.isNotEmpty) {
      // Auto-load the most recent order if nothing is saved
      final latestOrder = _activeOrdersCache.first;
      await loadOrder(existingOrder: latestOrder);
    } else {
      emit(GroupOrderInitial(
        recentStores: _recentStoresCache,
        storeProfiles: _storeProfilesCache,
        activeOrders: _activeOrdersCache,
      ));
    }
  }

  Future<void> fetchActiveOrders() async {
    try {
      final today = DateTime.now().toIso8601String().split('T')[0];
      final rawOrders = await _repo.getOrdersByDate(today);
      _activeOrdersCache = rawOrders.map((e) => GroupOrderModel.fromJson(e)).toList();
      
      if (state is GroupOrderLoaded) {
        emit((state as GroupOrderLoaded).copyWith(activeOrders: _activeOrdersCache));
      } else if (state is GroupOrderInitial) {
        emit(GroupOrderInitial(
          recentStores: _recentStoresCache,
          storeProfiles: _storeProfilesCache,
          activeOrders: _activeOrdersCache,
        ));
      }
    } catch (e) {
      print("❌ Error fetching active orders: $e");
    }
  }

  void setLoading() {
    emit(GroupOrderLoading(
      recentStores: _recentStoresCache,
      storeProfiles: _storeProfilesCache,
      activeOrders: _activeOrdersCache,
    ));
  }

  void resetToInitial() {
    emit(GroupOrderInitial(
      recentStores: _recentStoresCache,
      storeProfiles: _storeProfilesCache,
      activeOrders: _activeOrdersCache,
    ));
  }

  Future<void> loadOrder({String? orderId, GroupOrderModel? existingOrder}) async {
    await _refreshCaches();
    
    if (existingOrder != null) {
      // If we already have the data, ensure menu is attached
      var orderWithMenu = existingOrder;
      if (orderWithMenu.storeMenu.isEmpty) {
        orderWithMenu = await _attachMenuToOrder(orderWithMenu);
      }

      _prefs.setString('current_order_id', orderWithMenu.id);
      await _repo.createOrder(orderWithMenu);
      emit(GroupOrderLoaded(
        orderWithMenu,
        recentStores: _recentStoresCache,
        storeProfiles: _storeProfilesCache,
        activeOrders: _activeOrdersCache,
      ));
      _startOrderStreaming(orderWithMenu.id);
      return;
    }

    emit(GroupOrderLoading(
      recentStores: _recentStoresCache,
      storeProfiles: _storeProfilesCache,
      activeOrders: _activeOrdersCache,
    ));
    final id = orderId ?? _prefs.getString('current_order_id');

    if (id != null) {
      try {
        final intId = int.tryParse(id);
        if (intId != null) {
          var initialData = await _repo.getOrderDetails(intId);
          if (initialData.storeMenu.isEmpty) {
            initialData = await _attachMenuToOrder(initialData);
          }
          emit(GroupOrderLoaded(
            initialData,
            recentStores: _recentStoresCache,
            storeProfiles: _storeProfilesCache,
            activeOrders: _activeOrdersCache,
          ));
          _startOrderStreaming(id);
        } else {
          resetToInitial();
        }
      } catch (e) {
        print("⚠️ Load error: $e");
        resetToInitial();
      }
    }
  }

  Future<GroupOrderModel> _attachMenuToOrder(GroupOrderModel order) async {
    try {
      // Try to find restaurant ID by name if missing
      String? rId = order.restaurantId;
      if (rId == null) {
        final profile = _storeProfilesCache.values.firstWhere(
          (p) => p.name == order.storeName,
          orElse: () => throw Exception('Restaurant not found'),
        );
        rId = profile.id.toString();
      }

      if (rId != null) {
        final menu = await _repo.getRestaurantMenu(int.parse(rId));
        return order.copyWith(restaurantId: rId, storeMenu: menu);
      }
    } catch (e) {
      print("⚠️ Could not attach menu: $e");
    }
    return order;
  }

  Future<void> refreshOrderDetails() async {
    if (state is GroupOrderLoaded) {
      // Skip polling update if we just did a manual update in the last 6 seconds
      if (_lastManualUpdateTime != null && 
          DateTime.now().difference(_lastManualUpdateTime!) < const Duration(seconds: 6)) {
        return;
      }

      final order = (state as GroupOrderLoaded).order;
      final intOrderId = int.tryParse(order.id);
      if (intOrderId == null) return;

      try {
        emit((state as GroupOrderLoaded).copyWith(isRefreshing: true));
        final updatedOrder = await _repo.getOrderDetails(intOrderId);
        
        // Safety: If the server returns empty users but we know we have members, 
        // don't overwrite local state yet (server might be lagging)
        if (updatedOrder.members.isEmpty && order.members.isNotEmpty) {
          print("⚠️ Server returned empty members, ignoring to prevent disappearance");
          emit((state as GroupOrderLoaded).copyWith(isRefreshing: false));
          return;
        }

        emit((state as GroupOrderLoaded).copyWith(order: updatedOrder, isRefreshing: false));
      } catch (e) {
        print("❌ Error refreshing details: $e");
        if (state is GroupOrderLoaded) {
          emit((state as GroupOrderLoaded).copyWith(isRefreshing: false));
        }
      }
    }
  }

  Future<List<StoreProfileModel>> getRestaurants() async {
    try {
      return await _repo.getAllStoreProfiles();
    } catch (e) {
      return [];
    }
  }

  Future<List<MenuItemModel>> getRestaurantMenu(int id) async {
    try {
      return await _repo.getRestaurantMenu(id);
    } catch (e) {
      return [];
    }
  }

  Future<void> loadOrdersByDate(String date) async {
    try {
      final orders = await _repo.getOrdersByDate(date);
      print("📅 Orders for $date: $orders");
      // For now, we just log them, but we could update state to show a list of history
    } catch (e) {
      print("❌ Error loading orders by date: $e");
    }
  }

  Future<void> _refreshCaches() async {
    final profiles = await _repo.getAllStoreProfiles();
    _storeProfilesCache = profiles.fold<Map<String, StoreProfileModel>>({}, (map, p) => map..[p.name] = p);
    _recentStoresCache = profiles;
  }

  DateTime? _lastManualUpdateTime;
  Timer? _pollingTimer;

  void _markManualUpdate() {
    _lastManualUpdateTime = DateTime.now();
  }

  void _startOrderStreaming(String orderId) {
    _orderSub?.cancel();
    _pollingTimer?.cancel();
    _prefs.setString('current_order_id', orderId);

    _orderSub = _repo.streamOrder(orderId).listen((order) {
      if (state is GroupOrderLoaded || state is GroupOrderLoading) {
        emit(GroupOrderLoaded(
          order,
          recentStores: _recentStoresCache,
          storeProfiles: _storeProfilesCache,
          activeOrders: _activeOrdersCache,
        ));
      }
    }, onError: (e) {
      if (state is! GroupOrderLoaded) {
        emit(GroupOrderError(
          "خطأ في الاتصال: ${_getErrorMessage(e)}",
          recentStores: _recentStoresCache,
          storeProfiles: _storeProfilesCache,
          activeOrders: _activeOrdersCache,
        ));
      }
    });

    // Polling every 5 seconds for real-time updates from other users
    _pollingTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (state is GroupOrderLoaded) {
        refreshOrderDetails();
      } else {
        timer.cancel();
      }
    });
  }

  void clearOrder() {
    _orderSub?.cancel();
    _pollingTimer?.cancel();
    _prefs.remove('current_order_id');
    emit(GroupOrderInitial(
      recentStores: _recentStoresCache,
      storeProfiles: _storeProfilesCache,
      activeOrders: _activeOrdersCache,
    ));
  }

  // ── Order Creation ──

  Future<void> createNewOrder(String storeName, {int? restaurantId, List<MenuItemModel>? initialMenu, bool navigate = true}) async {
    emit(GroupOrderLoading(
      recentStores: _recentStoresCache,
      storeProfiles: _storeProfilesCache,
    ));
    try {
      int? apiOrderId;
      int? finalRestaurantId = restaurantId;

      if (finalRestaurantId == null) {
        // Create new restaurant on the server
        try {
          finalRestaurantId = await _repo.createRestaurant({
            'name': storeName,
            'address': 'بدون عنوان',
            'mobile': '0000000000',
            'status': true,
            'sort': 1,
          });
        } catch (e) {
          emit(GroupOrderError(
            "فشل إنشاء المطعم على السيرفر: ${_getErrorMessage(e)}",
            recentStores: _recentStoresCache,
            storeProfiles: _storeProfilesCache,
            activeOrders: _activeOrdersCache,
          ));
          return; // STOP HERE as requested
        }
      }

      if (finalRestaurantId != null) {
        try {
          apiOrderId = await _repo.createOrderApi(finalRestaurantId);
        } catch (e) {
          emit(GroupOrderError(
            "فشل إنشاء الطلب على السيرفر: ${_getErrorMessage(e)}",
            recentStores: _recentStoresCache,
            storeProfiles: _storeProfilesCache,
            activeOrders: _activeOrdersCache,
          ));
          return; // STOP HERE
        }
      }

      final profile = await _repo.getStoreProfile(storeName);
      final menu = initialMenu ?? profile?.savedMenu ?? [];
      final initialMembers = profile?.savedMembers ?? [];

      if (profile == null) {
        await _repo.saveStoreProfile(StoreProfileModel(id: finalRestaurantId, name: storeName, savedMenu: menu));
        await _refreshCaches();
      }

      final order = GroupOrderModel(
        id: apiOrderId?.toString() ?? _uuid.v4(),
        restaurantId: finalRestaurantId?.toString(),
        storeName: storeName,
        storeMenu: menu,
        members: initialMembers,
      );

      await _repo.createOrder(order);
      await _prefs.setString('current_order_id', order.id);
      
      emit(GroupOrderLoaded(
        order,
        recentStores: _recentStoresCache,
        storeProfiles: _storeProfilesCache,
        activeOrders: _activeOrdersCache,
        isNewOrder: navigate,
      ));
      
      _startOrderStreaming(order.id);
    } catch (e) {
      emit(GroupOrderError(
        "فشل العملية: ${_getErrorMessage(e)}",
        recentStores: _recentStoresCache,
        storeProfiles: _storeProfilesCache,
        activeOrders: _activeOrdersCache,
      ));
    }
  }

  // ── Store Profile Management ──

  Future<void> deleteStore(String storeName) async {
    await _repo.deleteStore(storeName);
    await _refreshCaches();
    emit(GroupOrderInitial(
      recentStores: _recentStoresCache,
      storeProfiles: _storeProfilesCache,
    ));
  }

  Future<void> updateStoreImage(String storeName, File image) async {
    final profile = await _repo.getStoreProfile(storeName) ?? StoreProfileModel(name: storeName);
    await _repo.saveStoreProfile(profile.copyWith(imagePath: image.path));
    await _refreshCaches();
    if (state is GroupOrderLoaded) {
      emit((state as GroupOrderLoaded).copyWith(storeProfiles: _storeProfilesCache));
    }
  }

  Future<void> updateStoreMenuImage(String storeName, File image) async {
    final profile = await _repo.getStoreProfile(storeName) ?? StoreProfileModel(name: storeName);
    await _repo.saveStoreProfile(profile.copyWith(menuImagePath: image.path));
    await _refreshCaches();
    if (state is GroupOrderLoaded) {
      emit((state as GroupOrderLoaded).copyWith(storeProfiles: _storeProfilesCache));
    }
  }

  // ── Menu Management ──

  Future<void> addMenuItem(String name, double price) async {
    if (state is GroupOrderLoaded) {
      final order = (state as GroupOrderLoaded).order;
      final newItem = MenuItemModel(id: _uuid.v4(), name: name, price: price);
      
      print("➕ Attempting to add menu item. Restaurant ID: ${order.restaurantId}");
      
      try {
        final intRestaurantId = int.tryParse(order.restaurantId ?? '');
        if (intRestaurantId != null) {
          print("📡 Calling API to add menu item. Including restaurant_id $intRestaurantId");
          await _repo.addMenu({
            'restaurant_id': intRestaurantId,
            'menu_category_id': 1,
            'name': name,
            'description': 'بدون وصف',
            'price': price,
            'status': true,
            'sort': 1,
          });
          Fluttertoast.showToast(msg: "تم إضافة الوجبة للسيرفر بنجاح ✅");
        } else {
          print("⚠️ Skipping API call: restaurantId is null or invalid");
        }
      } catch (e) {
        print("❌ Failed to add menu item to API: $e");
      }

      _markManualUpdate();
      final updatedMenu = List<MenuItemModel>.from(order.storeMenu)..add(newItem);
      
      await _repo.updateOrderMenu(order.id, updatedMenu.map((e) => e.toJson()).toList());
      
      final profile = (await _repo.getStoreProfile(order.storeName) ?? StoreProfileModel(name: order.storeName))
          .copyWith(savedMenu: updatedMenu);
      await _repo.saveStoreProfile(profile);
      await _refreshCaches();
    }
  }

  Future<void> addMenuItems(List<Map<String, dynamic>> items) async {
    if (state is GroupOrderLoaded) {
      final order = (state as GroupOrderLoaded).order;
      final List<MenuItemModel> newItems = items.map((item) => MenuItemModel(
        id: _uuid.v4(), 
        name: item['name'] as String, 
        price: (item['price'] as num).toDouble()
      )).toList();
      
      final updatedMenu = List<MenuItemModel>.from(order.storeMenu)..addAll(newItems);
      await _repo.updateOrderMenu(order.id, updatedMenu.map((e) => e.toJson()).toList());
      
      final profile = (await _repo.getStoreProfile(order.storeName) ?? StoreProfileModel(name: order.storeName))
          .copyWith(savedMenu: updatedMenu);
      await _repo.saveStoreProfile(profile);
      await _refreshCaches();
    }
  }

  Future<void> updateMenuItem(String itemId, String newName, double newPrice) async {
    if (state is GroupOrderLoaded) {
      final order = (state as GroupOrderLoaded).order;
      
      _markManualUpdate();
      // API Sync: Try to update on server if ID is numeric
      final intItemId = int.tryParse(itemId);
      final intRestaurantId = int.tryParse(order.restaurantId ?? '');
      
      if (intItemId != null && intRestaurantId != null) {
        try {
          await _repo.updateMenu(intItemId, {
            'restaurant_id': intRestaurantId,
            'name': newName,
            'price': newPrice,
            'description': 'تم التحديث',
            'status': true,
          });
          Fluttertoast.showToast(msg: "تم تحديث الوجبة بنجاح ✅");
        } catch (e) {
          print("❌ API Error updating menu item: $e");
        }
      }

      final updatedMenu = order.storeMenu.map((item) => item.id == itemId ? item.copyWith(name: newName, price: newPrice) : item).toList();
      await _repo.updateOrderMenu(order.id, updatedMenu.map((e) => e.toJson()).toList());
      
      for (var member in order.members) {
        if (member.orderedItems.any((i) => i.id == itemId)) {
          final updatedItems = member.orderedItems.map((i) => i.id == itemId ? i.copyWith(name: newName, price: newPrice) : i).toList();
          await _repo.updateMember(member.id, {'ordered_items': updatedItems.map((e) => e.toJson()).toList()});
        }
      }

      final profile = (await _repo.getStoreProfile(order.storeName) ?? StoreProfileModel(name: order.storeName))
          .copyWith(savedMenu: updatedMenu);
      await _repo.saveStoreProfile(profile);
      await _refreshCaches();
    }
  }

  Future<void> removeMenuItem(String itemId) async {
    if (state is GroupOrderLoaded) {
      final order = (state as GroupOrderLoaded).order;

      _markManualUpdate();
      // API Sync: Try to delete from server if ID is numeric
      final intItemId = int.tryParse(itemId);

      if (intItemId != null) {
        try {
          await _repo.deleteMenu(intItemId);
          Fluttertoast.showToast(msg: "تم حذف الوجبة من السيرفر ✅");
        } catch (e) {
          print("❌ API Error deleting menu item: $e");
        }
      }

      final updatedMenu = order.storeMenu.where((i) => i.id != itemId).toList();
      await _repo.updateOrderMenu(order.id, updatedMenu.map((e) => e.toJson()).toList());
      
      for (var member in order.members) {
        if (member.orderedItems.any((i) => i.id == itemId)) {
          final updatedItems = member.orderedItems.where((i) => i.id != itemId).toList();
          await _repo.updateMember(member.id, {'ordered_items': updatedItems.map((e) => e.toJson()).toList()});
        }
      }

      final profile = (await _repo.getStoreProfile(order.storeName) ?? StoreProfileModel(name: order.storeName))
          .copyWith(savedMenu: updatedMenu);
      await _repo.saveStoreProfile(profile);
      await _refreshCaches();
    }
  }

  // ── Member Management ──

  Future<void> addMember(String name) async {
    if (state is GroupOrderLoaded) {
      final order = (state as GroupOrderLoaded).order;
      final newMember = GroupMemberModel(id: _uuid.v4(), name: name);
      
      // Optimistic UI Update
      final updatedMembers = List<GroupMemberModel>.from(order.members)..add(newMember);
      emit((state as GroupOrderLoaded).copyWith(order: order.copyWith(members: updatedMembers)));
      
      try {
        // Backend Sync
        await _repo.addMember(order.id, newMember);
        
        // PERSISTENCE: Save to global contacts table so they never disappear
        await _repo.saveContact(newMember);

        // Sync to store profile for restaurant-specific suggestions
        final profile = await _repo.getStoreProfile(order.storeName);
        if (profile != null) {
          final savedMembers = List<GroupMemberModel>.from(profile.savedMembers);
          if (!savedMembers.any((m) => m.name == name)) {
            savedMembers.add(newMember);
            await _repo.saveStoreProfile(profile.copyWith(savedMembers: savedMembers));
          }
        }
        await _refreshCaches();
        print("✅ Member $name saved successfully to DB and Contacts");
      } catch (e) {
        print("❌ Failed to save member to DB: $e");
        // We could revert optimistic update here if needed
        emit(GroupOrderError(
          "تعذر حفظ الشخص في قاعدة البيانات: ${_getErrorMessage(e)}",
          recentStores: _recentStoresCache,
          storeProfiles: _storeProfilesCache,
          activeOrders: _activeOrdersCache,
        ));
      }
    }
  }
  Future<void> assignItemToMember(String memberId, MenuItemModel item) async {
    _markManualUpdate();
    if (state is GroupOrderLoaded) {
      final order = (state as GroupOrderLoaded).order;
      // Optimistic UI Update
      List<GroupMemberModel> updatedMembers = List<GroupMemberModel>.from(order.members);
      int memberIndex = updatedMembers.indexWhere((m) => m.id == memberId);
      if (memberIndex >= 0) {
        List<MenuItemModel> memberItems = List<MenuItemModel>.from(updatedMembers[memberIndex].orderedItems);
        int itemIndex = memberItems.indexWhere((i) => i.id == item.id || i.name == item.name);
        
        if (itemIndex >= 0) {
          memberItems[itemIndex] = memberItems[itemIndex].copyWith(quantity: memberItems[itemIndex].quantity + 1);
        } else {
          memberItems.add(item.copyWith(quantity: 1));
        }
        
        updatedMembers[memberIndex] = updatedMembers[memberIndex].copyWith(orderedItems: memberItems);
        final updatedOrder = order.copyWith(members: updatedMembers);
        emit((state as GroupOrderLoaded).copyWith(order: updatedOrder));

        // Backend Sync inside the check
        final member = updatedMembers[memberIndex];
        
        // REAL API SYNC: If order ID is numeric, sync with backend
        final intOrderId = int.tryParse(order.id);
        final intItemId = int.tryParse(item.id);
        if (intOrderId != null && intItemId != null) {
          try {
            await _repo.addItemToOrder(intOrderId, intItemId, 1); // Increment by 1
          } catch (e) {
            print("❌ API Error adding item: $e");
          }
        }

        await _repo.updateMember(memberId, {'ordered_items': member.orderedItems.map((e) => e.toJson()).toList()});
      }
    }
  }

  Future<void> updateMemberItemQuantity(String memberId, String itemId, int newQuantity) async {
    _markManualUpdate();
    if (state is GroupOrderLoaded) {
      final order = (state as GroupOrderLoaded).order;
      
      // Optimistic UI Update
      List<GroupMemberModel> updatedMembers = List<GroupMemberModel>.from(order.members);
      int memberIndex = updatedMembers.indexWhere((m) => m.id == memberId);
      if (memberIndex >= 0) {
        List<MenuItemModel> memberItems = List<MenuItemModel>.from(updatedMembers[memberIndex].orderedItems);
        int itemIndex = memberItems.indexWhere((i) => i.id == itemId || i.name == itemId);
        
        if (itemIndex >= 0) {
          final targetItem = memberItems[itemIndex];
          if (newQuantity <= 0) {
            memberItems.removeAt(itemIndex);
          } else {
            memberItems[itemIndex] = targetItem.copyWith(quantity: newQuantity);
          }
          
          updatedMembers[memberIndex] = updatedMembers[memberIndex].copyWith(orderedItems: memberItems);
          emit((state as GroupOrderLoaded).copyWith(order: order.copyWith(members: updatedMembers)));
          
          _markManualUpdate();
          // Backend Sync
          final intOrderId = int.tryParse(order.id);
          int? resolvedProductId = int.tryParse(itemId);
          
          final itemName = targetItem.name;
          final menuItem = order.storeMenu.firstWhere(
            (mi) => mi.name == itemName,
            orElse: () => const MenuItemModel(id: '', name: '', price: 0),
          );
          
          if (menuItem.id.isNotEmpty) {
            resolvedProductId = int.tryParse(menuItem.id);
          }

          if (intOrderId != null && resolvedProductId != null) {
            try {
              // Decide whether to use editOrderItem (increment/decrement) or updateOrderItem (direct set)
              final oldQuantity = targetItem.quantity;
              if (newQuantity == oldQuantity + 1) {
                await _repo.editOrderItem(intOrderId, resolvedProductId, "increment");
              } else if (newQuantity == oldQuantity - 1 && newQuantity >= 0) {
                await _repo.editOrderItem(intOrderId, resolvedProductId, "decrement");
              } else if (newQuantity <= 0) {
                await _repo.deleteOrderItem(intOrderId, resolvedProductId);
              } else {
                await _repo.updateOrderItem(intOrderId, resolvedProductId, newQuantity);
              }
            } catch (e) {
              print("❌ API Error updating quantity: $e");
            }
          }

          await _repo.updateMember(memberId, {'ordered_items': memberItems.map((e) => e.toJson()).toList()});
        }
      }
    }
  }

  Future<void> removeMemberItem(String memberId, int itemIndex) async {
    if (state is GroupOrderLoaded) {
      final order = (state as GroupOrderLoaded).order;
      final member = order.members.firstWhere((m) => m.id == memberId);
      final updatedItems = List<MenuItemModel>.from(member.orderedItems)..removeAt(itemIndex);
      await _repo.updateMember(memberId, {'ordered_items': updatedItems.map((e) => e.toJson()).toList()});
    }
  }

  Future<void> deleteMember(String memberId) async {
    await _repo.deleteMember(memberId);
  }

  // ── Summary Generation ──

  String generateSummaryText() {
    if (state is! GroupOrderLoaded) return "";
    final order = (state as GroupOrderLoaded).order;
    
    StringBuffer buffer = StringBuffer();
    buffer.writeln("🧾 ملخص طلب: ${order.storeName}");
    buffer.writeln("----------------------------");
    
    for (var member in order.members) {
      if (member.orderedItems.isNotEmpty) {
        buffer.writeln("👤 ${member.name}:");
        for (var item in member.orderedItems) {
          buffer.writeln("   - ${item.name} (${item.quantity}x) = ${item.price * item.quantity} ر.س");
        }
        buffer.writeln("   💰 الإجمالي: ${member.totalDue} ر.س");
        buffer.writeln("");
      }
    }
    
    buffer.writeln("----------------------------");
    buffer.writeln("💵 الإجمالي النهائي: ${order.totalOrderCost} ر.س");
    return buffer.toString();
  }

  String _getErrorMessage(dynamic e) {
    if (e is DioException) {
      if (e.response?.data is Map && e.response?.data['message'] != null) {
        return e.response?.data['message'];
      }
      return e.message ?? "حدث خطأ غير متوقع";
    }
    return e.toString();
  }

  @override
  Future<void> close() {
    _orderSub?.cancel();
    _pollingTimer?.cancel();
    return super.close();
  }
}
