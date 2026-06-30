import 'package:flower_wms_tsd/services/config_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'services/secure_storage.dart';
import 'services/auth_service.dart';
import 'services/logger_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ConfigService.instance.loadConfig();
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ALPHA WMS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.green,
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF2E7D32),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2E7D32),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            minimumSize: const Size(double.infinity, 48),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: const BorderSide(color: Color(0xFF2E7D32)),
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      home: const AuthCheck(), // 👈 ПРОВЕРКА АВТОРИЗАЦИИ
      routes: {
        '/login': (context) => const LoginScreen(),
        '/home': (context) => const HomeScreen(),
      },
    );
  }
}

// ============================================================
// ПРОВЕРКА АВТОРИЗАЦИИ ПРИ ЗАПУСКЕ
// ============================================================

class AuthCheck extends StatefulWidget {
  const AuthCheck({super.key});

  @override
  State<AuthCheck> createState() => _AuthCheckState();
}

class _AuthCheckState extends State<AuthCheck> {
  final SecureStorageService _storage = SecureStorageService();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    try {
      final token = await _storage.getToken();
      final userJson = await _storage.getUser();

      if (token != null && token.isNotEmpty && userJson != null) {
        LoggerService.info(
            '🔑 Найден сохраненный токен, пробуем автоматический вход');

        // Проверяем валидность токена (если есть интернет)
        final authService = AuthService();
        final isValid = await authService.validateToken(token);

        if (isValid) {
          LoggerService.success('✅ Токен валидный, вход выполнен');
          _navigateToHome();
        } else {
          LoggerService.warning('⚠️ Токен невалидный, требуется вход');
          await _storage.clear();
          _navigateToLogin();
        }
      } else {
        LoggerService.info('🔑 Нет сохраненного токена, показываем логин');
        _navigateToLogin();
      }
    } catch (e) {
      LoggerService.error('❌ Ошибка проверки авторизации: $e');
      // Если ошибка (например, нет интернета) — пробуем войти по сохраненному токену
      final token = await _storage.getToken();
      if (token != null && token.isNotEmpty) {
        LoggerService.info(
            '🌐 Интернет отсутствует, пробуем войти по сохраненному токену');
        _navigateToHome();
      } else {
        _navigateToLogin();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _navigateToHome() {
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/home');
    }
  }

  void _navigateToLogin() {
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: _isLoading
            ? const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                    color: Color(0xFF2E7D32),
                  ),
                  SizedBox(height: 16),
                  Text('Загрузка...'),
                ],
              )
            : const SizedBox.shrink(),
      ),
    );
  }
}
