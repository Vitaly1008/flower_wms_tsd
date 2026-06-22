import 'dart:convert';

import 'package:dio/dio.dart';

import '../models/auth.dart';
import 'api_service.dart';
import 'secure_storage.dart';
import '../utils/constants.dart';

class AuthService {
  final ApiService _api = ApiService();

  Future<LoginResponse> login(String username, String password) async {
    try {
      final request = LoginRequest(username: username, password: password);
      final response = await _api.post(
        ApiEndpoints.login,
        data: request.toJson(),
      );

      final loginResponse = LoginResponse.fromJson(response.data);

      await SecureStorageService().saveToken(loginResponse.token);
      await SecureStorageService().saveUser(jsonEncode({
        'username': loginResponse.username,
        'role': loginResponse.role,
      }));

      return loginResponse;
    } on DioException catch (e) {
      throw Exception(
          'Ошибка авторизации: ${e.response?.data['message'] ?? e.message}');
    }
  }

  Future<bool> isAuthenticated() async {
    final token = await SecureStorageService().getToken();
    return token != null && token.isNotEmpty;
  }

  Future<void> logout() async {
    await SecureStorageService().clear();
  }

  Future<String?> getToken() async {
    return await SecureStorageService().getToken();
  }
}
