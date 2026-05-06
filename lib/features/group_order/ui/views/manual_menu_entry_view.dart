import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../logic/group_order_cubit.dart';

class ManualMenuEntryView extends StatefulWidget {
  final String storeName;

  const ManualMenuEntryView({
    Key? key,
    required this.storeName,
  }) : super(key: key);

  @override
  State<ManualMenuEntryView> createState() => _ManualMenuEntryViewState();
}

class _ManualMenuEntryViewState extends State<ManualMenuEntryView> {
  final List<Map<String, dynamic>> _items = [];
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();

  void _addItem() {
    final name = _nameController.text.trim();
    final priceStr = _priceController.text.trim();
    final price = double.tryParse(priceStr);

    if (name.isNotEmpty && price != null) {
      setState(() {
        _items.add({'name': name, 'price': price});
        _nameController.clear();
        _priceController.clear();
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('الرجاء إدخال اسم وسعر صحيح')),
      );
    }
  }

  void _removeItem(int index) => setState(() => _items.removeAt(index));

  bool _isSaving = false;

  Future<void> _saveAndFinish() async {
    if (_items.isEmpty) return;

    setState(() => _isSaving = true);
    
    try {
      final cubit = context.read<GroupOrderCubit>();
      await cubit.addMenuItems(_items);
      if (mounted) Navigator.pop(context, _items.length);
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('حدث خطأ أثناء الحفظ: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1E1E1E),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('منيو ${widget.storeName}', 
          style: const TextStyle(fontFamily: 'Rubik', color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          // Input Section
          Container(
            padding: const EdgeInsets.all(20),
            margin: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: const Color(0xFF2A2A2A),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                TextField(
                  controller: _nameController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'اسم الصنف (مثلاً: شاورما دجاج)',
                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
                    border: InputBorder.none,
                  ),
                ),
                const Divider(color: Colors.white12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _priceController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: 'السعر (مثلاً: 15)',
                          hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: _addItem,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6D00),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('إضافة'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Items List
          Expanded(
            child: _items.isEmpty
                ? const Center(child: Text('لا يوجد أصناف بعد', style: TextStyle(color: Colors.white38)))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    itemCount: _items.length,
                    itemBuilder: (ctx, i) => Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2A2A2A),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: Text(_items[i]['name'], style: const TextStyle(color: Colors.white))),
                          Text('${_items[i]['price']} ر.س', 
                            style: const TextStyle(color: Color(0xFFFF6D00), fontWeight: FontWeight.bold)),
                          const SizedBox(width: 10),
                          GestureDetector(
                            onTap: () => _removeItem(i),
                            child: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 20),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),

          // Action Button
          Padding(
            padding: const EdgeInsets.all(20),
            child: SizedBox(
              width: double.infinity,
                child: ElevatedButton(
                  onPressed: (_items.isNotEmpty && !_isSaving) ? _saveAndFinish : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6D00),
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: _isSaving 
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('تأكيد وحفظ المنيو', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
            ),
          ),
        ],
      ),
    );
  }
}
