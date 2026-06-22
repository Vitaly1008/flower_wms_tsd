import 'dart:async'; // 👈 ДОБАВИТЬ ЭТУ СТРОКУ
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class BarcodeScannerService {
  static Future<String> scanBarcode(BuildContext context) async {
    // Если Web - показываем диалог ручного ввода
    if (kIsWeb) {
      return _manualInput(context);
    }

    // Для Android - используем mobile_scanner
    return _scanWithCamera(context);
  }

  static Future<String> _manualInput(BuildContext context) async {
    final controller = TextEditingController();
    String? result;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Введите штрихкод'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Например: (01)04601234567890...',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) {
            result = value;
            Navigator.pop(context);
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
                result = controller.text;
                Navigator.pop(context);
              }
            },
            child: const Text('Сканировать'),
          ),
        ],
      ),
    );

    return result ?? '';
  }

  static Future<String> _scanWithCamera(BuildContext context) async {
    final completer = Completer<String>();
    bool hasResult = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        contentPadding: EdgeInsets.zero,
        content: SizedBox(
          width: double.maxFinite,
          height: 400,
          child: Stack(
            children: [
              MobileScanner(
                onDetect: (capture) {
                  if (hasResult) return;
                  final barcodes = capture.barcodes;
                  if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
                    hasResult = true;
                    completer.complete(barcodes.first.rawValue);
                    Navigator.pop(context);
                  }
                },
              ),
              // Overlay с рамкой
              Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Colors.green,
                    width: 3,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                margin: const EdgeInsets.all(40),
              ),
              Positioned(
                bottom: 16,
                left: 0,
                right: 0,
                child: TextButton(
                  onPressed: () {
                    if (!completer.isCompleted) {
                      completer.complete('');
                      Navigator.pop(context);
                    }
                  },
                  child: const Text('Отмена'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return completer.future;
  }
}
