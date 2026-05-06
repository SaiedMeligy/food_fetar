import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../logic/group_order_cubit.dart';
import '../../logic/group_order_state.dart';

class OrderSummaryView extends StatefulWidget {
  const OrderSummaryView({Key? key}) : super(key: key);

  @override
  State<OrderSummaryView> createState() => _OrderSummaryViewState();
}

class _OrderSummaryViewState extends State<OrderSummaryView> {
  @override
  void initState() {
    super.initState();
    // Fetch latest details from server
    context.read<GroupOrderCubit>().refreshOrderDetails();
  }

  Future<void> _shareToWhatsApp(String text) async {
    final encodedText = Uri.encodeComponent(text);
    final url = Uri.parse("https://wa.me/?text=$encodedText");
    final appUrl = Uri.parse("whatsapp://send?text=$encodedText");
    
    try {
      if (await canLaunchUrl(appUrl)) {
        await launchUrl(appUrl);
      } else if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        debugPrint("Could not launch WhatsApp");
      }
    } catch (e) {
      debugPrint("Error launching WhatsApp: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('ملخص الطلب', style: TextStyle(fontFamily: 'Rubik', color: Colors.white, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            onPressed: () => context.read<GroupOrderCubit>().refreshOrderDetails(),
            icon: const Icon(Icons.refresh_rounded),
          )
        ],
      ),
      body: BlocBuilder<GroupOrderCubit, GroupOrderState>(
        builder: (context, state) {
          if (state is! GroupOrderLoaded) return const Center(child: CircularProgressIndicator(color: Color(0xFFFF6D00)));
          final order = state.order;

          final totalItems = <String, int>{};
          for (var m in order.members) {
            for (var i in m.orderedItems) {
              totalItems[i.name] = (totalItems[i.name] ?? 0) + (i.quantity as num).toInt();
            }
          }

          return RefreshIndicator(
            onRefresh: () => context.read<GroupOrderCubit>().refreshOrderDetails(),
            color: const Color(0xFFFF6D00),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Digital Receipt Card
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2A2A2A),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10)),
                      ]
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Icon(Icons.receipt_long_rounded, color: Color(0xFFFF6D00), size: 48),
                        const SizedBox(height: 12),
                        Text(order.storeName, style: const TextStyle(fontFamily: 'Rubik', fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                        const SizedBox(height: 24),
                        const Divider(color: Colors.white24, thickness: 1),
                        const SizedBox(height: 24),
                        
                        // Breakdown per member
                        const Align(
                          alignment: Alignment.centerRight,
                          child: Text('تفاصيل الحساب لكل شخص', style: TextStyle(fontFamily: 'Rubik', fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
                        ),
                        const SizedBox(height: 16),
                        ...order.members.map((m) {
                          double total = m.orderedItems.fold(0.0, (sum, i) => sum + (i.price * i.quantity));
                          if (total == 0) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(m.name, style: const TextStyle(fontFamily: 'Rubik', fontSize: 18, color: Colors.white, fontWeight: FontWeight.w600)),
                                    Text('${total.toStringAsFixed(1)} ر.س', style: const TextStyle(fontFamily: 'Rubik', fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  m.orderedItems.map((i) => "${i.name} (${i.quantity}x)").join("، "),
                                  style: TextStyle(fontFamily: 'Rubik', fontSize: 13, color: Colors.white.withOpacity(0.5)),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
  
                        const SizedBox(height: 24),
                        const Divider(color: Colors.white24, thickness: 1), 
                        const SizedBox(height: 24),
  
                        // Items Summary
                        const Align(
                          alignment: Alignment.centerRight,
                          child: Text('الطلبات الإجمالية للمطعم', style: TextStyle(fontFamily: 'Rubik', fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
                        ),
                        const SizedBox(height: 16),
                        ...totalItems.entries.map((e) => Padding(
                          padding: const EdgeInsets.only(bottom: 8.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(e.key, style: const TextStyle(fontFamily: 'Rubik', fontSize: 16, color: Colors.white70)),
                              Text('${e.value}x', style: const TextStyle(fontFamily: 'Rubik', fontSize: 16, color: Colors.white, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        )).toList(),
  
                        const SizedBox(height: 30),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF6D00).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(16)
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('الإجمالي', style: TextStyle(fontFamily: 'Rubik', fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFFFF6D00))),
                              Text('${order.totalOrderCost.toStringAsFixed(1)} ر.س', style: const TextStyle(fontFamily: 'Rubik', fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFFFF6D00))),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 40),
                  
                  ElevatedButton.icon(
                    onPressed: () {
                      final text = context.read<GroupOrderCubit>().generateSummaryText();
                      _shareToWhatsApp(text);
                    },
                    icon: const Icon(Icons.share_rounded, color: Colors.white),
                    label: const Text('مشاركة الفاتورة عبر واتساب', style: TextStyle(fontFamily: 'Rubik', fontSize: 18, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF00C853), // WhatsApp Green
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 8,
                      shadowColor: const Color(0xFF00C853).withOpacity(0.5)
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
