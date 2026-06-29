import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class LoggerService {
  static final LoggerService _instance = LoggerService._internal();
  factory LoggerService() => _instance;
  LoggerService._internal();

  static const String _logFileName = 'wms_errors.log';
  static const int _maxLogSize = 1024 * 1024; // 1 MB

  // ============================================================
  // КОНСОЛЬНЫЙ ЛОГ (для отладки)
  // ============================================================

  static void log(String message, {bool isError = false}) {
    final prefix = isError ? '❌' : '📌';
    print('$prefix $message');
  }

  static void info(String message) {
    print('ℹ️ $message');
  }

  static void success(String message) {
    print('✅ $message');
  }

  static void warning(String message) {
    print('⚠️ $message');
  }

  static void error(String message, {dynamic error, StackTrace? stackTrace}) {
    print('❌ $message');
    if (error != null) {
      print('  Ошибка: $error');
    }
    if (stackTrace != null) {
      print('  Стек: $stackTrace');
    }
  }

  static void debug(String message) {
    if (kDebugMode) {
      print('🔍 $message');
    }
  }

  // ============================================================
  // ЗАПИСЬ В ФАЙЛ
  // ============================================================

  Future<String> _getLogFilePath() async {
    final directory = await getApplicationDocumentsDirectory();
    return '${directory.path}/$_logFileName';
  }

  /// Запись ошибки в лог-файл
  Future<void> logError(String error, {StackTrace? stackTrace}) async {
    try {
      final path = await _getLogFilePath();
      final file = File(path);

      final timestamp = DateTime.now().toIso8601String();
      final logEntry = '''
========================================
[$timestamp] ОШИБКА:
$error
${stackTrace != null ? 'СТЕК ТРЕЙС:\n$stackTrace\n' : ''}
========================================
''';

      // Проверяем размер файла
      if (await file.exists()) {
        final size = await file.length();
        if (size > _maxLogSize) {
          // Архивируем старый лог
          final archivePath = '$path.old';
          final archiveFile = File(archivePath);
          if (await archiveFile.exists()) {
            await archiveFile.delete();
          }
          await file.rename(archivePath);
        }
      }

      await file.writeAsString(logEntry, mode: FileMode.append);
      print('📝 Ошибка записана в лог: $path');
    } catch (e) {
      print('❌ Не удалось записать ошибку в лог: $e');
    }
  }

  /// Чтение лог-файла
  Future<String> readLog() async {
    try {
      final path = await _getLogFilePath();
      final file = File(path);
      if (await file.exists()) {
        return await file.readAsString();
      }
      return 'Лог пуст';
    } catch (e) {
      return 'Ошибка чтения лога: $e';
    }
  }

  /// Очистка лог-файла
  Future<void> clearLog() async {
    try {
      final path = await _getLogFilePath();
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
        print('🗑️ Лог очищен');
      }
    } catch (e) {
      print('❌ Не удалось очистить лог: $e');
    }
  }
}
