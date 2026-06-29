class Box {
  final String id;
  final String barcode;
  final int boxNumber;
  final String productName;
  final String productEan13;
  final int quantity;
  final String grade;
  final String? locationId;
  final String? locationCode;
  final String? orderId;
  final String? status;

  Box({
    required this.id,
    required this.barcode,
    required this.boxNumber,
    required this.productName,
    required this.productEan13,
    required this.quantity,
    required this.grade,
    this.locationId,
    this.locationCode,
    this.orderId,
    this.status,
  });

  factory Box.fromJson(Map<String, dynamic> json) {
    // 👇 ВЫВОДИМ ВЕСЬ JSON ДЛЯ ОТЛАДКИ
    print('📦 Box.fromJson получил: $json');
    print('📦 Ключи: ${json.keys}');

    // Безопасное извлечение
    String getString(dynamic value, {String defaultValue = ''}) {
      if (value == null) {
        print('⚠️ getString: value is null, using default: "$defaultValue"');
        return defaultValue;
      }
      return value.toString();
    }

    int getInt(dynamic value, {int defaultValue = 0}) {
      if (value == null) {
        print('⚠️ getInt: value is null, using default: $defaultValue');
        return defaultValue;
      }
      if (value is int) return value;
      if (value is double) return value.toInt();
      if (value is String) return int.tryParse(value) ?? defaultValue;
      return defaultValue;
    }

    final box = Box(
      id: getString(json['boxId'] ?? json['id']),
      barcode: getString(json['barcode']),
      boxNumber: getInt(json['boxNumber']),
      productName: getString(json['productName'] ?? json['name'],
          defaultValue: 'Неизвестный продукт'),
      productEan13: getString(json['productEan13'] ?? json['ean13']),
      quantity: getInt(json['quantity'] ?? json['currentQuantity']),
      grade: getString(json['grade'], defaultValue: 'Unknown'),
      locationId: json['locationId']?.toString(),
      locationCode: json['locationCode']?.toString(),
      orderId: json['orderId']?.toString(),
      status: json['status']?.toString(),
    );

    print('✅ Box создан: #${box.boxNumber}, ${box.productName}');
    return box;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'barcode': barcode,
        'boxNumber': boxNumber,
        'productName': productName,
        'productEan13': productEan13,
        'quantity': quantity,
        'grade': grade,
        'locationId': locationId,
        'locationCode': locationCode,
        'orderId': orderId,
        'status': status,
      };
}
