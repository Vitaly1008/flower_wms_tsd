import 'dart:convert';
import 'package:flutter/services.dart';

class ConfigService {
  static ConfigService? _instance;
  static ConfigService get instance {
    _instance ??= ConfigService._();
    return _instance!;
  }

  String apiBaseUrl = '';
  String deviceId = '';

  ConfigService._();

  Future<void> loadConfig() async {
    try {
      final String configString =
          await rootBundle.loadString('assets/config.json');
      final Map<String, dynamic> config = jsonDecode(configString);

      apiBaseUrl = config['apiBaseUrl'] ?? 'http://localhost:5152';
      deviceId = config['deviceId'] ?? 'RT40_001';

      print('✅ Конфигурация загружена: $apiBaseUrl');
    } catch (e) {
      print(
          '⚠️ Не удалось загрузить конфигурацию, используем значения по умолчанию');
      apiBaseUrl = 'http://localhost:5152';
      deviceId = 'RT40_001';
    }
  }
}
