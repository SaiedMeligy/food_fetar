import 'package:dio/dio.dart';
import 'api_endpoints.dart';

class ApiService {
  final Dio _dio;

  ApiService(this._dio);

  Future<Response> post(String endpoint, {Map<String, dynamic>? data, Map<String, dynamic>? queryParameters, Map<String, dynamic>? headers}) async {
    return await _dio.post(
      endpoint,
      data: data,
      queryParameters: queryParameters,
      options: Options(headers: headers),
    );
  }

  Future<Response> get(String endpoint, {Map<String, dynamic>? queryParameters, Map<String, dynamic>? headers}) async {
    return await _dio.get(
      endpoint,
      queryParameters: queryParameters,
      options: Options(headers: headers),
    );
  }

  Future<Response> put(String endpoint, {Map<String, dynamic>? data, Map<String, dynamic>? queryParameters, Map<String, dynamic>? headers}) async {
    return await _dio.put(
      endpoint,
      data: data,
      queryParameters: queryParameters,
      options: Options(headers: headers),
    );
  }

  Future<Response> delete(String endpoint, {Map<String, dynamic>? data, Map<String, dynamic>? queryParameters, Map<String, dynamic>? headers}) async {
    return await _dio.delete(
      endpoint,
      data: data,
      queryParameters: queryParameters,
      options: Options(headers: headers),
    );
  }
}
