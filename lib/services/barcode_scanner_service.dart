import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intent_receiver/intent_receiver.dart';

class BarcodeScannerService {
  static StreamSubscription<IntentReceived>? _intentSubscription;
  static bool _isListening = false;

  // Известные action для Urovo RT40
  static const List<String> _scanActions = [
    'com.urovo.scanner.ACTION_BARCODE_RESULT',
    'com.urovo.scanner.ACTION_SCAN_RESULT',
    'com.urovo.scanner.ACTION_SCAN',
    'com.urovo.scanservice.ACTION_SCAN',
    'com.android.scanner.ACTION_SCAN',
    'android.intent.action.VIEW',
  ];

  static void startListening(Function(String) onScan) {
    if (_isListening) {
      print('ℹ️ Сканер уже активен');
      return;
    }

    try {
      print('🔵 Активация сканера Urovo RT40 через IntentReceiver...');

      // Инициализируем IntentReceiver и подписываемся на события
      _intentSubscription = IntentReceiver.initialize().listen(
        (IntentReceived intent) {
          _handleIntent(intent, onScan);
        },
        onError: (error) {
          print('❌ Ошибка в IntentReceiver: $error');
        },
        onDone: () {
          print('🔴 IntentReceiver завершил работу');
          _isListening = false;
        },
      );

      _isListening = true;
      print('✅ Сканер Urovo RT40 успешно активирован');
      print('📌 Нажмите триггер на ТСД для сканирования');
    } catch (e, stackTrace) {
      print('❌ Ошибка активации сканера: $e');
      print('Stack trace: $stackTrace');
    }
  }

  static void _handleIntent(IntentReceived intent, Function(String) onScan) {
    print('📡 Получен Intent:');
    print('  Action: ${intent.action}');
    print('  Data: ${intent.data}');
    print('  Extras: ${intent.extras}');

    String? barcode;

    // 1. Проверяем action - если не наш, игнорируем
    if (!_scanActions.contains(intent.action)) {
      print('  ⏭️ Пропускаем (неизвестный action)');
      return;
    }

    // 2. Ищем штрихкод в extras (наиболее частый случай)
    if (intent.extras != null) {
      // Основные ключи для RT40
      final barcodeKeys = [
        'barcode',
        'data',
        'code',
        'scanData',
        'SCAN_RESULT',
        'BARCODE',
        'value',
        'text',
        'result',
        'scan_result',
        'scan_data',
        'string',
        'content',
        'BarcodeData',
        'scandata',
      ];

      for (final key in barcodeKeys) {
        final value = intent.extras?[key];
        if (value != null && value.toString().isNotEmpty) {
          barcode = value.toString();
          print('  📍 Найден штрихкод в extras[$key]: $barcode');
          break;
        }
      }
    }

    // 3. Если не нашли в extras, проверяем data
    if (barcode == null || barcode.isEmpty) {
      if (intent.data != null && intent.data!.isNotEmpty) {
        barcode = intent.data;
        print('  📍 Найден штрихкод в data: $barcode');
      }
    }

    // 4. Если нашли штрихкод - вызываем колбэк
    if (barcode != null && barcode.isNotEmpty) {
      print('✅ Отсканирован штрихкод: $barcode');

      // Добавляем виброотклик
      HapticFeedback.heavyImpact();

      onScan(barcode);
    } else {
      print('⚠️ Не удалось извлечь штрихкод из Intent');
      print('  Полный Intent: $intent');
    }
  }

  static void stopListening() {
    if (!_isListening) return;

    try {
      print('🔵 Деактивация сканера...');

      _intentSubscription?.cancel();
      _intentSubscription = null;
      _isListening = false;

      print('✅ Сканер Urovo RT40 деактивирован');
    } catch (e) {
      print('❌ Ошибка деактивации: $e');
    }
  }

  static bool isListening() => _isListening;

  // Метод для проверки статуса (опционально)
  static Future<bool> checkScannerStatus() async {
    // Просто возвращаем статус подписки
    return _isListening;
  }
}
