import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../logic/group_order_cubit.dart';
import '../../logic/group_order_state.dart';
import 'manual_menu_entry_view.dart';
import 'members_management_view.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:animate_do/animate_do.dart';
import 'package:quickalert/quickalert.dart';
import 'package:uuid/uuid.dart';
import '../../data/models/store_profile_model.dart';
import '../../data/models/menu_item_model.dart';

class CreateGroupOrderView extends StatefulWidget {
  const CreateGroupOrderView({Key? key}) : super(key: key);

  @override
  State<CreateGroupOrderView> createState() => _CreateGroupOrderViewState();
}

class _CreateGroupOrderViewState extends State<CreateGroupOrderView> {
  final TextEditingController _storeController = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  File? _storeImage;
  File? _menuImage;
  List<StoreProfileModel> _restaurants = [];
  StoreProfileModel? _selectedRestaurant;
  bool _isLoadingRestaurants = true;

  @override
  void initState() {
    super.initState();
    _fetchRestaurants();
  }

  Future<void> _fetchRestaurants() async {
    final restaurants = await context.read<GroupOrderCubit>().getRestaurants();
    if (mounted) {
      setState(() {
        _restaurants = restaurants;
        _isLoadingRestaurants = false;
      });
    }
  }

  @override
  void dispose() {
    _storeController.dispose();
    super.dispose();
  }

  Future<void> _pickStoreImage() async {
    _showImageSourceDialog((source) async {
      final XFile? picked = await _picker.pickImage(
        source: source, 
        imageQuality: 70,
        maxWidth: 800,
        maxHeight: 800,
      );
      if (picked != null) {
        setState(() => _storeImage = File(picked.path));
      }
    });
  }

  Future<void> _pickMenuImage() async {
    _showImageSourceDialog((source) async {
      final XFile? picked = await _picker.pickImage(
        source: source, 
        imageQuality: 80,
        maxWidth: 1024,
        maxHeight: 1024,
      );
      if (picked != null) {
        setState(() => _menuImage = File(picked.path));
      }
    });
  }

