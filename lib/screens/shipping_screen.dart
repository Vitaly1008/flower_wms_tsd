import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/barcode_scanner_service.dart';
import '../widgets/custom_button.dart';

class ShippingScreen extends ConsumerStatefulWidget {
  const ShippingScreen({super.key});

  @override
  ConsumerState<ShippingScreen> createState() => _ShippingScreenState();
}

class _ShippingScreenState extends ConsumerState<ShippingScreen> {
  final List<Map<String, dynamic>> _scannedBoxes = [];
  String? _orderNumber;
  bool _isLoading = false;

  Future<void> _scanBarcode() async {
    final barcode = await BarcodeScannerService.scanBarcode(context);
    if (barcode.isEmpty) return;

    // Проверяем, не является ли штрихкод номером заказа
    if (barcode.startsWith('SO-')) {
      setState(() {
        _orderNumber = barcode;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('📋 Заказ $_orderNumber загружен'),
            backgroundColor: Colors.blue,
          ),
        );
      }
      return;
    }

    setState(() {
      _scannedBoxes.add({
        'barcode': barcode,
        'boxNumber': _scannedBoxes.length + 1,
        'productName': 'Тестовый продукт #${_scannedBoxes.length + 1}',
        'productEan13': '4601234567890',
        'quantity': 100,
        'grade': 'Premium',
        'isInOrder': _orderNumber != null ? true : null,
      });
    });

    // TODO: Запрос к API для получения информации о коробке
    // _getBoxInfo(barcode);
  }

  Future<void> _scanOrder() async {
    final order = await BarcodeScannerService.scanBarcode(context);
    if (order.isEmpty) return;

    setState(() {
      _orderNumber = order;
    });

    // Проверяем коробки на принадлежность заказу
    for (var box in _scannedBoxes) {
      // TODO: Проверка через API
      box['isInOrder'] = true; // Временно
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('📋 Заказ $_orderNumber загружен'),
          backgroundColor: Colors.blue,
        ),
      );
    }
  }

  Future<void> _confirmShipping() async {
    if (_scannedBoxes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Нет коробок для отгрузки'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // TODO: Отправка на сервер
      // await _api.shipBoxes(_scannedBoxes, _orderNumber);

      await Future.delayed(const Duration(seconds: 1));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '✅ Отгружено ${_scannedBoxes.length} коробок${_orderNumber != null ? ' по заказу $_orderNumber' : ''}'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Ошибка: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _cancelOperation() {
    _scannedBoxes.clear();
    _orderNumber = null;
    Navigator.pop(context);
  }

  void _removeBox(int index) {
    setState(() {
      _scannedBoxes.removeAt(index);
    });
  }

  void _showBoxesList() {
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
              if (_orderNumber != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Text('Заказ: $_orderNumber',
                      style: const TextStyle(color: Colors.blue)),
                ),
              const Divider(),
              Expanded(
                child: _scannedBoxes.isEmpty
                    ? const Center(child: Text('Нет отсканированных коробок'))
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: _scannedBoxes.length,
                        itemBuilder: (context, index) {
                          final box = _scannedBoxes[index];
                          return Card(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.orange[100],
                                child: Text('${index + 1}'),
                              ),
                              title: Text('Коробка #${box['boxNumber']}'),
                              subtitle: Text(
                                '${box['productName']} | ${box['grade']} | ${box['quantity']} шт.',
                              ),
                              trailing: IconButton(
                                icon:
                                    const Icon(Icons.delete, color: Colors.red),
                                onPressed: () => _removeBox(index),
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('📤 Отгрузка'),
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
                          '${_scannedBoxes.length}',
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
                          _orderNumber ?? 'Нет',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: _orderNumber != null
                                ? Colors.blue
                                : Colors.grey,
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
              isLoading: false,
            ),
            const SizedBox(height: 12),
            CustomButton(
              onPressed: _scanOrder,
              text: '📋 Сканировать заказ',
              isPrimary: false,
              isLoading: false,
            ),
            const Spacer(),

            // Кнопки действий
            Row(
              children: [
                Expanded(
                  child: CustomButton(
                    onPressed: _showBoxesList,
                    text: '📋 Список (${_scannedBoxes.length})',
                    isPrimary: false,
                    isLoading: false,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CustomButton(
                    onPressed: _confirmShipping,
                    text: '✅ Отгрузить',
                    isPrimary: true,
                    isLoading: _isLoading,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            CustomButton(
              onPressed: _cancelOperation,
              text: '❌ Отмена',
              isPrimary: false,
              isLoading: false,
            ),
          ],
        ),
      ),
    );
  }
}
