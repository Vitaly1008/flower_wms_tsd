import 'dart:convert';
import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flower_wms_tsd/services/secure_storage.dart';
import '../models/box.dart';
import '../services/offline_service.dart';
import '../services/api_service.dart';
import '../services/logger_service.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  final OfflineService _offlineService = OfflineService();
  final ApiService _apiService = ApiService();
  final Connectivity _connectivity = Connectivity();

  bool _isSyncing = false;
  bool _isInitialized = false;

  final StreamController<SyncStatus> _statusController =
      StreamController<SyncStatus>.broadcast();
  Stream<SyncStatus> get statusStream => _statusController.stream;

  final StreamController<int> _pendingCountController =
      StreamController<int>.broadcast();
  Stream<int> get pendingCountStream => _pendingCountController.stream;

  // ============================================================
  // ИНИЦИАЛИЗАЦИЯ
  // ============================================================

  Future<void> init() async {
    if (_isInitialized) return;
    _isInitialized = true;

    LoggerService.info('🔄 Инициализация SyncService');

    await _checkConnectivity();

    _connectivity.onConnectivityChanged.listen((result) {
      _onConnectivityChanged(result);
    });

    Timer.periodic(const Duration(seconds: 10), (timer) async {
      final count = await _offlineService.getPendingCount();
      _pendingCountController.add(count);
    });

    await syncAll();
  }

  // ============================================================
  // ПРОВЕРКА ПОДКЛЮЧЕНИЯ
  // ============================================================

  Future<void> _checkConnectivity() async {
    final result = await _connectivity.checkConnectivity();
    _onConnectivityChanged(result);
  }

  void _onConnectivityChanged(List<ConnectivityResult> result) {
    final isConnected =
        result.isNotEmpty && result.first != ConnectivityResult.none;

    if (isConnected) {
      LoggerService.success('🌐 Интернет восстановлен');
      _statusController.add(SyncStatus.online);
      syncAll();
    } else {
      LoggerService.warning('🌐 Интернет отсутствует');
      _statusController.add(SyncStatus.offline);
    }
  }

  // ============================================================
  // СИНХРОНИЗАЦИЯ
  // ============================================================

  Future<void> syncAll() async {
    if (_isSyncing) {
      LoggerService.warning('🔄 Синхронизация уже выполняется');
      return;
    }

    final isConnected = await _checkInternet();
    if (!isConnected) {
      LoggerService.warning('🌐 Нет интернета, синхронизация отложена');
      return;
    }

    final pendingCount = await _offlineService.getPendingCount();
    if (pendingCount == 0) {
      LoggerService.info('✅ Нет транзакций для синхронизации');
      return;
    }

    _isSyncing = true;
    _statusController.add(SyncStatus.syncing);

    LoggerService.info('🔄 Начало синхронизации ($pendingCount транзакций)');

    try {
      final transactions = await _offlineService.getUnsyncedTransactions();
      int successCount = 0;
      int errorCount = 0;

      for (var tx in transactions) {
        try {
          final payload = jsonDecode(tx['payload']);
          final operationType = tx['operation_type'];
          final boxesData = payload['boxes'] as List<dynamic>? ?? [];

          LoggerService.info(
              '  📤 Синхронизация: ${tx['transaction_id']}, операций: ${boxesData.length}');

          // 👇 ДОБАВЛЯЕМ ПРОВЕРКУ
          if (boxesData.isEmpty) {
            LoggerService.warning('⚠️ Нет коробок в транзакции!');
            continue;
          }

          LoggerService.info(
              '  📦 Коробки в транзакции: ${boxesData.map((b) => b['barcode']).join(', ')}');

          bool allSuccess = true;
          for (var boxData in boxesData) {
            final box = Box.fromJson(boxData as Map<String, dynamic>);

            LoggerService.info('  📤 Отправка коробки: ${box.barcode}');

            final result = await _apiService.syncOfflineTransaction(
              transactionId: tx['transaction_id'],
              operationType: operationType,
              barcode: box.barcode,
              payload: {
                'boxId': box.id,
                'boxNumber': box.boxNumber,
                'productName': box.productName,
                'productEan13': box.productEan13,
                'quantity': box.quantity,
                'locationCode': payload['locationCode'] ?? 'UNKNOWN',
                'grade': box.grade,
                'operationType': operationType,
              },
            );

            LoggerService.info(
                '  📥 Результат: ${result['success']}'); // 👈 ДОБАВЛЯЕМ

            if (result['success'] != true) {
              allSuccess = false;
              break;
            }
          }

          if (allSuccess) {
            await _offlineService.markAsSynced(tx['transaction_id']);
            successCount++;
            LoggerService.success(
                '  ✅ ${tx['transaction_id']} синхронизирована');
          } else {
            await _offlineService.markAsError(
              tx['transaction_id'],
              'Ошибка синхронизации коробок',
            );
            errorCount++;
            LoggerService.error(
                '  ❌ ${tx['transaction_id']}: ошибка синхронизации');
          }
        } catch (e) {
          await _offlineService.markAsError(
            tx['transaction_id'],
            e.toString(),
          );
          errorCount++;
          LoggerService.error('  ❌ ${tx['transaction_id']}: $e');
        }

        final remaining = await _offlineService.getPendingCount();
        _pendingCountController.add(remaining);
      }

      LoggerService.success(
          '✅ Синхронизация завершена: $successCount успешно, $errorCount ошибок');

      await _offlineService.cleanOldSynced();
    } catch (e) {
      LoggerService.error('❌ Ошибка синхронизации: $e');
    } finally {
      _isSyncing = false;
      _statusController.add(SyncStatus.online);

      final remaining = await _offlineService.getPendingCount();
      _pendingCountController.add(remaining);
    }
  }

  Future<void> syncManual() async {
    LoggerService.info('🔄 Ручная синхронизация');
    await syncAll();
  }

  // ============================================================
  // ВСПОМОГАТЕЛЬНЫЕ МЕТОДЫ
  // ============================================================

  Future<bool> _checkInternet() async {
    final result = await _connectivity.checkConnectivity();
    return result.isNotEmpty && result.first != ConnectivityResult.none;
  }

  Future<int> getPendingCount() async {
    return await _offlineService.getPendingCount();
  }

  Future<bool> hasPending() async {
    final count = await getPendingCount();
    return count > 0;
  }

  bool get isSyncing => _isSyncing;

  Future<bool> hasInternet() async {
    return await _checkInternet();
  }

  /// Принудительная проверка интернета (обход connectivity_plus)
  Future<bool> checkInternetManual() async {
    try {
      final token = await SecureStorageService().getToken();
      if (token == null || token.isEmpty) {
        LoggerService.warning('🌐 Нет токена для проверки интернета');
        return false;
      }

      final response = await _apiService.get(
        '/api/auth/me',
        headers: {
          'Authorization': 'Bearer $token',
        },
      );

      final isOnline = response.statusCode == 200;
      if (isOnline) {
        LoggerService.success('🌐 Интернет доступен');
      } else {
        LoggerService.warning(
            '🌐 Сервер ответил с кодом: ${response.statusCode}');
      }
      return isOnline;
    } catch (e) {
      LoggerService.warning('🌐 Проверка интернета: недоступен ($e)');
      return false;
    }
  }

  void dispose() {
    _statusController.close();
    _pendingCountController.close();
  }
}

enum SyncStatus {
  online,
  offline,
  syncing,
}
