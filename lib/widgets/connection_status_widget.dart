import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/sync_service.dart';

// Provider для статуса подключения
final connectionStatusProvider =
    StateNotifierProvider<ConnectionNotifier, ConnectionStatus>((ref) {
  return ConnectionNotifier();
});

enum ConnectionStatus {
  online,
  offline,
  syncing,
}

class ConnectionNotifier extends StateNotifier<ConnectionStatus> {
  final SyncService _syncService = SyncService();

  ConnectionNotifier() : super(ConnectionStatus.online) {
    _init();
  }

  void _init() {
    // Слушаем статус синхронизации
    _syncService.statusStream.listen((status) {
      switch (status) {
        case SyncStatus.online:
          state = ConnectionStatus.online;
          break;
        case SyncStatus.offline:
          state = ConnectionStatus.offline;
          break;
        case SyncStatus.syncing:
          state = ConnectionStatus.syncing;
          break;
      }
    });
  }
}

// Виджет статуса
class ConnectionStatusWidget extends ConsumerWidget {
  const ConnectionStatusWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(connectionStatusProvider);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _getColor(status).withOpacity(0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _getColor(status), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _getIcon(status),
            color: _getColor(status),
            size: 16,
          ),
          const SizedBox(width: 6),
          Text(
            _getText(status),
            style: TextStyle(
              color: _getColor(status),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Color _getColor(ConnectionStatus status) {
    switch (status) {
      case ConnectionStatus.online:
        return Colors.green;
      case ConnectionStatus.offline:
        return Colors.red;
      case ConnectionStatus.syncing:
        return Colors.orange;
    }
  }

  IconData _getIcon(ConnectionStatus status) {
    switch (status) {
      case ConnectionStatus.online:
        return Icons.wifi;
      case ConnectionStatus.offline:
        return Icons.wifi_off;
      case ConnectionStatus.syncing:
        return Icons.sync;
    }
  }

  String _getText(ConnectionStatus status) {
    switch (status) {
      case ConnectionStatus.online:
        return 'Онлайн';
      case ConnectionStatus.offline:
        return 'Офлайн';
      case ConnectionStatus.syncing:
        return 'Синхр...';
    }
  }
}

// ============================================================
// БЕЙДЖ С КОЛИЧЕСТВОМ ОЖИДАЮЩИХ ТРАНЗАКЦИЙ
// ============================================================

class PendingBadge extends StatefulWidget {
  const PendingBadge({super.key});

  @override
  State<PendingBadge> createState() => _PendingBadgeState();
}

class _PendingBadgeState extends State<PendingBadge> {
  int _pendingCount = 0;
  final SyncService _syncService = SyncService();

  @override
  void initState() {
    super.initState();
    _loadPendingCount();

    _syncService.pendingCountStream.listen((count) {
      if (mounted) {
        setState(() {
          _pendingCount = count;
        });
      }
    });
  }

  Future<void> _loadPendingCount() async {
    final count = await _syncService.getPendingCount();
    if (mounted) {
      setState(() {
        _pendingCount = count;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_pendingCount == 0) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.orange,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.sync,
            color: Colors.white,
            size: 12,
          ),
          const SizedBox(width: 2),
          Text(
            '$_pendingCount',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
