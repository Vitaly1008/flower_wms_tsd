import 'package:flower_wms_tsd/widgets/connection_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';

import '../providers/operation_provider.dart';
import '../services/barcode_scanner_service.dart';
import '../widgets/custom_button.dart';
import '../services/logger_service.dart';

class ReceivingScreen extends ConsumerStatefulWidget {
  const ReceivingScreen({super.key});

  @override
  ConsumerState<ReceivingScreen> createState() => _ReceivingScreenState();
}

class _ReceivingScreenState extends ConsumerState<ReceivingScreen> {
  bool _isLoading = false;
  String? _lastScannedBarcode;
  Timer? _statusTimer;

  @override
  void initState() {
    super.initState();
    _initializeScreen();
  }

  @override
  void dispose() {
    BarcodeScannerService.stopListening();
    _statusTimer?.cancel();
    super.dispose();
  }

  Future<void> _initializeScreen() async {
    await _startOperation();
    _initializeScanner();
  }

  void _initializeScanner() {
    BarcodeScannerService.startListening(
      onScan: _onBarcodeScanned,
      onError: (error) {
        LoggerService.error('Ошибка сканера: $error');
      },
    );
    LoggerService.info('✅ Сканер активирован');
  }

  void _onBarcodeScanned(String barcode) {
    setState(() {
      _lastScannedBarcode = barcode;
    });
    _handleScannedBarcode(barcode);
  }

  // ============================================================
  // ОБРАБОТКА СКАНИРОВАНИЯ
  // ============================================================

  Future<void> _handleScannedBarcode(String barcode) async {
    if (barcode.isEmpty) return;

    setState(() => _isLoading = true);

    try {
      final isBoxBarcode = _isBoxBarcode(barcode);

      if (isBoxBarcode) {
        // Сканирование коробки
        final box = await ref.read(operationProvider.notifier).scanBox(barcode);

        try {
          HapticFeedback.lightImpact();
        } catch (e) {
          // Игнорируем
        }

        LoggerService.success('✅ Коробка #${box.boxNumber} отсканирована');

        // Показываем краткое сообщение об успехе
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ Коробка #${box.boxNumber} добавлена'),
              duration: const Duration(milliseconds: 800),
              backgroundColor: Colors.green,
            ),
          );
        }
      } else {
        // Сканирование локации
        LoggerService.info('📍 Сканирование локации: $barcode');

        ref.read(operationProvider.notifier).updateAllBoxesLocation(barcode);

        try {
          HapticFeedback.lightImpact();
        } catch (e) {
          // Игнорируем
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('📍 Локация изменена на $barcode'),
              duration: const Duration(seconds: 1),
              backgroundColor: Colors.blue,
            ),
          );
        }
      }

      setState(() {
        _lastScannedBarcode = barcode;
      });
    } catch (e) {
      LoggerService.error('Ошибка сканирования: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ ${e.toString().replaceFirst('Exception: ', '')}'),
            duration: const Duration(seconds: 3),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Определяем, является ли штрихкод коробкой
  bool _isBoxBarcode(String barcode) {
    final type = BarcodeScannerService.identifyBarcodeType(barcode);
    // Логирование для отладки
    LoggerService.debug('Штрихкод: "$barcode" → тип: $type');
    return type == 'box';
  }

  // ============================================================
  // ОСТАЛЬНЫЕ МЕТОДЫ
  // ============================================================

  Future<void> _startOperation() async {
    try {
      await ref.read(operationProvider.notifier).startOperation('Receiving');
    } catch (e) {
      LoggerService.error('Ошибка запуска операции: $e');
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

  Future<void> _showLocationInput() async {
    final state = ref.read(operationProvider);
    final TextEditingController controller =
        TextEditingController(text: state.currentLocation);

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('📍 Введите код локации'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Например: A-01',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.location_on),
          ),
          onSubmitted: (value) {
            if (value.isNotEmpty) {
              Navigator.pop(context, value);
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
              if (controller.text.isNotEmpty) {
                Navigator.pop(context, controller.text);
              }
            },
            child: const Text('Подтвердить'),
          ),
        ],
      ),
    );

    if (result != null && result.isNotEmpty) {
      ref.read(operationProvider.notifier).updateAllBoxesLocation(result);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('📍 Локация изменена на $result'),
            duration: const Duration(seconds: 1),
            backgroundColor: Colors.blue,
          ),
        );
      }
    }
  }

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
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );
        _lastScannedBarcode = null;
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

  Future<void> _cancelOperation() async {
    try {
      await ref.read(operationProvider.notifier).cancelOperation();
      if (mounted) {
        BarcodeScannerService.stopListening();
        Navigator.pop(context);
      }
    } catch (e) {
      LoggerService.error('Ошибка отмены: $e');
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
          // 👈 ИНДИКАТОР СТАТУСА (без текста)
          const ConnectionIcon(),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.list),
            onPressed: _showBoxesList,
            tooltip: 'Список коробок',
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              // Информационное поле
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _lastScannedBarcode != null
                      ? Colors.green[50]
                      : Colors.grey[100],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _lastScannedBarcode != null
                        ? Colors.green[300]!
                        : Colors.grey[300]!,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _lastScannedBarcode != null
                          ? Icons.check_circle
                          : Icons.qr_code_scanner,
                      color: _lastScannedBarcode != null
                          ? Colors.green
                          : Colors.grey,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _lastScannedBarcode != null
                                ? '✅ Отсканировано: $_lastScannedBarcode'
                                : '📷 Ожидание сканирования',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: _lastScannedBarcode != null
                                  ? Colors.black87
                                  : Colors.grey,
                            ),
                          ),
                          if (_lastScannedBarcode != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Коробка добавлена в список',
                              style: TextStyle(
                                color: Colors.grey[600],
                                fontSize: 12,
                              ),
                            ),
                          ] else ...[
                            Text(
                              'Нажмите триггер для сканирования',
                              style: TextStyle(
                                color: Colors.grey[600],
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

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
                          GestureDetector(
                            onTap: _showLocationInput,
                            child: Text(
                              state.currentLocation,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.blue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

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
      ),
    );
  }
}
