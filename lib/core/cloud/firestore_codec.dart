// Перетворення доменних моделей на поля Firestore та назад.
import 'package:cloud_firestore/cloud_firestore.dart';

import '../pantry/pantry_models.dart';
import 'cloud_models.dart';

typedef Fields = Map<String, dynamic>;

DateTime? _date(Object? value) => value is Timestamp ? value.toDate() : null;
DateTime get _pendingDate => DateTime.fromMillisecondsSinceEpoch(0);

Pantry decodePantry(String id, Fields data) {
  return Pantry(
    id: id,
    name: data['name'] as String,
    description: data['description'] as String,
    createdAt: _date(data['createdAt']) ?? _pendingDate,
    updatedAt: _date(data['updatedAt']),
    isDeleting: data['deleting'] as bool? ?? false,
  );
}

Fields encodePantry(Pantry value) => {
  'id': value.id,
  'name': value.name,
  'description': value.description,
};

PantryCategory decodeCategory(String id, Fields data) {
  return PantryCategory(
    id: id,
    name: data['name'] as String,
    createdAt: _date(data['createdAt']),
    updatedAt: _date(data['updatedAt']),
  );
}

Fields encodeCategory(PantryCategory value) => {
  'id': value.id,
  'name': value.name,
};

StockItem decodeStock(String id, Fields data) {
  // Беремо календарний день із UTC, щоб часовий пояс не змістив дату придатності.
  final expiration = _date(data['expirationDate'])?.toUtc();
  return StockItem(
    id: id,
    name: data['name'] as String,
    pantryId: data['pantryId'] as String,
    categoryId: data['categoryId'] as String,
    brand: data['brand'] as String,
    quantity: (data['quantity'] as num).toDouble(),
    minimumQuantity: (data['minimumQuantity'] as num).toDouble(),
    unit: data['unit'] as String,
    expirationDate: expiration == null
        ? null
        : DateTime(expiration.year, expiration.month, expiration.day),
    notes: data['notes'] as String,
    photoUrl: data['photoUrl'] as String?,
    photoStoragePath: data['photoStoragePath'] as String?,
    shopping: data['shopping'] as bool? ?? false,
    createdAt: _date(data['createdAt']) ?? _pendingDate,
    updatedAt: _date(data['updatedAt']) ?? _pendingDate,
  );
}

Fields encodeStock(StockItem value) {
  final expiration = value.expirationDate;
  return {
    'id': value.id,
    'name': value.name,
    'pantryId': value.pantryId,
    'categoryId': value.categoryId,
    'brand': value.brand,
    'quantity': value.quantity,
    'minimumQuantity': value.minimumQuantity,
    'unit': value.unit,
    'expirationDate': expiration == null
        ? null
        : Timestamp.fromDate(
            DateTime.utc(expiration.year, expiration.month, expiration.day),
          ),
    'notes': value.notes,
  };
}

UserProfile decodeProfile(String id, Fields data) {
  final settings = data['reminderSettings'] as Map?;
  return UserProfile(
    uid: id,
    name: data['name'] as String,
    email: data['email'] as String,
    photoUrl: data['photoUrl'] as String?,
    photoStoragePath: data['photoStoragePath'] as String?,
    createdAt: _date(data['createdAt']),
    updatedAt: _date(data['updatedAt']),
    settings: ReminderSettings(
      expiration: settings?['expiration'] as bool? ?? true,
      lowStock: settings?['lowStock'] as bool? ?? true,
    ),
  );
}

Fields encodeSettings(ReminderSettings settings) => {
  'expiration': settings.expiration,
  'lowStock': settings.lowStock,
};

Reminder decodeReminder(Fields data) {
  return Reminder(
    stockItemId: data['stockItemId'] as String,
    type: ReminderType.values.byName(data['type'] as String),
    scheduledAt: _date(data['scheduledAt'])!,
    status: data['status'] as String,
    createdAt: _date(data['createdAt']),
    updatedAt: _date(data['updatedAt']),
  );
}

Fields encodeReminder(Reminder value) => {
  'id': value.id,
  'stockItemId': value.stockItemId,
  'type': value.type.name,
  'status': value.status,
  'scheduledAt': Timestamp.fromDate(value.scheduledAt),
};

MediaFile decodeMedia(String id, Fields data) {
  return MediaFile(
    id: id,
    fileName: data['fileName'] as String,
    contentType: data['contentType'] as String,
    size: data['size'] as int,
    downloadUrl: data['downloadUrl'] as String,
    storagePath: data['storagePath'] as String,
    entityType: data['entityType'] as String,
    entityId: data['entityId'] as String,
    uploadedAt: _date(data['uploadedAt']),
    pendingDelete: data['pendingDelete'] as bool? ?? false,
  );
}

Fields encodeMedia(MediaFile value) => {
  'id': value.id,
  'fileName': value.fileName,
  'contentType': value.contentType,
  'size': value.size,
  'downloadUrl': value.downloadUrl,
  'storagePath': value.storagePath,
  'entityType': value.entityType,
  'entityId': value.entityId,
  'pendingDelete': value.pendingDelete,
  'uploadedAt': FieldValue.serverTimestamp(),
};
