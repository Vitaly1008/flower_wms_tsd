import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/box.dart';
import '../services/api_service.dart';
import '../services/logger_service.dart';
import '../utils/constants.dart';

final operationProvider =
    StateNotifierProvider<OperationNotifier, OperationState>((ref) {
  return OperationNotifier();
});

class OperationState {
  final bool isLoading;
  final String? error;
  final List<Box> scannedBoxes;
  final String currentLocation;
  final String? orderNumber;
  final String? orderId;
  final String? sessionId;
  final String operationType;

  OperationState({
    this.isLoading = false,
    this.error,
    this.scannedBoxes = const [],
    this.currentLocation = 'UNKNOWN',
    this.orderNumber,
    this.orderId,
    this.sessionId,
    this.operationType = '',
  });

  OperationState copyWith({
    bool? isLoading,
    String? error,
    List<Box>? scannedBoxes,
    String? currentLocation,
    String? orderNumber,
    String? orderId,
    String? sessionId,
    String? operationType,
  }) {
    return OperationState(
      isLoading: isLoading ?? this.isLoading,
      error: error,
      scannedBoxes: scannedBoxes ?? this.scannedBoxes,
      currentLocation: currentLocation ?? this.currentLocation,
      orderNumber: orderNumber ?? this.orderNumber,
      orderId: orderId ?? this.orderId,
      sessionId: sessionId ?? this.sessionId,
      operationType: operationType ?? this.operationType,
    );
  }
}

class OperationNotifier extends StateNotifier<OperationState> {
  final ApiService _api = ApiService();
  final LoggerService _logger = LoggerService();

  OperationNotifier() : super(OperationState());

  void clearError() {
    state = state.copyWith(error: null);
  }

  // ============================================================
  // НАЧАТЬ ОПЕРАЦИЮ
  // ============================================================

  Future<void> startOperation(String type) async {
    print('🚀 startOperation: $type');
    state = state.copyWith(isLoading: true, error: null, operationType: type);

    try {
      final result = await _api.startOperation(
        operationType: type,
        deviceId: AppConstants.deviceId,
      );

      print('✅ startOperation ответ: $result');

      state = state.copyWith(
        isLoading: false,
        sessionId: result['sessionId']?.toString(),
        scannedBoxes: [],
        currentLocation: 'UNKNOWN',
      );
    } catch (e) {
      print('❌ startOperation ошибка: $e');
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
      rethrow;
    }
  }

  // ============================================================
  // СКАНИРОВАТЬ КОРОБКУ
  // ============================================================

  Future<Box> scanBox(String barcode) async {
    print('📷 scanBox: $barcode');

    // 👇 ПРОВЕРКА: уже сканировали эту коробку?
    final alreadyScanned =
        state.scannedBoxes.any((box) => box.barcode == barcode);
    if (alreadyScanned) {
      LoggerService.warning('⚠️ Коробка с ШК $barcode уже отсканирована');
      throw Exception('Коробка уже отсканирована');
    }

    try {
      final result = await _api.scanBarcode(
        barcode: barcode,
        deviceId: AppConstants.deviceId,
      );

      print('📦 Полный ответ от API: $result');
      print('📦 Тип result: ${result.runtimeType}');
      print('📦 Ключи result: ${result.keys}');

      // Проверяем success
      final success = result['success'] ?? false;
      print('📦 success: $success');

      if (!success) {
        final errorMessage =
            result['message']?.toString() ?? 'Неизвестная ошибка';
        print('❌ Ошибка от сервера: $errorMessage');
        throw Exception(errorMessage);
      }

      // Проверяем наличие данных
      final boxData = result['data'];
      print('📦 boxData: $boxData');
      print('📦 Тип boxData: ${boxData.runtimeType}');

      if (boxData == null) {
        print('❌ boxData is null');
        throw Exception('Сервер не вернул данные о коробке');
      }

      if (boxData is! Map<String, dynamic>) {
        print('❌ boxData не является Map: ${boxData.runtimeType}');
        throw Exception('Неверный формат данных от сервера');
      }

      print('📦 Ключи boxData: ${boxData.keys}');

      // Создаем Box из данных
      final box = Box.fromJson(boxData);
      print('✅ Коробка создана: #${box.boxNumber}, ${box.productName}');

      // Добавляем в список
      state = state.copyWith(
        scannedBoxes: [...state.scannedBoxes, box],
      );

      return box;
    } catch (e) {
      // 👇 ЛОГИРУЕМ ОШИБКУ
      await _logger.logError('scanBox ошибка: $e');
      print('❌ scanBox ошибка: $e');
      rethrow;
    }
  }

