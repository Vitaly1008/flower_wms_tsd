import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';

import '../providers/operation_provider.dart';
import '../services/barcode_scanner_service.dart';
import '../widgets/custom_button.dart';

class ShippingScreen extends ConsumerStatefulWidget {
  const ShippingScreen({super.key});

  @override
  ConsumerState<ShippingScreen> createState() => _ShippingScreenState();
}

class _ShippingScreenState extends ConsumerState<ShippingScreen> {
  bool _isLoading = false;

  // Для дебаунса
  Timer? _debounceTimer;
  String? _lastScannedBarcode;

  // Контроллер для диалога ввода заказа
  final TextEditingController _orderController = TextEditingController();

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
    _orderController.dispose();

    super.dispose();
  }

  Future<void> _initializeScreen() async {
    print('📌 Инициализация экрана отгрузки');

    // 1. Запускаем операцию
    await _startOperation();

    // 2. Активируем сканер
    _initializeScanner();
  }

  void _initializeScanner() {
    print('🔵 Активация сканера на экране отгрузки');

    BarcodeScannerService.startListening(_onBarcodeScanned);

    if (BarcodeScannerService.isListening()) {
      print('✅ Сканер успешно активирован на экране отгрузки');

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
      print('⚠️ Сканер НЕ активирован на экране отгрузки');
    }
  }

  void _onBarcodeScanned(String barcode) {
    // Дебаунс
    if (_debounceTimer?.isActive ?? false) {
      print('⏳ Дебаунс: пропускаем повторное сканирование: $barcode');
      return;
    }

    if (_lastScannedBarcode == barcode) {
      print('🔄 Повторный штрихкод: $barcode (игнорируем)');
      return;
    }

    _lastScannedBarcode = barcode;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      _lastScannedBarcode = null;
    });

    print('📷 Сканирование на экране отгрузки: $barcode');

    _handleScannedBarcode(barcode);
  }

  Future<void> _handleScannedBarcode(String barcode) async {
    if (barcode.isEmpty) return;

    setState(() => _isLoading = true);

    try {
      // Проверяем, не является ли штрихкод номером заказа
      if (barcode.startsWith('SO-')) {
        print('📋 Обнаружен номер заказа: $barcode');
        await _scanOrder(barcode);
        setState(() => _isLoading = false);
        return;
      }

      // Иначе это коробка
      print('📦 Сканирование коробки: $barcode');

      final box = await ref.read(operationProvider.notifier).scanBox(barcode);

      print('✅ Коробка #${box.boxNumber} успешно отсканирована');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('✅ Коробка #${box.boxNumber} отсканирована для отгрузки'),
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );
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

  Future<void> _scanOrder(String orderNumber) async {
    try {
      print('🔄 Загрузка заказа: $orderNumber');

      await ref.read(operationProvider.notifier).scanOrder(orderNumber);

      print('✅ Заказ $orderNumber успешно загружен');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('📋 Заказ $orderNumber загружен'),
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.blue,
          ),
        );
      }
    } catch (e) {
      print('❌ Ошибка загрузки заказа: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ $e'),
            duration: const Duration(seconds: 3),
            backgroundColor: Colors.red,
          ),
        );
      }
      rethrow;
    }
  }

  Future<void> _scanOrderManual() async {
    print('📋 Открытие диалога ручного ввода заказа');

    String? result;
    _orderController.clear();

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('📋 Введите номер заказа'),
        content: TextField(
          controller: _orderController,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Например: SO-001234',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.receipt_long),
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
              if (_orderController.text.isNotEmpty) {
                result = _orderController.text;
                Navigator.pop(context);
              }
            },
            child: const Text('Подтвердить'),
          ),
        ],
      ),
    );

    if (result != null && result!.isNotEmpty) {
      await _scanOrder(result!);
    }
  }

  Future<void> _startOperation() async {
    try {
      print('🚀 Запуск операции отгрузки');

      await ref.read(operationProvider.notifier).startOperation('Shipping');

      print('✅ Операция отгрузки успешно запущена');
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

  Future<void> _confirmShipping() async {
    final state = ref.read(operationProvider);

    print('📋 Подтверждение отгрузки. Коробок: ${state.scannedBoxes.length}');

    if (state.scannedBoxes.isEmpty) {
      print('⚠️ Попытка подтвердить пустую отгрузку');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ Нет коробок для отгрузки'),
            duration: Duration(seconds: 2),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    setState(() => _isLoading = true);

    try {
      print('🔄 Отправка подтверждения отгрузки...');

      await ref.read(operationProvider.notifier).confirmOperation(
            comment: 'Отгрузка через ТСД',
          );

      print(
          '✅ Отгрузка успешно подтверждена. Коробок: ${state.scannedBoxes.length}');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '✅ Отгружено ${state.scannedBoxes.length} коробок${state.orderNumber != null ? ' по заказу ${state.orderNumber}' : ''}',
            ),
            duration: const Duration(seconds: 3),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.pop(context);
      }
    } catch (e) {
      print('❌ Ошибка подтверждения отгрузки: $e');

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
    print('❌ Отмена операции отгрузки');

    try {
      await ref.read(operationProvider.notifier).cancelOperation();

      print('✅ Операция отменена');

      if (mounted) {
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

  void _removeBox(int index) {
    print('🗑️ Удаление коробки #${index + 1} из списка');
    ref.read(operationProvider.notifier).removeBox(index);
  }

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
              if (state.orderNumber != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Text(
                    '📦 Заказ: ${state.orderNumber}',
                    style: const TextStyle(
                      color: Colors.blue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              const Divider(),
              Expanded(
                child: state.scannedBoxes.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.outbox, size: 64, color: Colors.grey),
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
                                backgroundColor: Colors.orange[100],
                                child: Text('${index + 1}'),
                              ),
                              title: Text('Коробка #${box.boxNumber}'),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${box.productName} | ${box.grade}'),
                                  Text(
                                    '${box.quantity} шт.',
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
        title: const Text('📤 Отгрузка'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _cancelOperation,
          tooltip: 'Отменить отгрузку',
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
                        const Text('Заказ',
                            style: TextStyle(color: Colors.grey)),
                        Text(
                          state.orderNumber ?? 'Нет',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: state.orderNumber != null
                                ? Colors.blue
                                : Colors.grey,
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
                              ? 'Нажмите триггер для сканирования коробки или заказа'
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

            // Кнопки
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    onPressed: _scanOrderManual,
                    text: '📋 Ввести заказ',
                    isPrimary: false,
                    isLoading: _isLoading || state.isLoading,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CustomButton(
                    onPressed: _confirmShipping,
                    text: '✅ Отгрузить',
                    isPrimary: true,
                    isLoading: _isLoading || state.isLoading,
                  ),
                ),
              ],
            ),
            const Spacer(),

            // Кнопка списка и отмена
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
                    onPressed: _cancelOperation,
                    text: '❌ Отмена',
                    isPrimary: false,
                    isLoading: _isLoading || state.isLoading,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
