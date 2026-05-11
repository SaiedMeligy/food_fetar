import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/models/group_order_model.dart';
import '../../data/models/store_profile_model.dart';
import '../../data/models/menu_item_model.dart';
import '../../logic/group_order_cubit.dart';
import '../../logic/group_order_state.dart';
import 'create_group_order_view.dart';
import 'members_management_view.dart';
import 'package:quickalert/quickalert.dart';
import '../../../profile/ui/views/profile_view.dart';

class GroupOrderDashboard extends StatelessWidget {
  const GroupOrderDashboard({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E),
      body: BlocListener<GroupOrderCubit, GroupOrderState>(
        listener: (context, state) {
          if (state is GroupOrderLoaded && state.isNewOrder) {
            Navigator.push(context, MaterialPageRoute(builder: (_) => MembersManagementView()));
          }
        },
        child: BlocBuilder<GroupOrderCubit, GroupOrderState>(
          builder: (context, state) {
            GroupOrderModel? activeOrder;
            List<StoreProfileModel> recentStores = [];
            Map<String, StoreProfileModel> storeProfiles = {};
            bool isLoading = state is GroupOrderLoading;
            List<GroupOrderModel> activeOrdersList = [];
            
            if (state is GroupOrderLoaded) {
              activeOrder = state.order;
              recentStores = state.recentStores;
              storeProfiles = state.storeProfiles;
              activeOrdersList = state.activeOrders;
            } else if (state is GroupOrderLoading) {
              recentStores = state.recentStores;
              storeProfiles = state.storeProfiles;
              activeOrdersList = state.activeOrders;
            } else if (state is GroupOrderInitial) {
              recentStores = state.recentStores;
              storeProfiles = state.storeProfiles;
              activeOrdersList = state.activeOrders;
            } else if (state is GroupOrderError) {
              recentStores = state.recentStores;
              storeProfiles = state.storeProfiles;
              activeOrdersList = state.activeOrders;
            }

            return Stack(
              children: [
                RefreshIndicator(
                  onRefresh: () async {
                    await context.read<GroupOrderCubit>().init();
                  },
                  color: const Color(0xFFFF6D00),
                  backgroundColor: const Color(0xFF2A2A2A),
                  child: CustomScrollView(
                    physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                    slivers: [
                      _buildAppBar(context, activeOrder),
                      if (activeOrder != null) _buildActiveOrderCard(context, activeOrder),

                      _buildSectionTitle('المطاعم الأخيرة'),
                      _buildRecentStoresGrid(context, recentStores, storeProfiles),
                      const SliverToBoxAdapter(child: SizedBox(height: 100)),
                    ],
                  ),
                ),
                
                // Subtle Loading Overlay (Not full screen refresh)
                if (isLoading)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: SafeArea(
                      child: LinearProgressIndicator(
                        backgroundColor: Colors.transparent,
                        valueColor: AlwaysStoppedAnimation<Color>(const Color(0xFFFF6D00).withOpacity(0.8)),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateGroupOrderView()));
        },
        backgroundColor: const Color(0xFFFF6D00),
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text('طلب جديد', style: TextStyle(fontFamily: 'Rubik', color: Colors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, GroupOrderModel? activeOrder) {
    return SliverAppBar(
      expandedHeight: 120,
      floating: true,
      backgroundColor: const Color(0xFF1E1E1E),
      elevation: 0,
      actions: [
        Padding(
          padding: const EdgeInsets.only(left: 16),
          child: IconButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileView())),
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.person_rounded, color: Colors.white, size: 20),
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        centerTitle: false,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('أهلاً بك 👋', style: TextStyle(fontFamily: 'Rubik', fontSize: 14, color: Colors.grey)),
            Text(activeOrder != null ? 'طلبك الحالي جارٍ' : 'اطلب مع أصحابك', 
              style: const TextStyle(fontFamily: 'Rubik', fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveOrderCard(BuildContext context, GroupOrderModel order) {
    return SliverToBoxAdapter(
      child: GestureDetector(
        onTap: () async {
          final cubit = context.read<GroupOrderCubit>();
          await cubit.loadOrder(existingOrder: order);
          if (context.mounted) {
            Navigator.push(context, MaterialPageRoute(builder: (_) => const MembersManagementView()));
          }
        },
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFF6D00), Color(0xFFFFAB40)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(color: const Color(0xFFFF6D00).withOpacity(0.3), blurRadius: 15, offset: const Offset(0, 8)),
            ]
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.restaurant_rounded, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(order.storeName, style: const TextStyle(fontFamily: 'Rubik', fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text('${order.members.length} أشخاص • ${order.totalItemsCount} طلبات', 
                      style: TextStyle(fontFamily: 'Rubik', fontSize: 14, color: Colors.white.withOpacity(0.9))),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActiveOrdersList(BuildContext context, List<GroupOrderModel> orders) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final order = orders[index];
          return GestureDetector(
            onTap: () {
              final cubit = context.read<GroupOrderCubit>();
              cubit.loadOrder(existingOrder: order);
              Navigator.push(context, MaterialPageRoute(builder: (_) => MembersManagementView()));
            },
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A2A),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.05)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6D00).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.group_rounded, color: Color(0xFFFF6D00), size: 24),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('طلب من ${order.storeName}', 
                          style: const TextStyle(fontFamily: 'Rubik', fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                        const SizedBox(height: 4),
                        Text('${order.members.length} أشخاص يشاركون في هذا الطلب', 
                          style: TextStyle(fontFamily: 'Rubik', fontSize: 12, color: Colors.white.withOpacity(0.6))),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white54, size: 16),
                ],
              ),
            ),
          );
        },
        childCount: orders.length,
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Text(title, style: const TextStyle(fontFamily: 'Rubik', fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
      ),
    );
  }

  Widget _buildRecentStoresGrid(BuildContext context, List<StoreProfileModel> stores, Map<String, StoreProfileModel> profiles) {
    if (stores.isEmpty) {
      return SliverToBoxAdapter(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(40.0),
            child: Column(
              children: [
                Icon(Icons.storefront_rounded, size: 64, color: Colors.white.withOpacity(0.1)),
                const SizedBox(height: 16),
                const Text('لا توجد مطاعم سابقة', style: TextStyle(fontFamily: 'Rubik', color: Colors.grey)),
              ],
            ),
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 0.85,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final profile = stores[index];
            final storeName = profile.name;
            return _StoreCard(storeName: storeName, profile: profile);
          },
          childCount: stores.length,
        ),
      ),
    );
  }
}

class _StoreCard extends StatelessWidget {
  final String storeName;
  final StoreProfileModel? profile;

  const _StoreCard({required this.storeName, this.profile});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final cubit = context.read<GroupOrderCubit>();
        cubit.setLoading();
        
        try {
          List<MenuItemModel> menu = [];
          if (profile?.id != null) {
            menu = await cubit.getRestaurantMenu(profile!.id!);
          }
          
          await cubit.createNewOrder(
            storeName,
            restaurantId: profile?.id,
            initialMenu: menu,
          );
        } catch (e) {
          cubit.resetToInitial();
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
          }
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF2A2A2A),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withOpacity(0.05)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF333333),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  image: profile?.imagePath != null
                      ? DecorationImage(image: FileImage(profile!.imageFile!), fit: BoxFit.cover)
                      : null,
                ),
                child: profile?.imagePath == null
                    ? Center(child: Icon(Icons.restaurant_rounded, color: Colors.white.withOpacity(0.1), size: 40))
                    : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(storeName, 
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.bold, color: Colors.white)),
                  const SizedBox(height: 4),
                  Text('${profile?.savedMenu.length ?? 0} أصناف', 
                    style: const TextStyle(fontFamily: 'Rubik', fontSize: 12, color: Colors.grey)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
