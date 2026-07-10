import 'dart:convert';
import 'package:flower_wms_tsd/services/logger_service.dart';
import 'package:sqflite/sqflite.dart';
import '../database/database_helper.dart';
import '../models/box.dart';

class OfflineService {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  // ============================================================
  // ТРАНЗАКЦИИ
  // ============================================================

  /// Сохранение транзакции
  Future<String> saveTransaction({
    required String operationType,
    required String barcode,
    required Map<String, dynamic> payload,
    required String deviceId,
  }) async {
    try {
      final db = await _dbHelper.database;
      final transactionId = 'offline_${DateTime.now().millisecondsSinceEpoch}';

      await db.insert(
        'offline_transactions',
        {
          'transaction_id': transactionId,
          'operation_type': operationType,
          'barcode': barcode,
          'payload': jsonEncode(payload),
          'device_id': deviceId,
          'created_at': DateTime.now().millisecondsSinceEpoch,
          'is_synced': 0,
          'retry_count': 0,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      print('💾 Транзакция сохранена: $transactionId');
      return transactionId;
    } catch (e) {
      print('❌ Ошибка сохранения транзакции: $e');
      rethrow;
    }
  }

  /// Получение всех несинхронизированных транзакций
  Future<List<Map<String, dynamic>>> getUnsyncedTransactions() async {
    try {
      final db = await _dbHelper.database;
      return await db.query(
        'offline_transactions',
        where: 'is_synced = 0 AND retry_count < 5',
        orderBy: 'created_at ASC',
      );
    } catch (e) {
      print('❌ Ошибка получения транзакций: $e');
      return [];
    }
  }

  /// Получение количества несинхронизированных транзакций
  Future<int> getPendingCount() async {
    try {
      final db = await _dbHelper.database;
      final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM offline_transactions WHERE is_synced = 0',
      );
      return (result.first['count'] as int?) ?? 0;
    } catch (e) {
      print('❌ Ошибка подсчета транзакций: $e');
      return 0;
    }
  }

  /// Отметить транзакцию как синхронизированную
  Future<void> markAsSynced(String transactionId) async {
    try {
      final db = await _dbHelper.database;
      await db.update(
        'offline_transactions',
        {
          'is_synced': 1,
          'synced_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );
      print('✅ Транзакция синхронизирована: $transactionId');
    } catch (e) {
      print('❌ Ошибка отметки синхронизации: $e');
    }
  }

  /// Отметить транзакцию с ошибкой
  Future<void> markAsError(String transactionId, String error) async {
    try {
      final db = await _dbHelper.database;
      await db.update(
        'offline_transactions',
        {
          'retry_count': db.rawUpdate('''
            UPDATE offline_transactions 
            SET retry_count = retry_count + 1
            WHERE transaction_id = ?
          ''', [transactionId]),
          'error_message': error,
        },
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );
      print('⚠️ Транзакция с ошибкой: $transactionId - $error');
    } catch (e) {
      print('❌ Ошибка отметки ошибки: $e');
    }
  }

  /// Удалить старые синхронизированные транзакции
  Future<void> cleanOldSynced({int olderThanDays = 30}) async {
    try {
      final db = await _dbHelper.database;
      final cutoff = DateTime.now()
          .subtract(Duration(days: olderThanDays))
          .millisecondsSinceEpoch;

      final deleted = await db.delete(
        'offline_transactions',
        where: 'is_synced = 1 AND synced_at < ?',
        whereArgs: [cutoff],
      );

      if (deleted > 0) {
        print('🗑️ Удалено $deleted старых транзакций');
      }
    } catch (e) {
      print('❌ Ошибка очистки транзакций: $e');
    }
  }

  // ============================================================
  // КЭШ КОРОБОК
  // ============================================================

  /// Кэширование коробки
  Future<void> cacheBox(Box box) async {
    try {
      final db = await _dbHelper.database;
      await db.insert(
        'boxes_cache',
        {
          'box_id': box.id,
          'barcode': box.barcode,
          'box_number': box.boxNumber,
          'product_name': box.productName,
          'product_ean13': box.productEan13,
          'quantity': box.quantity,
          'grade': box.grade,
          'location_code': box.locationCode,
          'status': box.status,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      print('💾 Коробка закэширована: #${box.boxNumber}');
    } catch (e) {
      print('❌ Ошибка кэширования коробки: $e');
    }
  }

  /// Получение коробки из кэша по штрихкоду
  Future<Box?> getCachedBox(String barcode) async {
    try {
      final db = await _dbHelper.database;
      final result = await db.query(
        'boxes_cache',
        where: 'barcode = ?',
        whereArgs: [barcode],
      );

      if (result.isNotEmpty) {
        final data = result.first;
        return Box(
          id: data['box_id'] as String,
          barcode: data['barcode'] as String,
          boxNumber: data['box_number'] as int,
          productName: data['product_name'] as String,
          productEan13: data['product_ean13'] as String,
          quantity: data['quantity'] as int,
          grade: data['grade'] as String,
          locationCode: data['location_code'] as String?,
          status: data['status'] as String?,
        );
      }
      return null;
    } catch (e) {
      print('❌ Ошибка получения коробки из кэша: $e');
      return null;
    }
  }

  /// Получение всех коробок из кэша
  Future<List<Box>> getAllCachedBoxes() async {
    try {
      final db = await _dbHelper.database;
      final result = await db.query(
        'boxes_cache',
        orderBy: 'box_number ASC',
      );

      return result
          .map((data) => Box(
                id: data['box_id'] as String,
                barcode: data['barcode'] as String,
                boxNumber: data['box_number'] as int,
                productName: data['product_name'] as String,
                productEan13: data['product_ean13'] as String,
                quantity: data['quantity'] as int,
                grade: data['grade'] as String,
                locationCode: data['location_code'] as String?,
                status: data['status'] as String?,
              ))
          .toList();
    } catch (e) {
      print('❌ Ошибка получения коробок из кэша: $e');
      return [];
    }
  }

  // ============================================================
  // СТАТИСТИКА
  // ============================================================

  /// Получение статистики офлайн-режима
  Future<Map<String, dynamic>> getStats() async {
    final pending = await getPendingCount();
    final cachedBoxes = await getAllCachedBoxes();

    return {
      'pendingTransactions': pending,
      'cachedBoxes': cachedBoxes.length,
      'hasOfflineData': pending > 0 || cachedBoxes.isNotEmpty,
    };
  }

  /// Удаление транзакции
  Future<void> deleteTransaction(String transactionId) async {
    try {
      final db = await _dbHelper.database;
      await db.delete(
        'offline_transactions',
        where: 'transaction_id = ?',
        whereArgs: [transactionId],
      );
      print('🗑️ Транзакция удалена: $transactionId');
    } catch (e) {
      print('❌ Ошибка удаления транзакции: $e');
      rethrow;
    }
  }

  /// Проверка, существует ли коробка с таким номером в кэше
  Future<bool> isBoxNumberExists(int boxNumber) async {
    try {
      final db = await _dbHelper.database;
      final result = await db.query(
        'boxes_cache',
        where: 'box_number = ?',
        whereArgs: [boxNumber],
      );
      return result.isNotEmpty;
    } catch (e) {
      LoggerService.error('Ошибка проверки номера коробки: $e');
      return false;
    }
  }

  /// Получение всех номеров коробок из кэша
  Future<List<int>> getAllBoxNumbers() async {
    try {
      final db = await _dbHelper.database;
      final result = await db.query(
        'boxes_cache',
        columns: ['box_number'],
      );
      return result.map((row) => row['box_number'] as int).toList();
    } catch (e) {
      LoggerService.error('Ошибка получения номеров коробок: $e');
      return [];
    }
  }
}
