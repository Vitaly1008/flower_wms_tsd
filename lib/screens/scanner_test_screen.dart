import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/barcode_scanner_service.dart';

class ScannerTestScreen extends StatefulWidget {
  const ScannerTestScreen({super.key});

  @override
  State<ScannerTestScreen> createState() => _ScannerTestScreenState();
}

class _ScannerTestScreenState extends State<ScannerTestScreen> {
  final List<String> _scannedBarcodes = [];
  final List<String> _rawBarcodes = []; // 👈 ДЛЯ СЫРЫХ ДАННЫХ
  bool _isScanning = false;
  String _lastRawBarcode = '';

  @override
  void initState() {
    super.initState();
    _startScanner();
  }

  void _startScanner() {
    setState(() => _isScanning = true);

    BarcodeScannerService.startListening(
      onScan: (barcode) {
        // 👇 ПОДРОБНОЕ ЛОГИРОВАНИЕ В КОНСОЛЬ
        print('========================================');
        print('📷 СЫРОЙ ШТРИХКОД ИЗ СЕРВИСА: "$barcode"');
        print('📷 Длина: ${barcode.length}');
        print('📷 Коды символов: ${barcode.codeUnits.join(", ")}');
        print(
            '📷 Hex: ${barcode.codeUnits.map((c) => c.toRadixString(16).padLeft(2, '0')).join(" ")}');
        print('========================================');

        setState(() {
          _lastRawBarcode = barcode;
          final timestamp = DateTime.now().toString().substring(11, 19);

          // Добавляем в список с отображением кодов
          final displayText = '[$timestamp] "$barcode" (${barcode.length})';
          _scannedBarcodes.insert(0, displayText);

          // Сохраняем сырой штрихкод отдельно
          _rawBarcodes.insert(0, barcode);
        });

        if (mounted) {
          // Показываем в SnackBar с информацией о длине
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('✅ Штрихкод: "$barcode"'),
                  Text(
                    'Длина: ${barcode.length}, Коды: ${barcode.codeUnits.take(10).join(", ")}${barcode.length > 10 ? "..." : ""}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
              duration: const Duration(seconds: 2),
              backgroundColor: Colors.green,
            ),
          );
        }
      },
      onError: (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ $error'),
              duration: const Duration(seconds: 2),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
    );
  }

  @override
  void dispose() {
    BarcodeScannerService.stopListening();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🧪 Тест сканера RT40'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        actions: [
          // 👇 ДОБАВЛЯЕМ КНОПКУ ДЛЯ КОПИРОВАНИЯ ПОСЛЕДНЕГО
          IconButton(
            icon: const Icon(Icons.copy),
            onPressed: _lastRawBarcode.isNotEmpty
                ? () {
                    Clipboard.setData(ClipboardData(text: _lastRawBarcode));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('📋 Последний штрихкод скопирован'),
                        duration: Duration(milliseconds: 800),
                      ),
                    );
                  }
                : null,
            tooltip: 'Копировать последний',
          ),
          IconButton(
            icon: const Icon(Icons.delete_sweep),
            onPressed: () => setState(() {
              _scannedBarcodes.clear();
              _rawBarcodes.clear();
              _lastRawBarcode = '';
            }),
            tooltip: 'Очистить список',
          ),
        ],
      ),
      body: Column(
        children: [
          // Статус сканера
          Container(
            padding: const EdgeInsets.all(16),
            color: _isScanning ? Colors.green[50] : Colors.red[50],
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.qr_code_scanner,
                  color: _isScanning ? Colors.green : Colors.red,
                  size: 32,
                ),
                const SizedBox(width: 12),
                Text(
                  _isScanning ? '✅ Сканер активен' : '❌ Сканер неактивен',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: _isScanning ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ),
          ),

          // 👇 ПОКАЗЫВАЕМ ПОСЛЕДНИЙ ШТРИХКОД С КОДАМИ
          if (_lastRawBarcode.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue[300]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '📋 Последний штрихкод:',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '"$_lastRawBarcode"',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Длина: ${_lastRawBarcode.length} | Коды: ${_lastRawBarcode.codeUnits.join(", ")}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  Text(
                    'Hex: ${_lastRawBarcode.codeUnits.map((c) => c.toRadixString(16).padLeft(2, '0')).join(" ")}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),

          // Инструкция
          const Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                Text(
                  '📌 Нажмите триггер на ТСД Urovo RT40',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                ),
                SizedBox(height: 4),
                Text(
                  'Для сканирования штрихкода',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                ),
              ],
            ),
          ),

          // Статистика
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '📊 Отсканировано: ${_scannedBarcodes.length}',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.bold),
                ),
                if (_scannedBarcodes.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() {
                      _scannedBarcodes.clear();
                      _rawBarcodes.clear();
                      _lastRawBarcode = '';
                    }),
                    child: const Text('Очистить'),
                  ),
              ],
            ),
          ),

          const Divider(height: 1),

          // Список сканирований
          Expanded(
            child: _scannedBarcodes.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.qr_code_scanner,
                          size: 64,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 16),
                        Text(
                          'Нет сканирований',
                          style: TextStyle(fontSize: 16, color: Colors.grey),
                        ),
                        Text(
                          'Нажмите триггер для сканирования',
                          style: TextStyle(fontSize: 14, color: Colors.grey),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    reverse: false,
                    padding: const EdgeInsets.all(8),
                    itemCount: _scannedBarcodes.length,
                    itemBuilder: (context, index) {
                      final displayText = _scannedBarcodes[index];
                      // Извлекаем время и штрихкод
                      final time = displayText.substring(1, 8);
                      final barcodePart = displayText.substring(11);
                      final rawBarcode = _rawBarcodes[index];

                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        elevation: 2,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.deepPurple[100],
                            child: Text(
                              '${_scannedBarcodes.length - index}',
                              style: TextStyle(
                                color: Colors.deepPurple[700],
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            rawBarcode,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '🕐 $time | Длина: ${rawBarcode.length}',
                                style: const TextStyle(
                                    color: Colors.grey, fontSize: 12),
                              ),
                              Text(
                                'Коды: ${rawBarcode.codeUnits.take(5).join(", ")}${rawBarcode.length > 5 ? "..." : ""}',
                                style: const TextStyle(
                                    color: Colors.grey, fontSize: 10),
                              ),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.copy,
                                    size: 20, color: Colors.grey),
                                onPressed: () {
                                  Clipboard.setData(
                                      ClipboardData(text: rawBarcode));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('📋 Скопировано в буфер'),
                                      duration: Duration(milliseconds: 800),
                                    ),
                                  );
                                },
                                tooltip: 'Копировать',
                              ),
                              // 👇 ДОБАВЛЯЕМ ИНДИКАТОР ЕСТЬ ЛИ ПРЕФИКС
                              if (rawBarcode.startsWith('] '))
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.red[100],
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    ']',
                                    style: TextStyle(
                                      color: Colors.red[700],
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_isScanning) {
            BarcodeScannerService.stopListening();
            setState(() => _isScanning = false);
          } else {
            _startScanner();
          }
        },
        backgroundColor: _isScanning ? Colors.red : Colors.deepPurple,
        icon: Icon(_isScanning ? Icons.stop : Icons.play_arrow),
        label: Text(_isScanning ? 'Остановить' : 'Запустить'),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}
