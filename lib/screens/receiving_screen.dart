import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';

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

  // Для дебаунса
  Timer? _debounceTimer;
  String? _lastScannedBarcode;

  // Контроллер для диалога ввода локации
  final TextEditingController _locationController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _initializeScreen();
  }

  @override
  void dispose() {
    // 1. Останавливаем сканер
    BarcodeScannerService.stopListening();

    // 2. Отменяем таймер дебаунса
    _debounceTimer?.cancel();

    // 3. Освобождаем контроллеры
    _locationController.dispose();

    super.dispose();
  }

  Future<void> _initializeScreen() async {
    print('📌 Инициализация экрана приемки');

    // 1. Запускаем операцию
    await _startOperation();

    // 2. Активируем сканер
    _initializeScanner();
  }

  void _initializeScanner() {
    print('🔵 Активация сканера на экране приемки');

    // Активируем сканер с обработчиком
    BarcodeScannerService.startListening(_onBarcodeScanned);

    // Проверяем статус
    if (BarcodeScannerService.isListening()) {
      print('✅ Сканер успешно активирован на экране приемки');

      // Показываем уведомление пользователю
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('📷 Сканер готов. Нажмите триггер для сканирования'),
            duration: Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );
      }
    } else {
      print('⚠️ Сканер НЕ активирован на экране приемки');
    }
  }

  void _onBarcodeScanned(String barcode) {
    // Дебаунс - предотвращает множественные сканирования
    if (_debounceTimer?.isActive ?? false) {
      print('⏳ Дебаунс: пропускаем повторное сканирование: $barcode');
      return;
    }

    // Проверяем на дубликаты
    if (_lastScannedBarcode == barcode) {
      print('🔄 Повторный штрихкод: $barcode (игнорируем)');
      return;
    }

    _lastScannedBarcode = barcode;

    // Таймер дебаунса 500ms
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _lastScannedBarcode = null;
    });

    print('📷 Сканирование на экране приемки: $barcode');

    // Обработка сканирования
    _handleScannedBarcode(barcode);
  }

  Future<void> _handleScannedBarcode(String barcode) async {
    if (barcode.isEmpty) {
      print('⚠️ Пустой штрихкод, игнорируем');
      return;
    }

    setState(() => _isLoading = true);

    try {
      print('🔄 Обработка штрихкода: $barcode');

      final box = await ref.read(operationProvider.notifier).scanBox(barcode);

      print('✅ Коробка #${box.boxNumber} успешно отсканирована');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '✅ Коробка #${box.boxNumber} отсканирована (${box.productName})'),
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );

        // Виброотклик
        // HapticFeedback.mediumImpact();
      }
    } catch (e) {
      print('❌ Ошибка сканирования: $e');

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

  Future<void> _startOperation() async {
    try {
      print('🚀 Запуск операции приемки');

      await ref.read(operationProvider.notifier).startOperation('Receiving');

      print('✅ Операция приемки успешно запущена');
    } catch (e) {
      print('❌ Ошибка запуска операции: $e');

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
    print('📍 Открытие диалога ручного ввода локации');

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
      print('📍 Установка локации: $result');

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

    print('📋 Подтверждение приемки. Коробок: ${state.scannedBoxes.length}');

    if (state.scannedBoxes.isEmpty) {
      print('⚠️ Попытка подтвердить пустую приемку');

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
      print('🔄 Отправка подтверждения приемки...');

      await ref.read(operationProvider.notifier).confirmOperation(
            comment: 'Приемка через ТСД',
          );

      print(
          '✅ Приемка успешно подтверждена. Коробок: ${state.scannedBoxes.length}');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Принято ${state.scannedBoxes.length} коробок'),
            duration: const Duration(seconds: 3),
            backgroundColor: Colors.green,
          ),
        );

        // Возвращаемся на главный экран
        Navigator.pop(context);
      }
    } catch (e) {
      print('❌ Ошибка подтверждения приемки: $e');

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
    print('❌ Отмена операции приемки');

    try {
      await ref.read(operationProvider.notifier).cancelOperation();

      print('✅ Операция отменена');

      if (mounted) {
        // Останавливаем сканер перед переходом
        BarcodeScannerService.stopListening();
        Navigator.pop(context);
      }
    } catch (e) {
      print('❌ Ошибка отмены: $e');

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
    print('🗑️ Удаление коробки #${index + 1} из списка');
    ref.read(operationProvider.notifier).removeBox(index);
  }

  // Показать список коробок
  void _showBoxesList() {
    final state = ref.read(operationProvider);

    print('📋 Открытие списка коробок (${state.scannedBoxes.length} шт.)');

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
          // Индикатор статуса сканера
          Container(
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: BarcodeScannerService.isListening()
                  ? Colors.green.withOpacity(0.3)
                  : Colors.red.withOpacity(0.3),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.qr_code_scanner,
                  size: 16,
                  color: BarcodeScannerService.isListening()
                      ? Colors.green
                      : Colors.red,
                ),
                const SizedBox(width: 4),
                Text(
                  BarcodeScannerService.isListening() ? 'Активен' : 'Выкл',
                  style: TextStyle(
                    fontSize: 12,
                    color: BarcodeScannerService.isListening()
                        ? Colors.green
                        : Colors.red,
                  ),
                ),
              ],
            ),
          ),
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
                        const Text('Статус',
                            style: TextStyle(color: Colors.grey)),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: BarcodeScannerService.isListening()
                                ? Colors.green[100]
                                : Colors.red[100],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            BarcodeScannerService.isListening()
                                ? 'Сканер активен'
                                : 'Сканер выкл',
                            style: TextStyle(
                              color: BarcodeScannerService.isListening()
                                  ? Colors.green
                                  : Colors.red,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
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
                      height: 20,
                      width: 20,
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
