import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/box.dart';
import '../services/api_service.dart';
import '../services/logger_service.dart';
import '../utils/constants.dart';
import '../services/sync_service.dart';
import '../services/offline_service.dart';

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
  final OfflineService _offlineService = OfflineService();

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

    final alreadyScanned =
        state.scannedBoxes.any((box) => box.barcode == barcode);
    if (alreadyScanned) {
      LoggerService.warning('⚠️ Коробка с ШК $barcode уже отсканирована');
      throw Exception('Коробка уже отсканирована');
    }

    // Парсим номер коробки для проверки
    final boxNumber = _extractBoxNumber(barcode);
    if (boxNumber > 0) {
      // Проверка в локальном кэше (офлайн-режим)
      final exists = await _offlineService.isBoxNumberExists(boxNumber);
      if (exists) {
        LoggerService.warning(
            '⚠️ Коробка №$boxNumber уже существует на складе');
        throw Exception('❌ Коробка №$boxNumber уже существует на складе!');
      }
    }

    try {
      final result = await _api.scanBarcode(
        barcode: barcode,
        deviceId: AppConstants.deviceId,
      );

      final success = result['success'] ?? false;
      if (!success) {
        final errorMessage =
            result['message']?.toString() ?? 'Неизвестная ошибка';
        throw Exception(errorMessage);
      }

      final boxData = result['data'];
      if (boxData == null) {
        throw Exception('Сервер не вернул данные о коробке');
      }

      final box = Box.fromJson(boxData);

      state = state.copyWith(
        scannedBoxes: [...state.scannedBoxes, box],
      );

      LoggerService.success(
          '✅ Коробка #${box.boxNumber} отсканирована (онлайн)');
      return box;
    } catch (e) {
      // 👇 ОФЛАЙН-РЕЖИМ: создаем локальную коробку, НЕ сохраняем в офлайн
      LoggerService.warning(
          '🌐 Офлайн-режим: создаем локальную коробку для $barcode');

      final box = _createLocalBox(barcode);

      state = state.copyWith(
        scannedBoxes: [...state.scannedBoxes, box],
      );

      // ❌ НЕ сохраняем сканирование в офлайн-транзакции
      // await _offlineService.saveTransaction(...)

      LoggerService.success('✅ Коробка добавлена локально (офлайн)');
      return box;
    }
  }

  /// Извлечение номера коробки из штрихкода
  int _extractBoxNumber(String barcode) {
    final parts = barcode.split('-');
    if (parts.length > 3 && parts[3].isNotEmpty) {
      return int.tryParse(parts[3]) ?? 0;
    }
    // Пробуем найти число в конце
    final match = RegExp(r'-(\d+)$').firstMatch(barcode);
    if (match != null) {
      return int.tryParse(match.group(1) ?? '0') ?? 0;
    }
    return 0;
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

    final boxes = state.scannedBoxes;
    if (boxes.isEmpty) {
      LoggerService.warning('⚠️ Нет коробок для подтверждения');
      throw Exception('Нет коробок для подтверждения');
    }

    state = state.copyWith(isLoading: true);

    try {
      // 1. Сохраняем операцию в офлайн-транзакцию (всегда)
      final transactionId = await _offlineService.saveTransaction(
        operationType: state.operationType,
        barcode: boxes.map((b) => b.barcode).join(','),
        payload: {
          'operationType': state.operationType,
          'boxes': boxes.map((b) => b.toJson()).toList(),
          'locationCode': state.currentLocation,
          'orderNumber': state.orderNumber,
          'comment': comment,
          'deviceId': AppConstants.deviceId,
          'timestamp': DateTime.now().toIso8601String(),
        },
        deviceId: AppConstants.deviceId,
      );

      LoggerService.info(
          '💾 Операция сохранена: $transactionId, коробок: ${boxes.length}');

      // 2. Пытаемся синхронизировать сразу (если есть интернет)
      final syncService = SyncService();
      final hasInternet =
          await syncService.checkInternetManual(); // 👈 ИЗМЕНЕНО

      if (hasInternet) {
        LoggerService.info('🌐 Интернет есть, синхронизация...');

        try {
          // Отправляем все коробки на сервер
          for (var box in boxes) {
            await _api.syncOfflineTransaction(
              transactionId: transactionId,
              operationType: state.operationType,
              barcode: box.barcode,
              payload: {
                'boxId': box.id,
                'boxNumber': box.boxNumber,
                'productName': box.productName,
                'productEan13': box.productEan13,
                'quantity': box.quantity,
                'locationCode': state.currentLocation,
                'grade': box.grade,
                'operationType': state.operationType,
              },
            );
          }

          // Если всё успешно — помечаем транзакцию как синхронизированную
          await _offlineService.markAsSynced(transactionId);
          LoggerService.success(
              '✅ Синхронизация успешна: ${boxes.length} коробок');
        } catch (e) {
          // Если синхронизация не удалась — транзакция остается в списке
          await _offlineService.markAsError(transactionId, e.toString());
          LoggerService.warning(
              '⚠️ Синхронизация не удалась, транзакция сохранена: $e');
        }
      } else {
        LoggerService.warning(
            '🌐 Нет интернета, транзакция сохранена в офлайн');
      }

      // 3. Очищаем состояние (всегда, даже если синхронизация не удалась)
      state = state.copyWith(
        isLoading: false,
        scannedBoxes: [],
        currentLocation: 'UNKNOWN',
        orderNumber: null,
        orderId: null,
      );

      // 4. Обновляем бейдж
      final pendingCount = await _offlineService.getPendingCount();
      LoggerService.info('📊 Ожидает синхронизации: $pendingCount транзакций');

      return;
    } catch (e) {
      LoggerService.error('❌ confirmOperation ошибка: $e');
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
      await _logger.logError('confirmOperation ошибка: $e');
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

  /// Создание локальной коробки из штрихкода (офлайн-режим)
  Box _createLocalBox(String barcode) {
    final parts = barcode.split('-');

    String ean13 = parts.isNotEmpty ? parts[0] : '0000000000000';
    int quantity = parts.length > 1 && parts[1].isNotEmpty
        ? int.tryParse(parts[1]) ?? 0
        : 0;
    String grade =
        parts.length > 2 && parts[2].isNotEmpty ? parts[2] : 'Premium';
    int boxNumber = parts.length > 3 && parts[3].isNotEmpty
        ? int.tryParse(parts[3]) ?? 0
        : 0;

    // Если не удалось распарсить номер коробки
    if (boxNumber == 0) {
      final match = RegExp(r'-(\d+)$').firstMatch(barcode);
      if (match != null) {
        boxNumber = int.tryParse(match.group(1) ?? '0') ?? 0;
      }
      if (boxNumber == 0) {
        boxNumber = DateTime.now().millisecondsSinceEpoch % 10000;
      }
    }

    // 👇 ПРОВЕРКА: номер коробки уже используется в текущей сессии?
    final existingInSession =
        state.scannedBoxes.any((b) => b.boxNumber == boxNumber);
    if (existingInSession) {
      LoggerService.warning(
          '⚠️ Коробка №$boxNumber уже отсканирована в этой сессии');
      // Бросаем исключение, которое будет обработано в UI
      throw Exception('❌ Коробка №$boxNumber уже отсканирована в этой сессии!');
    }

    return Box(
      id: 'local_${DateTime.now().millisecondsSinceEpoch}',
      barcode: barcode,
      boxNumber: boxNumber,
      productName: 'Локальная коробка #$boxNumber',
      productEan13: ean13,
      quantity: quantity > 0 ? quantity : 100,
      grade: grade,
      locationCode: state.currentLocation,
      status: 'Active',
    );
  }
}
