import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:async';

import '../providers/operation_provider.dart';
import '../services/barcode_scanner_service.dart';
import '../widgets/custom_button.dart';
import '../models/box.dart';

enum Mode { inventory, move }

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  Mode _currentMode = Mode.inventory;

  bool _isLoading = false;
  Box? _selectedBox;
  int _actualQuantity = 0;
  String? _targetLocation;

  // Для дебаунса
  Timer? _debounceTimer;
  String? _lastScannedBarcode;

  final TextEditingController _quantityController = TextEditingController();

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
    _quantityController.dispose();

    super.dispose();
  }

  Future<void> _initializeScreen() async {
    print('📌 Инициализация экрана инвентаризации');

    // 1. Запускаем операцию
    await _startOperation();

    // 2. Активируем сканер
    _initializeScanner();
  }

  void _initializeScanner() {
    print('🔵 Активация сканера на экране инвентаризации');

    BarcodeScannerService.startListening(_onBarcodeScanned);

    if (BarcodeScannerService.isListening()) {
      print('✅ Сканер успешно активирован на экране инвентаризации');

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
      print('⚠️ Сканер НЕ активирован на экране инвентаризации');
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

    print('📷 Сканирование на экране инвентаризации: $barcode');

    _handleScannedBarcode(barcode);
  }

  void _handleScannedBarcode(String barcode) {
    if (_currentMode == Mode.inventory) {
      _scanBoxForInventory(barcode);
    } else {
      _scanBoxForMove(barcode);
    }
  }

  Future<void> _startOperation() async {
    try {
      print('🚀 Запуск операции инвентаризации');

      await ref.read(operationProvider.notifier).startOperation('Inventory');

      print('✅ Операция инвентаризации успешно запущена');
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

  // ============================================================
  // ИНВЕНТАРИЗАЦИЯ
  // ============================================================

  Future<void> _scanBoxForInventory(String barcode) async {
    print('📊 Инвентаризация: сканирование коробки $barcode');

    setState(() => _isLoading = true);

    try {
      final box = await ref.read(operationProvider.notifier).scanBox(barcode);

      setState(() {
        _selectedBox = box;
        _actualQuantity = box.quantity;
        _quantityController.text = box.quantity.toString();
      });

      print(
          '✅ Коробка #${box.boxNumber} загружена для инвентаризации. Текущее количество: ${box.quantity}');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '📦 Коробка #${box.boxNumber}. Текущее количество: ${box.quantity} шт.'),
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.blue,
          ),
        );
      }
    } catch (e) {
      print('❌ Ошибка сканирования коробки: $e');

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
      setState(() => _isLoading = false);
    }
  }

  Future<void> _confirmInventory() async {
    if (_selectedBox == null) {
      print('⚠️ Попытка подтвердить инвентаризацию без выбранной коробки');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⚠️ Сначала отсканируйте коробку'),
            duration: Duration(seconds: 2),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    print(
        '📊 Подтверждение инвентаризации: коробка #${_selectedBox!.boxNumber}, новое количество: $_actualQuantity');

    setState(() => _isLoading = true);

    try {
      // TODO: Вызвать API для инвентаризации
      // await _api.inventoryBox(_selectedBox!.id, _actualQuantity);

      // Имитация API вызова
      await Future.delayed(const Duration(seconds: 1));

      print(
          '✅ Инвентаризация подтверждена: коробка #${_selectedBox!.boxNumber}, количество: $_actualQuantity');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '✅ Коробка #${_selectedBox!.boxNumber} обновлена: $_actualQuantity шт.'),
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );

        setState(() {
          _selectedBox = null;
          _actualQuantity = 0;
          _quantityController.clear();
        });
      }
    } catch (e) {
      print('❌ Ошибка подтверждения инвентаризации: $e');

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
      setState(() => _isLoading = false);
    }
  }

  // ============================================================
  // ПЕРЕМЕЩЕНИЕ
  // ============================================================

  Future<void> _scanBoxForMove(String barcode) async {
    print('🔄 Перемещение: сканирование коробки $barcode');

    setState(() => _isLoading = true);

    try {
      final box = await ref.read(operationProvider.notifier).scanBox(barcode);

      setState(() {
        _selectedBox = box;
        _targetLocation = null;
      });

      print('✅ Коробка #${box.boxNumber} выбрана для перемещения');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '📦 Коробка #${box.boxNumber} выбрана. Сканируйте новую локацию.'),
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.blue,
          ),
        );
      }
    } catch (e) {
      print('❌ Ошибка сканирования коробки для перемещения: $e');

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
      setState(() => _isLoading = false);
    }
  }

  void _scanLocationForMove(String barcode) {
    print('🔄 Перемещение: сканирование локации $barcode');

    setState(() {
      _targetLocation = barcode;
    });

    // TODO: Вызвать API для перемещения коробки
    // await _api.moveBox(_selectedBox!.id, barcode);

    // Имитация API вызова
    Future.delayed(const Duration(seconds: 1), () {
      print('✅ Коробка #${_selectedBox!.boxNumber} перемещена в $barcode');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '✅ Коробка #${_selectedBox!.boxNumber} перемещена в $barcode'),
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.green,
          ),
        );

        setState(() {
          _selectedBox = null;
          _targetLocation = null;
        });
      }
    });
  }

  // ============================================================
  // ОБЩИЕ МЕТОДЫ
  // ============================================================

  Future<void> _cancelOperation() async {
    print('❌ Отмена операции инвентаризации');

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

  void _switchMode(Mode mode) {
    print(
        '🔄 Смена режима: ${mode == Mode.inventory ? "Инвентаризация" : "Перемещение"}');

    setState(() {
      _currentMode = mode;
      _selectedBox = null;
      _actualQuantity = 0;
      _targetLocation = null;
      _quantityController.clear();
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(mode == Mode.inventory
              ? '📊 Режим: Инвентаризация'
              : '🔄 Режим: Перемещение'),
          duration: const Duration(seconds: 1),
          backgroundColor: Colors.blue,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(operationProvider);
    final isMoveMode = _currentMode == Mode.move;

    return Scaffold(
      appBar: AppBar(
        title: const Text('📊 Инвентаризация'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _cancelOperation,
          tooltip: 'Отменить инвентаризацию',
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
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Переключатель режимов
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    onPressed: () => _switchMode(Mode.inventory),
                    text: '📊 Инвентаризация',
                    isPrimary: _currentMode == Mode.inventory,
                    isLoading: false,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CustomButton(
                    onPressed: () => _switchMode(Mode.move),
                    text: '🔄 Перемещение',
                    isPrimary: _currentMode == Mode.move,
                    isLoading: false,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Информация о состоянии
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            const Text('Коробка',
                                style: TextStyle(color: Colors.grey)),
                            Text(
                              _selectedBox != null
                                  ? '#${_selectedBox!.boxNumber}'
                                  : 'Не выбрана',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: _selectedBox != null
                                    ? Colors.blue
                                    : Colors.grey,
                              ),
                            ),
                          ],
                        ),
                        Container(
                            width: 1, height: 40, color: Colors.grey[300]),
                        Column(
                          children: [
                            Text(
                              isMoveMode ? 'Новая локация' : 'Количество',
                              style: const TextStyle(color: Colors.grey),
                            ),
                            isMoveMode
                                ? Text(
                                    _targetLocation ?? 'Ожидание...',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: _targetLocation != null
                                          ? Colors.green
                                          : Colors.grey,
                                    ),
                                  )
                                : SizedBox(
                                    width: 100,
                                    child: TextField(
                                      controller: _quantityController,
                                      keyboardType: TextInputType.number,
                                      enabled: _selectedBox != null,
                                      decoration: const InputDecoration(
                                        border: OutlineInputBorder(),
                                        labelText: 'Кол-во',
                                        contentPadding: EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                      ),
                                      onChanged: (value) {
                                        setState(() {
                                          _actualQuantity =
                                              int.tryParse(value) ?? 0;
                                        });
                                      },
                                    ),
                                  ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isMoveMode
                          ? (_selectedBox == null
                              ? 'Сканируйте коробку для перемещения'
                              : 'Сканируйте новую локацию')
                          : (_selectedBox == null
                              ? 'Сканируйте коробку для инвентаризации'
                              : 'Введите новое количество'),
                      style: TextStyle(color: Colors.grey[600], fontSize: 14),
                    ),
                    // Статус сканера
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.qr_code_scanner,
                          size: 14,
                          color: BarcodeScannerService.isListening()
                              ? Colors.green
                              : Colors.red,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          BarcodeScannerService.isListening()
                              ? 'Сканер активен'
                              : 'Сканер неактивен',
                          style: TextStyle(
                            fontSize: 12,
                            color: BarcodeScannerService.isListening()
                                ? Colors.green
                                : Colors.red,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),

            // Кнопки действий
            if (!isMoveMode && _selectedBox != null)
              CustomButton(
                onPressed: _confirmInventory,
                text: '✅ Подтвердить количество',
                isPrimary: true,
                isLoading: _isLoading || state.isLoading,
              ),
            if (isMoveMode && _selectedBox != null && _targetLocation != null)
              CustomButton(
                onPressed: () => _scanLocationForMove(_targetLocation!),
                text: '✅ Подтвердить перемещение',
                isPrimary: true,
                isLoading: _isLoading || state.isLoading,
              ),
            const SizedBox(height: 8),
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
