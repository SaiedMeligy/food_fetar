import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../auth/logic/auth_cubit.dart';
import '../../../group_order/logic/group_order_cubit.dart';
import '../../../group_order/logic/group_order_state.dart';
import '../../../group_order/ui/views/members_management_view.dart';

class ProfileView extends StatelessWidget {
  const ProfileView({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // Refresh orders list when entering profile
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<GroupOrderCubit>().fetchActiveOrders();
    });
    
    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text('الملف الشخصي', style: TextStyle(fontFamily: 'Rubik', color: Colors.white, fontWeight: FontWeight.bold)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: BlocBuilder<AuthCubit, AuthState>(
        builder: (context, state) {
          String name = 'مستخدم';
          String phone = '';

          if (state is Authenticated) {
            name = state.name;
            phone = state.phone;
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                // Avatar
                Center(
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFFFF6D00), Color(0xFFFFAB40)],
                      ),
                    ),
                    child: Center(
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : 'U',
                        style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(name, style: const TextStyle(fontFamily: 'Rubik', fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                Text(phone, style: const TextStyle(fontFamily: 'Rubik', fontSize: 16, color: Colors.grey)),
                
                const SizedBox(height: 32),
                
                // History Section
                Row(
                  children: [
                    const Icon(Icons.history_rounded, color: Color(0xFFFF6D00), size: 20),
                    const SizedBox(width: 8),
                    const Text('سجل الطلبات', style: TextStyle(fontFamily: 'Rubik', fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
                const SizedBox(height: 16),
                
                BlocBuilder<GroupOrderCubit, GroupOrderState>(
                  builder: (context, goState) {
                    final orders = (goState is GroupOrderLoaded) ? goState.activeOrders : 
                                   (goState is GroupOrderInitial) ? goState.activeOrders : 
                                   (goState is GroupOrderLoading) ? goState.activeOrders : [];
                                   
                    if (orders.isEmpty) {
                      return Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Center(
                          child: Text('لا توجد طلبات سابقة', style: TextStyle(fontFamily: 'Rubik', color: Colors.grey)),
                        ),
                      );
                    }
                    
                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: orders.length,
                      itemBuilder: (context, index) {
                        final order = orders[index];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: ListTile(
                            onTap: () {
                              context.read<GroupOrderCubit>().loadOrder(existingOrder: order);
                              Navigator.push(context, MaterialPageRoute(builder: (_) => MembersManagementView()));
                            },
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF6D00).withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.shopping_bag_outlined, color: Color(0xFFFF6D00), size: 20),
                            ),
                            title: Text(order.storeName, style: const TextStyle(fontFamily: 'Rubik', color: Colors.white, fontWeight: FontWeight.bold)),
                            subtitle: Text('${order.members.length} مشاركين', style: const TextStyle(fontFamily: 'Rubik', color: Colors.grey, fontSize: 12)),
                            trailing: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white24, size: 14),
                          ),
                        );
                      },
                    );
                  },
                ),
                
                const SizedBox(height: 40),
                
                // Logout
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      context.read<AuthCubit>().logout();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent.withOpacity(0.1),
                      foregroundColor: Colors.redAccent,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('تسجيل الخروج', style: TextStyle(fontFamily: 'Rubik', fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
