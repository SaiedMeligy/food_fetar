import 'package:equatable/equatable.dart';
import '../data/models/group_order_model.dart';
import '../data/models/store_profile_model.dart';

abstract class GroupOrderState extends Equatable {
  const GroupOrderState();

  @override
  List<Object?> get props => [];
}

class GroupOrderInitial extends GroupOrderState {
  final List<StoreProfileModel> recentStores;
  final Map<String, StoreProfileModel> storeProfiles;
  final List<GroupOrderModel> activeOrders;
  
  const GroupOrderInitial({
    this.recentStores = const [], 
    this.storeProfiles = const {},
    this.activeOrders = const [],
  });

  @override
  List<Object?> get props => [recentStores, storeProfiles, activeOrders];
}

class GroupOrderLoading extends GroupOrderState {
  final List<StoreProfileModel> recentStores;
  final Map<String, StoreProfileModel> storeProfiles;
  final List<GroupOrderModel> activeOrders;

  const GroupOrderLoading({
    this.recentStores = const [],
    this.storeProfiles = const {},
    this.activeOrders = const [],
  });

  @override
  List<Object?> get props => [recentStores, storeProfiles, activeOrders];
}

class GroupOrderLoaded extends GroupOrderState {
  final GroupOrderModel order;
  final List<StoreProfileModel> recentStores;
  final Map<String, StoreProfileModel> storeProfiles;
  final List<GroupOrderModel> activeOrders;
  final bool isNewOrder;
  final bool isRefreshing;

  const GroupOrderLoaded(
    this.order, {
    this.recentStores = const [],
    this.storeProfiles = const {},
    this.activeOrders = const [],
    this.isNewOrder = false,
    this.isRefreshing = false,
  });

  GroupOrderLoaded copyWith({
    GroupOrderModel? order,
    List<StoreProfileModel>? recentStores,
    Map<String, StoreProfileModel>? storeProfiles,
    List<GroupOrderModel>? activeOrders,
    bool? isNewOrder,
    bool? isRefreshing,
  }) {
    return GroupOrderLoaded(
      order ?? this.order,
      recentStores: recentStores ?? this.recentStores,
      storeProfiles: storeProfiles ?? this.storeProfiles,
      activeOrders: activeOrders ?? this.activeOrders,
      isNewOrder: isNewOrder ?? this.isNewOrder,
      isRefreshing: isRefreshing ?? this.isRefreshing,
    );
  }

  @override
  List<Object?> get props => [order, recentStores, storeProfiles, activeOrders, isNewOrder, isRefreshing];
}

class GroupOrderError extends GroupOrderState {
  final String message;
  final GroupOrderModel? order;
  final List<StoreProfileModel> recentStores;
  final Map<String, StoreProfileModel> storeProfiles;
  final List<GroupOrderModel> activeOrders;

  const GroupOrderError(
    this.message, {
    this.order,
    this.recentStores = const [],
    this.storeProfiles = const {},
    this.activeOrders = const [],
  });

  @override
  List<Object?> get props => [message, order, recentStores, storeProfiles, activeOrders];
}
