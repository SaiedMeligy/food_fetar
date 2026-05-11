import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:animate_do/animate_do.dart';
import '../../../auth/logic/auth_cubit.dart';
import '../../data/models/group_member_model.dart';
import '../../data/models/group_order_model.dart';
import '../../data/models/menu_item_model.dart';
import '../../logic/group_order_cubit.dart';
import '../../logic/group_order_state.dart';
import 'package:quickalert/quickalert.dart';
import 'order_summary_view.dart';

class MembersManagementView extends StatefulWidget {
  const MembersManagementView({Key? key}) : super(key: key);

  @override
  State<MembersManagementView> createState() => _MembersManagementViewState();
}

class _MembersManagementViewState extends State<MembersManagementView> {
  String? _selectedMemberId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      body: BlocListener<GroupOrderCubit, GroupOrderState>(
        listener: (context, state) {
          if (state is GroupOrderError) {
            QuickAlert.show(
              context: context,
              type: QuickAlertType.error,
              title: 'خطأ',
              text: state.message,
              confirmBtnText: 'موافق',
              confirmBtnColor: Colors.redAccent,
              backgroundColor: const Color(0xFF2A2A2A),
              titleColor: Colors.white,
              textColor: Colors.white70,
            );
          }
        },
        child: BlocBuilder<GroupOrderCubit, GroupOrderState>(
          builder: (context, state) {
          if (state is GroupOrderError && (state.order == null)) {
            return _buildErrorState(state.message);
          }
          if (state is! GroupOrderLoaded && state is! GroupOrderError && state is! GroupOrderLoading) {
             return const Center(child: CircularProgressIndicator(color: Color(0xFFFF6D00)));
          }

          final order = state is GroupOrderLoaded 
              ? state.order 
              : (state as dynamic).order; // Fallback to cache in state
          
          if (order == null) {
             return const Center(child: CircularProgressIndicator(color: Color(0xFFFF6D00)));
          }
          final storeProfile = (state as dynamic).storeProfiles[order.storeName];
          
          // Auto-select current logged-in user if none selected
          if (_selectedMemberId == null && order.members.isNotEmpty) {
            final authState = context.read<AuthCubit>().state;
            if (authState is Authenticated) {
              final me = order.members.indexWhere((m) => m.name == authState.name || m.phoneNumber == authState.phone);
              if (me != -1) {
                _selectedMemberId = order.members[me].id;
              } else {
                _selectedMemberId = order.members.first.id;
              }
            } else {
              _selectedMemberId = order.members.first.id;
            }
          }

          return RefreshIndicator(
            onRefresh: () async {
              await context.read<GroupOrderCubit>().refreshOrderDetails();
            },
            color: const Color(0xFFFF6D00),
            backgroundColor: const Color(0xFF2A2A2A),
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              slivers: [
                // ── MODERN HEADER ──
                _buildModernHeader(context, order, storeProfile, state is GroupOrderLoaded ? state.isRefreshing : false),

                if (state is GroupOrderLoaded && state.isRefreshing)
                  const SliverToBoxAdapter(
                    child: LinearProgressIndicator(
                      backgroundColor: Colors.transparent,
                      color: Color(0xFFFF6D00),
                      minHeight: 2,
                    ),
                  ),

                // ── MEMBERS ROW (LIVE) ──
                _buildMembersSection(context, order),

                // ── SELECTED MEMBER'S CART (LIVE QUANTITY) ──
                _buildMemberCartSection(context, order),

                // ── MENU BENTO GRID ──
                _buildMenuSection(context, order),

                const SliverToBoxAdapter(child: SizedBox(height: 120)),
              ],
            ),
          );
          },
        ),
      ),
      bottomNavigationBar: _buildBottomSummary(context),
    );
  }

  Widget _buildModernHeader(BuildContext context, dynamic order, dynamic profile, bool isRefreshing) {
    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      backgroundColor: const Color(0xFF121212),
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.qr_code_2_rounded, color: Color(0xFFFF6D00), size: 28),
          onPressed: () => _showShareSheet(context, order.id, order.storeName),
        ),
        const SizedBox(width: 8),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            if (profile?.imagePath != null)
              Image.file(File(profile!.imagePath!), fit: BoxFit.cover)
            else
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF2A2A2A), Color(0xFF121212)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: const Icon(Icons.restaurant_rounded, size: 80, color: Colors.white10),
              ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, const Color(0xFF121212).withOpacity(0.9)],
                ),
              ),
            ),
            Positioned(
              bottom: 20,
              right: 20,
              left: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(order.storeName, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.white, fontFamily: 'Rubik')),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: const Color(0xFFFF6D00).withOpacity(0.2), borderRadius: BorderRadius.circular(8)),
                        child: Text('${order.members.length} مشارك', style: const TextStyle(color: Color(0xFFFF6D00), fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 10),
                      Text('رقم الطلب: #${order.id.length > 5 ? order.id.substring(0, 5) : order.id}', style: const TextStyle(color: Colors.white38, fontSize: 12)),
                      if (isRefreshing) ...[
                        const SizedBox(width: 12),
                        const SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFFF6D00)),
                        ),
                        const SizedBox(width: 6),
                        const Text('جاري المزامنة...', style: TextStyle(color: Color(0xFFFF6D00), fontSize: 10, fontWeight: FontWeight.bold)),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMembersSection(BuildContext context, dynamic order) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text('من يطلب الآن؟', style: GoogleFonts.rubik(color: Colors.white70, fontWeight: FontWeight.bold, fontSize: 16)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 100,
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 15),
                scrollDirection: Axis.horizontal,
                itemCount: order.members.length + 1,
                itemBuilder: (context, index) {
                  if (index == order.members.length) {
                    return SizedBox();
                    // return _buildAddMemberButton(context);
                  }
                  final member = order.members[index];
                  final isSelected = _selectedMemberId == member.id;
                  final authState = context.read<AuthCubit>().state;
                  final bool isMe = (authState is Authenticated) && 
                                    (member.name == authState.name || member.phoneNumber == authState.phone);
                        
                  return GestureDetector(
                    onTap: () => setState(() => _selectedMemberId = member.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 85,
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: isSelected ? const Color(0xFFFF6D00).withOpacity(0.1) : Colors.transparent,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: isSelected ? const Color(0xFFFF6D00) : Colors.transparent),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircleAvatar(
                            radius: 25,
                            backgroundColor: isSelected ? const Color(0xFFFF6D00) : const Color(0xFF2A2A2A),
                            child: Text(
                              member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              isMe ? "أنا" : member.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isSelected ? Colors.white : Colors.white60,
                                fontSize: 11,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                fontFamily: 'Rubik'
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMemberCartSection(BuildContext context, dynamic order) {
    if (_selectedMemberId == null) return const SliverToBoxAdapter(child: SizedBox.shrink());
    
    final member = order.members.any((m) => m.id == _selectedMemberId) 
        ? order.members.firstWhere((m) => m.id == _selectedMemberId) 
        : null;
    if (member == null || member.orderedItems.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Text('لم يطلب شيئاً بعد..', style: TextStyle(color: Colors.white24, fontSize: 14)),
        ),
      );
    }

    return SliverToBoxAdapter(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFF6D00).withOpacity(0.05),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFFF6D00).withOpacity(0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('طلبات ${member.name}', style: const TextStyle(color: Color(0xFFFF6D00), fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ...member.orderedItems.map((item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(child: Text(item.name, style: const TextStyle(color: Colors.white))),
                  Text('${item.price} ر.س', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                  const SizedBox(width: 12),
                  _buildQuantityControls(context, member.id, item),
                ],
              ),
            )).toList(),
          ],
        ),
      ),
    );
  }

  Widget _buildQuantityControls(BuildContext context, String memberId, MenuItemModel item) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () => context.read<GroupOrderCubit>().updateMemberItemQuantity(memberId, item.id, item.quantity - 1),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), shape: BoxShape.circle),
            child: const Icon(Icons.remove_rounded, color: Colors.white, size: 16),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text('${item.quantity}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ),
        GestureDetector(
          onTap: () => context.read<GroupOrderCubit>().updateMemberItemQuantity(memberId, item.id, item.quantity + 1),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: const Color(0xFFFF6D00), shape: BoxShape.circle),
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 16),
          ),
        ),
      ],
    );
  }

  Widget _buildMenuSection(BuildContext context, dynamic order) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 0.9,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            if (index == order.storeMenu.length) return _buildAddMenuItemButton(context);
            
            final item = order.storeMenu[index];
            return _buildMenuCard(context, item, order);
          },
          childCount: order.storeMenu.length + 1,
        ),
      ),
    );
  }

  Widget _buildMenuCard(BuildContext context, MenuItemModel item, GroupOrderModel order) {
    final memberItems = _selectedMemberId != null 
      ? order.members.firstWhere((m) => m.id == _selectedMemberId, orElse: () => GroupMemberModel(id: '', name: '')).orderedItems
      : <MenuItemModel>[];
    final itemInCart = memberItems.firstWhere((i) => i.id == item.id, orElse: () => MenuItemModel(id: '', name: '', price: 0));
    final hasItem = itemInCart.id.isNotEmpty;

    return GestureDetector(
      onLongPress: () => _showEditItemDialog(context, item),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: hasItem ? const Color(0xFFFF6D00) : Colors.white.withOpacity(0.05),
            width: hasItem ? 2 : 1,
          ),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2A2A2A),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                    ),
                    child: const Icon(Icons.fastfood_rounded, color: Colors.white10, size: 40),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.rubik(color: Colors.white, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text('${item.price} ر.س', 
                              style: GoogleFonts.rubik(color: const Color(0xFFFF6D00), fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          _buildAddButton(context, item, itemInCart),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (hasItem)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6D00),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${itemInCart.quantity}x',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ),
            // Delete button for store menu item
            Positioned(
              top: 8,
              left: 8,
              child: GestureDetector(
                onTap: () {
                  QuickAlert.show(
                    context: context,
                    type: QuickAlertType.confirm,
                    title: 'حذف الوجبة',
                    text: 'هل أنت متأكد من حذف ${item.name} نهائياً؟',
                    confirmBtnText: 'حذف',
                    cancelBtnText: 'إلغاء',
                    confirmBtnColor: Colors.red,
                    onConfirmBtnTap: () {
                      context.read<GroupOrderCubit>().removeMenuItem(item.id);
                      Navigator.pop(context);
                    },
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.4),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.delete_outline_rounded, color: Colors.white70, size: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddButton(BuildContext context, MenuItemModel item, MenuItemModel? itemInCart) {
    final hasItem = itemInCart != null && itemInCart.id.isNotEmpty;

    if (hasItem) {
      // Use the original 'item' (from storeMenu) for ID, but 'itemInCart' for quantity
      return _buildQuantityControls(context, _selectedMemberId!, item.copyWith(quantity: itemInCart.quantity));
    }

    return InkWell(
      onTap: () async {
        if (_selectedMemberId != null) {
          context.read<GroupOrderCubit>().assignItemToMember(_selectedMemberId!, item);
        } else {
          // If no member selected and order has members, use first one
          final cubit = context.read<GroupOrderCubit>();
          final state = cubit.state;
          if (state is GroupOrderLoaded) {
            if (state.order.members.isNotEmpty) {
              _selectedMemberId = state.order.members.first.id;
              cubit.assignItemToMember(_selectedMemberId!, item);
              setState(() {});
            } else {
              // No members exist at all, create one from profile automatically
              final name = cubit.currentUserName ?? 'أنا';
              await cubit.addMember(name);
              final updatedState = cubit.state;
              if (updatedState is GroupOrderLoaded && updatedState.order.members.isNotEmpty) {
                _selectedMemberId = updatedState.order.members.first.id;
                cubit.assignItemToMember(_selectedMemberId!, item);
                setState(() {});
              }
            }
          }
        }
      },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: const BoxDecoration(color: Color(0xFFFF6D00), shape: BoxShape.circle),
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 18),
      ),
    );
  }

  Widget _buildBottomSummary(BuildContext context) {
    return BlocBuilder<GroupOrderCubit, GroupOrderState>(
      builder: (context, state) {
        if (state is! GroupOrderLoaded) return const SizedBox.shrink();
        final order = state.order;
        
        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.5), blurRadius: 40)],
          ),
          child: SafeArea(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('الإجمالي حتى الآن', style: TextStyle(color: Colors.white54, fontSize: 12)),
                      Text('${order.totalOrderCost.toStringAsFixed(1)} ر.س', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OrderSummaryView())),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6D00),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text('عرض الفاتورة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── HELPER WIDGETS ──

  Widget _buildAddMemberButton(BuildContext context) {
    return GestureDetector(
      onTap: () => _showAddMemberDialog(context),
      child: Container(
        width: 80,
        margin: const EdgeInsets.symmetric(horizontal: 5),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF2A2A2A),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.1), style: BorderStyle.solid),
              ),
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Icon(Icons.person_add_rounded, color: Colors.white38),
              ),
            ),
            const SizedBox(height: 6),
            const Text('إضافة', style: TextStyle(color: Colors.white38, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _buildAddMenuItemButton(BuildContext context) {
    return GestureDetector(
      onTap: () => _showAddItemDialog(context),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withOpacity(0.1), style: BorderStyle.solid),
        ),
        child: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_circle_outline_rounded, color: Colors.white38, size: 32),
              SizedBox(height: 8),
              Text('أضف وجبة', style: TextStyle(color: Colors.white38)),
            ],
          ),
        ),
      ),
    );
  }

  // ── DIALOGS & SHEETS ──

  void _showShareSheet(BuildContext context, String orderId, String storeName) {
    final shareUrl = 'https://ckybeusswdkbbwelaftx.supabase.co/join?id=$orderId';
    
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 20),
            const Text('شارك الطلب مع أصدقائك', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold, fontFamily: 'Rubik')),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
              child: QrImageView(data: shareUrl, version: QrVersions.auto, size: 200.0),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Share.share('يالا اطلب معايا من $storeName!\nاستخدم اللينك ده عشان تنضم للطلب:\n$shareUrl');
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.share_rounded),
                    label: const Text('مشاركة الرابط'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6D00),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                IconButton(
                  onPressed: () {
                    // Copy to clipboard logic
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ الرابط!')));
                  },
                  icon: const Icon(Icons.copy_rounded, color: Colors.white70),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withOpacity(0.05),
                    padding: const EdgeInsets.all(16),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showAddMemberDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('إضافة شخص جديد', style: TextStyle(color: Colors.white, fontFamily: 'Rubik')),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'اسم الشخص',
            hintStyle: const TextStyle(color: Colors.white30),
            filled: true,
            fillColor: const Color(0xFF1E1E1E),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            onPressed: () {
              if (controller.text.isNotEmpty) {
                context.read<GroupOrderCubit>().addMember(controller.text.trim());
                Navigator.pop(ctx);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6D00)),
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  // (Keeping other methods like _showEditItemDialog, _showAddItemDialog and _buildErrorState same but with style updates)

  void _showEditItemDialog(BuildContext context, MenuItemModel item) {
    final nameController = TextEditingController(text: item.name);
    final priceController = TextEditingController(text: item.price.toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('تعديل الصنف', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController, 
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'الاسم', 
                labelStyle: TextStyle(color: Color(0xFFFF6D00)),
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white12)),
              )
            ),
            TextField(
              controller: priceController, 
              keyboardType: TextInputType.number, 
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'السعر', 
                labelStyle: TextStyle(color: Color(0xFFFF6D00)),
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white12)),
              )
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            onPressed: () async {
              final price = double.tryParse(priceController.text);
              if (nameController.text.isNotEmpty && price != null) {
                await context.read<GroupOrderCubit>().updateMenuItem(item.id, nameController.text.trim(), price);
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6D00)),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  void _showAddItemDialog(BuildContext context) {
    final nameController = TextEditingController();
    final priceController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('إضافة للمنيو', style: TextStyle(color: Colors.white)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController, 
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                hintText: 'اسم الوجبة', 
                hintStyle: TextStyle(color: Colors.white24),
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white12)),
              )
            ),
            TextField(
              controller: priceController, 
              keyboardType: TextInputType.number, 
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                hintText: 'السعر', 
                hintStyle: TextStyle(color: Colors.white24),
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white12)),
              )
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            onPressed: () async {
              final price = double.tryParse(priceController.text);
              if (nameController.text.isNotEmpty && price != null) {
                await context.read<GroupOrderCubit>().addMenuItem(nameController.text.trim(), price);
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6D00)),
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 60),
          const SizedBox(height: 16),
          Text(message, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 24),
          ElevatedButton(onPressed: () => context.read<GroupOrderCubit>().loadOrder(), child: const Text('إعادة محاولة')),
        ],
      ),
    );
  }
}
