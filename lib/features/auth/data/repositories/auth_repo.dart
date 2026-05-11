import 'package:dio/dio.dart';
import '../../../../core/networking/api_service.dart';
import '../../../../core/networking/api_endpoints.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthRepo {
  final ApiService _apiService;
  final SharedPreferences _prefs;

  AuthRepo(this._apiService, this._prefs);

  Future<Map<String, dynamic>> login({required String phone}) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.login,
        data: {'phone': phone},
      );
      
      if (response.statusCode == 200) {
        final token = response.data['token'];
        await _prefs.setString('token', token);
        await _prefs.setString('user_name', response.data['user']['name']);
        await _prefs.setString('user_phone', response.data['user']['phone']);
        return response.data;
      } else {
        throw Exception(response.data['message'] ?? 'فشل تسجيل الدخول');
      }
    } on DioException catch (e) {
      final message = e.response?.data['message'] ?? e.message ?? 'فشل تسجيل الدخول';
      throw Exception(message);
    } catch (e) {
      throw Exception('حدث خطأ غير متوقع');
    }
  }

  Future<Map<String, dynamic>> register({
    required String name,
    required String phone,
  }) async {
    try {
      final response = await _apiService.post(
        ApiEndpoints.register,
        data: {
          'name': name,
          'phone': phone,
        },
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final token = response.data['token'];
        await _prefs.setString('token', token);
        await _prefs.setString('user_name', response.data['user']['name']);
        await _prefs.setString('user_phone', response.data['user']['phone']);
        return response.data;
      } else {
        throw Exception(response.data['message'] ?? 'فشل إنشاء الحساب');
      }
    } on DioException catch (e) {
      final message = e.response?.data['message'] ?? e.message ?? 'فشل إنشاء الحساب';
      throw Exception(message);
    } catch (e) {
      throw Exception('حدث خطأ غير متوقع');
    }
  }

  Future<void> signOut() async {
    try {
      await _apiService.post(ApiEndpoints.logout);
    } catch (e) {
      // Even if API logout fails, we clear local session
    }
    await _prefs.remove('token');
    await _prefs.remove('user_name');
    await _prefs.remove('user_phone');
  }

  Future<Map<String, dynamic>> getProfile() async {
    final response = await _apiService.get(ApiEndpoints.profile);
    if (response.statusCode == 200) {
      return response.data;
    } else {
      throw Exception('فشل جلب بيانات الملف الشخصي');
    }
  }

  bool isLoggedIn() {
    return _prefs.getString('token') != null;
  }
  
  String? get userName => _prefs.getString('user_name');
  String? get userPhone => _prefs.getString('user_phone');
}
