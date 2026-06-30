import 'dart:convert';

import 'package:dio/dio.dart';

import '../models/auth.dart';
import 'api_service.dart';
import 'secure_storage.dart';
import '../utils/constants.dart';
import 'logger_service.dart';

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

      LoggerService.success(
          '✅ Пользователь ${loginResponse.username} вошел в систему');
      return loginResponse;
    } on DioException catch (e) {
      LoggerService.error(
          'Ошибка авторизации: ${e.response?.data['message'] ?? e.message}');
      throw Exception(
          'Ошибка авторизации: ${e.response?.data['message'] ?? e.message}');
    }
  }

  // 👇 НОВЫЙ МЕТОД: ПРОВЕРКА ТОКЕНА
  Future<bool> validateToken(String token) async {
    try {
      final response = await _api.get(
        '/api/auth/me',
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      // Если ответ 200 — токен валидный
      LoggerService.success('✅ Токен валидный');
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        LoggerService.warning('⚠️ Токен невалидный (401)');
        return false;
      }
      // Другие ошибки (например, нет интернета)
      LoggerService.warning('🌐 Не удалось проверить токен: ${e.message}');
      // Если нет интернета, но токен есть — доверяем ему
      return true;
    } catch (e) {
      LoggerService.error('❌ Ошибка проверки токена: $e');
      // В случае ошибки доверяем токену
      return true;
    }
  }

  Future<bool> isAuthenticated() async {
    final token = await SecureStorageService().getToken();
    return token != null && token.isNotEmpty;
  }

  Future<void> logout() async {
    await SecureStorageService().clear();
    LoggerService.info('🔑 Пользователь вышел из системы');
  }

  Future<String?> getToken() async {
    return await SecureStorageService().getToken();
  }
}
