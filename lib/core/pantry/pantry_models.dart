// Локальні моделі запасів та їхня JSON-серіалізація з лабораторної №5.
class Pantry {
  const Pantry({
    required this.id,
    required this.name,
    required this.description,
    required this.createdAt,
    this.updatedAt,
    this.isDeleting = false,
  });

  final String id;
  final String name;
  final String description;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final bool isDeleting;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
  };

  factory Pantry.fromJson(Map<String, Object?> json) => Pantry(
    id: json['id']! as String,
    name: json['name']! as String,
    description: json['description']! as String,
    createdAt: DateTime.parse(json['createdAt']! as String),
    updatedAt: _optionalDate(json['updatedAt']),
  );
}

class PantryCategory {
  const PantryCategory({
    required this.id,
    required this.name,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'createdAt': createdAt?.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
  };

  factory PantryCategory.fromJson(Map<String, Object?> json) => PantryCategory(
    id: json['id']! as String,
    name: json['name']! as String,
    createdAt: _optionalDate(json['createdAt']),
    updatedAt: _optionalDate(json['updatedAt']),
  );
}

class StockItem {
  const StockItem({
    required this.id,
    required this.pantryId,
    required this.name,
    required this.categoryId,
    required this.brand,
    required this.quantity,
    required this.unit,
    required this.minimumQuantity,
    required this.expirationDate,
    required this.notes,
    required this.createdAt,
    required this.updatedAt,
    this.photoUrl,
    this.photoStoragePath,
    this.shopping = false,
  });

  final String id;
  final String pantryId;
  final String name;
  final String categoryId;
  final String brand;
  final double quantity;
  final String unit;
  final double minimumQuantity;
  final DateTime? expirationDate;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? photoUrl;
  final String? photoStoragePath;
  final bool shopping;

  bool get isLowStock => quantity < minimumQuantity;

  bool get isExpired {
    final expiration = expirationDate;
    if (expiration == null) return false;
    return daysUntilExpiration(DateTime.now())! < 0;
  }

  bool get isExpiringSoon {
    final daysLeft = daysUntilExpiration(DateTime.now());
    return daysLeft != null && daysLeft >= 0 && daysLeft <= 7;
  }

  int? daysUntilExpiration(DateTime now) {
    final expiration = expirationDate;
    if (expiration == null) return null;
    return _dateOnly(expiration).difference(_dateOnly(now)).inDays;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'pantryId': pantryId,
    'name': name,
    'categoryId': categoryId,
    'brand': brand,
    'quantity': quantity,
    'unit': unit,
    'minimumQuantity': minimumQuantity,
    'expirationDate': expirationDate?.toIso8601String(),
    'notes': notes,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'photoUrl': photoUrl,
    'photoStoragePath': photoStoragePath,
    'shopping': shopping,
  };

  factory StockItem.fromJson(Map<String, Object?> json) => StockItem(
    id: json['id']! as String,
    pantryId: json['pantryId']! as String,
    name: json['name']! as String,
    categoryId: json['categoryId']! as String,
    brand: json['brand']! as String,
    quantity: (json['quantity']! as num).toDouble(),
    unit: json['unit']! as String,
    minimumQuantity: (json['minimumQuantity']! as num).toDouble(),
    expirationDate: json['expirationDate'] == null
        ? null
        : DateTime.parse(json['expirationDate']! as String),
    notes: json['notes']! as String,
    createdAt: DateTime.parse(json['createdAt']! as String),
    updatedAt: DateTime.parse(json['updatedAt']! as String),
    photoUrl: json['photoUrl'] as String?,
    photoStoragePath: json['photoStoragePath'] as String?,
    shopping: json['shopping'] as bool? ?? false,
  );
}

DateTime _dateOnly(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

DateTime? _optionalDate(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;
