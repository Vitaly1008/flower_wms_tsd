import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../widgets/connection_status_widget.dart';

class ConnectionIcon extends ConsumerWidget {
  const ConnectionIcon({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(connectionStatusProvider);

    return Container(
      padding: const EdgeInsets.all(4),
      child: Icon(
        status == ConnectionStatus.online ? Icons.wifi : Icons.wifi_off,
        color: status == ConnectionStatus.online ? Colors.green : Colors.red,
        size: 20,
      ),
    );
  }
}
