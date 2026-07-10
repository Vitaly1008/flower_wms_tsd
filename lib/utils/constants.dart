import '../services/config_service.dart';

class AppConstants {
  static String get apiBaseUrl => ConfigService.instance.apiBaseUrl;
  static String get deviceId => ConfigService.instance.deviceId;
  static const String tokenKey = 'auth_token';
  static const String userKey = 'user_data';
}

class ApiEndpoints {
  static const String login = '/api/auth/login';
  static const String startOperation = '/api/tsd/operation/start';
  static const String scan = '/api/tsd/scan';
  static const String confirmOperation = '/api/tsd/operation/confirm';
  static const String endOperation = '/api/tsd/operation/end';
  static const String syncOffline = '/api/tsd/sync';

  static const String syncBox = '/api/barcodes/sync-box';
}
