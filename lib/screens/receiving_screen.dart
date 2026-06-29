import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';

import '../providers/operation_provider.dart';
import '../services/barcode_scanner_service.dart';
import '../widgets/custom_button.dart';
import '../widgets/scanner_status_widget.dart';

class ReceivingScreen extends ConsumerStatefulWidget {
  const ReceivingScreen({super.key});

  @override
  ConsumerState<ReceivingScreen> createState() => _ReceivingScreenState();
}

class _ReceivingScreenState extends ConsumerState<ReceivingScreen> {
  bool _isLoading = false;
  String? _lastScannedBarcode;
  Timer? _statusTimer;

  // Контроллер для диалога
  final TextEditingController _locationController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initializeScreen();
  }

  @override
  void dispose() {
    BarcodeScannerService.stopListening();
    _statusTimer?.cancel();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _initializeScreen() async {
    await _startOperation();
    _initializeScanner();

    // Обновляем статус каждые 2 секунды
    _statusTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (mounted) setState(() {});
    });
  }

  void _initializeScanner() {
    BarcodeScannerService.startListening(
      onScan: _onBarcodeScanned,
      onError: (error) {
        // ❌ УБРАЛИ SnackBar с ошибкой
        print('⚠️ Ошибка сканера: $error');
      },
    );

    // ❌ УБРАЛИ SnackBar "Сканер готов. Нажмите триггер"
    print('✅ Сканер активирован');
  }

  void _onBarcodeScanned(String barcode) {
    // Визуальная обратная связь
    setState(() {
      _lastScannedBarcode = barcode;
    });

    // Обработка
    _handleScannedBarcode(barcode);
  }

  Future<void> _handleScannedBarcode(String barcode) async {
    if (barcode.isEmpty) return;

    setState(() => _isLoading = true);

    try {
      final box = await ref.read(operationProvider.notifier).scanBox(barcode);

      // ❌ УБРАЛИ SnackBar
      // Только обновляем последний штрихкод
      setState(() {
        _lastScannedBarcode = barcode;
      });
    } catch (e) {
      // ❌ УБРАЛИ SnackBar с ошибкой
      // Ошибка будет видна в интерфейсе
      print('❌ Ошибка сканирования: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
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

  // Ручной ввод локации
  Future<void> _scanLocationManual() async {
    String? result;
    _locationController.clear();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('📍 Введите код локации'),
        content: TextField(
          controller: _locationController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Например: A-01',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.location_on),
          ),
          onSubmitted: (value) {
            if (value.isNotEmpty) {
              result = value;
              Navigator.pop(context);
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () {
              if (_locationController.text.isNotEmpty) {
                result = _locationController.text;
                Navigator.pop(context);
              }
            },
            child: const Text('Подтвердить'),
          ),
        ],
      ),
    );

    if (result != null && result!.isNotEmpty) {
      ref.read(operationProvider.notifier).scanLocation(result!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('📍 Локация изменена на $result'),
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.blue,
          ),
        );
      }
    }
  }

  // Подтверждение приемки
  Future<void> _confirmReceiving() async {
    final state = ref.read(operationProvider);

    if (state.scannedBoxes.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ Нет коробок для приемки'),
            duration: Duration(seconds: 2),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    setState(() => _isLoading = true);

    try {
      await ref.read(operationProvider.notifier).confirmOperation(
            comment: 'Приемка через ТСД',
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Принято ${state.scannedBoxes.length} коробок'),
            duration: const Duration(seconds: 3),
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
            duration: const Duration(seconds: 3),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // Отмена операции
  Future<void> _cancelOperation() async {
    try {
      await ref.read(operationProvider.notifier).cancelOperation();
      if (mounted) {
        BarcodeScannerService.stopListening();
        Navigator.pop(context);
      }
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

  // Удаление коробки из списка
  void _removeBox(int index) {
    ref.read(operationProvider.notifier).removeBox(index);
  }

  // Показать список коробок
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '📋 Список коробок',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '${state.scannedBoxes.length} шт.',
                    style: const TextStyle(color: Colors.grey),
                  ),
                ],
              ),
              const Divider(),
              Expanded(
                child: state.scannedBoxes.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inbox, size: 64, color: Colors.grey),
                            SizedBox(height: 16),
                            Text(
                              'Нет отсканированных коробок',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                      )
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
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${box.productName} | ${box.grade}'),
                                  Text(
                                    '${box.quantity} шт. | 📍 ${box.locationCode ?? state.currentLocation}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                              ),
                              isThreeLine: true,
                              trailing: IconButton(
                                icon:
                                    const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => _removeBox(index),
                                tooltip: 'Удалить коробку',
                              ),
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
          tooltip: 'Отменить приемку',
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
            // Индикатор последнего сканирования
            if (_lastScannedBarcode != null)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green[300]!),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: Colors.green),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Последний штрихкод:',
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                          Text(
                            _lastScannedBarcode!,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.clear, size: 20),
                      onPressed: () =>
                          setState(() => _lastScannedBarcode = null),
                    ),
                  ],
                ),
              ),

            // Информация о сессии
            Card(
              elevation: 2,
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
                        const Text('Локация',
                            style: TextStyle(color: Colors.grey)),
                        Text(
                          state.currentLocation,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue,
                          ),
                        ),
                      ],
                    ),
                    Container(width: 1, height: 40, color: Colors.grey[300]),
                    Column(
                      children: [
                        const Text('Сканер',
                            style: TextStyle(color: Colors.grey)),
                        const ScannerStatusWidget(
                          showLabel: true,
                          size: 16,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Информация о сканировании
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: BarcodeScannerService.isListening()
                    ? Colors.blue[50]
                    : Colors.grey[200],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.qr_code_scanner,
                    color: BarcodeScannerService.isListening()
                        ? Colors.blue[700]
                        : Colors.grey,
                    size: 32,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          BarcodeScannerService.isListening()
                              ? '📷 Сканируйте штрихкод'
                              : '⚠️ Сканер не активен',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: BarcodeScannerService.isListening()
                                ? Colors.black87
                                : Colors.grey,
                          ),
                        ),
                        Text(
                          BarcodeScannerService.isListening()
                              ? 'Нажмите триггер на ТСД для сканирования коробки'
                              : 'Пожалуйста, перезапустите приложение',
                          style: TextStyle(
                            color: BarcodeScannerService.isListening()
                                ? Colors.grey[600]
                                : Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_isLoading)
                    const SizedBox(
                      height: 24,
                      width: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.blue,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Кнопка ручного ввода локации
            CustomButton(
              onPressed: _scanLocationManual,
              text: '📍 Ввести локацию вручную',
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
