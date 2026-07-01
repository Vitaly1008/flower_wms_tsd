import 'package:dio/dio.dart';
import '../utils/constants.dart';
import 'secure_storage.dart';
import 'logger_service.dart';
import 'offline_service.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;

  late Dio _dio;
  final LoggerService _logger = LoggerService();
  final OfflineService _offlineService = OfflineService();
  bool _isOffline = false;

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
          await _logger.logError(
            'Dio Error: ${error.message}',
            stackTrace: error.stackTrace,
          );

          if (error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.receiveTimeout ||
              error.type == DioExceptionType.connectionError) {
            _isOffline = true;
            LoggerService.warning('🌐 Офлайн-режим: ${error.message}');
          }

          if (error.response?.statusCode == 401) {
            await SecureStorageService().clear();
          }
          return handler.next(error);
        },
      ),
    );
  }

  // ============================================================
  // БАЗОВЫЕ МЕТОДЫ
  // ============================================================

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

  // ============================================================
  // МЕТОД С ОФЛАЙН-ПОДДЕРЖКОЙ
  // ============================================================

  Future<Map<String, dynamic>> requestWithOfflineSupport({
    required String method,
    required String path,
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
    String? operationType,
    String? barcode,
  }) async {
    try {
      final response = await _dio.request(
        path,
        options: Options(
          method: method,
          headers: headers,
        ),
        data: data,
        queryParameters: queryParameters,
      );

      _isOffline = false;
      return response.data;
    } on DioException catch (e) {
      if (_isOffline && operationType != null) {
        LoggerService.info('💾 Сохранение в офлайн: $operationType');

        await _offlineService.saveTransaction(
          operationType: operationType,
          barcode: barcode ?? 'unknown',
          payload: {
            'data': data,
            'headers': headers,
          },
          deviceId: AppConstants.deviceId,
        );

        return {
          'success': false,
          'offline': true,
          'message': 'Операция сохранена для синхронизации',
          'data': data,
        };
      }

      rethrow;
    }
  }

  // ============================================================
  // ОПЕРАЦИИ ТСД (С ОФЛАЙН-ПОДДЕРЖКОЙ)
  // ============================================================

  Future<Map<String, dynamic>> startOperation({
    required String operationType,
    required String deviceId,
    String? context,
  }) async {
    try {
      LoggerService.info(
          '📤 Запрос startOperation: $operationType, deviceId: $deviceId');

      final result = await requestWithOfflineSupport(
        method: 'POST',
        path: ApiEndpoints.startOperation,
        data: {
          'operationType': operationType,
          'context': context,
        },
        headers: {
          'deviceId': deviceId,
        },
        operationType: 'start_operation',
        barcode: operationType,
      );

      LoggerService.info('📥 Ответ startOperation: $result');
      return result;
    } on DioException catch (e) {
      LoggerService.error('Ошибка начала операции: ${e.response?.data}');
      throw Exception(
          'Ошибка начала операции: ${e.response?.data['message'] ?? e.message}');
    }
  }

  Future<Map<String, dynamic>> scanBarcode({
    required String barcode,
    required String deviceId,
    int? quantity,
    String? comment,
  }) async {
    try {
      return await requestWithOfflineSupport(
        method: 'POST',
        path: ApiEndpoints.scan,
        data: {
          'barcode': barcode,
          'deviceId': deviceId,
          'quantity': quantity,
          'comment': comment,
        },
        headers: {
          'deviceId': deviceId,
        },
        operationType: 'scan',
        barcode: barcode,
      );
    } on DioException catch (e) {
      LoggerService.error('Dio ошибка: ${e.response?.data}');
      final errorMessage = e.response?.data?['message'] ?? e.message;
      throw Exception('Ошибка сканирования: $errorMessage');
    }
  }

  Future<Map<String, dynamic>> confirmOperation({
    required String deviceId,
    String? comment,
  }) async {
    try {
      return await requestWithOfflineSupport(
        method: 'POST',
        path: ApiEndpoints.confirmOperation,
        data: {
          'comment': comment,
        },
        headers: {
          'deviceId': deviceId,
        },
        operationType: 'confirm_operation',
        barcode: 'confirm',
      );
    } on DioException catch (e) {
      LoggerService.error(
          'Ошибка подтверждения: ${e.response?.data['message'] ?? e.message}');
      throw Exception(
          'Ошибка подтверждения: ${e.response?.data['message'] ?? e.message}');
    }
  }

  Future<Map<String, dynamic>> endOperation({
    required String deviceId,
  }) async {
    try {
      return await requestWithOfflineSupport(
        method: 'POST',
        path: ApiEndpoints.endOperation,
        data: {},
        headers: {
          'deviceId': deviceId,
        },
        operationType: 'end_operation',
        barcode: 'end',
      );
    } on DioException catch (e) {
      LoggerService.error(
          'Ошибка завершения: ${e.response?.data['message'] ?? e.message}');
      throw Exception(
          'Ошибка завершения: ${e.response?.data['message'] ?? e.message}');
    }
  }

  Future<Map<String, dynamic>> syncOfflineTransaction({
    required String transactionId,
    required String operationType,
    required String barcode,
    required Map<String, dynamic> payload,
  }) async {
    try {
      final headers = payload['headers'] as Map<String, String>? ?? {};
      final data = payload['data'] as Map<String, dynamic>? ?? {};

      final response = await _dio.post(
        ApiEndpoints.scan,
        data: {
          'barcode': barcode,
          'deviceId': AppConstants.deviceId,
          ...data,
        },
        options: Options(
          headers: headers,
        ),
      );

      return {
        'success': true,
        'data': response.data,
      };
    } on DioException catch (e) {
      LoggerService.error(
          'Ошибка синхронизации: ${e.response?.data['message'] ?? e.message}');
      return {
        'success': false,
        'message': e.response?.data['message'] ?? e.message,
      };
    }
  }

  Future<Map<String, dynamic>> getBoxInfo(String barcode) async {
    try {
      final response = await get('/api/boxes/by-barcode/$barcode');
      return response.data;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        throw Exception('Коробка с штрихкодом $barcode не найдена');
      }
      LoggerService.error(
          'Ошибка получения информации о коробке: ${e.message}');
      throw Exception('Ошибка получения информации о коробке: ${e.message}');
    }
  }

  Future<Map<String, dynamic>> getOrderInfo(String orderNumber) async {
    try {
      final response = await get('/api/orders/by-number/$orderNumber');
      return response.data;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        throw Exception('Заказ $orderNumber не найден');
      }
      LoggerService.error('Ошибка получения информации о заказе: ${e.message}');
      throw Exception('Ошибка получения информации о заказе: ${e.message}');
    }
  }
}
