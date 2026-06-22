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
  });

  factory Box.fromJson(Map<String, dynamic> json) => Box(
        id: json['boxId'] ?? json['id'],
        barcode: json['barcode'],
        boxNumber: json['boxNumber'],
        productName: json['productName'] ?? json['productName'],
        productEan13: json['productEan13'] ?? json['ean13'],
        quantity: json['quantity'] ?? json['currentQuantity'],
        grade: json['grade'],
        locationId: json['locationId'],
        locationCode: json['locationCode'],
        orderId: json['orderId'],
      );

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
      };
}
