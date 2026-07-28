class ReceiptRecord {
  ReceiptRecord({
    required this.id,
    required this.merchantName,
    required this.businessNumber,
    required this.address,
    required this.paidAt,
    required this.total,
    required this.imagePath,
    required this.rawOcrText,
    this.category = '미분류',
    this.syncStatus = 'local',
  });

  final String id;
  String merchantName;
  String businessNumber;
  String address;
  DateTime paidAt;
  int total;
  final String imagePath;
  final String rawOcrText;
  String category;
  String syncStatus;

  Map<String, Object?> toMap() => {
    'id': id,
    'merchant_name': merchantName,
    'business_number': businessNumber,
    'address': address,
    'paid_at': paidAt.toIso8601String(),
    'total': total,
    'image_path': imagePath,
    'raw_ocr_text': rawOcrText,
    'category': category,
    'sync_status': syncStatus,
    'updated_at': DateTime.now().toIso8601String(),
  };

  factory ReceiptRecord.fromMap(Map<String, Object?> map) => ReceiptRecord(
    id: map['id']! as String,
    merchantName: map['merchant_name']! as String,
    businessNumber: (map['business_number'] ?? '') as String,
    address: (map['address'] ?? '') as String,
    paidAt: DateTime.parse(map['paid_at']! as String),
    total: (map['total']! as num).toInt(),
    imagePath: map['image_path']! as String,
    rawOcrText: (map['raw_ocr_text'] ?? '') as String,
    category: (map['category'] ?? '미분류') as String,
    syncStatus: (map['sync_status'] ?? 'local') as String,
  );

  Map<String, Object?> toExportMap() => {
    'id': id,
    'merchantName': merchantName,
    'businessNumber': businessNumber,
    'address': address,
    'paidAt': paidAt.toIso8601String(),
    'total': total,
    'imageFile': imagePath.split(RegExp(r'[/\\]')).last,
    'category': category,
    'syncStatus': syncStatus,
  };
}
