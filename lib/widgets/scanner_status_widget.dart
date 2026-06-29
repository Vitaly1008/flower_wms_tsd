import 'package:flutter/material.dart';
import '../services/barcode_scanner_service.dart';

class ScannerStatusWidget extends StatefulWidget {
  final bool showLabel;
  final double size;

  const ScannerStatusWidget({
    super.key,
    this.showLabel = true,
    this.size = 16,
  });

  @override
  State<ScannerStatusWidget> createState() => _ScannerStatusWidgetState();
}

class _ScannerStatusWidgetState extends State<ScannerStatusWidget> {
  bool _isListening = false;
  String _lastBarcode = '';

  @override
  void initState() {
    super.initState();
    _updateStatus();
  }

  void _updateStatus() {
    setState(() {
      _isListening = BarcodeScannerService.isListening();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _isListening
            ? Colors.green.withOpacity(0.2)
            : Colors.red.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.qr_code_scanner,
            size: widget.size,
            color: _isListening ? Colors.green : Colors.red,
          ),
          if (widget.showLabel) ...[
            const SizedBox(width: 4),
            Text(
              _isListening ? 'Сканер' : 'Выкл',
              style: TextStyle(
                fontSize: widget.size * 0.75,
                color: _isListening ? Colors.green : Colors.red,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
