import 'dart:async';

import 'package:flower_wms_tsd/screens/pending_transactions_screen.dart';
import 'package:flower_wms_tsd/services/logger_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/auth_service.dart';
import '../services/sync_service.dart';
import '../widgets/connection_status_widget.dart';
import 'receiving_screen.dart';
import 'shipping_screen.dart';
import 'inventory_screen.dart';
import 'about_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final SyncService _syncService = SyncService();
  bool _isSyncing = false;
  Timer? _internetCheckTimer;

  @override
  void initState() {
    super.initState();
    _syncService.init();

    _syncService.statusStream.listen((status) {
      if (mounted) {
        setState(() {
          _isSyncing = status == SyncStatus.syncing;
        });
      }
    });
    // 👇 ЗАПУСКАЕМ ПЕРИОДИЧЕСКУЮ ПРОВЕРКУ ИНТЕРНЕТА
    _startInternetCheck();
  }

  void _startInternetCheck() {
    // Проверяем сразу
    _checkAndSync();

    // И каждые 30 секунд
    _internetCheckTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      _checkAndSync();
    });
  }

  Future<void> _checkAndSync() async {
    final hasPending = await _syncService.hasPending();
    if (!hasPending) return;

    // Проверяем интернет через API
    final hasInternet = await _syncService.checkInternetManual();
    if (hasInternet) {
      LoggerService.info('🌐 Интернет доступен, запускаем синхронизацию...');
      await _syncService.syncManual();
    }
  }

  @override
  void dispose() {
    _internetCheckTimer?.cancel();
    super.dispose();
  }

  Future<void> _logout() async {
    await AuthService().logout();
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  Future<void> _manualSync() async {
    if (_isSyncing) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⏳ Синхронизация уже выполняется...'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    final hasPending = await _syncService.hasPending();
    if (!hasPending) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Нет транзакций для синхронизации'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('🔄 Синхронизация...'),
        duration: Duration(seconds: 2),
      ),
    );

    await _syncService.syncManual();

    final remaining = await _syncService.getPendingCount();
    if (remaining == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ Синхронизация завершена'),
          duration: Duration(seconds: 2),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('⚠️ Осталось $remaining транзакций'),
          duration: Duration(seconds: 2),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: null,
        actions: [
          // 👈 КНОПКА ПЕРЕХОДА К СПИСКУ ТРАНЗАКЦИЙ
          IconButton(
            icon: const Icon(Icons.list_alt),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PendingTransactionsScreen(),
                ),
              );
            },
            tooltip: 'Список операций на синхронизацию',
          ),
          const PendingBadge(),
          const SizedBox(width: 4),
          IconButton(
            icon: _isSyncing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.sync),
            onPressed: _isSyncing ? null : _manualSync,
            tooltip: 'Синхронизировать',
          ),
          const SizedBox(width: 4),
          const ConnectionStatusWidget(),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.info_outline),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AboutScreen(),
                ),
              );
            },
            tooltip: 'О программе',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Выйти',
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                /*const SizedBox(height: 20),
                const Text(
                  '📦 Выберите операцию',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 40),*/
                _buildOperationButton(
                  icon: Icons.inbox,
                  title: '📥 Приемка',
                  subtitle: 'Прием товара на склад',
                  color: Colors.blue,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ReceivingScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                _buildOperationButton(
                  icon: Icons.outbox,
                  title: '📤 Отгрузка',
                  subtitle: 'Отгрузка товара со склада',
                  color: Colors.orange,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ShippingScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                _buildOperationButton(
                  icon: Icons.inventory,
                  title: '📊 Инвентаризация',
                  subtitle: 'Пересчет остатков и перемещение',
                  color: Colors.teal,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const InventoryScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOperationButton({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: Colors.grey[400],
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