  void _showImageSourceDialog(Future<void> Function(ImageSource) onPicked) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF2A2A2A),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40, height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 20),
              const Text('اختر مصدر الصورة', style: TextStyle(fontFamily: 'Rubik', color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 20),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: const Color(0xFFFF6D00).withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.camera_alt_rounded, color: Color(0xFFFF6D00)),
                ),
                title: const Text('الكاميرا', style: TextStyle(fontFamily: 'Rubik', color: Colors.white, fontWeight: FontWeight.w600)),
                subtitle: const Text('التقط صورة جديدة', style: TextStyle(fontFamily: 'Rubik', color: Colors.white38, fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  onPicked(ImageSource.camera);
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.blueAccent.withOpacity(0.15), borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.photo_library_rounded, color: Colors.blueAccent),
                ),
                title: const Text('المعرض', style: TextStyle(fontFamily: 'Rubik', color: Colors.white, fontWeight: FontWeight.w600)),
                subtitle: const Text('اختر من الصور المحفوظة', style: TextStyle(fontFamily: 'Rubik', color: Colors.white38, fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  onPicked(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _submitOrder() async {
    final storeName = _selectedRestaurant?.name ?? _storeController.text.trim();
    if (storeName.isEmpty) return;

    final cubit = context.read<GroupOrderCubit>();
    
    List<MenuItemModel> menu = [];
    if (_selectedRestaurant != null && _selectedRestaurant!.id != null) {
      menu = await cubit.getRestaurantMenu(_selectedRestaurant!.id!);
    }

    await cubit.createNewOrder(
      storeName,
      restaurantId: _selectedRestaurant?.id,
      initialMenu: menu,
    );

    if (mounted && cubit.state is GroupOrderLoaded) {
      Navigator.pop(context);
    }
  }

  void _addManualMenuNow() async {
    final storeName = _storeController.text.trim();
    if (storeName.isEmpty) return;

    final cubit = context.read<GroupOrderCubit>();
    cubit.createNewOrder(storeName, navigate: false);

    if (_storeImage != null) {
      cubit.updateStoreImage(storeName, _storeImage!);
    }
    if (_menuImage != null) {
      cubit.updateStoreMenuImage(storeName, _menuImage!);
    }

    // Navigate to manual entry
    final result = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => ManualMenuEntryView(storeName: storeName),
      ),
    );

    if (mounted && result != null && result > 0) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم إضافة $result صنف للمنيو ✅', style: const TextStyle(fontFamily: 'Rubik')),
          backgroundColor: const Color(0xFFFF6D00),
          behavior: SnackBarBehavior.floating,
        ),
      );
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
        title: Text(
          'إنشاء طلب جديد',
          style: GoogleFonts.rubik(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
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
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              // Store Image
              Center(
                child: FadeInDown(
                  child: GestureDetector(
                    onTap: _pickStoreImage,
                    child: Container(
                      width: 130, height: 130,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2A2A2A),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0xFFFF6D00).withOpacity(0.4), width: 2),
                        image: _storeImage != null ? DecorationImage(image: FileImage(_storeImage!), fit: BoxFit.cover) : null,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFF6D00).withOpacity(0.2),
                            blurRadius: 15,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: _storeImage == null ? const Icon(Icons.add_a_photo_rounded, size: 36, color: Color(0xFFFF6D00)) : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 30),

              // Restaurant Selection
              const Text('اختر المطعم', style: TextStyle(fontFamily: 'Rubik', fontSize: 16, color: Colors.white, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              if (_isLoadingRestaurants)
                const Center(child: CircularProgressIndicator(color: Color(0xFFFF6D00)))
              else
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A2A2A),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<StoreProfileModel>(
                      value: _selectedRestaurant,
                      dropdownColor: const Color(0xFF2A2A2A),
                      isExpanded: true,
                      hint: const Text('اختر من القائمة', style: TextStyle(color: Colors.white30, fontFamily: 'Rubik')),
                      items: _restaurants.map((r) {
                        return DropdownMenuItem(
                          value: r,
                          child: Text(r.name, style: const TextStyle(color: Colors.white, fontFamily: 'Rubik')),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setState(() {
                          _selectedRestaurant = val;
                          if (val != null) _storeController.text = val.name;
                        });
                      },
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              
              if (_selectedRestaurant == null) ...[
                const Text('أو أدخل اسم مطعم جديد', style: TextStyle(fontFamily: 'Rubik', fontSize: 16, color: Colors.white, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                TextField(
                  controller: _storeController,
                  style: const TextStyle(color: Colors.white, fontFamily: 'Rubik'),
                  decoration: InputDecoration(
                    hintText: 'مثال: شاورما كلاسيك',
                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
                    filled: true,
                    fillColor: const Color(0xFF2A2A2A),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFFF6D00), width: 2)),
                  ),
                ),
              ],
              const SizedBox(height: 30),

              // Menu Image Reference
              const Text('صورة المنيو للرجوع إليها', style: TextStyle(fontFamily: 'Rubik', fontSize: 16, color: Colors.white, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: _pickMenuImage,
                child: Container(
                  height: 100,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A2A2A),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _menuImage != null ? const Color(0xFFFF6D00) : Colors.white10),
                  ),
                  child: _menuImage != null 
                    ? ClipRRect(borderRadius: BorderRadius.circular(18), child: Image.file(_menuImage!, fit: BoxFit.cover))
                    : const Center(child: Icon(Icons.image_outlined, color: Colors.white30)),
                ),
              ),

              const SizedBox(height: 24),

              // Add Menu Items Button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _addManualMenuNow,
                  icon: const Icon(Icons.list_alt_rounded, color: Color(0xFFFF6D00)),
                  label: const Text('إضافة أصناف المنيو يدوياً', style: TextStyle(fontFamily: 'Rubik', color: Color(0xFFFF6D00), fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFFFF6D00), width: 1.5),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Submit Button
              ElevatedButton(
                onPressed: _submitOrder,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6D00),
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text('بدء الطلب الجماعي', style: TextStyle(fontFamily: 'Rubik', fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}
