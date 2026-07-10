import 'package:flutter/material.dart';
import '../services/offline_service.dart';
import '../services/sync_service.dart';
import '../services/logger_service.dart';

class PendingTransactionsScreen extends StatefulWidget {
  const PendingTransactionsScreen({super.key});

  @override
  State<PendingTransactionsScreen> createState() =>
      _PendingTransactionsScreenState();
}

class _PendingTransactionsScreenState extends State<PendingTransactionsScreen> {
  final OfflineService _offlineService = OfflineService();
  final SyncService _syncService = SyncService();
  List<Map<String, dynamic>> _transactions = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTransactions();
  }

  Future<void> _loadTransactions() async {
    setState(() => _isLoading = true);
    try {
      _transactions = await _offlineService.getUnsyncedTransactions();
    } catch (e) {
      LoggerService.error('Ошибка загрузки транзакций: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteTransaction(String transactionId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить операцию?'),
        content:
            const Text('Операция будет удалена без синхронизации. Продолжить?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        // Удаляем транзакцию из БД
        await _offlineService.deleteTransaction(transactionId);
        _transactions.removeWhere((t) => t['transaction_id'] == transactionId);
        setState(() {});

        // Обновляем бейдж
        final pendingCount = await _offlineService.getPendingCount();
        // TODO: обновить бейдж через стрим

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Операция удалена'),
            duration: Duration(seconds: 1),
            backgroundColor: Colors.green,
          ),
        );
      } catch (e) {
        LoggerService.error('Ошибка удаления: $e');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Ошибка: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _syncAll() async {
    if (_transactions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Нет операций для синхронизации'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await _syncService.syncManual();
      await _loadTransactions();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              '✅ Синхронизация завершена. Осталось: ${_transactions.length}'),
          duration: Duration(seconds: 2),
          backgroundColor: _transactions.isEmpty ? Colors.green : Colors.orange,
        ),
      );
    } catch (e) {
      LoggerService.error('Ошибка синхронизации: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Ошибка: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('📋 Ожидают синхронизации (${_transactions.length})'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadTransactions,
            tooltip: 'Обновить',
          ),
          IconButton(
            icon: const Icon(Icons.sync),
            onPressed: _syncAll,
            tooltip: 'Синхронизировать все',
          ),
          if (_transactions.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Удалить все операции?'),
                    content: const Text(
                        'Все операции будут удалены без синхронизации. Продолжить?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Отмена'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Удалить все',
                            style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                );

                if (confirm == true) {
                  for (var tx in _transactions) {
                    await _offlineService
                        .deleteTransaction(tx['transaction_id']);
                  }
                  await _loadTransactions();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('🗑️ Все операции удалены'),
                      duration: Duration(seconds: 1),
                      backgroundColor: Colors.grey,
                    ),
                  );
                }
              },
              tooltip: 'Удалить все',
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _transactions.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle, size: 64, color: Colors.green),
                      SizedBox(height: 16),
                      Text(
                        'Нет операций для синхронизации',
                        style: TextStyle(fontSize: 18, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(8),
                  itemCount: _transactions.length,
                  itemBuilder: (context, index) {
                    final tx = _transactions[index];
                    final createdAt =
                        DateTime.fromMillisecondsSinceEpoch(tx['created_at']);
                    final operationType = tx['operation_type'] ?? 'Unknown';
                    final barcode = tx['barcode'] ?? 'Нет';
                    final retryCount = tx['retry_count'] ?? 0;
                    final errorMessage = tx['error_message'];

                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      elevation: 2,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: errorMessage != null
                              ? Colors.red[100]
                              : Colors.orange[100],
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              color: errorMessage != null
                                  ? Colors.red
                                  : Colors.orange,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          '📦 $operationType',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Штрихкод: $barcode'),
                            Text(
                              '🕐 ${createdAt.toLocal().toString().substring(0, 19)}',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey),
                            ),
                            if (retryCount > 0)
                              Text(
                                '⚠️ Попыток: $retryCount',
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.orange),
                              ),
                            if (errorMessage != null)
                              Text(
                                '❌ $errorMessage',
                                style: const TextStyle(
                                    fontSize: 12, color: Colors.red),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                        isThreeLine: errorMessage != null,
                        trailing: IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () =>
                              _deleteTransaction(tx['transaction_id']),
                          tooltip: 'Удалить',
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
