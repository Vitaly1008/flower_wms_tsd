import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/operation_provider.dart';
import '../services/barcode_scanner_service.dart';
import '../widgets/custom_button.dart';

class ReceivingScreen extends ConsumerStatefulWidget {
  const ReceivingScreen({super.key});

  @override
  ConsumerState<ReceivingScreen> createState() => _ReceivingScreenState();
}

class _ReceivingScreenState extends ConsumerState<ReceivingScreen> {
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Начинаем операцию при открытии экрана
    _startOperation();
  }

  Future<void> _startOperation() async {
    try {
      await ref.read(operationProvider.notifier).startOperation('Receiving');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Ошибка: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _scanBarcode() async {
    final barcode = await BarcodeScannerService.scanBarcode(context);
    if (barcode.isEmpty) return;

    setState(() => _isLoading = true);

    try {
      final box = await ref.read(operationProvider.notifier).scanBox(barcode);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Коробка #${box.boxNumber} отсканирована'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _scanLocation() async {
    final location = await BarcodeScannerService.scanBarcode(context);
    if (location.isEmpty) return;

    ref.read(operationProvider.notifier).scanLocation(location);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('📍 Место изменено на $location'),
          backgroundColor: Colors.blue,
        ),
      );
    }
  }

  Future<void> _confirmReceiving() async {
    final state = ref.read(operationProvider);
    if (state.scannedBoxes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Нет коробок для приемки'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      await ref.read(operationProvider.notifier).confirmOperation(
            comment: 'Приемка через ТСД',
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Принято ${state.scannedBoxes.length} коробок'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _cancelOperation() async {
    try {
      await ref.read(operationProvider.notifier).cancelOperation();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Ошибка отмены: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _removeBox(int index) {
    ref.read(operationProvider.notifier).removeBox(index);
  }

  void _showBoxesList() {
    final state = ref.read(operationProvider);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        builder: (context, scrollController) => Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '📋 Список коробок',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const Divider(),
              Expanded(
                child: state.scannedBoxes.isEmpty
                    ? const Center(child: Text('Нет отсканированных коробок'))
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: state.scannedBoxes.length,
                        itemBuilder: (context, index) {
                          final box = state.scannedBoxes[index];
                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.green[100],
                                child: Text('${index + 1}'),
                              ),
                              title: Text('Коробка #${box.boxNumber}'),
                              subtitle: Text(
                                '${box.productName} | ${box.grade} | ${box.quantity} шт.\n📍 ${box.locationCode ?? state.currentLocation}',
                              ),
                              trailing: IconButton(
                                icon:
                                    const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => _removeBox(index),
                              ),
                              isThreeLine: true,
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(operationProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('📥 Приемка'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _cancelOperation,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.list),
            onPressed: _showBoxesList,
            tooltip: 'Список коробок',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Информация о сессии
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Column(
                      children: [
                        const Text('Коробок',
                            style: TextStyle(color: Colors.grey)),
                        Text(
                          '${state.scannedBoxes.length}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Container(width: 1, height: 40, color: Colors.grey[300]),
                    Column(
                      children: [
                        const Text('Текущее место',
                            style: TextStyle(color: Colors.grey)),
                        Text(
                          state.currentLocation,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Кнопки сканирования
            CustomButton(
              onPressed: _scanBarcode,
              text: '📷 Сканировать коробку',
              isPrimary: true,
              isLoading: _isLoading || state.isLoading,
            ),
            const SizedBox(height: 12),
            CustomButton(
              onPressed: _scanLocation,
              text: '📍 Сканировать место',
              isPrimary: false,
              isLoading: _isLoading || state.isLoading,
            ),
            const Spacer(),

            // Кнопки действий
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    onPressed: _showBoxesList,
                    text: '📋 Список (${state.scannedBoxes.length})',
                    isPrimary: false,
                    isLoading: false,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CustomButton(
                    onPressed: _confirmReceiving,
                    text: '✅ Принять',
                    isPrimary: true,
                    isLoading: _isLoading || state.isLoading,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            CustomButton(
              onPressed: _cancelOperation,
              text: '❌ Отмена',
              isPrimary: false,
              isLoading: _isLoading || state.isLoading,
            ),
          ],
        ),
      ),
    );
  }
}