  // ============================================================
  // СКАНИРОВАТЬ ЛОКАЦИЮ
  // ============================================================

  void scanLocation(String locationCode) {
    print('📍 scanLocation: $locationCode');

    state = state.copyWith(
      currentLocation: locationCode,
      scannedBoxes: state.scannedBoxes.map((box) {
        return Box(
          id: box.id,
          barcode: box.barcode,
          boxNumber: box.boxNumber,
          productName: box.productName,
          productEan13: box.productEan13,
          quantity: box.quantity,
          grade: box.grade,
          locationId: box.locationId,
          locationCode: locationCode,
          orderId: box.orderId,
          status: box.status,
        );
      }).toList(),
    );
  }

  // ============================================================
  // СКАНИРОВАТЬ ЗАКАЗ
  // ============================================================

  Future<void> scanOrder(String orderNumber) async {
    print('📋 scanOrder: $orderNumber');

    try {
      final result = await _api.getOrderInfo(orderNumber);
      print('📋 getOrderInfo ответ: $result');

      state = state.copyWith(
        orderNumber: orderNumber,
        orderId: result['id']?.toString(),
      );
    } catch (e) {
      print('❌ scanOrder ошибка: $e');
      rethrow;
    }
  }

  // ============================================================
  // УДАЛИТЬ КОРОБКУ ИЗ СПИСКА
  // ============================================================

  void removeBox(int index) {
    print('🗑️ removeBox: index=$index');
    final newList = List<Box>.from(state.scannedBoxes);
    newList.removeAt(index);
    state = state.copyWith(scannedBoxes: newList);
  }

  // ============================================================
  // ПОДТВЕРДИТЬ ОПЕРАЦИЮ
  // ============================================================

  Future<void> confirmOperation({String? comment}) async {
    print('✅ confirmOperation');
    state = state.copyWith(isLoading: true);

    try {
      final result = await _api.confirmOperation(
        deviceId: AppConstants.deviceId,
        comment: comment,
      );

      print('✅ confirmOperation ответ: $result');

      state = state.copyWith(
        isLoading: false,
        scannedBoxes: [],
        currentLocation: 'UNKNOWN',
        orderNumber: null,
        orderId: null,
      );
    } catch (e) {
      print('❌ confirmOperation ошибка: $e');
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
      rethrow;
    }
  }

  // ============================================================
  // ОТМЕНИТЬ ОПЕРАЦИЮ
  // ============================================================

  Future<void> cancelOperation() async {
    print('❌ cancelOperation');
    state = state.copyWith(isLoading: true);

    try {
      final result = await _api.endOperation(
        deviceId: AppConstants.deviceId,
      );

      print('✅ cancelOperation ответ: $result');

      state = state.copyWith(
        isLoading: false,
        scannedBoxes: [],
        currentLocation: 'UNKNOWN',
        orderNumber: null,
        orderId: null,
        sessionId: null,
      );
    } catch (e) {
      print('❌ cancelOperation ошибка: $e');
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
      rethrow;
    }
  }

  // ============================================================
  // СБРОСИТЬ СОСТОЯНИЕ
  // ============================================================

  void reset() {
    print('🔄 reset');
    state = OperationState();
  }

  /// Обновить локацию для всех коробок в сессии
  void updateAllBoxesLocation(String locationCode) {
    LoggerService.info('📍 Обновление локации для всех коробок: $locationCode');

    state = state.copyWith(
      currentLocation: locationCode,
      scannedBoxes: state.scannedBoxes.map((box) {
        return Box(
          id: box.id,
          barcode: box.barcode,
          boxNumber: box.boxNumber,
          productName: box.productName,
          productEan13: box.productEan13,
          quantity: box.quantity,
          grade: box.grade,
          locationId: box.locationId,
          locationCode: locationCode,
          orderId: box.orderId,
          status: box.status,
        );
      }).toList(),
    );
  }
}
