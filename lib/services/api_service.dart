import 'package:dio/dio.dart';

import '../utils/constants.dart';
import 'secure_storage.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;

  late Dio _dio;

  ApiService._internal() {
    _dio = Dio(BaseOptions(
      baseUrl: AppConstants.apiBaseUrl,
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    ));

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await SecureStorageService().getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
        onError: (error, handler) async {
          if (error.response?.statusCode == 401) {
            await SecureStorageService().clear();
            // TODO: Перенаправить на экран логина
          }
          return handler.next(error);
        },
      ),
    );
  }

  // =============================================
  // БАЗОВЫЕ МЕТОДЫ
  // =============================================

  Future<Response> post(
    String path, {
    dynamic data,
    Map<String, String>? headers,
  }) async {
    final options = Options(headers: headers);
    return await _dio.post(path, data: data, options: options);
  }

  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
  }) async {
    final options = Options(headers: headers);
    return await _dio.get(
      path,
      queryParameters: queryParameters,
      options: options,
    );
  }

  Future<Response> put(
    String path, {
    dynamic data,
    Map<String, String>? headers,
  }) async {
    final options = Options(headers: headers);
    return await _dio.put(path, data: data, options: options);
  }

  Future<Response> delete(
    String path, {
    Map<String, String>? headers,
  }) async {
    final options = Options(headers: headers);
    return await _dio.delete(path, options: options);
  }

  // =============================================
  // ОПЕРАЦИИ ТСД
  // =============================================

  /// Начать операцию
  Future<Map<String, dynamic>> startOperation({
    required String operationType,
    required String deviceId,
    String? context,
  }) async {
    try {
      final response = await post(
        ApiEndpoints.startOperation,
        data: {
          'operationType': operationType,
          'context': context,
        },
        headers: {
          'deviceId': deviceId,
        },
      );
      return response.data;
    } on DioException catch (e) {
      throw Exception(
          'Ошибка начала операции: ${e.response?.data['message'] ?? e.message}');
    }
  }

  /// Обработка сканирования
  Future<Map<String, dynamic>> scanBarcode({
    required String barcode,
    required String deviceId,
    int? quantity,
    String? comment,
  }) async {
    try {
      final response = await post(
        ApiEndpoints.scan,
        data: {
          'barcode': barcode,
          'deviceId': deviceId,
          'quantity': quantity,
          'comment': comment,
        },
        headers: {
          'deviceId': deviceId,
        },
      );
      return response.data;
    } on DioException catch (e) {
      throw Exception(
          'Ошибка сканирования: ${e.response?.data['message'] ?? e.message}');
    }
  }

  /// Подтвердить операцию
  Future<Map<String, dynamic>> confirmOperation({
    required String deviceId,
    String? comment,
  }) async {
    try {
      final response = await post(
        ApiEndpoints.confirmOperation,
        data: {
          'comment': comment,
        },
        headers: {
          'deviceId': deviceId,
        },
      );
      return response.data;
    } on DioException catch (e) {
      throw Exception(
          'Ошибка подтверждения: ${e.response?.data['message'] ?? e.message}');
    }
  }

  /// Завершить операцию
  Future<Map<String, dynamic>> endOperation({
    required String deviceId,
  }) async {
    try {
      final response = await post(
        ApiEndpoints.endOperation,
        data: {},
        headers: {
          'deviceId': deviceId,
        },
      );
      return response.data;
    } on DioException catch (e) {
      throw Exception(
          'Ошибка завершения: ${e.response?.data['message'] ?? e.message}');
    }
  }

  /// Получить информацию о коробке по штрихкоду
  Future<Map<String, dynamic>> getBoxInfo(String barcode) async {
    try {
      final response = await get('/api/boxes/by-barcode/$barcode');
      return response.data;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        throw Exception('Коробка с штрихкодом $barcode не найдена');
      }
      throw Exception('Ошибка получения информации о коробке: ${e.message}');
    }
  }

  /// Получить информацию о заказе по номеру
  Future<Map<String, dynamic>> getOrderInfo(String orderNumber) async {
    try {
      final response = await get('/api/orders/by-number/$orderNumber');
      return response.data;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        throw Exception('Заказ $orderNumber не найден');
      }
      throw Exception('Ошибка получения информации о заказе: ${e.message}');
    }
  }
}
