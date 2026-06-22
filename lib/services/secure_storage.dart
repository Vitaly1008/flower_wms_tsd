import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageService {
  static final SecureStorageService _instance =
      SecureStorageService._internal();
  factory SecureStorageService() => _instance;

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  SecureStorageService._internal();

  Future<void> saveToken(String token) async {
    await _storage.write(key: 'token', value: token);
  }

  Future<String?> getToken() async {
    return await _storage.read(key: 'token');
  }

  Future<void> saveUser(String userJson) async {
    await _storage.write(key: 'user', value: userJson);
  }

  Future<String?> getUser() async {
    return await _storage.read(key: 'user');
  }

  Future<void> clear() async {
    await _storage.deleteAll();
  }
}
