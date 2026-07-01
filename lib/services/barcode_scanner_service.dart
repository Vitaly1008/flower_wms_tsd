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

      _channel.setMethodCallHandler((call) async {
        print('📡 Получен вызов: ${call.method}');
        if (call.method == 'onBarcodeScanned') {
          final barcode = call.arguments as String?;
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

  static String _cleanBarcode(String raw) {
    if (raw.isEmpty) return raw;

    String cleaned = raw;

    final prefixes = [
      '] ',
      ']',
      '\\',
      '/',
      '--',
      '??',
    ];

    for (var prefix in prefixes) {
      if (cleaned.startsWith(prefix)) {
        cleaned = cleaned.substring(prefix.length);
        print('  🔧 Удален префикс "$prefix"');
        break;
      }
    }

    cleaned = cleaned.trim();

    final controlChars = ['\n', '\r', '\t', '\0', '\x1B', '\x00'];
    for (var char in controlChars) {
      while (cleaned.isNotEmpty && cleaned.endsWith(char)) {
        cleaned = cleaned.substring(0, cleaned.length - 1);
        print('  🔧 Удален управляющий символ: $char');
      }
    }

    cleaned = cleaned.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '');
    return cleaned;
  }

  static void _handleScannedBarcode(String barcode) {
    final cleaned = _cleanBarcode(barcode);

    if (cleaned.isEmpty) {
      print('⚠️ Штрихкод пуст после очистки');
      _onErrorCallback?.call('Пустой штрихкод');
      return;
    }

    print('📷 Очищенный штрихкод: "$cleaned"');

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

    try {
      HapticFeedback.heavyImpact();
    } catch (e) {
      // Игнорируем
    }

    _onScanCallback?.call(cleaned);
  }

  // ============================================================
  // 👇 ДОБАВЛЯЕМ МЕТОД
  // ============================================================

  /// Определяем тип штрихкода
  static String identifyBarcodeType(String barcode) {
    // Считаем количество тире
    final dashCount = barcode.split('-').length - 1;

    // Если 2 тире и формат буква-цифра-цифра → локация
    if (dashCount == 2) {
      final locationPattern = RegExp(r'^[A-Z]-\d{2}-\d{2}$');
      if (locationPattern.hasMatch(barcode)) {
        return 'location';
      }
    }

    // Если 3 тире → коробка (новый формат)
    if (dashCount == 3) {
      final parts = barcode.split('-');
      if (parts.isNotEmpty && RegExp(r'^\d{13}$').hasMatch(parts[0])) {
        return 'box';
      }
    }

    // Проверка на GS1-128 (обратная совместимость)
    if (barcode.startsWith('(01)')) {
      return 'box';
    }

    return 'unknown';
  }
}
