import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class BarcodeScannerService {
  static const MethodChannel _channel = MethodChannel('com.urovo.scanner');
  static bool _isListening = false;
  static Function(String)? _onScanCallback;
  static Function(String)? _onErrorCallback;
  static Timer? _debounceTimer;
  static String? _lastScannedBarcode;

  // ============================================================
  // ПУБЛИЧНЫЕ МЕТОДЫ
  // ============================================================

  static void startListening({
    required Function(String) onScan,
    Function(String)? onError,
  }) {
    if (_isListening) {
      print('ℹ️ Сканер уже активен');
      return;
    }

    _onScanCallback = onScan;
    _onErrorCallback = onError;

    try {
      print('🔵 Активация сканера...');

      // Устанавливаем обработчик для входящих сообщений
      _channel.setMethodCallHandler((call) async {
        print('📡 Получен вызов: ${call.method}');
        if (call.method == 'onBarcodeScanned') {
          final barcode = call.arguments as String?;
          // ✅ ЛОГИРУЕМ ТО, ЧТО ПРИШЛО ИЗ ANDROID
          print('📷 Сырой штрихкод из Android: "$barcode"');
          print('📷 Длина: ${barcode?.length}');
          if (barcode != null) {
            print('📷 Коды символов: ${barcode.codeUnits.join(", ")}');
          }
          if (barcode != null && barcode.isNotEmpty) {
            print('📷 Сырой штрихкод: "$barcode"');
            _handleScannedBarcode(barcode);
          }
        }
        return null;
      });

      // Активируем сканер
      _channel.invokeMethod('activateScanner');

      _isListening = true;
      print('✅ Сканер активирован');
    } catch (e) {
      print('❌ Ошибка активации: $e');
      _onErrorCallback?.call('Ошибка активации сканера: $e');
    }
  }

  static void stopListening() {
    if (!_isListening) return;

    try {
      _channel.invokeMethod('deactivateScanner');
      _channel.setMethodCallHandler(null);
      _isListening = false;
      _onScanCallback = null;
      _onErrorCallback = null;
      _debounceTimer?.cancel();
      _lastScannedBarcode = null;
      print('✅ Сканер деактивирован');
    } catch (e) {
      print('❌ Ошибка деактивации: $e');
    }
  }

  static bool isListening() => _isListening;

  // ============================================================
  // ПРИВАТНЫЕ МЕТОДЫ
  // ============================================================

  /// Очистка штрихкода от префиксов и управляющих символов
  static String _cleanBarcode(String raw) {
    if (raw.isEmpty) return raw;

    String cleaned = raw;

    // 1. Удаляем распространенные префиксы сканеров
    final prefixes = [
      '] ', // Urovo RT40 через DataWedge
      ']', // Некоторые сканеры
      '\\', // Экранирование
      '/', // Некоторые сканеры
      '--', // Некоторые сканеры
      '??', // Ошибка распознавания
    ];

    for (var prefix in prefixes) {
      if (cleaned.startsWith(prefix)) {
        cleaned = cleaned.substring(prefix.length);
        print('  🔧 Удален префикс "$prefix"');
        break;
      }
    }

    // 2. Удаляем пробелы в начале и конце
    cleaned = cleaned.trim();

    // 3. Удаляем управляющие символы в конце
    final controlChars = ['\n', '\r', '\t', '\0', '\x1B', '\x00'];
    for (var char in controlChars) {
      while (cleaned.isNotEmpty && cleaned.endsWith(char)) {
        cleaned = cleaned.substring(0, cleaned.length - 1);
        print('  🔧 Удален управляющий символ: $char');
      }
    }

    // 4. Удаляем невидимые символы
    cleaned = cleaned.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '');

    return cleaned;
  }

  static void _handleScannedBarcode(String barcode) {
    // 1. Очищаем штрихкод
    final cleaned = _cleanBarcode(barcode);

    if (cleaned.isEmpty) {
      print('⚠️ Штрихкод пуст после очистки');
      _onErrorCallback?.call('Пустой штрихкод');
      return;
    }

    print('📷 Очищенный штрихкод: "$cleaned"');

    // 2. Дебаунс (защита от двойного сканирования)
    if (_debounceTimer?.isActive ?? false) {
      print('⏳ Дебаунс: пропускаем повторное сканирование');
      return;
    }

    if (_lastScannedBarcode == cleaned) {
      print('🔄 Повторный штрихкод, игнорируем');
      return;
    }

    _lastScannedBarcode = cleaned;
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      _lastScannedBarcode = null;
    });

    // 3. Виброотклик
    try {
      HapticFeedback.heavyImpact();
    } catch (e) {
      // Игнорируем ошибки вибрации
    }

    // 4. Вызываем колбэк
    _onScanCallback?.call(cleaned);
  }
}
