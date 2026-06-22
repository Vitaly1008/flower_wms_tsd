class AppConstants {
  static const String apiBaseUrl = 'http://localhost:5152';
  static const String tokenKey = 'auth_token';
  static const String userKey = 'user_data';
  static const String deviceId = 'FLUTTER_WEB_001'; // Для Web версии
}

class ApiEndpoints {
  static const String login = '/api/auth/login';
  static const String startOperation = '/api/tsd/operation/start';
  static const String scan = '/api/tsd/scan';
  static const String confirmOperation = '/api/tsd/operation/confirm';
  static const String endOperation = '/api/tsd/operation/end';
  static const String syncOffline = '/api/tsd/sync';
}
