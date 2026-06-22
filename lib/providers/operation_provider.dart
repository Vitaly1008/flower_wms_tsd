import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/box.dart';
import '../services/api_service.dart';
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

  OperationNotifier() : super(OperationState());

  void clearError() {
    state = state.copyWith(error: null);
  }

  // Начать операцию
  Future<void> startOperation(String type) async {
    state = state.copyWith(isLoading: true, error: null, operationType: type);

    try {
      final result = await _api.startOperation(
        operationType: type,
        deviceId: AppConstants.deviceId,
      );

      state = state.copyWith(
        isLoading: false,
        sessionId: result['sessionId'],
        scannedBoxes: [],
        currentLocation: 'UNKNOWN',
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
      rethrow;
    }
  }

  // Сканировать коробку
  Future<Box> scanBox(String barcode) async {
    try {
      final result = await _api.scanBarcode(
        barcode: barcode,
        deviceId: AppConstants.deviceId,
      );

      // Если сканирование вернуло данные о коробке
      if (result['success'] == true && result['data'] != null) {
        final boxData = result['data'];
        final box = Box(
          id: boxData['boxId'] ?? boxData['id'],
          barcode: barcode,
          boxNumber: boxData['boxNumber'] ?? 0,
          productName: boxData['productName'] ?? boxData['productName'],
          productEan13: boxData['ean13'] ?? '',
          quantity: boxData['quantity'] ?? boxData['currentQuantity'] ?? 0,
          grade: boxData['grade'] ?? '',
          locationId: boxData['locationId'],
          locationCode: boxData['locationCode'],
        );

        state = state.copyWith(
          scannedBoxes: [...state.scannedBoxes, box],
        );

        return box;
      }

      throw Exception('Не удалось получить информацию о коробке');
    } catch (e) {
      rethrow;
    }
  }

  // Сканировать локацию
  void scanLocation(String locationCode) {
    state = state.copyWith(
      currentLocation: locationCode,
      // Меняем локацию у всех коробок в списке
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
        );
      }).toList(),
    );
  }

  // Сканировать заказ
  Future<void> scanOrder(String orderNumber) async {
    try {
      final result = await _api.getOrderInfo(orderNumber);
      state = state.copyWith(
        orderNumber: orderNumber,
        orderId: result['id'],
      );
    } catch (e) {
      rethrow;
    }
  }

  // Удалить коробку из списка
  void removeBox(int index) {
    final newList = List<Box>.from(state.scannedBoxes);
    newList.removeAt(index);
    state = state.copyWith(scannedBoxes: newList);
  }

  // Подтвердить операцию
  Future<void> confirmOperation({String? comment}) async {
    state = state.copyWith(isLoading: true);

    try {
      await _api.confirmOperation(
        deviceId: AppConstants.deviceId,
        comment: comment,
      );

      state = state.copyWith(
        isLoading: false,
        scannedBoxes: [],
        currentLocation: 'UNKNOWN',
        orderNumber: null,
        orderId: null,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
      rethrow;
    }
  }

  // Завершить операцию (отмена)
  Future<void> cancelOperation() async {
    state = state.copyWith(isLoading: true);

    try {
      await _api.endOperation(
        deviceId: AppConstants.deviceId,
      );

      state = state.copyWith(
        isLoading: false,
        scannedBoxes: [],
        currentLocation: 'UNKNOWN',
        orderNumber: null,
        orderId: null,
        sessionId: null,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
      rethrow;
    }
  }

  // Очистить состояние (при выходе)
  void reset() {
    state = OperationState();
  }
}
